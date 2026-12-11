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
