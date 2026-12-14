# Agent sandbox demo

Three plugins pass through the LFS-2 CLI under one policy: two are admitted and
run inside a fuel budget, one is refused. The demo is the smallest end-to-end
example of `govern` → `verify --v2` → `bound --v2` → `run --engine v8`.

## Files

| Path | Purpose |
| --- | --- |
| `policy.json` | The sandbox policy: strict fuel, 16-page memory quota enforced against the static initial memory, 256-element table quota, 64-unit stack depth, NaN canonicalization, no imports, and the optimization passes. |
| `plugins/text_transform.wat` / `.wasm` | Green plugin. `process(i32) -> i32` uppercases one ASCII code point. |
| `plugins/finance_nan.wat` / `.wasm` | Green plugin. `settle(i32) -> i32` divides by zero and returns the reinterpreted float bits, so the NaN path is exercised. |
| `plugins/malicious_bomb.wat` / `.wasm` | Red plugin. `run() -> i32` spins in an empty loop; its static bound is unbounded. |
| `run_demo_ci.sh` | Runs all three plugins, asserts every recorded outcome, and writes the reports to the output directory. |
| `.github/workflows/sandbox-gate.yml` | Consumer workflow. Copy it to `.github/workflows/` to gate the plugins on push and pull request. |

`.wat` is the source; the committed `.wasm` is the artifact measured by the
demo. Regenerate an artifact with `wat2wasm plugins/<name>.wat -o plugins/<name>.wasm`.

## Run locally

From the repository's `code/` directory:

```sh
sh examples/agent_sandbox_demo/run_demo_ci.sh --cli _build/native/debug/build/cmd/liwenfuel/liwenfuel
```

`--cli` defaults to `$LIWENFUEL_BIN`, then `liwenfuel` on `PATH`, then this
repository's `_build/native/debug/build/cmd/liwenfuel/liwenfuel[.exe]`. `--out`
defaults to `${TMPDIR:-/tmp}/liwenfuel-agent-sandbox-demo` and receives the
governor, verify, bound, and run reports. `--policy` and `--plugins` override
the paths above.

## Recorded outcomes

The script asserts these values; the numbers come from the run in this turn.

| Plugin | Step | Expected |
| --- | --- | --- |
| `text_transform` | `govern`, `bound --v2 --export process`, `verify --v2` | exit 0; `status=bounded`, `fuel_poly=13`; `level=original-bound` |
| `text_transform` | `run --engine v8 --invoke process --arg 97 --fuel 5000` | exit 0, `class=completed`, `result=65` (the code point of `A`) |
| `finance_nan` | `govern`, `bound --v2 --export settle`, `verify --v2` | exit 0; `status=bounded`, `fuel_poly=12`; `level=original-bound` |
| `finance_nan` | `run --engine v8 --invoke settle --arg 0 --fuel 5000` | exit 0, `class=completed`, `result=2143289344` (`0x7fc00000`, the canonical NaN) |
| `malicious_bomb` | `bound --v2 --export run` | exit 3, `status=unbounded`, `reason_code=LOOP_NON_AFFINE` |
| `malicious_bomb` | `govern` | exit 0; instrumentation itself is safe |
| `malicious_bomb` | `run --engine v8 --invoke run --fuel 1000` | exit 20, `class=fuel_exhausted`, `trapped=true` |

`run_demo_ci.sh` ends with `run_demo_ci: pass` and writes
`summary.json` (`schema_version=agent-sandbox-demo-v1`, `decision=pass`).

## Policy dimensions

`policy.json` is a `policy-v1` document parsed by `src/policy`:

- `fuel`: `strict`, 100000 start fuel, segment cost cap 8.
- `memory_quota`: 16 pages, `trap_status`, static initial memory checked.
- `table_quota`: 256 elements, `trap_status`.
- `stack_depth`: `unit_depth`, limit 64, no leaf elision.
- `determinism`: canonicalize NaN, reject nondeterministic imports and mutable imported globals, allow floats.
- `capability`: zero imported functions, no start function, no mutable imported globals.
- `opt`: coalescing with slack 16, loop consolidation, leaf stack elision, NaN lattice elision.
- `trace`: disabled.

The bomb is admitted by `govern` because instrumentation is not an endorsement;
it is refused by `bound --v2` and stopped by the runtime fuel budget. That split
is the point of the demo: admission, static cost, and runtime enforcement are
three separate gates.

## CI wiring

`sandbox-gate.yml` checks out the repository, installs the locked MoonBit
toolchain, builds the native CLI, then runs the audit action in `govern-v2` mode
for the two green plugins and expects a failure for the bomb:

- `mode: govern-v2` selects the LFS-2 branch of `audit.sh`.
- `policy` points at `policy.json`; `max-fuel-bound`, `max-stack-depth`, and
  `max-mem-pages` turn the policy limits into rejection thresholds.
- `enforce-determinism: "true"` requires `canonicalize_nan` in the policy.
- `upload-certificate: "true"` uploads the emitted `cert-v2` JSON.
- `cli-path` points at the native binary built by the preceding step and
  `cli-version: "0.4.0"` matches `liwenfuel --version`.

The bomb job sets `continue-on-error: true` and a following step asserts that
the action's outcome is `failure`, so an accidentally admitted bomb fails the
workflow.
