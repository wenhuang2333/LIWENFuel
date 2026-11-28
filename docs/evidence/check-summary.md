# check.sh 证据摘要

生成时间：2026-11-28 20:44:30

## 规则指纹

```
cost-v1  rule_id=29c4f2e4f979920a
```

## 跨后端黄金摘要（NFR-02）

```
wasm 303357c3d9d9975070808827fff6b17e5f120674e845ca994b9e9ced13742877
wasm-gc 303357c3d9d9975070808827fff6b17e5f120674e845ca994b9e9ced13742877
js 303357c3d9d9975070808827fff6b17e5f120674e845ca994b9e9ced13742877
native 303357c3d9d9975070808827fff6b17e5f120674e845ca994b9e9ced13742877
```

并集：1 个不同值 / 4 个后端

## 集成测试执行分母（G-03）

- total: 142
- not executed: 0
- executed and passed: 142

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

## 真实 MoonBit 示例

moonbit-example: ok

## 五个评审演示

demos: ran 01-05 (see docs/evidence/demos.txt)

## LIA 0.1

lia: ok

## 外部验证器（P0-4）

external-validator: ok

```
external-validator: originals=30 valid=29 invalid-input=1 instrumented=27 outputs-valid=27 unsupported=2 fixtures=6 fixtures-valid=6 mismatches=0 negative-control=ok
external-validator: wabt originals-checked=29 accepted=27 rejected=2 outputs-checked=26 valid=26 mismatches=0 tool=1.0.42
large-module: in=1070954 out=1113032
```

## 第二执行环境

- wasm5：已配置（/Users/zhanshishan/.moon/bin/wasm5）

## 未执行项

- 无
