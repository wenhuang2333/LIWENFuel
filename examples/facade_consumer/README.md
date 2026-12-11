# 门面库消费示例

这是一个独立 MoonBit 模块，只导入 `zhanshishan/liwenfuel/src/liwenfuel` 门面包
（另用 `moonbitlang/x/fs` 读取文件），不导入任何内部包。它演示发布包消费者会
怎样使用静态上界、默认插桩、独立验证和身份清单。

```sh
sh run.sh
# bound_exports=1
# charge_points=1
# metered_bytes=1387
# verified=true
# verification_level=original-bound
# identity_entries=15
```

`moon.work` 把仓库根模块与这个消费模块放进同一工作区，因此 `moon.mod` 里声明的
`zhanshishan/liwenfuel@0.4.0` 在本地解析到同源源码。`run_published.sh` 把同一份
清单和源码复制到空目录、去掉工作区，让依赖从公开注册表解析：

```sh
MOON_HOME=<工具链> sh examples/facade_consumer/run_published.sh
```

也可以在新目录直接：

```sh
moon add zhanshishan/liwenfuel@0.4.0
```

`main.mbt` 只调用 `bound`、`instrument_default`、`verify` 与
`identity_manifest`；默认配置由门面的 `default_config` / `instrument_default` /
`instrument_checked_default` 提供，调用方不需要导入 `src/instrument`。
