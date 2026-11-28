# check.sh 证据摘要

生成时间：2026-11-28 18:19:08

## 规则指纹

```
cost-v1  rule_id=29c4f2e4f979920a
```

## 跨后端黄金摘要（NFR-02）

```
wasm 4fdc50fe05cecdd1d030482fa7c51e6b37da17b747e767f14ceded1c983a3961
wasm-gc 4fdc50fe05cecdd1d030482fa7c51e6b37da17b747e767f14ceded1c983a3961
js 4fdc50fe05cecdd1d030482fa7c51e6b37da17b747e767f14ceded1c983a3961
native 4fdc50fe05cecdd1d030482fa7c51e6b37da17b747e767f14ceded1c983a3961
```

并集：1 个不同值 / 4 个后端

## 集成测试执行分母（G-03）

- total: 141
- not executed: 8
- executed and passed: 133

## 变异目录（G-06）

```
mutation: tests=44 ids=27/27 unsound=26 killed=26/26 equivalent=1/1
corpus-mutation: modules=26 skipped=2 positions=487 dynamic=13 unsound=961 killed=961/961 equivalent=474/474
```

## 官方套件

spec: not executed (WABT_DIR / reference_tests unavailable)

## CLI JSON 契约（P1-2）

schema: ok

## 未执行项

- wasm5 引擎：未配置 LIWENFUEL_WASM5，引擎级测试与 conformance lab 未执行
- 集成测试环境 skip：8 条（wasm5 / node / python3 缺失）；执行并通过 133 条（total 141）
- 官方 WebAssembly 套件：not executed (WABT_DIR / reference_tests unavailable)
