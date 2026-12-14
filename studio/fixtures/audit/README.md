# audit-v1 fixture

`audit-summary.json` is the unedited output of a real `audit.sh` run on the 0.2.0 release candidate:

```sh
LIWENFUEL_BIN=code/.claude/worktrees/fix-d01-d13/_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe \
  sh code/.claude/worktrees/fix-d01-d13/.github/actions/liwenfuel-audit/audit.sh \
  --module examples/add.wasm --export run --budget 2 \
  --baseline "$PREVIOUS_PASS/audit-summary.json" --out "$TMP"
```

The run exits 1 by design: `bound 3 exceeds budget 2` sets `decision: fail` with `stage: decision`. The baseline was a separate budget-3 run of the same module; it is `comparable`, with `bound_delta: 0` and `growth_delta: 0`. The module path stays relative because it was passed relative from the worktree root. `run_id`/`run_dir` and the declared `metered_sha256` are those of the recorded run; the archived per-stage files are not part of this directory.

Studio treats this file as `kind=audit`, validates its shape, and shows the decision, budget, bound, rule identity, growth, baseline trend, problems, run identity and per-command status on Overview. It does not re-run the audit or recompute the bound.
