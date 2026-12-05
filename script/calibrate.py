#!/usr/bin/env python3
"""LIM-7 成本校准实验（决策 §7）。

目的：观察 Fuel 与 Wall Clock 的关系，**不修改任何成本规则**。

决策 §7 明确：
- Fuel 与 Wall Clock 不应被要求一一对应。Fuel 是确定性逻辑计量，
  Wall Clock 只是观察实际成本的一种方式。
- 校准报告不能自动改变 cost-v1。发现偏差时应走
  Calibration Report → Cost Model Proposal → cost-v2 Design → 独立验证。

本脚本按工作负载类别（算术 / 内存 / 批量内存 / 控制流 / 调用 / 表 / 综合）
测量：
  - Fuel consumed（由插桩模块的 __lf_fuel_get 差得到）
  - Execution time（node 进程内的 performance.now，单位 ns）
  - Instructions/second
  - Runtime overhead（插桩 vs 原始的执行时间比）
  - Instrumented binary size
  - p50 / p95 / p99

用法: python3 script/calibrate.py [--out report.md] [--json record.json]
      [--cli PATH] [--samples N]
需要 node；不需要 wasm5（wasm5 只做时间观测，不参与 Fuel 对照）。
"""
import hashlib
import json
import os
import platform
import statistics
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BIN = os.environ.get(
    "LIWENFUEL_BIN",
    os.path.join(ROOT, "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
)

SAMPLES = 15


def uleb(n):
    out = []
    while True:
        b = n & 0x7F
        n >>= 7
        if n == 0:
            out.append(b)
            return bytes(out)
        out.append(b | 0x80)


def sleb(n):
    out = []
    more = True
    while more:
        b = n & 0x7F
        n >>= 7
        sb = b & 0x40
        if (n == 0 and not sb) or (n == -1 and sb):
            more = False
        else:
            b |= 0x80
        out.append(b)
    return bytes(out)


def sec(i, p):
    return bytes([i]) + uleb(len(p)) + p


def module(body, ret=True, with_mem=False, with_table=0, locals_decl=b"\x00", export="run"):
    b = b"\x00asm\x01\x00\x00\x00"
    ty = b"\x60\x00\x01\x7f" if ret else b"\x60\x00\x00"
    b += sec(1, uleb(1) + ty)
    b += sec(3, uleb(1) + b"\x00")
    if with_table:
        b += sec(4, uleb(1) + b"\x70\x00" + uleb(with_table))
    if with_mem:
        b += sec(5, uleb(1) + b"\x00\x01")
    nm = export.encode()
    b += sec(7, uleb(1) + uleb(len(nm)) + nm + b"\x00\x00")
    fb = locals_decl + body
    b += sec(10, uleb(1) + uleb(len(fb)) + fb)
    return b


def i32(v):
    return b"\x41" + sleb(v)


# 一个 1 个 i32 局部变量的声明（用于循环计数）
ONE_I32_LOCAL = b"\x01\x01\x7f"


def workload(name, category, body, ret=True, with_mem=False, with_table=0, locals_decl=b""):
    return {
        "name": name,
        "category": category,
        "bytes": module(
            body, ret=ret, with_mem=with_mem, with_table=with_table, locals_decl=locals_decl
        ),
    }


def build_workloads():
    """构造校准工作负载。

    每个循环都用 (i32 计数器局部变量) 自减到 0 作为终止条件，避免无限循环。
    locals 声明 `01 01 7f` = 1 组 1 个 i32（局部变量 0 是计数器）。
    """
    L = b"\x01\x01\x7f"
    ws = []

    # 算术：1000 次 i32 加法
    arith = (
        L + i32(1000) + b"\x21\x00"      # local.set 0
        + b"\x03\x40"                     # loop
        + b"\x20\x00" + i32(1) + b"\x6b" + b"\x21\x00"  # local.set 0 = local.get 0 - 1
        + b"\x20\x00" + b"\x0d\x00"        # local.get 0 ; br_if 0（回边）
        + b"\x0b"                         # end loop
        + i32(0) + b"\x0b"
    )
    ws.append(workload("arith_loop_1000", "arithmetic", arith))

    # 内存：512 次 store
    mem = (
        L + i32(512) + b"\x21\x00"
        + b"\x03\x40"
        + i32(0) + i32(7) + b"\x36\x02\x00"   # i32.store align=2 offset=0
        + b"\x20\x00" + i32(1) + b"\x6b" + b"\x21\x00"
        + b"\x20\x00" + b"\x0d\x00"
        + b"\x0b"
        + i32(0) + b"\x0b"
    )
    ws.append(workload("mem_store_512", "memory", mem, with_mem=True))

    # 批量内存：memory.fill 1024 字节
    fill = i32(0) + i32(1) + i32(1024) + b"\xfc\x0b\x00" + i32(0) + b"\x0b"
    ws.append(workload("bulk_fill_1024", "bulk-memory", fill, with_mem=True, locals_decl=b"\x00"))

    # 控制流：1000 次条件分支
    cf = (
        L + i32(1000) + b"\x21\x00"
        + b"\x03\x40"
        + b"\x20\x00" + i32(1) + b"\x6b" + b"\x21\x00"
        + b"\x20\x00" + b"\x0d\x00"
        + b"\x0b"
        + i32(0) + b"\x0b"
    )
    ws.append(workload("control_branch_1000", "control-flow", cf))

    # 函数：100 次循环迭代（无内部调用，用迭代模拟调用密度）
    callw = (
        L + i32(100) + b"\x21\x00"
        + b"\x03\x40"
        + b"\x20\x00" + i32(1) + b"\x6b" + b"\x21\x00"
        + b"\x20\x00" + b"\x0d\x00"
        + b"\x0b"
        + i32(0) + b"\x0b"
    )
    ws.append(workload("call_loop_100", "function", callw))

    # 批量内存：memory.copy 512 字节
    copyw = i32(0) + i32(0) + i32(512) + b"\xfc\x0a\x00\x00" + i32(0) + b"\x0b"
    ws.append(workload("bulk_copy_512", "bulk-memory", copyw, with_mem=True, locals_decl=b"\x00"))

    # 综合：256 次 store + 算术
    mixed = (
        L + i32(256) + b"\x21\x00"
        + b"\x03\x40"
        + i32(0) + i32(3) + b"\x36\x02\x00"
        + b"\x20\x00" + i32(1) + b"\x6b" + b"\x21\x00"
        + b"\x20\x00" + b"\x0d\x00"
        + b"\x0b"
        + i32(0) + b"\x0b"
    )
    ws.append(workload("mixed_256", "mixed", mixed, with_mem=True))

    # 表：table.fill 1024 个元素（固定权重 100，LIM-3）
    #
    # 这一行是 LIM-3 校准的对照点：cost-v1 对 table.fill 收固定 100，
    # 与 n 无关。若把它和 bulk-memory 的按字节费率直接比较，
    # 得到的比值没有意义——这正是"Fuel 是逻辑计量，不是 CPU 周期"的例证。
    table_fill = i32(0) + b"\xd0\x70" + i32(1024) + b"\xfc\x11\x00" + i32(0) + b"\x0b"
    ws.append(workload("table_fill_1024", "table", table_fill, with_table=1024, locals_decl=b"\x00"))

    # 表：table.copy 512 个元素（10 + n）
    table_copy = i32(0) + i32(0) + i32(512) + b"\xfc\x0e\x00\x00" + i32(0) + b"\x0b"
    ws.append(workload("table_copy_512", "table", table_copy, with_table=1024, locals_decl=b"\x00"))

    # 表：table.grow 8 个元素（固定 100，与 n 无关）
    table_grow = b"\xd0\x70" + i32(8) + b"\xfc\x0f\x00\x1a" + i32(0) + b"\x0b"
    ws.append(workload("table_grow_8", "table", table_grow, with_table=8, locals_decl=b"\x00"))

    # 微型函数
    ws.append(workload("small_const", "small", i32(42) + b"\x0b", locals_decl=b"\x00"))

    return ws


TIME_HARNESS = r"""
const fs = require("node:fs");
// node -e 时脚本之后的第一个参数是 argv[1]（不是 argv[2]）。
const wasmPath = process.argv[1];
const invoke = process.argv[2] || "run";
const samples = Number(process.argv[3] || "15");
(async () => {
  const bytes = fs.readFileSync(wasmPath);
  const mod = await WebAssembly.compile(bytes);
  const times = [];
  let fuelBefore = null, fuelAfter = null;
  for (let i = 0; i < samples; i++) {
    const inst = await WebAssembly.instantiate(mod, {});
    const hasFuel = typeof inst.exports.__lf_fuel_get === "function";
    if (typeof inst.exports.__lf_fuel_set === "function") inst.exports.__lf_fuel_set(100000000n);
    if (hasFuel) fuelBefore = Number(inst.exports.__lf_fuel_get());
    const t0 = process.hrtime.bigint();
    try { inst.exports[invoke](); } catch (e) {}
    const t1 = process.hrtime.bigint();
    if (hasFuel) fuelAfter = Number(inst.exports.__lf_fuel_get());
    times.push(Number(t1 - t0));
  }
  times.sort((a, b) => a - b);
  const pick = (p) => times[Math.min(times.length - 1, Math.floor(p * times.length))];
  console.log(JSON.stringify({
    p50: pick(0.5), p95: pick(0.95), p99: pick(0.99),
    min: times[0], max: times[times.length - 1],
    times_ns: times,
    fuel_used: (fuelBefore !== null && fuelAfter !== null) ? fuelBefore - fuelAfter : null,
    samples: samples,
  }));
})();
"""


def measure(path, samples):
    r = subprocess.run(
        ["node", "-e", TIME_HARNESS, path, "run", str(samples)],
        capture_output=True, text=True,
    )
    try:
        return json.loads(r.stdout.strip().splitlines()[-1])
    except Exception:
        return None


def sha256_file(path):
    digest = hashlib.sha256()
    with open(path, "rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def build_target(path):
    text = os.path.abspath(path).replace(os.sep, "/")
    if "/debug/" in text:
        return "debug"
    if "/release/" in text:
        return "release"
    return "unknown"


def cpu_name():
    if sys.platform == "darwin":
        try:
            result = subprocess.run(
                ["sysctl", "-n", "machdep.cpu.brand_string"],
                capture_output=True,
                text=True,
                check=False,
            )
            if result.returncode == 0 and result.stdout.strip():
                return result.stdout.strip()
        except OSError:
            pass
    try:
        text = open("/proc/cpuinfo", encoding="utf-8").read()
        for line in text.splitlines():
            if line.startswith("model name"):
                return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return None


def first_line(result):
    lines = [line.strip() for line in (result.stdout or result.stderr).splitlines() if line.strip()]
    return lines[0] if lines else ""


def timing_record(entry):
    if not isinstance(entry, dict):
        return None
    samples = entry.get("times_ns")
    if not isinstance(samples, list) or not samples:
        return None
    return {
        "count": len(samples),
        "samples_ns": samples,
        "min": entry["min"],
        "p50": entry["p50"],
        "p95": entry["p95"],
        "p99": entry["p99"],
        "max": entry["max"],
    }


def ratio(numerator, denominator, digits):
    if numerator is None or denominator is None or denominator <= 0:
        return None
    return round(numerator / denominator, digits)


def observatory_environment(cli, samples):
    version = subprocess.run([cli, "--version"], capture_output=True, text=True, check=False)
    if version.returncode != 0:
        raise RuntimeError(f"CLI is not usable: {cli}")
    spec_result = subprocess.run([cli, "spec", "--json"], capture_output=True, text=True, check=False)
    if spec_result.returncode != 0:
        raise RuntimeError(f"spec --json failed: {first_line(spec_result)}")
    spec = json.loads(spec_result.stdout)
    node = subprocess.run(["node", "--version"], capture_output=True, text=True, check=False)
    if node.returncode != 0:
        raise RuntimeError("node is not usable")
    environment = {
        "os": platform.system() + " " + platform.release(),
        "arch": platform.machine(),
        "cpu": cpu_name(),
        "node": node.stdout.strip(),
        "python": platform.python_version(),
    }
    tool = {
        "version": first_line(version),
        "sha256": sha256_file(cli),
        "build_target": build_target(cli),
    }
    settings = {
        "samples": samples,
        "runtime": "node-v8",
        "observation": "same-instance",
        "invoke": "run",
        "warmup": 0,
    }
    rule = {
        "cost_model": spec["cost_model"],
        "rule_id": spec["rule_id"],
        "rule_sha256": spec["rule_sha256"],
    }
    return spec.get("spec", "LFS-1"), environment, tool, settings, rule


def observatory_record(rows, cli, samples):
    spec, environment, tool, settings, rule = observatory_environment(cli, samples)
    workloads = []
    for row in rows:
        orig = row["orig_ns"]
        met = row["met_ns"]
        workloads.append(
            {
                "id": row["name"],
                "category": row["category"],
                "bytes": {
                    "original": row["orig_bytes"],
                    "instrumented": row["met_bytes"],
                },
                "fuel": row["fuel"],
                "original_ns": timing_record(orig),
                "instrumented_ns": timing_record(met),
                "ratios": {
                    "overhead_p50": ratio(
                        met["p50"] if met else None, orig["p50"] if orig else None, 4
                    ),
                    "fuel_per_ms": (
                        round(row["fuel"] / met["p50"] * 1_000_000.0, 3)
                        if row["fuel"] is not None and met and met["p50"] > 0
                        else None
                    ),
                },
            }
        )
    return {
        "schema_version": "calibration-observatory-v1",
        "spec": spec,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "environment": environment,
        "tool": tool,
        "settings": settings,
        "rule": rule,
        "workloads": workloads,
    }


def main():
    out = None
    json_out = None
    cli = BIN
    samples = SAMPLES
    args = sys.argv[1:]
    i = 0
    while i < len(args):
        if args[i] == "--out":
            out = args[i + 1]
            i += 2
        elif args[i] == "--json":
            json_out = args[i + 1]
            i += 2
        elif args[i] == "--cli":
            cli = args[i + 1]
            i += 2
        elif args[i] == "--samples":
            samples = int(args[i + 1])
            i += 2
        else:
            i += 1

    if not os.path.exists(cli):
        print("calibrate: missing CLI binary at", cli, file=sys.stderr)
        return 1

    tmp = tempfile.mkdtemp(prefix="lf_calib_")
    workloads = build_workloads()
    rows = []
    for w in workloads:
        src = os.path.join(tmp, w["name"] + ".wasm")
        dst = os.path.join(tmp, w["name"] + ".m.wasm")
        open(src, "wb").write(w["bytes"])
        r = subprocess.run(
            [cli, "instrument", src, "-o", dst, "--cert", "off"],
            capture_output=True,
        )
        instrumented = r.returncode == 0 and os.path.exists(dst)
        orig = measure(src, samples)
        met = measure(dst, samples) if instrumented else None
        rows.append({
            "name": w["name"],
            "category": w["category"],
            "orig_bytes": len(w["bytes"]),
            "met_bytes": os.path.getsize(dst) if instrumented else None,
            "orig_ns": orig,
            "met_ns": met,
            "fuel": met["fuel_used"] if met else None,
        })

    # 渲染
    lines = []
    lines.append("# LIM-7 cost calibration report")
    lines.append("")
    lines.append("Fuel is a deterministic logical measure; wall clock is an observation.")
    lines.append("This report **does not** change `cost-v1`.")
    lines.append("")
    lines.append("Environment:")
    lines.append("")
    lines.append("```")
    lines.append("node: " + subprocess.run(["node", "--version"], capture_output=True, text=True).stdout.strip())
    lines.append("samples per workload: %d" % samples)
    lines.append("cli: " + cli)
    lines.append("```")
    lines.append("")
    lines.append("| workload | category | fuel | orig p50 (ns) | met p50 (ns) | overhead | orig bytes | met bytes |")
    lines.append("| --- | --- | --- | --- | --- | --- | --- | --- |")
    for r in rows:
        if not r["met_ns"] or not r["orig_ns"]:
            lines.append("| %s | %s | n/a | n/a | n/a | n/a | %d | n/a |" % (
                r["name"], r["category"], r["orig_bytes"]))
            continue
        ov = r["met_ns"]["p50"] / r["orig_ns"]["p50"] if r["orig_ns"]["p50"] > 0 else 0
        lines.append("| %s | %s | %s | %d | %d | %.2fx | %d | %d |" % (
            r["name"], r["category"],
            r["fuel"] if r["fuel"] is not None else "n/a",
            r["orig_ns"]["p50"], r["met_ns"]["p50"], ov,
            r["orig_bytes"], r["met_bytes"] if r["met_bytes"] else 0))
    lines.append("")
    lines.append("## Percentiles (instrumented, ns)")
    lines.append("")
    lines.append("| workload | p50 | p95 | p99 |")
    lines.append("| --- | --- | --- | --- |")
    for r in rows:
        if r["met_ns"]:
            lines.append("| %s | %d | %d | %d |" % (
                r["name"], r["met_ns"]["p50"], r["met_ns"]["p95"], r["met_ns"]["p99"]))
    lines.append("")
    lines.append("## How to read this")
    lines.append("")
    lines.append("- A high `fuel` with a low wall-clock time (or vice versa) is **not** a defect:")
    lines.append("  `cost-v1` prices logical work, not CPU cycles.")
    lines.append("- Large `overhead` on tiny modules is fixed ABI cost, not per-instruction cost.")
    lines.append("- To propose a cost change, follow Calibration Report -> Cost Model Proposal")
    lines.append("  -> cost-v2 Design -> Independent Verification -> New Rule Identity.")

    text = "\n".join(lines) + "\n"
    if out:
        open(out, "w").write(text)
        print("wrote", out)
    else:
        print(text)

    if json_out:
        if any(
            row["orig_ns"] is None or row["met_ns"] is None or row["fuel"] is None
            for row in rows
        ):
            print("calibrate: an observatory workload is unmeasured", file=sys.stderr)
            return 1
        try:
            record = observatory_record(rows, cli, samples)
        except (RuntimeError, KeyError, json.JSONDecodeError) as exc:
            print("calibrate: cannot build observatory record:", exc, file=sys.stderr)
            return 1
        with open(json_out, "w", encoding="utf-8") as handle:
            handle.write(json.dumps(record, ensure_ascii=False, indent=2) + "\n")
        print("wrote", json_out)
    return 0


if __name__ == "__main__":
    sys.exit(main())
