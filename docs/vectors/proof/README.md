# Coverage / Bound 证明向量包

`vector-pack-v1.json` 是 `liwenfuel-proof-v1` 的可重放证明向量：固定三个小模块、8 个证明案例，以及每个案例的检查结果类别、失败前已通过的检查项、反例码、声明的证明摘要和检查器假设集合。正向案例必须 `verified`；负向案例分别钉住反例与未知格式路径。向量只记录当前研究原型检查器的行为，不是稳定版能力声明。

## 复放

在仓库根执行：

```sh
python3 script/proof_vector_test.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

脚本只在临时目录写入模块与证明副本，逐案例运行 `check-proof` 或 `check-bound-proof`，并逐项核对退出码、结果、检查项、反例码、`proof_sha256`、`assumptions` 和模块 SHA-256。任一字段漂移即退出 1。正向案例的 `verified` 同时要求检查器重算规范编码摘要一致（`PB-106` / `PB-206`）；因此修改证明内容而不更新摘要会直接失败。向量自身校验字段集合、模块摘要、十六进制和案例名唯一性。

## 重新生成

维护者用 `script/gen_proof_vectors.py` 重建向量包；该生成器不在 Gate 中运行：

```sh
python3 -B script/gen_proof_vectors.py \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe
```

生成器先断言每个案例的结果类别、检查项前缀与反例码，再写入固定字段；行为变化会先让它失败，而不是静默改写期望值。重新生成必须同时复核 `script/proof_vector_test.py` 的只读复放。

## 案例

| 案例 | 命题 | 断言边界 |
| --- | --- | --- |
| `coverage-add-verified` | Coverage | 单函数 Core 模块通过 `PB-101` 至 `PB-106`，检查器假设集合为 Coverage 固定值 |
| `coverage-witness-tampered` | Coverage | 函数见证的 `charges_sha256` 被清零；`PB-101` 至 `PB-104` 通过后以 `PR-105` 拒绝 |
| `coverage-assumptions-tampered` | Coverage | 解析器假设标识被改写；解析阶段即 `unknown-format`（`PF-001`），`proof_sha256` 为 `null` |
| `coverage-metered-mismatch` | Coverage | 证明声明的原件与另一模块的插桩件错配；`PR-101` 拒绝，绑定失败先于逐函数核对 |
| `bound-countdown-verified` | Bound | 倒计时循环 `n ∈ [0, 8]` 通过 `PB-201` 至 `PB-206`，检查器假设集合为 Bound 固定值 |
| `bound-expression-tampered` | Bound | 表达式改为 `6` 且同步改写其摘要；独立推导不符，`PB-201` 后以 `PR-202` 拒绝 |
| `bound-assumptions-tampered` | Bound | 整数运算标识改为 `i32-expression-evaluation`；`unknown-format`（`PF-001`） |
| `bound-domain-widened` | Bound | 参数上界由 8 放宽到 9；`PB-201` 后以 `PR-203` 拒绝 |

模块表只保存 3 份字节：`coverage-add` 的原件与插桩件、`coverage-two` 的插桩件（用于错配案例）、`bound-countdown` 的原件。证明对象内嵌在案例中，不依赖生成命令或外部工具。

## 固定值政策

- 模块摘要、证明摘要、检查项序列、反例码与假设集合一经发布即固定。改变证明格式、检查顺序或假设常量会改变这些值，必须同时更新向量、检查脚本和文档，并说明原因。
- 负向案例记录的是失败前的已通过检查项，不是“通过前缀”的近似；不要只改结果类别而放宽检查项断言。
- 新增案例用于覆盖新的拒绝路径、检查项或真实语料；删除案例需要记录理由，不能用删除向量来让重放转绿。
