# 可重放失败向量

`failure-vector-pack-v1` 从 `mwcb-report-v1` 的 `regression_assets` 导出声明不支持的
失败向量，供 MoonBit 项目或其他工具在锁定依赖树上复现同一个拒绝行为。向量包不复制
第三方模块字节，只固定相对源路径、源摘要、编译后模块摘要与期望的退出码/错误码。

## 文件

| 文件 | 职责 |
| --- | --- |
| `script/failure_vector.py` | `record` 导出向量包；`replay` 复核并写出 `failure-vector-replay-v1` |
| `docs/schema/failure-vector-pack.schema.json` | 向量包：来源报告摘要、相对路径、源/模块摘要、期望拒绝 |
| `docs/schema/failure-vector-replay.schema.json` | 重放结果：CLI 身份、逐向量观测、五种状态与汇总 |
| `docs/vectors/failures/vector-pack-v1.json` | 当次导出的 4 个失败向量 |
| `docs/evidence/failure-vector-replay.json` / `.txt` | 当次重放记录与可读摘要 |
| `script/failure_vector_test.py` | 契约测试 |

## 命令

```sh
python3 -B script/failure_vector.py record \
  --corpus docs/evidence/corpus.json \
  --root . \
  --wasm-tools /opt/homebrew/bin/wasm-tools \
  --out docs/vectors/failures/vector-pack-v1.json

python3 -B script/failure_vector.py replay \
  --pack docs/vectors/failures/vector-pack-v1.json \
  --root . \
  --wasm-tools /opt/homebrew/bin/wasm-tools \
  --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  --out docs/evidence/failure-vector-replay.json
```

`--root` 同时用于路径解析与记录中的路径归一化；`--wasm-tools` 只在遇到 WAST 向量时
必需，也可由 `WASM_TOOLS` 环境变量提供。`record` 与 `replay` 都不修改输入。

## 向量与重放

每个向量包含：

- `id`、`source_path`、`source_sha256`：来源身份；
- `sha256`、`bytes`：实际送入 `inspect` 的模块身份；
- `reason`、`error_code`、`expected_exit`、`observed`：期望拒绝与历史诊断；
- 可选的 `build.kind = "wast-first-module"`：源文件是 WAST 时，按语料报告相同的
  “首个模块”规则提取，并用 `wasm-tools parse` 编译。

重放时先核对源摘要，再按需编译并核对模块摘要，最后运行候选 CLI 的 `inspect`，
比较退出码与首个 `LF-E###`。状态为：

| 状态 | 含义 |
| --- | --- | 
| `match` | 退出码与错误码都符合期望 |
| `mismatch` | 模块可执行，但退出码或错误码不同 |
| `missing` | 源路径不存在 |
| `artifact-changed` | 源摘要或编译后模块摘要变化 |
| `build-failed` | WAST 提取或 `wasm-tools parse` 失败 |

只有全部 `match` 时退出 0；任一其他状态退出 1；包畸形、路径越界或缺少所需工具
退出 2。路径必须位于 `--root` 下，绝对路径与 `..` 都会被拒绝。

## 当次结果

从 `docs/evidence/corpus.json` 导出 4 个声明不支持的向量，其中 3 个是原始 Wasm，
1 个来自 WAST 首个模块。重放同一候选构建：

```
failure-vector: 4 vector(s), 4 matched, 0 mismatched, 0 missing, 0 artifact-changed, 0 build-failed; statuses: match=4
```

四条观测分别为 exception handling、GC any heap type、GC rec group 与 GC ref type，
全部退出 2 并返回 `LF-E002`。`script/failure_vector_test.py` 本机 38/38 通过：覆盖
真实导出、摘要漂移、缺失文件、错误期望、WAST 编译失败、路径越界、重复 id、畸形包
与已检入包重放。

## 边界

向量包只固定声明不支持的拒绝行为，不包含执行结果、性能样本或证明，也不表示这些
特性已受支持。重放依赖调用方提供相同的 `--root` 依赖树与 `wasm-tools`；包不内嵌
第三方字节，因此第三方模块的许可证和来源仍由原依赖树承担。
