#!/bin/sh
# 生成一致性向量（FR-20）：对固定模块插桩并写入期望读数。
# 需要设置 LIWENFUEL_WASM5 与一个已构建的 liwenfuel。
set -e
cd "$(dirname "$0")"
BIN="${LIWENFUEL_BIN:-../../_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe}"

# 生成输入模块
python3 - <<'PY'
def uleb(n):
    out=[]
    while True:
        b=n&0x7f; n>>=7
        if n==0: out.append(b); break
        out.append(b|0x80)
    return bytes(out)
def mod(body, ret=True):
    b=b"\x00\x61\x73\x6d\x01\x00\x00\x00"
    ty = b"\x60\x00\x01\x7f" if ret else b"\x60\x00\x00"
    b+=bytes([1])+uleb(1+len(ty))+uleb(1)+ty
    b+=bytes([3,2,1,0])
    b+=bytes([7,7,1,3])+b"run"+bytes([0,0])
    fb=b"\x00"+body
    cb=uleb(1)+uleb(len(fb))+fb
    b+=bytes([0x0a])+uleb(len(cb))+cb
    return b
open('src_add.wasm','wb').write(mod(b"\x41\x01\x41\x02\x6a\x0b"))
open('src_const.wasm','wb').write(mod(b"\x41\x2a\x0b"))
PY

# 插桩（固定 start-fuel）
"$BIN" instrument src_add.wasm -o add.metered.wasm --start-fuel 100 --cert off >/dev/null
"$BIN" instrument src_const.wasm -o const.metered.wasm --start-fuel 50 --cert off >/dev/null
# 预算不足：add 模块成本 3，start-fuel 2 ⇒ strict 在计量点 trap。
"$BIN" instrument src_add.wasm -o trap.metered.wasm --start-fuel 2 --cert off >/dev/null

cat > add.json <<'JSON'
{ "module": "add.metered.wasm", "invoke": "run", "expect_status": 0, "expect_trap": false, "expect_class": "completed" }
JSON
cat > const.json <<'JSON'
{ "module": "const.metered.wasm", "invoke": "run", "expect_status": 0, "expect_trap": false, "expect_class": "completed" }
JSON
cat > trap.json <<'JSON'
{ "module": "trap.metered.wasm", "invoke": "run", "expect_status": 0, "expect_trap": true, "expect_class": "unclassified_trap" }
JSON
echo "vectors written"
