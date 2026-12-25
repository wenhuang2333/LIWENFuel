#!/bin/sh
# LFS-2 five-act demo (Doc 11 §2), executable end to end.
#
# Act 1  bound-v2 + admit-v2: exact budget admits (exit 0), one less exits 20
# Act 2  opt-v1: charge-point drop + V8 speedup; witness tamper -> VF-603/VF-402
# Act 3  multi-dimensional governance: G_STATUS 3, G_STATUS 2, canonical NaN,
#        trace digest
# Act 4  wasm-gc Map: Exact Coalescing sizes, V5 check, VF-801 mutant,
#        receipt_check.py cert-v2 + admit-v2
# Act 5  Studio web core: six tamper attacks; agent sandbox CI demo
#
# Every act asserts its expected outcome; the script stops at the first
# failure and prints the measured total wall time at the end.
#
# Usage: sh script/demo_v2.sh [--cli PATH]
set -eu

HERE=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$HERE/.." && pwd)
cd "$ROOT"

CLI=${LIWENFUEL_BIN:-}
if [ "${1:-}" = "--cli" ]; then CLI=$2; fi
if [ -z "$CLI" ]; then
  if [ -x _build/native/release/build/cmd/liwenfuel/liwenfuel.exe ]; then
    CLI=_build/native/release/build/cmd/liwenfuel/liwenfuel.exe
  else
    CLI=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
  fi
fi
[ -x "$CLI" ] || { echo "demo_v2: missing CLI: $CLI" >&2; exit 2; }
for tool in node python3 wasm-tools wasm-validate; do
  command -v "$tool" >/dev/null 2>&1 || { echo "demo_v2: missing $tool" >&2; exit 2; }
done
NODE=$(command -v node)

WORK="${TMPDIR:-/tmp}/liwenfuel-demo-v2.$$"
mkdir -p "$WORK"
trap 'rm -rf "$WORK"' EXIT INT TERM

START=$(python3 -c 'import time;print(time.time())')
say() { printf '%s\n' "$*"; }
die() { printf 'demo_v2: FAIL: %s\n' "$*" >&2; exit 1; }
json_field() { python3 -c 'import json,sys;d=json.load(open(sys.argv[1]));print(d.get(sys.argv[2]))' "$1" "$2"; }

python3 - "$WORK" <<'PY'
import json, pathlib, sys
work = pathlib.Path(sys.argv[1])
def pol(opt=None, nan=False, stack=True, max_pages=64, trace=False, start=100_000_000):
    return {
      "schema_version":"policy-v1",
      "fuel":{"enforcement":"strict","start_fuel":start,"max_segment_cost":1000},
      "memory_quota":{"max_pages":max_pages,"on_exceed":"trap_status","enforce_static_initial":True},
      "table_quota":{"max_elems":1024,"on_exceed":"trap_status"},
      "stack_depth":({"mode":"unit_depth","max_limit":256,"elide_leaf":False} if stack else None),
      "determinism":{"canonicalize_nan":nan,"reject_nondet_imports":True,"reject_mutable_imported_globals":True,"forbid_floats":False},
      "capability":{"allow_modules":[],"deny_modules":[],"deny_patterns":[],"max_imported_functions":1024,"forbid_start_function":False,"forbid_mutable_imported_globals":True},
      "opt":opt,
      "trace":{"enabled":trace,"mode":"digest","include_edges":True},
    }
(work/"p_mem.json").write_text(json.dumps(pol(max_pages=4),sort_keys=True))
(work/"p_rec.json").write_text(json.dumps(pol(),sort_keys=True))
(work/"p_tail.json").write_text(json.dumps(pol(),sort_keys=True))
(work/"p_nan.json").write_text(json.dumps(pol(nan=True),sort_keys=True))
(work/"p_trace.json").write_text(json.dumps(pol(stack=False,trace=True),sort_keys=True))
PY

# =========================================================================
say "[Act 1] bound-v2 + admit-v2: 0-instruction admission"
cat > "$WORK/act1.wat" <<'WAT'
(module
  (func $inner (param $x i32) (result i32)
    local.get $x
    i32.const 3
    i32.mul)
  (func $outer (param $x i32) (result i32)
    local.get $x
    call $inner
    local.get $x
    i32.const 1
    i32.add
    call $inner
    i32.add)
  (func (export "run") (param $n i32) (result i32)
    (local $i i32) (local $acc i32)
    i32.const 0 local.set $i
    i32.const 0 local.set $acc
    block
      loop
        local.get $i local.get $n i32.ge_u br_if 1
        local.get $acc local.get $i call $outer i32.add local.set $acc
        local.get $i i32.const 1 i32.add local.set $i
        br 0
      end
    end
    local.get $acc))
WAT
wasm-tools parse "$WORK/act1.wat" -o "$WORK/act1.wasm"
"$CLI" bound --v2 "$WORK/act1.wasm" --param 0:0:1024 --export run \
  --report "$WORK/act1.bound.json" --json > "$WORK/act1.bound.out" || die "bound-v2 failed"
FUEL=$(json_field "$WORK/act1.bound.json" fuel_upper)
DEPTH=$(json_field "$WORK/act1.bound.json" max_depth)
MEM=$(json_field "$WORK/act1.bound.json" max_mem_pages)
POLY=$(json_field "$WORK/act1.bound.json" fuel_poly)
say "  bound: $POLY; U_fuel=$FUEL U_depth=$DEPTH U_mem=$MEM"
"$CLI" admit --bound "$WORK/act1.bound.json" --original "$WORK/act1.wasm" \
  --arg 1024 --fuel "$FUEL" --depth "$DEPTH" --mem-pages "$MEM" \
  --json > "$WORK/act1.admit.json" || die "exact budget was rejected"
say "  exact budget -> admit exit 0"
set +e
"$CLI" admit --bound "$WORK/act1.bound.json" --original "$WORK/act1.wasm" \
  --arg 1024 --fuel $((FUEL - 1)) --depth "$DEPTH" --mem-pages "$MEM" \
  --json > "$WORK/act1.reject.json"
CODE=$?
set -e
[ "$CODE" -eq 20 ] || die "one-less budget exited $CODE, expected 20"
say "  budget-1 -> exit 20 (no engine started)"

# =========================================================================
say "[Act 2] opt-v1: charge-point drop, V8 speedup, witness tamper"
cat > "$WORK/extract.mjs" <<'JS'
import { writeFileSync } from "node:fs";
const core = await import(process.argv[2]);
const samples = JSON.parse(core.web_demo_samples());
const s = samples.find((x) => x.id === process.argv[3]);
if (!s) { console.error("missing sample"); process.exit(2); }
writeFileSync(process.argv[4], Buffer.from(s.wasm_base64, "base64"));
writeFileSync(process.argv[5], s.policy_json);
JS
"$NODE" "$WORK/extract.mjs" "$ROOT/studio/vendor/liwenfuel-web.js" branch_loop_opt "$WORK/sample.wasm" "$WORK/sample.policy.json"
python3 - "$WORK" <<'PY'
import json, pathlib, sys
work = pathlib.Path(sys.argv[1])
p = json.loads((work/"sample.policy.json").read_text())
(work/"sample.strict.policy.json").write_text(json.dumps({**p, "opt": None}, sort_keys=True))
PY
"$CLI" govern "$WORK/sample.wasm" -o "$WORK/sample.strict.wasm" \
  --policy "$WORK/sample.strict.policy.json" --witness "$WORK/sample.strict.wit.json" \
  --json > "$WORK/sample.strict.out" || die "strict govern failed"
"$CLI" govern "$WORK/sample.wasm" -o "$WORK/sample.opt.wasm" \
  --policy "$WORK/sample.policy.json" --witness "$WORK/sample.opt.wit.json" \
  --cert-out "$WORK/sample.opt.cert.json" --json > "$WORK/sample.opt.out" || die "opt govern failed"
python3 - "$WORK" <<'PY'
import json, pathlib, sys
work = pathlib.Path(sys.argv[1])
s = json.loads((work/"sample.strict.out").read_text())
o = json.loads((work/"sample.opt.out").read_text())
cs, co = s["cert_v2"]["charge_points"], o["cert_v2"]["charge_points"]
print("  charge points: strict %d -> opt %d (%.1f%% drop)" % (cs, co, 100.0*(cs-co)/cs))
w = json.loads((work/"sample.opt.wit.json").read_text())
print("  witness: %d coalesced regions, %d elided NaN sites, %d elided leaf frames" % (
  sum(len(f["coalesced_regions"]) for f in w["functions"]),
  sum(len(f["elided_nan_sites"]) for f in w["functions"]),
  sum(1 for f in w["functions"] if f["elided_leaf_stack"])))
PY
STRICT_MS=$("$NODE" script/bench_v8.mjs "$WORK/sample.strict.wasm" run "[1000]" --iters 1 --samples 7 --warmup 1 \
  | python3 -c 'import json,sys;print("%.4f"%json.load(sys.stdin)["p50"])')
OPT_MS=$("$NODE" script/bench_v8.mjs "$WORK/sample.opt.wasm" run "[1000]" --iters 1 --samples 7 --warmup 1 \
  | python3 -c 'import json,sys;print("%.4f"%json.load(sys.stdin)["p50"])')
python3 -c "s=float('$STRICT_MS');o=float('$OPT_MS');print('  V8 p50: strict %.4f ms -> opt %.4f ms (%.1fx)'%(s,o,s/o))"
python3 - "$WORK" <<'PY'
import json, pathlib, sys
work = pathlib.Path(sys.argv[1])
w = json.loads((work/"sample.opt.wit.json").read_text())
for f in w["functions"]:
    for r in f["coalesced_regions"]:
        r["hoisted_cost"] = max(0, r["hoisted_cost"] - 1)
        break
    else:
        continue
    break
with (work/"sample.tampered.wit.json").open("w") as fh:
    json.dump(w, fh, separators=(",", ":"))
PY
set +e
"$CLI" verify --v2 "$WORK/sample.opt.wasm" --original "$WORK/sample.wasm" \
  --policy "$WORK/sample.policy.json" --witness "$WORK/sample.tampered.wit.json" \
  --json > "$WORK/tamper.verify.json"
CODE=$?
set -e
[ "$CODE" -ne 0 ] || die "tampered witness was accepted"
CODES=$(python3 -c 'import json,sys;print(" ".join(v["code"] for v in json.load(open(sys.argv[1])).get("violations",[])))' "$WORK/tamper.verify.json")
case " $CODES " in
  *" VF-603 "*|*" VF-402 "*) say "  witness tamper -> $CODES" ;;
  *) die "expected VF-603/VF-402, got: $CODES" ;;
esac

# =========================================================================
say "[Act 3] multi-dimensional governance and cross-engine determinism"
cat > "$WORK/mem.wat" <<'WAT'
(module
  (memory 1)
  (func (export "run") (result i32)
    i32.const -1
    memory.grow))
WAT
cat > "$WORK/rec.wat" <<'WAT'
(module
  (func $rec (param $n i32) (result i32)
    local.get $n i32.eqz
    if (result i32)
      i32.const 0
    else
      local.get $n i32.const 1 i32.sub call $rec
      local.get $n i32.add
    end)
  (func (export "run") (param $n i32) (result i32)
    local.get $n call $rec))
WAT
cat > "$WORK/tail.wat" <<'WAT'
(module
  (func $sum (param $n i32) (param $acc i32) (result i32)
    local.get $n i32.eqz
    if (result i32)
      local.get $acc
    else
      local.get $n i32.const 1 i32.sub
      local.get $acc local.get $n i32.add
      return_call $sum
    end)
  (func (export "run") (param $n i32) (result i32)
    local.get $n i32.const 0 call $sum))
WAT
cat > "$WORK/nan.wat" <<'WAT'
(module
  (func (export "run") (result i32)
    f32.const 0
    f32.const 0
    f32.div
    i32.reinterpret_f32))
WAT
cat > "$WORK/trace.wat" <<'WAT'
(module
  (func (export "run") (param $n i32) (result i32)
    (local $i i32) (local $acc i32)
    i32.const 0 local.set $i
    block
      loop
        local.get $i local.get $n i32.ge_u br_if 1
        local.get $i i32.const 1 i32.and
        if
          local.get $acc local.get $i i32.add local.set $acc
        else
          local.get $acc i32.const 1 i32.add local.set $acc
        end
        local.get $i i32.const 1 i32.add local.set $i
        br 0
      end
    end
    local.get $acc))
WAT
for f in mem rec tail nan trace; do wasm-tools parse "$WORK/$f.wat" -o "$WORK/$f.wasm"; done
"$CLI" govern "$WORK/mem.wasm" -o "$WORK/mem.gov.wasm" --policy "$WORK/p_mem.json" --json >/dev/null
"$CLI" govern "$WORK/rec.wasm" -o "$WORK/rec.gov.wasm" --policy "$WORK/p_rec.json" --json >/dev/null
"$CLI" govern "$WORK/tail.wasm" -o "$WORK/tail.gov.wasm" --policy "$WORK/p_tail.json" --json >/dev/null
"$CLI" govern "$WORK/nan.wasm" -o "$WORK/nan.gov.wasm" --policy "$WORK/p_nan.json" --json >/dev/null
"$CLI" govern "$WORK/trace.wasm" -o "$WORK/trace.gov.wasm" --policy "$WORK/p_trace.json" --json >/dev/null
MEM_STATUS=$(LF_START_FUEL=100000000 LF_BUDGET=40000000000000 LF_MEM_PAGES=1 "$NODE" script/v8_exec.mjs "$WORK/mem.gov.wasm" run \
  | python3 -c 'import json,sys;print(json.load(sys.stdin).get("status"))')
[ "$MEM_STATUS" = "3" ] || die "memory quota status $MEM_STATUS, expected 3"
MEM_CM14_STATUS=$(LF_START_FUEL=100000000 LF_MEM_PAGES=1 "$NODE" script/v8_exec.mjs "$WORK/mem.gov.wasm" run \
  | python3 -c 'import json,sys;print(json.load(sys.stdin).get("status"))')
[ "$MEM_CM14_STATUS" = "1" ] || die "CM-14.1 charge-before-quota status $MEM_CM14_STATUS, expected 1"
say "  memory.grow(0xFFFFFFFF): 40T fuel -> G_STATUS=3; 100M fuel -> G_STATUS=1 (CM-14.1)"
DEPTH_STATUS=$(LF_START_FUEL=100000000 LF_DEPTH=10 "$NODE" script/v8_exec.mjs "$WORK/rec.gov.wasm" run 9 \
  | python3 -c 'import json,sys;print(json.load(sys.stdin).get("status"))')
[ "$DEPTH_STATUS" = "2" ] || die "depth status $DEPTH_STATUS, expected 2"
say "  non-tail depth 11 at LF_DEPTH=10 -> G_STATUS=2"
TAIL_RESULT=$(LF_START_FUEL=100000000 LF_DEPTH=8 "$NODE" script/v8_exec.mjs "$WORK/tail.gov.wasm" run 10000 \
  | python3 -c 'import json,sys;d=json.load(sys.stdin);print(d.get("result"))')
[ "$TAIL_RESULT" = "50005000" ] || die "tail result $TAIL_RESULT"
say "  tail recursion 10000 deep -> completed, result 50005000"
NAN_V8=$(LF_START_FUEL=100000000 "$NODE" script/v8_exec.mjs "$WORK/nan.gov.wasm" run \
  | python3 -c 'import json,sys;print(json.load(sys.stdin).get("result"))')
NAN_W5="-"
if command -v wasm5 >/dev/null 2>&1; then
  NAN_W5=$(wasm5 "$WORK/nan.gov.wasm" --invoke run | tail -1)
fi
[ "$NAN_V8" = "2143289344" ] || die "V8 NaN bits $NAN_V8"
[ "$NAN_W5" = "-" ] || [ "$NAN_W5" = "2143289344" ] || die "wasm5 NaN bits $NAN_W5"
say "  canonical NaN: V8 $NAN_V8, wasm5 $NAN_W5 (0x7FC00000)"
TRACE_JSON=$(LF_START_FUEL=100000000 LF_TRACE=1 "$NODE" script/v8_exec.mjs "$WORK/trace.gov.wasm" run 16)
TRACE_HASH=$(printf '%s' "$TRACE_JSON" | python3 -c 'import json,sys;print(json.load(sys.stdin).get("traceHash"))')
TRACE_EDGES=$(printf '%s' "$TRACE_JSON" | python3 -c 'import json,sys;print(json.load(sys.stdin).get("traceEdges"))')
[ "$TRACE_HASH" != "None" ] && [ "$TRACE_EDGES" != "None" ] || die "trace exports missing"
say "  trace-v1: hash=$TRACE_HASH edges=$TRACE_EDGES (V8; wasm5 CLI cannot read post-call globals)"

# =========================================================================
say "[Act 4] wasm-gc Map: Exact Coalescing, V5 check, VF-801, reference checker"
MAP=examples/moonbit_gc/business/business_map.wasm
[ -f "$MAP" ] || die "missing $MAP"
"$CLI" gc-instrument "$MAP" --profile gc-restricted-2 -o "$WORK/map.base.wasm" --json >/dev/null
"$CLI" gc-instrument "$MAP" --profile gc-restricted-2 --exact -o "$WORK/map.exact.wasm" --json >/dev/null
ORIG=$(wc -c < "$MAP" | tr -d ' '); BASE=$(wc -c < "$WORK/map.base.wasm" | tr -d ' '); EXACT=$(wc -c < "$WORK/map.exact.wasm" | tr -d ' ')
python3 -c "print('  sizes: %d B -> baseline %d B (%.3fx) -> exact %d B (%.3fx)'%($ORIG,$BASE,$BASE/$ORIG,$EXACT,$EXACT/$ORIG))"
"$CLI" gc-check-instrument "$MAP" "$WORK/map.exact.wasm" --profile gc-restricted-2 --exact --json > "$WORK/map.check.json" \
  || die "V5 check rejected the exact module"
[ "$(json_field "$WORK/map.check.json" ok)" = "True" ] || die "V5 check not ok"
say "  V5 independent check: ok"
wasm-tools print "$WORK/map.exact.wasm" > "$WORK/map.exact.wat"
python3 - "$WORK" <<'PY'
import pathlib, sys
work = pathlib.Path(sys.argv[1])
lines = (work/"map.exact.wat").read_text().splitlines()
out, done = [], False
for line in lines:
    out.append(line)
    if not done and "loop" in line:
        out += ["      i32.const 1", "      memory.grow", "      drop"]
        done = True
(work/"map.vf801.wat").write_text("\n".join(out) + "\n")
if not done:
    raise SystemExit("no loop found to mutate")
PY
wasm-tools parse "$WORK/map.vf801.wat" -o "$WORK/map.vf801.wasm"
set +e
"$CLI" gc-check-instrument "$MAP" "$WORK/map.vf801.wasm" --profile gc-restricted-2 --exact > "$WORK/vf801.txt" 2>&1
CODE=$?
set -e
[ "$CODE" -ne 0 ] || die "mutated module was accepted"
grep -q "VF-801" "$WORK/vf801.txt" || die "VF-801 not reported"
say "  hidden memory.grow inside a block -> VF-801"
python3 examples/reference_checker/receipt_check.py "$WORK/sample.opt.cert.json" \
  --mode cert-v2 --original "$WORK/sample.wasm" --witness "$WORK/sample.opt.wit.json" > "$WORK/cert.check.txt" \
  || die "receipt_check cert-v2 rejected"
grep -q "verified" "$WORK/cert.check.txt" || die "cert-v2 not verified"
say "  receipt_check.py cert-v2: verified"
python3 examples/reference_checker/receipt_check.py "$WORK/act1.admit.json" \
  --mode admit-v2 --original "$WORK/act1.wasm" > "$WORK/admit.check.txt" \
  || die "receipt_check admit-v2 rejected"
grep -q "verified" "$WORK/admit.check.txt" || die "admit-v2 not verified"
say "  receipt_check.py admit-v2: verified"

# =========================================================================
say "[Act 5] Studio web core: six tamper attacks + agent sandbox CI"
cat > "$WORK/attacks.mjs" <<'JS'
const core = await import(process.argv[2]);
const samples = JSON.parse(core.web_demo_samples());
const s = samples.find((x) => x.id === "branch_loop_opt");
const g = JSON.parse(core.web_govern(s.wasm_base64, s.policy_json));
const attacks = [
  ["delete_charge", "VF-202"], ["forge_witness", "VF-402"],
  ["inflate_mem_cap", "VF-101"], ["delete_nan_canon", "VF-701"],
  ["delete_stack_epilogue", "VF-504"], ["tamper_guest_instr", "VF-301"],
];
let bad = 0;
for (const [attack, expected] of attacks) {
  const t = JSON.parse(core.web_tamper_mutate(g.governed_base64, g.opt_witness, attack));
  const witness = t.tampered_witness_json ?? g.opt_witness;
  const v = JSON.parse(core.web_verify_v2(t.tampered_base64, s.wasm_base64, s.policy_json, witness));
  const codes = (v.violations || []).map((x) => x.code);
  const ok = v.ok === false && codes.includes(expected);
  if (!ok) bad += 1;
  console.log(`  ${attack}: expected ${expected}, got ${codes.join(",")} ${ok ? "PASS" : "FAIL"}`);
}
process.exit(bad ? 1 : 0);
JS
"$NODE" "$WORK/attacks.mjs" "$ROOT/studio/vendor/liwenfuel-web.js" \
  || die "a web tamper attack was not caught"
sh examples/agent_sandbox_demo/run_demo_ci.sh --cli "$CLI" --out "$WORK/agent" > "$WORK/agent.log" 2>&1 \
  || { tail -20 "$WORK/agent.log"; die "agent sandbox demo failed"; }
say "  agent_sandbox_demo/run_demo_ci.sh: exit 0"

# =========================================================================
END=$(python3 -c 'import time;print(time.time())')
python3 -c "print('[demo] total wall time: %.2f s'%($END-$START))"
say "[demo] PASS: all five acts"
