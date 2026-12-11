#!/usr/bin/env python3
"""生成 C0-C4 结构化一致性向量（I-04，决策 §四）。

每个等级生成一组向量，并写入 manifest.json 说明期望：

  C0 binary acceptance  : 原模块与插桩模块都能被加载；不支持的特性拒绝
  C1 guest semantics    : 返回值 / 是否 trap
  C2 fuel ledger        : 初始 / 消耗 / 剩余 fuel 与 status
  C3 exhaustion         : 刚好够 / 少 1 / 为 0
  C4 dynamic-cost       : memory.fill / memory.copy 的 0/1/8/64/1024 规模

用法: python3 gen_levels.py <outdir> <liwenfuel-binary>
"""
import json
import os
import subprocess
import sys

OUT = sys.argv[1]
BIN = sys.argv[2]
os.makedirs(OUT, exist_ok=True)

# 清理上一次生成留下的同名产物。
#
# 这一步不只是整洁问题：如果只为新增的操作生成向量而留下旧向量，
# 旧向量会继续被计数，报告里的"N/N 通过"就会混入上一轮的规模点。
# 只删本脚本生成的命名空间，不碰目录里的其他文件。
OWNED_PREFIXES = ("c0_", "c1_", "c2_", "c3_", "c4_")
OWNED_EXACT = ("manifest.json",)
for name in os.listdir(OUT):
    owned = name in OWNED_EXACT or any(name.startswith(p) for p in OWNED_PREFIXES)
    if owned:
        try:
            os.remove(os.path.join(OUT, name))
        except FileNotFoundError:
            # 并发的另一个生成实例已经删过；清理是幂等的，不是错误。
            pass


def uleb(n):
    out = []
    while True:
        b = n & 0x7F
        n >>= 7
        if n == 0:
            out.append(b)
            return bytes(out)
        out.append(b | 0x80)


def sec(i, p):
    return bytes([i]) + uleb(len(p)) + p


def module(body, ret=True, with_mem=False, export="run", pre_code=b"", post_code=b"", with_table=0, data_len=0):
    b = b"\x00asm\x01\x00\x00\x00"
    ty = b"\x60\x00\x01\x7f" if ret else b"\x60\x00\x00"
    b += sec(1, uleb(1) + ty)
    b += sec(3, uleb(1) + b"\x00")
    if with_table:
        # 1 张表：funcref(0x70)，无上限(0x00)，min = with_table
        b += sec(4, uleb(1) + b"\x70\x00" + uleb(with_table))
    if with_mem:
        b += sec(5, uleb(1) + b"\x00\x01")
    nm = export.encode()
    b += sec(7, uleb(1) + uleb(len(nm)) + nm + b"\x00\x00")
    b += pre_code
    # data count 节（id 12）的物理秩在 code（id 10）之前，必须排在这里。
    if data_len:
        b += sec(12, uleb(1))
    fb = b"\x00" + body
    b += sec(10, uleb(1) + uleb(len(fb)) + fb)
    b += post_code
    if data_len:
        # 一个被动数据段（memory.init 需要）
        b += sec(11, uleb(1) + b"\x01" + uleb(data_len) + b"\x00" * data_len)
    return b


def instrument(src_bytes, name, start_fuel, policy="strict"):
    src = os.path.join(OUT, name + ".src.wasm")
    dst = os.path.join(OUT, name + ".metered.wasm")
    open(src, "wb").write(src_bytes)
    cmd = [BIN, "instrument", src, "-o", dst, "--start-fuel", str(start_fuel)]
    if policy == "bounded_lazy":
        cmd += ["--policy", "bounded-lazy"]
    r = subprocess.run(cmd, capture_output=True, encoding="utf-8")
    if r.returncode != 0:
        raise SystemExit("instrument failed for %s: %s" % (name, r.stderr))
    return name + ".metered.wasm"


def write_vec(name, meta, start_fuel=None):
    # `start_fuel` 是插桩期写入模块的初始燃料，执行器需要它扣减 `start`
    # 已消耗的部分；放在对象首位，便于按字段名直接读取。
    if start_fuel is not None:
        meta = {"start_fuel": start_fuel, **meta}
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump(meta, f, indent=2)
        f.write("\n")


manifest = {}

# --- C0: binary acceptance -------------------------------------------------
# 原模块与插桩模块都在向量里，C0 要求两者都能被引擎加载。
c0_src = module(b"\x41\x2a\x0b")
c0_m = instrument(c0_src, "c0_const", 1000)
write_vec("c0_const_original", {
    "level": "C0", "module": "c0_const.src.wasm", "invoke": "run",
    "expect": {"loads": True},
})
write_vec("c0_const_metered", {
    "level": "C0", "module": c0_m, "invoke": "run",
    "expect": {"loads": True},
}, start_fuel=1000)

# --- C1: guest semantics ---------------------------------------------------
c1_m = instrument(module(b"\x41\x01\x41\x02\x6a\x0b"), "c1_add", 1000)
write_vec("c1_add", {
    "level": "C1", "module": c1_m, "invoke": "run",
    "expect": {"result": "3", "trapped": False},
}, start_fuel=1000)
# 业务 trap：unreachable
c1_trap_m = instrument(module(b"\x00\x0b", ret=False), "c1_trap", 1000)
write_vec("c1_trap", {
    "level": "C1", "module": c1_trap_m, "invoke": "run",
    "expect": {"trapped": True, "class": "guest_trap"},
}, start_fuel=1000)

# --- C2: fuel ledger -------------------------------------------------------
# 直线模块成本 3；预算 1000 ⇒ 剩余 997。
c2_m = instrument(module(b"\x41\x01\x41\x02\x6a\x0b"), "c2_ledger", 1000)
write_vec("c2_ledger", {
    "level": "C2", "module": c2_m, "invoke": "run",
    "expect": {"fuel_before": 1000, "fuel_after": 997, "status": 0, "class": "completed"},
}, start_fuel=1000)

# --- C3: exhaustion semantics ---------------------------------------------
# 直线成本 3：预算 3 刚好够；预算 2 少 1；预算 0 为 0。
for tag, fuel, exp_class in [
    ("exact", 3, "completed"),
    ("minus1", 2, "fuel_exhausted"),
    ("zero", 0, "fuel_exhausted"),
]:
    m = instrument(module(b"\x41\x01\x41\x02\x6a\x0b"), "c3_" + tag, fuel)
    # C3 的预算来自插桩期 start_fuel，运行期不得再设 --fuel 覆盖它。
    write_vec("c3_" + tag, {
        "level": "C3", "module": m, "invoke": "run",
        "budget": {"mode": "instrument", "start_fuel": fuel},
        "expect": {"class": exp_class},
    }, start_fuel=fuel)

# --- C4: dynamic-cost vectors ---------------------------------------------
# 覆盖 cost-v1 声明的**每一类**动态成本公式，而不只是 memory.fill：
#
#   memory.fill  / memory.copy : 10 + ceil(n/8)        （按字节）
#   memory.init                : 10 + n                （按元素）
#   table.copy                 : 10 + n                （按元素）
#   table.grow / table.fill    : 固定 100（LIM-3，不随 n 增长）
#
# 每个规模点的期望值都是"静态前缀成本 + 动态公式"，两侧都由同一份
# cost-v1 定义推出；运行时由真实引擎核对（决策 §四）。


def uleb_sleb(n):
    """i32.const 的 SLEB128。必须按有符号编码：0x40 单独出现是 -64，不是 64。"""
    out = []
    more = True
    while more:
        b = n & 0x7F
        n >>= 7
        sign_bit = b & 0x40
        if (n == 0 and not sign_bit) or (n == -1 and sign_bit):
            more = False
        else:
            b |= 0x80
        out.append(b)
    return bytes(out)


CONST = 1  # 每条 i32.const 的静态成本


def expected_bulk(n):
    """10 + ceil(n/8)，加三条 i32.const。"""
    return 3 * CONST + 10 + (n + 7) // 8


def expected_linear(n):
    """10 + n，加三条 i32.const。"""
    return 3 * CONST + 10 + n


def expected_fixed():
    """固定 100，加三条压栈指令（i32.const / ref.null / i32.const）。"""
    return 3 * CONST + 100


C4_SIZES = [0, 1, 8, 64, 1024]
c4_ops = {}


def add_c4(op, n, src, want, fuel=100000):
    name = "c4_%s_%d" % (op, n)
    m = instrument(src, name, fuel)
    write_vec(name, {
        "level": "C4", "module": m, "invoke": "run",
        "dynamic": {"op": op, "n": n},
        "expect": {"fuel_used": want},
    }, start_fuel=fuel)
    c4_ops.setdefault(op, 0)
    c4_ops[op] += 1


for n in C4_SIZES:
    # memory.fill：dst=0 ; val=1 ; len=n
    add_c4("memory.fill", n, module(
        b"\x41\x00\x41\x01\x41" + uleb_sleb(n) + b"\xfc\x0b\x00\x0b",
        ret=False, with_mem=True), expected_bulk(n))

    # memory.copy：dst=0 ; src=0 ; len=n
    add_c4("memory.copy", n, module(
        b"\x41\x00\x41\x00\x41" + uleb_sleb(n) + b"\xfc\x0a\x00\x00\x0b",
        ret=False, with_mem=True), expected_bulk(n))

    # table.copy：dst=0 ; src=0 ; len=n（10 + n）
    add_c4("table.copy", n, module(
        b"\x41\x00\x41\x00\x41" + uleb_sleb(n) + b"\xfc\x0e\x00\x00\x0b",
        ret=False, with_table=max(n, 1)), expected_linear(n))

    # table.fill：dst=0 ; ref.null ; len=n（固定 100）
    add_c4("table.fill", n, module(
        b"\x41\x00\xd0\x70\x41" + uleb_sleb(n) + b"\xfc\x11\x00\x0b",
        ret=False, with_table=max(n, 1)), expected_fixed())

    # table.grow：ref.null ; delta=n（固定 100）
    add_c4("table.grow", n, module(
        b"\xd0\x70\x41" + uleb_sleb(n) + b"\xfc\x0f\x00\x1a\x0b",
        ret=False, with_table=8), expected_fixed())

    # memory.init：dst=0 ; src=0 ; len=n（10 + n；被动数据段长 16）
    add_c4("memory.init", n, module(
        b"\x41\x00\x41\x00\x41" + uleb_sleb(n) + b"\xfc\x08\x00\x00\x0b",
        ret=False, with_mem=True, data_len=16), expected_linear(n))

with open(os.path.join(OUT, "manifest.json"), "w") as f:
    json.dump({
        "spec": "LFS-1",
        "cost_model": "cost-v1",
        "levels": ["C0", "C1", "C2", "C3", "C4"],
        "c4_coverage": c4_ops,
        "note": "SKIP is not PASS. NOT_APPLICABLE and NOT_COMPARABLE are not PASS.",
    }, f, indent=2)
    f.write("\n")

print("wrote C0-C4 vectors to", OUT)
print("C4 coverage:", json.dumps(c4_ops, sort_keys=True))
