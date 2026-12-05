# 证据目录

本目录的记录只能由 `script/check.sh` 在当前源码树上生成，不手工改写。
`check-summary.md` 汇总当次门禁的关键判定；其余文件是各步骤的原始输出。

## evidence-manifest.json

- `source`：生成时的 Git SHA、分支、标签和脏文件列表。`docs/evidence/`
  下的门禁输出不计入脏文件，它们由 `evidence[*]` 的 SHA-256 单独记录；
  其余路径出现在 `dirty_paths` 时，`dirty=true`，清单描述的是“工作树 +
  未提交改动”，不能当作某个 tag 的复现记录。
- `toolchain`：`moon version --all` 原文与解析后的版本；`moonc` 必须不低于
  `1.0.0-rc1`。
- `dependencies`：`moon.mod` 的 SHA-256 与已解析依赖的 `name@version` 摘要；
  `lock_digest_sha256` 以后者排序拼接计算。
- `summary`：从 `check-summary.md` 原文抽取的判定值（黄金摘要、集成测试分母、
  官方套件、CLI JSON 契约、LIA、MWCBS、发布资产和未执行项）。缺失的项不会补零。
- `report_validation`：从 LIA 向量和 MWCBS 案例复算分母、维度状态、Schema 与固定
  拒绝元数据；任一不一致都会阻止清单生成。
- `evidence`：全深度遍历 `docs/evidence/` 后的每个证据文件字节数与 SHA-256。
  `mtime` 只作辅助信息，校验时从不比较。
- `release_artifacts`：发布资产清单中位于 `docs/evidence/` 之外的文件，逐项记录
  角色、字节数与 SHA-256；校验同时重算发布资产清单，两个方向都不允许漏项或多列。

## 发布身份

`release-identity.json` 是发布清单而不是证据文件，因此不由证据清单反向哈希。
它引用证据清单和发布资产清单的 SHA-256；`docs/RELEASE-INDEX.md` 再引用发布身份，
避免循环哈希。候选身份可以生成和校验，但只有标签、证据提交、公开消费者记录和
干净受测源码全部一致时才能成为 `released`。

## 重新计算

```sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

校验会逐文件重算 SHA-256，并双向核对清单与磁盘：磁盘新增文件、清单缺失文件、
路径越界和目录外发布资产遗漏都会失败。
生成时用：

```sh
python3 script/evidence_manifest.py --command "sh script/check.sh" --gate-exit 0
```

清单永远比它所描述的工作树晚一步提交：它记录的是运行门禁的那棵树，
而不是包含清单本身的提交。反查时应以 `source.git_sha` 为准。
