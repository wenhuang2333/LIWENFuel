# Changelog

All notable changes are recorded here. Versions follow the published Mooncakes
package and the CLI `--version` string.

## [0.5.1] 2026-12-25 (candidate)

### Security & Hardening

- **Closed 1225 full-repo audit P0–P2 defects across CLI, verifier, meter,
  component, invocation, stream, ABI, CI, and Studio**:
  - `cmd/liwenfuel/run.mbt`: removed `cert-v2` syntax-only bypass; governed
    `run` requires unique `liwenfuel.cert.v2`, `--original`, and passing
    `verify_v2` (`original-bound`), failing closed exit 4 otherwise.
  - Strict `FUEL_MAX` (`4611686018427387903`) and checked `Int64` parsing
    across CLI flags, `v8_exec.mjs` (plus TDZ hoist fix and `NaN` arg
    rejection), `policy-v1`, and `instrument_v2`.
  - Rejected duplicate `liwenfuel.cert` / `liwenfuel.cert.v2` sections in
    verifiers, `proof`, and `examples/reference_checker/receipt_check.py`.
  - Fixed `Int64::to_int()` narrowing in `gcinst2.mbt` /
    `gc_independent.mbt` (`CV-01`), `commit_weight` enforcement (`VF-605`),
    structural `erased_sha256` binding, `trace-v1` probe erasure checks
    (`VF-901`), `0xD5`/`0xD6` (`br_on_null`/`br_on_non_null`) `scan_policy`
    alignment, `call_ref`/`return_call_ref` gating (Core fails closed
    `LF-E002`; `gc-restricted-2` admits `business_closure.wasm`), and
    `has_trace_bitmap && memory_quota` fail-closed rejection (`LF-V204`).
  - Upgraded `CR-401` in `src/component/component.mbt` to parse
    `parse_component_graph` and require `outer_metered` & `inner_metered`
    SHA-256 containment (updated `component_receipt_test.py` 39/39 and
    `schema_check.py` fixtures).
  - Hardened `studio/src/views/viz.js` (replaced `new Function` with bounded
    recursive-descent evaluator), added strict CSP without `'unsafe-eval'`,
    guarded Worker/client `OPS` with `Object.hasOwn`, sanitized fixture paths,
    and classified all LFS-2 JSON reports.
  - Hardened `.github/` workflows (minimal `permissions`, `timeout-minutes`,
    pinned `pages.yml` Actions, tag regex / no-`--clobber` in
    `release-sign.yml`, fixed hyphenated `$GITHUB_OUTPUT` keys in
    `action.yml`, added zero-dep `sarif_emit.py`).

### Changed

- **LFS-2 dynamic `table.fill` & pre-quota charging (`ER-01`/`TR-05`, `CM-14.1`)**:
  added `$__lf_dyn_table_fill` (`100 + n`) in LFS-2 (keeping frozen v1
  `cost-v1` unchanged at `rule 29c4f2e4f979920a`), and charged
  `memory.grow`/`table.grow` before quota rejection (`on_exceed:
  "return_neg_one"`).
- **Threaded `CostModel` (`CV-14`)**: passed `cost? : @cost.CostModel` through
  `instrument`, `instrument_v2`, `verify_v2`, `verify_gc_independent`, and
  `src/liwenfuel`.
- **Migrated CLI off `@gcprofile_legacy` (`CV-22`)**: ported all 45 v1 API
  symbols into `src/gcprofile`, migrated all 14 `cmd/liwenfuel/gc_*.mbt` files,
  and removed `@gcprofile_legacy` from `cmd/liwenfuel/moon.pkg`.
- **Contract & version alignment**: bumped `moon.mod`, CLI `--version`,
  `action.yml`, `sandbox-gate.yml`, `README*`, and `SECURITY.md` to `0.5.1`;
  added required `"host_work": "excluded"` to `bound-v2` and capped
  `--opt-slack` / `max_coalesce_slack` at `1,000,000`; added
  `script/bench_opt_10m.py`, `docs/evidence/benchmark-v2-2026-12-25.md`, and
  `docs/V0.5.1-RELEASE-CHECKLIST.md`.
  - Hardened `src/gate/gate.mbt` (`CV-27`: `(enforcement, policy)` pairing and
    v2 gate helpers), `src/policy/capability.mbt` / `src/verify_v2/` (`CV-28`:
    WASI P2 patterns, exact/wildcard `pattern_matches`, non-coalesced
    `max_segment_cost`), `src/proof/` (`CV-26`: `shared_tcb` allowlist, locals
    cap, const-expr tightening), and `src/gcprofile/gccostssecond.mbt`
    (`CV-30`: checked `Int64` + JSON escaping).
  - Added proof-enabled package `src/proof_lemmas/` (`quota_sum_wrap_free`,
    `checked_linear_cost`, `witness_slack_sound`; `moon prove` requires
    `alt-ergo`/`cvc5`/`z3`, absent locally on Windows — wired as non-blocking
    `z3` step in `ci.yml` pending first Linux CI run).
- **Historical `v0.5.0` provenance preserved**: `docs/evidence/provenance.json`
  and `provenance.sig` stay untouched (`108/108` verified); `docs/LFS-1.md`
  `CM-25` errata and `examples/ci_action_demo/.github/workflows/audit.yml`
  `0.5.1` bump are scheduled alongside `v0.5.1` provenance re-signing in
  `docs/V0.5.1-RELEASE-CHECKLIST.md`.

## [0.5.0] 2026-12-14

### Added

- **LFS-2 Multi-Dimensional Execution Governance (`src/policy` / `policy-v1`)**:
  Zero-import ABI v2 guards for 64-bit wrap-free Memory & Table quotas
  (`G_STATUS = 3 / 4`), deterministic `UnitDepth` / `WeightedFrame` stack depth
  with `return` preservation and `return_call*` tail-call accounting
  (`G_STATUS = 2`), branchless IEEE-754 `eq + select` NaN canonicalization, and
  fail-closed static Capability Gate (`allow_modules`, `deny_patterns`,
  `forbid_floats`, `forbid_start_function`, mutable imported globals).
- **Proof-Carrying Metering Optimization (`src/cfg`, `src/opt`, `src/instrument/instrument_v2.mbt`)**:
  $O(N)$ Wasm structured region/dominator tree and Tarjan SCC call graph;
  bounded-slack acyclic coalescing (`B_max >= 0`), loop-body check
  consolidation, leaf-function stack guard elision, and 3-point float lattice
  NaN elision emitting canonical `OptWitness` (`opt-witness-v1`) and `cert-v2`.
- **Zero-Trust Verifier V1–V5 & GC De-Common-Moding (`src/verify_v2`, `src/gcprofile`)**:
  Mechanically isolated TCB (`script/check-deps.sh`) performing ABI v2
  template checks, $O(N)$ `OptWitness` verification, 5-step reverse-order
  erasure equivalence, `cert-v2` full hash recomputation, and V5 independent
  linear GC verification (`VF-801`–`VF-804`). Isolated legacy `gc-restricted-1`
  into `src/gcprofile_legacy` (`src/gcprofile` reduced from 46,618 to 8,980 LOC
  at the `v0.5.0` snapshot; legacy is 45,850 LOC), added Exact Coalescing
  (`B_max = 0`) to `gc-restricted-2`, and exercised adversarial security
  mutations across unit and integration suites.
- **Static WCET & Multi-Dimensional Admission (`src/wcet`, `src/proof/bound_proof_v2.mbt`)**:
  Overflow-checked monotone `PolyExpr` algebra, 4-condition wrap-free affine
  loop inference with actionable `UnboundedExplanation`, bottom-up Tarjan SCC
  interprocedural `(Fuel, Depth, MemPages)` bounds, 0-instruction `admit-v2`
  (`exit 20`), and independently checkable `BoundProofV2`.
- **Trace, Component C3/C4, Engine & Checker Upgrades**:
  `src/trace` (`trace-v1` SplitMix64 `DigestMode` & `EdgeBitmapMode` LCOV);
  `src/component` (`InvocationBudgetContext` & `component-receipt-v2`);
  `src/engine` (`WasmoonEngine` dual stdout/stderr capture & version probe,
  `WasmtimeEngine`, 4-dimensional `CallClassV2`); and zero-dependency Python
  `receipt_check.py v2` (`cert-v2` + `admit-v2`).
- **CLI v2, Schemas, Sandbox Demo, CI Action & Static HTML Studio v2**:
  Grouped CLI v2 (`govern`, `verify`, `bound`, `admit`, `run`, `trace`, `gc`,
  `component`), `contracts/v2/*.schema.json`, `examples/agent_sandbox_demo/`,
  `examples/lia/policy-vectors-v2.json`, `src/web_abi`, and `studio/` (14-view
  local zero-upload HTML app with Web Worker live verifier and 6 tamper attacks).

## [0.4.0] 2026-12-11

### Added

- Business-level Wasm-GC coverage: five real MoonBit `wasm-gc` programs
  (Map, enum dispatch, closure capture, string indexing, nested arrays) and a
  GC constant-expression fixture under `examples/moonbit_gc/business/`.
- `gc-restricted-2` accepts abstract GC reference value types in function
  signatures, locals and `select` results, plus GC reference types and
  constant expressions in table and element sections. Constant expressions
  admit only GC constructors; load and conversion instructions stay
  fail-closed.
- `gc-metering-layout-v2` derives the appended type base from the type-index
  space (rec groups expanded) rather than the raw type-entry count.
- `script/gc_business_corpus_test.py` replays the fixtures through
  admission, cost sites, instrumentation, independent check, V8 execution and
  byte-exact erasure (102/102); `examples/moonbit_gc/build_business.sh`
  regenerates and canonicalizes them.
- `src/engine` gains a `WasmoonEngine` subprocess adapter. It reports
  `wasmoon-process-per-call` with no budget, ledger or trap-classification
  capability, and `capabilities` lists it when `LIWENFUEL_WASMOON` is set.
- `identity-manifest` publishes the `wasmoon-process-per-call` adapter with
  all six capabilities false, so the manifest and `capabilities` agree when
  `LIWENFUEL_WASMOON` is set; the identity schema accepts three adapters.
- `docs/DEPRECATION-POLICY.md` records the 2026-12-11 feature freeze of
  `gc-restricted-1` and `gc-metering-layout-v1`: no new instructions,
  heap-type operands or cost rules; security and correctness fixes that keep
  the accepted input set and digest unchanged remain allowed.
- `.github/workflows/release-sign.yml` signs the SLSA statement with cosign
  keyless OIDC on release published or manual dispatch, verifies the
  Sigstore bundle against the workflow certificate identity, and attaches
  `provenance.json` plus `provenance.sigstore.json` to the release.
  `script/release_sign_test.py` pins triggers, permissions, cosign version
  and checksum, bundle signing and verification.
- `gc-phase-c100` records GC table initializers as accepted under
  `gc-restricted-2` (0 GC instructions, 1 type entry), matching the decoder's
  table and element support; closed profiles still reject them.
- Grouped CLI entry points: `liwenfuel gc <subcommand>` and
  `liwenfuel component <subcommand>` dispatch to the existing `gc-*` and
  `component-*` commands. Flat names remain aliases; grouped and flat
  invocations produce identical output and exit codes
  (`script/cli_group_test.py`, 33/33). Unknown subcommands exit 1 with
  `--help`.

## [0.3.0] 2026-12-11

### Added

- `gc-restricted-2` now charges Core instructions: every non-GC instruction
  with a positive `cost-v1` static cost gets a precharge fragment on the same
  fuel global as GC sites. Dynamic-cost Core instructions fail closed.
- Independent `gc-instrument-check-v2` rebuilds and verifies both the GC site
  count and the Core charge count; erasure remains byte-exact.
- `script/gc_core_metering_test.py` reproduces the million-iteration Core loop
  acceptance case: budget 10 ends in `fuel_exhausted`.
- `gc-restricted-2` decodes and charges `0xFB 0x18–0x1E`: `br_on_cast` /
  `br_on_cast_fail` at static cost 2; `any.convert_extern`,
  `extern.convert_any`, `ref.i31`, `i31.get_s` and `i31.get_u` at static cost 1.
  The former `ref.i31` refusal fixture is now an instrument/check/erase case.
- The V8 executor captures `spectest.print_*` output and reports it as an
  independent `printed` channel, so `gc-run` compares print streams even when
  the export also returns a value. The stream crosses the Node boundary as
  UTF-8 bytes in `printed_hex`; receipts seal and replay it as well.
- `identity-manifest` publishes `gc-restricted-1`, `gc-restricted-2`,
  `gc-cost-v1`, `gc-cost-v2`, `gc-metering-layout-v1` and
  `gc-metering-layout-v2`.
- Facade API adds `bound`, `analyse`, `identity_manifest`, `prove_coverage`,
  `check_coverage`, and experimental `gc_instrument`, `gc_check_instrument`,
  `gc_core_charge_summary`.
- Gate and CI cover all 20 `src/` packages on `wasm`, `wasm-gc`, `js` and
  `native`, including `src/identity`.
- `CONTRIBUTING.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, issue/PR templates
  and `docs/DEPRECATION-POLICY.md`.
- `script/wasmoon_crosscheck_test.py` runs the GC vector pack on V8 and on the
  wasmoon interpreter: 7 executed cases agree on stdout and completion, 4 are
  skipped with recorded reasons. The wasmoon CLI exposes no fuel ledger, so
  this is a second-runtime semantic differential, not a second ledger.
- `examples/component/moonbit-add.component.wasm` is a real 499-byte component
  built from the MoonBit `wasm-gc` `add3` module by `wasm-tools component
  embed` / `component new`; wasmoon validates it and invokes `add3(1,2,3)` to
  `[6]`. `examples/component/build.sh` rebuilds it.
- `gc-run --receipt FILE` issues `gc-receipt-v1`: a canonical, SHA-256 sealed
  record of the module digests, budget, start/end fuel, charge, result, trap
  and engine version. `gc-check-receipt` independently replays the run and
  verifies identity binding, digests, ledger arithmetic and observation,
  including an exhausted overrun with a negative `fuel_after`.
  `script/gc_receipt_test.py` covers 24 cases.
- `examples/reference_checker/receipt_check.py` reimplements the
  `gc-receipt-v1` invariants with the Python standard library only: identity
  constants, module digests, erasure binding, ledger arithmetic and the
  canonical seal. It does not import LIWENFuel and does not replay V8.
  `script/reference_receipt_test.py` covers 24 cases, including six field
  tampers, an extra field, a wrong module and a pinned cost-model digest.
- `component-inspect` reads the outer Component Model graph as
  `component-graph-v1`: core module offsets/lengths/digests, core instance
  wiring, aliases, canonical `lift`/`lower` options and exports. It fails
  closed on out-of-range instances, duplicate exports, trailing section bytes
  and unsupported canonical kinds. It does not execute the Canonical ABI or
  recurse into nested components.
- `component-check` compares two components as `component-graph-diff-v1` and
  localizes each change to a graph path: inner core-module bytes or digest,
  core-instance wiring, alias names, canonical string-encoding/post-return
  options, exports, and nested-component digests. Identical graphs exit 0;
  changes exit 3. `script/component_check_test.py` covers 21 cases.
- Facade API adds experimental `component_graph` and `component_graph_diff`
  returning the typed `component-graph-v1` / `component-graph-diff-v1` values.

- `gc-bound` issues `gc-bound-v1` for exports whose module has no loop, no
  runtime-length site and an acyclic direct-call graph. A body with no block,
  branch, `return` or call reports `straight-line-static`; blocks, forward
  branches, `br_on_null`/`br_on_non_null`, `br_on_cast*` or direct calls report
  `acyclic-static`. The bound sums static GC and Core costs; with direct calls,
  each callee body is weighted by the number of caller executions derived from
  the call sites and the export/`start` roots. The five instrumented-static
  fixtures report 9, 6, 11, 11 and 2; the acyclic branch fixture reports 5; the
  direct-call fixture reports 9 and the two-call fixture 18, matching the V8
  charge. Recursion, indirect calls, tail calls and imported calls report
  `unbounded` with `call-cycle`, `indirect-call` or `import-call`.
  `gc-run` consumes either kind as `straight-line-static-upper` or
  `acyclic-static-upper`. `script/gc_bound_test.py` covers 40 cases.
- Facade API adds experimental `gc_bound`.

### Changed

- `gc-bound` now scans every function body for control flow, not only the
  exported body. A loop or call in a non-exported function (reachable through
  `start`) makes the module `unbounded` instead of understating the bound.
- `gc-run` reports the `gc-bound` result as `straight-line-static-upper` in
  `bound_kind` and `shape_reason`; `gc-run-report-v3` accepts that value and
  the schema suite now replays a bound-consuming run. Previously that JSON
  report fell outside the schema enum.
- `gc-instrument-v2` and `gc-instrument-check-v2` add Core charge fields;
  `vector-pack-v2.json` is rebound to 718 replay checks.

## [0.2.0] 2026-11-29

- Published Core `cost-v1` metering, independent verify, static bounds, proofs,
  Component C0-C5 prototypes and the GC Phase A closed profile.
