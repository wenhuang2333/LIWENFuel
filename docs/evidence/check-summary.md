# check.sh 证据摘要

生成时间：2026-11-29 15:49:46

## 规则指纹

```
cost-v1  rule_id=29c4f2e4f979920a
```

## CLI 身份

cli-identity: ok
path=/Users/zhanshishan/Desktop/LIWEN/LIWENFuel/code/.claude/worktrees/fix-d01-d13/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
version=liwenfuel 0.2.0 (LFS-1)
sha256=eef52081a5bc53b13a3339cc729794fd17cc017aa6d637e5e30f4932e4e8c688
self_identity_sha256=6046380b9c6a03461571c71969fbd1bc9974f14f9b981dfe5bdc61fdd07a23b9

## 跨后端黄金摘要（NFR-02）

```
wasm 2ddfe1e1f73a586ac52e82a424901a53344461c6e9ff974ffc8fc58e6b7b5c4b
wasm-gc 2ddfe1e1f73a586ac52e82a424901a53344461c6e9ff974ffc8fc58e6b7b5c4b
js 2ddfe1e1f73a586ac52e82a424901a53344461c6e9ff974ffc8fc58e6b7b5c4b
native 2ddfe1e1f73a586ac52e82a424901a53344461c6e9ff974ffc8fc58e6b7b5c4b
```

并集：1 个不同值 / 4 个后端

## 集成测试执行分母（G-03）

- total: 151
- not executed: 0
- executed and passed: 151

## 工具链锁定

toolchain-test: ok

## 消费者审计

audit: ok

## 变异目录（G-06）

```
mutation: tests=44 ids=27/27 unsound=26 killed=26/26 equivalent=1/1
corpus-mutation: modules=26 skipped=2 positions=487 dynamic=13 unsound=961 killed=961/961 equivalent=474/474
```

## 官方套件

spec: ok

```
spec: official suite -> files=98 ok=65 rejected=9 wat_rejected=23 no_module=1 fail=0 missing=0 (floor 25 instrumented+verified)
```

## CLI JSON 契约（P1-2）

schema: ok

## Wasm-GC / Component 特性边界

feature-profile: ok

## 真实 MoonBit 示例

moonbit-example: ok

## 五个评审演示

demos: ran 01-05 (see docs/evidence/demos.txt)

## LIA 0.1

lia: ok
lia: 18/18 cases passed; 0 skipped; 18 discovered
wrote examples/lia/public-vectors.json and examples/lia/public-vectors.md: 4 vectors, 7 cases, 7 schema-valid manifests

## MWCBS 语料

corpus: ok
corpus-report: 9 unit tests, 0 failures, 0 errors
corpus: 34 ok, 3 declared-unsupported, 0 regression (total 37, floor 32)

## 版本化发布资产

release-assets: ok
release-assets: wrote 37 file(s) to docs/evidence/release-assets.json
release-assets: 37 file(s) match sha256; source 4fbac893ffbe9de9ff70efe7510dbf7877c630db

## 外部验证器（P0-4）

external-validator: ok

```
external-validator: originals=30 valid=29 invalid-input=1 instrumented=27 outputs-valid=27 unsupported=2 fixtures=6 fixtures-valid=6 mismatches=0 negative-control=ok
external-validator: wabt originals-checked=29 accepted=27 rejected=2 outputs-checked=26 valid=26 mismatches=0 tool=1.0.42
large-module: in=1070954 out=1113032
```

## 第二执行环境

wasm5-engine: ok
path=/Users/zhanshishan/Desktop/LIWEN/LIWENFuel/code/.claude/worktrees/fix-d01-d13/_build/wasm5/wasm5
sha256=c7ae7cffa9bca0952ad615734bc7ff054f7af72c4bada55ab54966debe274869
smoke=42

## 未执行项

- 无
