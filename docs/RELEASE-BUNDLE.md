# 发布包配对：`release-bundle-v1`

本文件描述 `docs/vectors/release/bundle-v1.json` 与 `script/release_bundle_check.py`。发布包把同一 Feature Profile 下的规范文本、规范化示例字节、预期身份、正反向量和成本基线放在一条记录里，逐项固定 SHA-256 与身份关系。它落实远期规划 §6.3 中“发布包成对提供规范文本、规范化示例字节、预期身份、正反向量及对应 Profile”的代码层部分。

## 1 配对内容

当前 bundle 对应 `core-mvp.1`：

| 角色 | 路径或值 | 绑定 |
| --- | --- | --- |
| 规范文本 | `docs/LFS-1.md` | 文件 SHA-256 |
| 规范化示例 | `examples/add.wasm` | 原文件 SHA-256 与插桩后 SHA-256 |
| 示例在向量中的模块 | `coverage-add` | 示例摘要必须等于该模块的 `original` 与 `metered` 摘要 |
| 预期身份 | 7 项：`cost_model`、`dynamic_cost`、`enforcement_policy`、`core_abi`、`feature_profile`、`ruleset`、`metering_layout` | 每项从 `identity-manifest-v1` 参考向量读取，bundle 重复声明并逐项比对 |
| 正向量 | `coverage-add-verified`、`bound-countdown-verified` | 必须存在，`result=verified`、退出码 0 |
| 反向量 | 6 项 Coverage/Bound 反例与未知格式 | 必须存在，`result=counterexample` 或 `unknown-format`，退出码非 0 |
| Profile | `core-mvp.1` | 必须等于 `feature_profile` 身份 ID |
| 成本基线 | `docs/vectors/cost/baseline-v1.json` | 文件 SHA-256，且 `cost_model`、`rule_id`、`rule_sha256` 与 bundle 身份一致 |

bundle 还固定短规则 ID `29c4f2e4f979920a`；所有被选中的证明向量，其 `proof.artifact` 的 `cost_model_id`、`rule_id`、`rule_sha256`、`ruleset_sha256`、`support_profile`、`support_profile_sha256`、`abi_version`、`abi_sha256` 都必须与 bundle 的预期身份逐项相等。

## 2 检查器

```sh
python3 script/release_bundle_check.py \
  --bundle docs/vectors/release/bundle-v1.json \
  --root .
```

检查内容：

1. bundle 字段集严格等于 `release-bundle-v1`；重复键、未知字段、未知 schema 都按畸形输入拒绝。
2. 每条路径必须是仓库相对路径，不能是绝对路径、不能含 `..`、不能经过符号链接；目标必须是普通文件。
3. 每个文件的实际 SHA-256 必须等于 bundle 声明。
4. 示例摘要必须同时等于向量的 `original` 与 `metered` 摘要，且该模块在选中的向量包中只出现一次。
5. 身份清单的 `manifest_sha256` 与文件摘要必须同时匹配；7 项预期身份必须逐项存在于参考向量且 `id`、`sha256` 相同。
6. 正向量必须已验证，反向量必须被拒绝；同一案例不能在正反两侧重复出现。
7. 成本基线的模型 ID、规则 ID 与规则摘要必须与 bundle 身份一致。

退出码：0 通过，1 摘要或身份漂移，2 畸形输入或文件缺失。

## 3 与向量复放的分工

本检查器只验证**配对与摘要**，不重新执行证明检查器；证明的正反结论由 `script/proof_vector_test.py` 复放，成本数值由 `script/cost_baseline_test.py` 复放，规范身份兼容性由 `script/identity_test.py` 检查。三者引用同一批制品与摘要，但职责分开：本检查器回答“发布包是否把同一 Profile 的文本、字节、身份、向量和基线绑在一起”，向量脚本回答“这些向量现在重放是否仍得到记录的结果”。

Gate 4e 的循环依次运行 `proof_test`、`proof_vector_test`、`cost_baseline_test`、`release_bundle_test`、`contract_test` 等；这些脚本分别复放证明、向量与成本证据，`release_bundle_test` 验证配对和检查器。

## 4 当前结果

在仓库根执行：

```sh
python3 script/release_bundle_check.py
python3 script/release_bundle_test.py
python3 script/schema_check.py
```

当前实测：

```
release-bundle: ok
  profile=core-mvp.1
  spec=docs/LFS-1.md sha256=dddf2440…b9a87b
  example=examples/add.wasm original=f647d8f6…6a1b8d18 metered=b6c1149b…ec2f25b module=coverage-add
  identities=7 vector_packs=1 positive=2 negative=6
  cost_baseline=docs/vectors/cost/baseline-v1.json rule_id=29c4f2e4f979920a
```

- `script/release_bundle_test.py` 60/60：真实 bundle 通过；规范文本、示例、插桩示例、Profile、身份、身份清单、向量包、成本基线任一漂移都被拒绝；正反向量互换与重复选择被拒绝；路径逃逸、绝对路径、缺失文件、重复键、未知字段与未知 schema 退出 2；Schema 元校验与实例校验通过；输出确定且不修改输入。
- `script/schema_check.py` 元校验 63 份 Schema；本机 66 个 CLI 用例通过、0 个未执行、2 个严格结尾负例被拒绝。
- Gate 4e 的两个脚本循环都运行 `release_bundle_test.py`，结果写入 `docs/evidence/release_bundle_test.txt`，失败即阻断。

## 5 边界

- 当前只有 `core-mvp.1` 一个 bundle；GC 的 `gc-restricted-0` 与组件 Profile 不在此记录内。
- bundle 绑定的是发布资产之间的记录关系，不验证当前构建与参考身份是否兼容；后者由 `check-identity` 单独判断。
- 检查器不重放证明、不重新计算成本表、不验证签名或发布者身份。发布资产的摘要与
  签名由 `docs/PROVENANCE.md` 的独立 statement 记录，bundle 检查器仍不验证它。
- 文件摘要固定后，任何规范文本、示例、身份向量、证明向量或成本基线的有意更新都必须同步更新 bundle 并重新运行检查；检查器不会自动改写 bundle。
