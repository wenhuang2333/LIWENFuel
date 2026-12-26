# Security policy

## Supported versions

| Version | Status |
| --- | --- |
| 0.5.x | current release line (`v0.5.1` GitHub Release + Sigstore published; Mooncakes serves `0.5.0` until `moon publish`) |
| 0.4.x | previous baseline; security fixes only |
| < 0.4 | unsupported |

## Reporting a vulnerability

Use GitHub Security Advisories on this repository. Do not open a public issue
for an unfixed vulnerability. Include the affected command or API, the module
that triggers it (or a minimal builder), the observed result and the expected
fail-closed result.

## Scope

In scope:

- a metered module that executes without charging, or charges less than the
  published cost model;
- an erasure or verification path that accepts a tampered artifact;
- a fail-closed admission path that accepts an unsupported instruction;
- release or identity material that misstates the built artifact.

Out of scope: the host's own sandbox, node/V8 or wasm5 vulnerabilities, and
resource limits not claimed by the current profile. Those are documented in
`docs/LFS-1.md` and the feature profiles.

## Disclosure

We aim to acknowledge within 7 days and to ship a fix or a documented
mitigation within 30 days for confirmed in-scope reports.
