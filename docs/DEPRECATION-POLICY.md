# Versioning and deprecation policy

LIWENFuel publishes several independent identities: the `cost-v1` cost model,
report schemas, vector packs, GC profiles, GC cost models, metering layouts and
the aggregated `identity-manifest`. They do not share a version number.

## Rules

1. A published identity is immutable. Changes produce a new id
   (`cost-v2`, `gc-cost-v3`, `gc-instrument-v3`, ...), never a silent edit.
2. A new identity is admitted only with: a canonical descriptor, a SHA-256
   binding, a schema or format entry, a replay vector, and an entry in
   `identity-manifest`.
3. The identity manifest may add entries. Removing an entry or changing its
   digest, id or status is incompatible and is reported by
   `check-identity`.
4. Historic receipts and artifacts are validated against the identity they
   recorded, not against the current admission profile. Current admission
   failure is a separate verdict.
5. Deprecation is announced in `CHANGELOG.md` and in the identity status
   (`defined` -> `deprecated` -> removed). A deprecated identity stays
   verifiable for at least one published release.
6. The CLI version, package version and release tag must agree. A release is
   not made from a dirty working tree.

## Compatibility check

```sh
liwenfuel identity-manifest --json -o manifest.json
liwenfuel check-identity manifest.json --json
```

`status: compatible` means every reference identity is present with the same
digest. New entries are reported as `added` and do not break old readers.

## Frozen feature profiles

`gc-restricted-1` is feature-frozen as of 2026-12-11. It keeps its canonical
descriptor, digest, `gc-cost-v1` rules and replay vectors, and remains
verifiable for old modules, but accepts no new GC instructions, heap-type
operands or cost rules. New GC work targets `gc-restricted-2`.
`gc-metering-layout-v1` is frozen for the same reason; new layouts are
published as `gc-metering-layout-v2` or later. A security or correctness fix
may still change the implementation of a frozen profile, but it must not
widen the accepted input set or silently change a published digest; if it
does, it is a new profile identity.

## Grouped command entry points

`liwenfuel gc <subcommand> [options]` and
`liwenfuel component <subcommand> [options]` were added in 0.4.0 as grouped
spellings of the existing commands, for example `gc instrument` for
`gc-instrument` and `component check-receipt` for `check-component-receipt`.
The grouping is additive: every flat command name keeps its 0.3.0 behaviour
and argument order, and grouped invocation rewrites to the flat command before
parsing, so output, exit codes and fail-closed errors are identical. Flat
names are aliases and are not removed before a major release. New GC and
component subcommands are documented under the grouped form first and receive
a flat alias when the command becomes stable.
