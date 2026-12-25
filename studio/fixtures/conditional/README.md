# Conditional bound fixture

`bound-run.json` is the `liwenfuel bound --symbolic --param` output for the `memory.fill` vector used by the release branch demo. It exercises the third bound shape:

- `bound_type: conditional`
- `expression: (14 + ceil_div(n0, 8))`
- parameter domain `n0 in [0, 1024]`
- `precondition_enforced: false` in the bound report; the invocation check happens in `run --under-bound`

The report is classification and display evidence, not a runtime guarantee. The curve preview uses a safe recursive-descent arithmetic parser (no `eval`/`new Function`) for visualization only and never replaces core admission checks.
