# 评审入口

## 五分钟路径

```sh
moon build --target native cmd/liwenfuel
sh script/demo.sh        # 七个演示
sh script/check.sh       # 完整门禁与证据
```

## 看什么

| 关注点 | 文件 |
| --- | --- |
| 产品边界与能力 | `docs/PRODUCT.md`、`README.mbt.md` |
| 计量规格 | `docs/LFS-1.md` |
| 架构与不变量 | `docs/ARCHITECTURE.md`、`docs/adr/` |
| 安全假设 | `docs/SECURITY.md` |
| 数字来源 | `docs/evidence/check-summary.md`、`evidence-manifest.json` |
| 外部校验 | `docs/evidence/external-validator.txt` |
| 规模与性能方法 | `docs/BENCHMARK.md` |
| 一致性分级 | `docs/CONFORMANCE.md` |
| 互操作 | `docs/LIA-0.1.md` |
| 路线图完成度 | `docs/ROADMAP.md` |

## 复核证据

```sh
python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
```

清单的 `source.git_sha` 指向产生证据的源码树；证据提交本身是其子提交。
