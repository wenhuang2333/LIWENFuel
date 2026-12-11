# Contributing to LIWENFuel

LIWENFuel is a MoonBit library and native CLI for engine-agnostic WebAssembly
fuel metering. Changes are judged by the gate in `script/check.sh`: build,
four-backend checks, unit and integration tests, schema contracts, evidence
replay and release identity.

## Before you start

- Use the locked toolchain from `script/toolchain.lock` and
  `script/install_moonbit.sh`.
- Read `AGENTS.md` for repository layout and the rules for `doc/`, `code/` and
  `temp/`.
- For metering changes, read `docs/LFS-1.md` and the relevant
  `docs/GC-PHASE-C*-BASELINE.md` entry first.

## Local checks

```sh
moon build --target native cmd/liwenfuel
moon test --target native
sh script/check.sh
```

`sh script/check.sh` writes reproducible evidence under `docs/evidence/`. Do
not hand-edit those files; regenerate them through the gate.

For a focused change:

```sh
moon check --target wasm --deny-warn src/<package>
moon test --target native src/<package>
python3 script/gc_core_metering_test.py
```

## Pull requests

- Keep one concern per change and say which invariant or contract it touches.
- Include the commands you ran and their output for new numeric claims.
- Update `README.mbt.md`, `docs/ROADMAP.md`, schemas and vectors when a public
  format or identity changes.
- Do not commit `_build/`, `_err.txt`, editor state or credentials.
- New public behavior needs a test that fails without the change. New
  metering claims need a reproducible script, not only a prose description.

## Compatibility

Cost models, report schemas, vector packs and the `identity-manifest` are
versioned identities. Add a new version instead of mutating a published one;
see `docs/DEPRECATION-POLICY.md`.
