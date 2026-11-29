# MWCBS 语料实测

生成时间：`2026-11-29T06:08:49Z`。本文件由 `script/corpus_report.py` 从同次 JSON 观测生成。

## 摘要

`corpus: 34 ok, 3 declared-unsupported, 0 regression (total 37, floor 32)`

原始 28 条保持为 26 ok + 2 declared-unsupported；新增 9 条，其中 8 条通过、1 条为固定拒绝例。最终 Binary Validation 分母为 34。

## 资产范围与复现

- `wasm5/smith` 与 `wasm5/test/simple`：锁定 wasm5 0.1.1 的 28 个原始二进制，逐路径锁定 SHA-256。
- `wasm5/bench`：同一依赖完整源码树中的 6 个 WAT 基准，用 WABT 1.0.42 在临时目录编译。
- `moonbit:example:add3`：真实 `examples/moonbit_add` MoonBit 项目，用锁定 MoonBit 工具链构建 Wasm。
- `wasm5/spec`：从 wasm5 0.1.1 附带的 WebAssembly 官方 spec 资产抽取首个模块，用 wasm-tools wasm-tools 1.263.0 编译；包含 1 个 trap 向量与 1 个 GC 拒绝例。
- 依赖全深度 `.wasm` 清单双向闭合：缺失与意外文件均为空。二进制不复制进仓库，也不接收随机 fuzz 或自造空模块。

```sh
sh script/corpus.sh
# 或直接运行报告器
python3 script/corpus_report.py --out docs/evidence/corpus.json
```

`LIWENFUEL_BIN`、`LIWENFUEL_CORPUS_REPORT`、`LIWENFUEL_CORPUS_MIN`、
`LIWENFUEL_WASM5`、`LIWENFUEL_CORPUS_PERF_RUNS` 可覆盖默认值。

## 六维状态

| 维度 | pass | fail | not_executed | not_applicable | unsupported | not_comparable | 执行数 | 未执行数 | 排除数 | 分母 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| binary_validation | 34 | 0 | 0 | 0 | 3 | 0 | 34 | 0 | 3 | 34 |
| control_flow | 10 | 0 | 24 | 0 | 3 | 0 | 10 | 24 | 3 | 10 |
| trap_semantics | 1 | 0 | 24 | 9 | 3 | 0 | 1 | 24 | 12 | 1 |
| resource_metering | 10 | 0 | 24 | 0 | 3 | 0 | 10 | 24 | 3 | 10 |
| performance | 9 | 0 | 24 | 1 | 3 | 0 | 9 | 24 | 4 | 9 |
| differential_testing | 10 | 0 | 24 | 0 | 3 | 0 | 10 | 24 | 3 | 10 |

`pass`/`fail` 是实测并进入分母；`not_executed`、`not_applicable`、`unsupported`、`not_comparable` 都不进入通过分母。案例级聚合先保留任一 `fail`，否则保留可比运行时的 `pass`；矩阵逐单元格保留 `not_comparable`。Performance 的 pass 只表示采样完成且语义不变，不表示达到性能目标。

## runtime / adapter / observation_stage 矩阵

| runtime | adapter_capability | observation_stage | 维度 | 状态计数 | 分母 |
| --- | --- | --- | --- | --- | ---: |
| liwenfuel | static | instrument_verify | binary_validation | pass=34; unsupported=3 | 34 |
| liwenfuel | static | instrument_verify | control_flow | not_applicable=37 | 0 |
| liwenfuel | static | instrument_verify | trap_semantics | not_applicable=37 | 0 |
| liwenfuel | static | instrument_verify | resource_metering | not_applicable=37 | 0 |
| liwenfuel | static | instrument_verify | performance | not_applicable=37 | 0 |
| liwenfuel | static | instrument_verify | differential_testing | not_applicable=37 | 0 |
| v8 | same_instance | same_instance_post_call | binary_validation | not_applicable=37 | 0 |
| v8 | same_instance | same_instance_post_call | control_flow | pass=10; not_executed=24; unsupported=3 | 10 |
| v8 | same_instance | same_instance_post_call | trap_semantics | pass=1; not_executed=24; not_applicable=9; unsupported=3 | 1 |
| v8 | same_instance | same_instance_post_call | resource_metering | pass=10; not_executed=24; unsupported=3 | 10 |
| v8 | same_instance | same_instance_post_call | performance | pass=9; not_executed=24; not_applicable=1; unsupported=3 | 9 |
| v8 | same_instance | same_instance_post_call | differential_testing | pass=10; not_executed=24; unsupported=3 | 10 |
| wasm5 | process_per_call | process_exit | binary_validation | not_applicable=37 | 0 |
| wasm5 | process_per_call | process_exit | control_flow | pass=10; not_executed=24; unsupported=3 | 10 |
| wasm5 | process_per_call | process_exit | trap_semantics | not_executed=24; not_applicable=9; unsupported=3; not_comparable=1 | 0 |
| wasm5 | process_per_call | process_exit | resource_metering | not_executed=24; unsupported=3; not_comparable=10 | 0 |
| wasm5 | process_per_call | process_exit | performance | pass=9; not_executed=24; not_applicable=1; unsupported=3 | 9 |
| wasm5 | process_per_call | process_exit | differential_testing | pass=10; not_executed=24; unsupported=3 | 10 |

跨运行时比较：

- `cross_runtime_return_values`：pass，passed=9，denominator=9；only completed scalar/void outcomes with the same invocation and arguments are compared。
- `cross_runtime_trap_classification`：not_comparable，passed=0，denominator=0；same_instance_post_call can classify traps; process_exit cannot。
- `cross_runtime_fuel_ledger`：not_comparable，passed=0，denominator=0；wasm5 process-per-call exposes no post-call ledger。

## 逐条来源与摘要

| case | source_path | upstream / version / license | original SHA256 | bytes | Feature Profile | expected | disposition |
| --- | --- | --- | --- | ---: | --- | --- | --- |
| wasm5:smith:coverage_control | `.mooncakes/moonbitlang/wasm5/smith/coverage_control.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `c49be082de30525035b4f7d1642fbcdd431397db2a391630d5a9898136919633` | 259 | core-mvp+control-flow+numeric+reference-types+table+tail-call+variables | instrument+verify | ok |
| wasm5:smith:coverage_import_export | `.mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `1865a10e611422b6b4fc7643ac003473ffb9381f8589a2df90eec69d09cb2cde` | 107 | core-mvp+globals+memory+reference-types+table+unsupported:exception-handling | LF-E002 exception handling (tag import) | declared-unsupported |
| wasm5:smith:coverage_memory | `.mooncakes/moonbitlang/wasm5/smith/coverage_memory.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `8482b250b82163ce1368222208be524eb15627fe00d12968984e23943c9e7f27` | 260 | core-mvp+bulk-memory+memory+numeric | instrument+verify | ok |
| wasm5:smith:coverage_numeric | `.mooncakes/moonbitlang/wasm5/smith/coverage_numeric.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `172949bf6c4bb6a9ae49cd5abeee05cd79b20fafff0e8e178830e3a439173cde` | 1197 | core-mvp+nontrapping-float-conversion+numeric+sign-extension | instrument+verify | ok |
| wasm5:smith:coverage_reference | `.mooncakes/moonbitlang/wasm5/smith/coverage_reference.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `d01cbcd6980806aeda22c806b2e229b60fcd10416b2c12a691b6271a5732b426` | 128 | core-mvp+control-flow+reference-types | instrument+verify | ok |
| wasm5:smith:coverage_table | `.mooncakes/moonbitlang/wasm5/smith/coverage_table.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `770c164dc8c75a48da74416ff84f89d60e01bd0b104ec8ca561b13852adea5dc` | 148 | core-mvp+bulk-memory+numeric+reference-types+table | instrument+verify | ok |
| wasm5:smith:coverage_valtypes | `.mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `b34d8e6fcde110d801c966e97cb5505d22d61f0c0a1145300ba39dcfe555efd5` | 92 | core-mvp+reference-types+unsupported:gc+simd | LF-E002 GC (rec group) | declared-unsupported |
| wasm5:smith:global_counter | `.mooncakes/moonbitlang/wasm5/smith/global_counter.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `d5869992fc028af646a59347699c3cc80cb1859a70fb53e07f4188f1e1364f7e` | 68 | core-mvp+globals+numeric+variables | instrument+verify; inc()=8 | ok |
| wasm5:smith:memory_hello | `.mooncakes/moonbitlang/wasm5/smith/memory_hello.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `7e82fe0e74758562bd7a49d5fcfb8427ebe68f1f56110b03a3fa2f3cebdd92e0` | 60 | core-mvp+memory+numeric | instrument+verify | ok |
| wasm5:smith:simple_add | `.mooncakes/moonbitlang/wasm5/smith/simple_add.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `2e03a76e12f017a35deb7d81d5866a73ab1ac8984722f18f06ab3238a97b0bc1` | 56 | core-mvp+numeric+variables | instrument+verify; add(2,3)=5 | ok |
| wasm5:smith:validate_smith_alpha | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_alpha.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `6905de86c84ff4a0350ddcb301f616d881d364e1c45a209b1f41b87cb612de1a` | 154 | core-mvp+globals | instrument+verify | ok |
| wasm5:smith:validate_smith_bravo | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_bravo.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `c6ef23c75b45d3634f9631381928a21a35bb6fdbf908fe7d1b6dd7f8b2aa673e` | 169 | core-mvp+globals+memory+numeric+reference-types | instrument+verify | ok |
| wasm5:smith:validate_smith_charlie | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_charlie.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `d1df833f300e9ef204f5916a7e38f734c26585e7e36a9654c2a40f76eebd16a9` | 283 | core-mvp+globals+memory+multi-value+reference-types+table | instrument+verify | ok |
| wasm5:smith:validate_smith_delta | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_delta.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `9b107c70df3a17bd67b76e02b0e60101ab4a327f0ebf78ae9560bd6ca0fa3c09` | 323 | core-mvp+globals+memory+numeric | instrument+verify | ok |
| wasm5:smith:validate_smith_echo | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_echo.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `0672e9ff7ec1940f8e49645856be5ea9d92259cf2a2269099d5acda09919b2f8` | 166 | core-mvp+multi-value+reference-types | instrument+verify | ok |
| wasm5:smith:validate_smith_foxtrot | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_foxtrot.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `8157f7fd8f68b255ada4283c5ee8586e7fc242e1635ba1335b05cf900944aee0` | 463 | core-mvp+globals+memory+reference-types | instrument+verify | ok |
| wasm5:smith:validate_smith_golf | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_golf.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `e365c049b6a5204b36e6de80d4868300f05d52287c52381e54ff8b7a8623332c` | 516 | core-mvp+memory+reference-types+table | instrument+verify | ok |
| wasm5:smith:validate_smith_hotel | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_hotel.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `7f23eaf0802e7040ff45c829e6d2cb8211420edd3b7cf543bb2a184859392030` | 649 | core-mvp+reference-types+table | instrument+verify | ok |
| wasm5:smith:validate_smith_india | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_india.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `c20edcd2c16d8a469865de9562524132f7d3321ed0ca11a94cf48893a9438e0e` | 685 | core-mvp+globals | instrument+verify | ok |
| wasm5:smith:validate_smith_juliet | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_juliet.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `c8c3963c0729c3a6c7b20d50e78eb90e3786ac0978eef483ad53b6da3a18fd66` | 903 | core-mvp+globals+memory+reference-types+table | instrument+verify | ok |
| wasm5:smith:validate_smith_kilo | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_kilo.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `982ff4ca3327ea4cc89c3fd6e9b56fd16a2b309e0d41d0f218218adace2c5903` | 571 | core-mvp+multi-value | instrument+verify | ok |
| wasm5:smith:validate_smith_lima | `.mooncakes/moonbitlang/wasm5/smith/validate_smith_lima.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `60f1e80c8759bd9f28e8c46ef7f7e4fcf95ce35c7f9979adc3d5c37d99de415d` | 1158 | core-mvp+globals+memory+reference-types+table | instrument+verify | ok |
| wasm5:test:simple:add42 | `.mooncakes/moonbitlang/wasm5/test/simple/add42.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `4b034a853ea4bdbde1152e05ef84c8eba2f2c7fc3112c4dc39002a0b30ea4962` | 80 | core-mvp+memory+numeric+reference-types+table+variables | instrument+verify | ok |
| wasm5:test:simple:fib | `.mooncakes/moonbitlang/wasm5/test/simple/fib.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `26f6d7d48b45b27013ebb470b0d8a49aa8939952cf5f160b7a7b2c9c3e852ea1` | 141 | core-mvp+control-flow+memory+numeric+reference-types+table+variables | instrument+verify | ok |
| wasm5:test:simple:fib_slow | `.mooncakes/moonbitlang/wasm5/test/simple/fib_slow.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `fc2889b7e9dd2102d206c0d29e45ef2c9cf1ec0f7d8415ada42899e51ee4cee5` | 125 | core-mvp+control-flow+memory+numeric+reference-types+table+variables | instrument+verify | ok |
| wasm5:test:simple:import_side_effect | `.mooncakes/moonbitlang/wasm5/test/simple/import_side_effect.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `db44590f0d7cb92c9dca312da9f746fec0f13e1dd6a8477306ea71b9bf4b3f33` | 86 | core-mvp+control-flow+globals+variables | instrument+verify | ok |
| wasm5:test:simple:print42 | `.mooncakes/moonbitlang/wasm5/test/simple/print42.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `72ea13ae8f3ad177be189434c4facf014785610694fc49b89e9b5d6855b00585` | 7192 | core-mvp+bulk-memory+control-flow+globals+memory+multi-value+numeric+reference-types+table+variables | instrument+verify | ok |
| wasm5:test:simple:print_str | `.mooncakes/moonbitlang/wasm5/test/simple/print_str.wasm` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `e03b9852bc8fb28204aad9dab23c3199c1d282dd6bcdd1196f2790943411b71a` | 1693 | core-mvp+control-flow+globals+memory+numeric+reference-types+table+variables | instrument+verify | ok |
| wasm5:bench:bulk-ops | `.mooncakes/moonbitlang/wasm5/bench/wat/bulk-ops.wat` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `cf01d10f7044c05cbdc8f7d4c5706ea83a1131e5cd577230b608db14cff0748f` | 114 | core-mvp+bulk-memory+control-flow+globals+memory+numeric+variables | instrument+verify; run(0)=0 | ok |
| wasm5:bench:counter | `.mooncakes/moonbitlang/wasm5/bench/wat/counter.wat` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `d25ca610c86107a151d6a9fc90d44473da3875c92527d39345d8c4444780d2f7` | 65 | core-mvp+control-flow+numeric+variables | instrument+verify; run(4)=4 | ok |
| wasm5:bench:fib.iterative | `.mooncakes/moonbitlang/wasm5/bench/wat/fib.iterative.wat` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `caa04ca9ccfb7bb071d13ba836482b7b1b85ee64a2ff2c4592c95801dadd0735` | 97 | core-mvp+control-flow+numeric+variables | instrument+verify; run(10)=55 | ok |
| wasm5:bench:fib.recursive | `.mooncakes/moonbitlang/wasm5/bench/wat/fib.recursive.wat` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `640dd08a3cf9608d857958541ce21aca9f5a999f4f3ee7a39838fcaefa08b4a6` | 61 | core-mvp+control-flow+numeric+variables | instrument+verify; run(10)=55 | ok |
| wasm5:bench:matmul | `.mooncakes/moonbitlang/wasm5/bench/wat/matmul.wat` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `141131c144f817fab2cded3060f050e95031785f8cd4e7c02c9a1da08349fe66` | 228 | core-mvp+control-flow+globals+memory+numeric+variables | instrument+verify; run(2)=0 | ok |
| wasm5:bench:primes | `.mooncakes/moonbitlang/wasm5/bench/wat/primes.wat` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `e64b05ec6d3c97917d6e376b19d19decb1c384ee9c94c6e5fb1a603e7d97abae` | 188 | core-mvp+control-flow+memory+numeric+variables | instrument+verify; run(5)=11 | ok |
| moonbit:example:add3 | `examples/moonbit_add/lib/lib.mbt` | https://github.com/wenhuang2333/LIWENFuel / 0.1.1 / Apache-2.0 | `4604bc63ff2420dede98f34f10665956915f8234f39c9bc71dd4c6ae12db70b6` | 325 | core-mvp+memory+numeric+reference-types+table+variables | instrument+verify; add3(1,2,3)=6 | ok |
| wasm5:spec:type-rec:first-module | `.mooncakes/moonbitlang/wasm5/test/reference_tests/type-rec.wast` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `105206200dc23984983fb05c25da70059391885c0c4dff15b9905e74d0bd699e` | 104 | core-mvp+unsupported:gc | LF-E002 GC typed function reference (value type 0x64) | declared-unsupported |
| wasm5:spec:unreachable:first-module | `.mooncakes/moonbitlang/wasm5/test/reference_tests/unreachable.wast` | https://github.com/moonbitlang/wasm5 / 0.1.1 / Apache-2.0 | `3b0e72fa44e458e563e9bcba58332af31a21a7e7a1cd5857a6cab94c87a80481` | 1785 | core-mvp+control-flow+globals+memory+numeric+reference-types+table+variables | instrument+verify; trap | ok |

## 逐条六维结果

| case | Binary Validation | Control Flow | Trap Semantics | Resource Metering | Performance | Differential Testing |
| --- | --- | --- | --- | --- | --- | --- |
| wasm5:smith:coverage_control | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:coverage_import_export | unsupported | unsupported | unsupported | unsupported | unsupported | unsupported |
| wasm5:smith:coverage_memory | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:coverage_numeric | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:coverage_reference | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:coverage_table | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:coverage_valtypes | unsupported | unsupported | unsupported | unsupported | unsupported | unsupported |
| wasm5:smith:global_counter | pass | pass | not_applicable | pass | pass | pass |
| wasm5:smith:memory_hello | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:simple_add | pass | pass | not_applicable | pass | pass | pass |
| wasm5:smith:validate_smith_alpha | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_bravo | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_charlie | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_delta | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_echo | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_foxtrot | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_golf | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_hotel | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_india | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_juliet | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_kilo | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:smith:validate_smith_lima | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:test:simple:add42 | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:test:simple:fib | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:test:simple:fib_slow | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:test:simple:import_side_effect | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:test:simple:print42 | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:test:simple:print_str | pass | not_executed | not_executed | not_executed | not_executed | not_executed |
| wasm5:bench:bulk-ops | pass | pass | not_applicable | pass | pass | pass |
| wasm5:bench:counter | pass | pass | not_applicable | pass | pass | pass |
| wasm5:bench:fib.iterative | pass | pass | not_applicable | pass | pass | pass |
| wasm5:bench:fib.recursive | pass | pass | not_applicable | pass | pass | pass |
| wasm5:bench:matmul | pass | pass | not_applicable | pass | pass | pass |
| wasm5:bench:primes | pass | pass | not_applicable | pass | pass | pass |
| moonbit:example:add3 | pass | pass | not_applicable | pass | pass | pass |
| wasm5:spec:type-rec:first-module | unsupported | unsupported | unsupported | unsupported | unsupported | unsupported |
| wasm5:spec:unreachable:first-module | pass | pass | pass | pass | not_applicable | pass |

## 固定回归资产

| case | source_path | 原因 | 稳定错误码 | 当次观测 |
| --- | --- | --- | --- | --- |
| wasm5:smith:coverage_import_export | `.mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm` | exception handling (tag import) | LF-E002 | LF-E002 exception handling (tag import) (at byte 0x24) |
| wasm5:smith:coverage_valtypes | `.mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm` | GC (rec group) | LF-E002 | LF-E002 GC (rec group) (at byte 0x1) |
| wasm5:spec:type-rec:first-module | `.mooncakes/moonbitlang/wasm5/test/reference_tests/type-rec.wast` | GC typed function reference (value type 0x64) | LF-E002 | LF-E002 value type 0x64 (at byte 0x3) |

只有表中三例接受 `LF-E002`；错误码或原因漂移、其它拒绝、插桩/验证/执行差异都会使 Gate 失败。

## 工具链与身份

- CLI：`liwenfuel 0.1.1 (LFS-1)`，SHA256 `3973a367e4145cb636feb743c8f10f4d3bd36a82bc22af7110454fccf0b12ada`。
- 成本模型：`cost-v1`，rule_id `29c4f2e4f979920a`。
- MoonBit：`moon 0.1.20261126 (ccd306a 2026-11-26) ~/Desktop/LIWEN/LIWENFuel/code/.claude/worktrees/fix-d01-d13/_build/toolchain-content-test/bin/moon moonc v1.0.0-rc1+3c0520448 (2026-11-26) ~/Desktop/LIWEN/LIWENFuel/code/.claude/worktrees/fix-d01-d13/_build/toolchain-content-test/bin/moonc moonrun 0.1.20261126 (ccd306a 2026-11-26) ~/Desktop/LIWEN/LIWENFuel/code/.claude/worktrees/fix-d01-d13/_build/toolchain-content-test/bin/moonrun`。
- WABT：`1.0.42`；wasm-tools：`wasm-tools 1.263.0`。
- Node/V8：`v24.15.0` / `13.6.233.17-node.48`；wasm5：`0.1.1`。

## 中期边界

本轮形成可继承的公开语料资产，不建设完整 MWCBS 平台。V8 的 `same_instance_post_call` 与 wasm5 的 `process_exit` 不比较 trap 分类和燃料账本；不同 Cost Model 的数值不直接比较。Wasm-GC、Component Model、SIMD、异常处理、多内存、memory64 等仍按当前 Feature Profile 拒绝或未验证，燃料也不替代 CPU、内存或 I/O 的统一度量。
