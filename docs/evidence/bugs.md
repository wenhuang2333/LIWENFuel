# 开发中真实发现并修复的缺陷

记录被哪个测试或哪次运行发现，便于评审确认“开发与验证”维度。

## B01 内存索引在解码时被丢弃，重编码少字节

- 现象：含 `memory.grow`（操作数是 0 的内存索引）的模块，插桩后再次解码报
  `LF-E002 multi-memory`，重编码比原文少一个字节。
- 根因：`ImmKind::MemIdx/Mem2/DataIdx` 只校验索引为 0，却没有把它保留到 IR，
  编码时就省掉了这个字节。
- 修复：保留原索引到 `Imm::U32`/`Imm::Idx2`，编码时原样写回。
- 发现者：`tests/instrument/erase_test.mbt` 的“V3 erase: dynamic helper call removed”。

## B02 类型索引在 push 之后才取值，ABI 签名错位

- 现象：`__lf_fuel_get` 的类型被写成 `() -> ()` 而不是 `() -> i64`。
- 根因：`append_abi` 先在 `types` 里 push 新条目，再用 `m.types.length()` 当基址，
  基址因此后移了 6。
- 修复：push 之前记下 `t_base = m.types.length()`。
- 发现者：`tests/instrument/instrument_test.mbt` 的“FR-06 ABI export signatures”。

## B03 SHA-256 对非空消息给出错误摘要

- 现象：空串通过，`abc` 失败。
- 根因一：消息总长度用 32 位 `Int` 累计，且长度字节写入用了**算术**右移，
  `24 >> 56` 符号扩展污染了高位。
- 根因二：长度写入位置偏移，`w[14]/w[15]` 出现 24 而非保留字。
- 修复：长度改为 `Int64` 累计；长度字节写入用无符号右移。
- 发现者：`tests/cert/sha256_test.mbt` 的 NIST 向量。

## B04 规划器与验证器对 `else` 的切分不一致

- 现象：含 `if/else` 的模块插桩后 verify 报 VF-201/VF-203。
- 根因：树形规划器把 `else` 当作 then 分支之外的独立项，平铺扫描把它当作
  then 分支的最后一条终结指令；两者分段边界不同。
- 修复：统一为“`else` 属于 then 分支且是其最后一条”（LFS-1 R2）。
- 发现者：`tests/integration/verify_test.mbt` 的“if/else module”。

## B05 嵌套 block/loop 的 `end` 未计入平铺索引

- 现象：`block{loop{...}}` 之后的分段起点，规划器与验证器差 1。
- 根因：树里不含 `end`，但平铺指令流含；`count_instrs` 少算了每个结构的 `end`。
- 修复：`count_instrs` 为每个 block/loop/if 计 `+2`（自身 + `end`）。
- 发现者：`tests/integration/verify_test.mbt` 的“br_if inside block/loop aligns
  plan and verify”。

## B06 证书 payload 按 UTF-16 解码导致解析失败

- 现象：V4 报“certificate is malformed”，即便证书是合法 UTF-8 JSON。
- 根因：`parse_certificate` 用 `to_unchecked_string`（按 UTF-16 码元解释），
  而 payload 是 UTF-8。
- 修复：改用 UTF-8 解码。
- 发现者：`tests/integration/cert_test.mbt`。

## B07 `erased_sha256` 在插桩器与验证器两侧口径不一致

- 现象：V4 报 `erased_sha256 mismatch`。
- 根因：插桩器对“无证书版本”取摘要，验证器对“含证书版本”取摘要，且二者对
  是否保留 ABI 函数体处理不同。
- 修复：统一为“结构节取自插桩模块、原函数体恢复、剔除证书节、保留 ABI 函数体”。
- 发现者：`tests/integration/cert_test.mbt`。

## B08 死区里的动态指令被误报 VF-205

- 现象：官方套件 `br`、`return`、`unreachable` 的首个模块插桩成功，但 verify 报
  `VF-205 dynamic cost instruction has no helper call before it`。
- 根因：规划器按 R4 跳过无条件转移后的死区，不插辅助调用；验证器却把死区里的
  `memory.grow` 也记入 `dyn_sites`，要求一条永远不会执行的辅助调用。
- 修复：验证器扫描时维护死区与嵌套深度，死区里的动态点与辅助调用都不再收集；
  新增 `tests/integration/dead_code_test.mbt` 的 `memory.grow (br ...)` 回归。
- 发现者：官方套件全量扫描 98 个 `.wast`。

## B09 memarg offset 0xFFFFFFFF 被当成非法索引

- 现象：官方套件 `address.wast` 是合法 MVP 模块，`wasm-validate` 接受，但
  `instrument` 报 `LF-E001 u32 value exceeds addressable range`。
- 根因：memarg 的 align/offset 复用了 `u32_index`，该函数把大于 `2^31−1` 的
  u32 视为畸形；这两个字段是任意 u32，不是数组下标。
- 修复：新增 `u32_bits` 按位重解释，memarg 解码保留完整 32 位；编码经
  `reinterpret_as_uint` 原样写回，并加 roundtrip 测试。
- 发现者：官方套件全量扫描。

## B10 异常处理 tag 节被报成畸形而不是不支持

- 现象：含 tag 节的 EH 模块报 `LF-E001 unknown section id 13`，与“特性不支持”
  的 LF-E002 混淆。
- 根因：模块解码只接受节 id 1–12，13 落入未知节。
- 修复：节 id 13 显式报 `LF-E002 exception handling (tag section)`。
- 发现者：官方套件 `imports`、`instance`、`try_table`。

## B11 发布身份文档提交后 `--verify` 必然失配

- 现象：按 `docs/RELEASE-INDEX.md` 的顺序提交发布身份后，
  `python3 script/release_identity.py --verify --require-released` 报
  `release identity source does not match current state`，已发布的身份无法自证。
- 根因：`build()` 允许 HEAD 是证据提交之后的仅证据提交，`verify()` 却把
  `source.current_commit` 做严格等值比较；文档一旦提交，HEAD 就必然前进一个
  仅证据提交，两个判定互相矛盾。
- 修复：新增 `evidence_only_advance()`，`verify()` 在 `tested_commit`、`dirty` 完全相等
  且记录提交到 HEAD 的差异全部落在 `docs/evidence/` 内时接受该差异；任何非证据改动
  仍判失配。补 1 项回归，共 16 项。
- 发现者：0.2.0 发布流程实测（`temp/v020_finalize.sh` 的 `--verify` 步骤）。
