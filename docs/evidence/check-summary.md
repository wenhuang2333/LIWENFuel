# check.sh 证据摘要

生成时间：2026-12-13 14:00:11

## 规则指纹

```
cost-v1  rule_id=29c4f2e4f979920a
```

## CLI 身份

cli-identity: ok
path=_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
version=liwenfuel 0.4.0 (LFS-1)
sha256=2cfbd59c585b41975d5707bf64fd33551a386ec99183a3829fa9e34275d4b7e8
self_identity_sha256=8cf2311a3ea9280e56c06fc89859f4bdd438ab55a354c65b2dad2fa4f1f422ae

## 跨后端黄金摘要（NFR-02）

```
wasm a2ac8072fa546584b912f850d00d635862ed01b520bb5d183edd44d528af18e9
wasm-gc a2ac8072fa546584b912f850d00d635862ed01b520bb5d183edd44d528af18e9
js a2ac8072fa546584b912f850d00d635862ed01b520bb5d183edd44d528af18e9
native a2ac8072fa546584b912f850d00d635862ed01b520bb5d183edd44d528af18e9
```

并集：1 个不同值 / 4 个后端

## 集成测试执行分母（G-03）

- total: 161
- not executed: 0
- executed and passed: 161

## 工具链锁定

toolchain-test: ok

## 消费者审计

audit: ok

## 证明与契约门禁

assurance: ok

```
proof: 45 cases passed (coverage and bound proofs and counterexamples)
proof-vector: 290/290 checks passed (8 cases, verified 2, counterexample 4, unknown-format 2)
cost-baseline: 658/658 checks passed (209 entries, rule 29c4f2e4f979920a, 4 dynamic formulas)
release-bundle: 60/60 checks passed
contract: 12 cases passed (identity and rejection controls)
abi-meter: 44 cases passed (C1 attribution and rejection controls)
abi-boundary: 48 cases passed (C2 checkpoint and rejection controls)
proof-gate: 51 cases passed (admission and rejection controls)
proof-gate-action: 106/106 checks passed
version-replay: 59/59 checks passed
tool-divergence: 85/85 checks passed
corpus-history: 54/54 checks passed
failure-vector: 38 checks passed
perf-trend: 63/63 checks passed
version-gate-action: 38 checks passed
cost-gate-action: 34 checks passed
calibration-trend: 61 checks passed
receipt-status: 87/87 checks passed
invocation-context: 46 cases passed
component-receipt: 37 cases passed
future-context: 64/64 cases passed
stream-context: 68/68 cases passed
release-declarations: 14/14 cases passed
gc-profile: 1122/1122 cases passed
gc-phase-c: 142/142 cases passed
gc-phase-c2: 201/201 cases passed
gc-phase-c3: 117/117 cases passed
gc-phase-c4: 106/106 cases passed
gc-phase-c5: 134/134 cases passed
gc-phase-c6: 162/162 cases passed
gc-phase-c7: 106/106 cases passed
gc-phase-c8: 159/159 cases passed
gc-phase-c9: 118/118 cases passed
gc-phase-c10: 168/168 cases passed
gc-phase-c11: 195/195 cases passed
gc-phase-c12: 109/109 cases passed
gc-phase-c13: 195/195 cases passed
gc-phase-c14: 194/194 cases passed
gc-phase-c15: 188/188 cases passed
gc-phase-c16: 222/222 cases passed
gc-phase-c17: 184/184 cases passed
gc-phase-c18: 150/150 cases passed
gc-phase-c19: 167/167 cases passed
gc-phase-c20: 179/179 cases passed
gc-phase-c21: 196/196 cases passed
gc-phase-c22: 106/106 cases passed
gc-phase-c23: 89/89 cases passed
gc-phase-c24: 123/123 cases passed
gc-phase-c25: 118/118 cases passed
gc-phase-c26: 89/89 cases passed
gc-phase-c27: 111/111 cases passed
gc-phase-c28: 111/111 cases passed
gc-phase-c29: 116/116 cases passed
gc-phase-c30: 116/116 cases passed
gc-phase-c31: 116/116 cases passed
gc-phase-c32: 116/116 cases passed
gc-phase-c33: 136/136 cases passed
gc-phase-c34: 106/106 cases passed
gc-phase-c35: 128/128 cases passed
gc-phase-c36: 118/118 cases passed
gc-phase-c37: 146/146 cases passed
gc-phase-c38: 304/304 cases passed
gc-phase-c39: 142/142 cases passed
gc-phase-c40: 151/151 cases passed
gc-phase-c41: 151/151 cases passed
gc-phase-c42: 151/151 cases passed
gc-phase-c43: 172/172 cases passed
gc-phase-c44: 104/104 cases passed
gc-phase-c45: 112/112 cases passed
gc-phase-c46: 125/125 cases passed
gc-phase-c47: 129/129 cases passed
gc-phase-c48: 168/168 cases passed
gc-phase-c49: 108/108 cases passed
gc-phase-c50: 125/125 cases passed
gc-phase-c51: 172/172 cases passed
gc-phase-c52: 138/138 cases passed
gc-phase-c53: 138/138 cases passed
gc-phase-c54: 138/138 cases passed
gc-phase-c55: 138/138 cases passed
gc-phase-c56: 138/138 cases passed
gc-phase-c57: 138/138 cases passed
gc-phase-c58: 138/138 cases passed
gc-phase-c59: 138/138 cases passed
gc-phase-c60: 138/138 cases passed
gc-phase-c61: 138/138 cases passed
gc-phase-c62: 138/138 cases passed
gc-phase-c63: 138/138 cases passed
gc-phase-c64: 142/142 cases passed
gc-phase-c65: 134/134 cases passed
gc-phase-c66: 108/108 cases passed
gc-phase-c67: 108/108 cases passed
gc-phase-c68: 108/108 cases passed
gc-phase-c69: 108/108 cases passed
gc-phase-c70: 108/108 cases passed
gc-phase-c71: 91/91 cases passed
gc-phase-c72: 121/121 cases passed
gc-phase-c73: 194/194 cases passed
gc-phase-c74: 159/159 cases passed
gc-phase-c75: 159/159 cases passed
gc-phase-c76: 151/151 cases passed
gc-phase-c77: 151/151 cases passed
gc-phase-c78: 151/151 cases passed
gc-phase-c79: 155/155 cases passed
gc-phase-c80: 151/151 cases passed
gc-phase-c81: 151/151 cases passed
gc-phase-c82: 190/190 cases passed
gc-phase-c83: 163/163 cases passed
gc-phase-c84: 138/138 cases passed
gc-phase-c85: 159/159 cases passed
gc-phase-c86: 142/142 cases passed
gc-phase-c87: 155/155 cases passed
gc-phase-c88: 125/125 cases passed
gc-phase-c89: 155/155 cases passed
gc-phase-c90: 257/257 cases passed
gc-phase-c91: 161/161 cases passed
gc-phase-c92: 327/327 cases passed
gc-phase-c93: 236/236 cases passed
gc-phase-c94: 168/168 cases passed
gc-phase-c95: 121/121 cases passed
gc-phase-c96: 177/177 cases passed
gc-phase-c97: 41/41 cases passed
gc-phase-c98: 286/286 cases passed
gc-phase-c99: 100/100 cases passed
gc-phase-c107: 168/168 cases passed
gc-phase-c108: 58/58 cases passed
gc-phase-c106: 84/84 cases passed
gc-phase-c105: 98/98 cases passed
gc-phase-c104: 54/54 cases passed
gc-phase-c103: 125/125 cases passed
gc-phase-c102: 75/75 cases passed
gc-phase-c101: 109/109 cases passed
gc-phase-c100: 69/69 cases passed
gc-vector-v2: 718/718 checks passed (11 cases, sha256 bound)
gc-business-corpus: 102/102 checks passed
gc-core-metering: ok (core sites 4, core cost 13, charged 12 under budget 10, class fuel_exhausted, zero-seg dynamic rejected)
gc-vector: 3605/3605 checks passed (47 cases, sha256 bound)
gc-type-diff: 1688/1688 checks passed (324 modules, our-invalid 145)
ref-control: 60/60 checks passed (4 modules, segment-exact fuel on V8)
identity: 33/33 checks passed
v8-printed: 5/5 cases passed
help-coverage: 53/53 subcommands documented
cli-group: 33/33 checks passed
release-sign: static contract holds
identity-gate-action: 37/37 checks passed
gc-receipt: 24/24 cases passed
component-check: 21/21 cases passed
gc-bound: 40/40 cases passed
reference-receipt: 24/24 cases passed
gc-real-corpus: 20 cases passed (real MoonBit wasm-gc probe and component)
```

## 变异目录（G-06）

```
mutation: tests=44 ids=27/27 unsound=26 killed=26/26 equivalent=1/1
corpus-mutation: modules=25 skipped=3 positions=484 dynamic=13 unsound=955 killed=955/955 equivalent=471/471
```

## 官方套件

spec: ok

```
spec: official suite -> files=98 ok=66 rejected=8 wat_rejected=23 no_module=1 fail=0 missing=0 (floor 25 instrumented+verified)
```

## CLI JSON 契约（P1-2）

schema: ok

## Wasm-GC / Component 特性边界

feature-profile: ok

## 真实 MoonBit 示例

moonbit-example: ok

## 门面库消费示例

facade-consumer: ok

## 七个评审演示

demos: ran 01-07 (see docs/evidence/demos.txt)

## LIA 0.1

lia: ok
lia: 18/18 cases passed; 0 skipped; 18 discovered
wrote examples/lia/public-vectors.json and examples/lia/public-vectors.md: 4 vectors, 7 cases, 7 schema-valid manifests

## MWCBS 语料

corpus: ok
corpus-report: 9 unit tests, 0 failures, 0 errors
corpus: 34 ok, 4 declared-unsupported, 0 regression (total 38, floor 32)

## 版本化发布资产

release-assets: ok
release-assets: wrote 108 file(s) to docs/evidence/release-assets.json
release-assets: 108 file(s) match sha256; source 9735efd218d64f71502a79f1970d4d36abff704f

## 发布溯源（SLSA / in-toto）

provenance: ok
provenance: emitted 108 subject(s) for 9735efd218d64f71502a79f1970d4d36abff704f
provenance: verified 108 subject(s)

## 外部验证器（P0-4）

external-validator: ok

```
external-validator: originals=30 valid=29 invalid-input=1 instrumented=26 outputs-valid=26 unsupported=3 fixtures=6 fixtures-valid=6 mismatches=0 negative-control=ok
external-validator: wabt originals-checked=29 accepted=27 rejected=2 outputs-checked=26 valid=26 mismatches=0 tool=1.0.42
large-module: in=1070954 out=1113032
```

## 第二执行环境

wasm5-engine: ok
path=_build/wasm5/wasm5
sha256=0a8860421bdf82359909a66ed5f3d03eef0b9ec5dca16eaa2babb96fa788fae0
smoke=42

## 第三执行环境（wasmoon）

wasmoon-engine: ok
wasmoon: 0.22.0 sha256=22ae2af92cb5c19762dc035203a9ecdb94ed1a7efaad2a2e9424d511e9947588 mode=interpreter
cases: 9 executed, 4 skipped, 0 mismatch
component: examples/component/moonbit-add.component.wasm sha256=ed5c0ffff64f988480f77fc1b5af497548f45161ce2f1ee4956d104dc1425447 validate=ok invoke=[6]
summary: 9/9 executed cases agree on V8 and wasmoon

## 未执行项

- 无
