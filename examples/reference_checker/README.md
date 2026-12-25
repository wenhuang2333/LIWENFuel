# `gc-receipt-v1` reference checker

`receipt_check.py` is a second implementation of the receipt invariants, using
only the Python standard library. It imports nothing from LIWENFuel and does
not execute V8.

It checks:

- `gc-receipt-v1` identity constants (`gc-restricted-2`, `gc-cost-v2`,
  `gc-metering-layout-v2`, `v8`);
- SHA-256 of the original and metered modules against the receipt;
- `erased_sha256 == original_sha256`, `erased_bytes_equal=true` and
  `instrument_check=verified`;
- ledger arithmetic `charged = fuel_before - fuel_after`, with
  `fuel_before = budget` on an explicit budget and `start_fuel` otherwise;
- the canonical body seal in `receipt_sha256`.

It does not replay the runtime observation. Use `liwenfuel gc-check-receipt`
for that; the reference checker and the replay check answer different
questions.

## Run

```sh
python3 receipt_check.py receipt.json original.wasm metered.wasm --json
```

Pin the identity digests from a published identity manifest when checking a
release:

```sh
python3 receipt_check.py receipt.json original.wasm metered.wasm \
  --cost-model-sha256 HEX --layout-sha256 HEX --json
```

Exit 0 means `verified`; 3 means `rejected`; 2 means a file or JSON error; 1
means a usage error. The output is `gc-reference-receipt-check-v1` with
`checks`, `mismatches` and `replay=not-executed`.

`script/reference_receipt_test.py` exercises the checker against a real probe
receipt and field-level tampers.

## LFS-2 (`cert-v2` and `admit-v2`)

`receipt_check.py` also includes Python standard-library sub-checks for
`cert-v2` (`liwenfuel.cert.v2` custom section or JSON, recomputing
`ruleset_v2_sha256` and checking `--witness` bindings when supplied) and
`admit-v2` (recomputing multi-dimensional admission decisions). Both checks
are **envelope-only**: they verify JSON schema/field consistency, digests, and
declared arithmetic, and do not re-execute guest bytecode or independently
strip/verify metered WebAssembly instructions. Run `script/reference_v2_test.py`
to exercise the v2 paths.
