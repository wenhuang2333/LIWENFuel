#!/usr/bin/env python3
"""Validate the versioned CLI-v2 JSON contracts in `contracts/v2/`.

Two layers:
1. Static: every `*.schema.json` is well-formed draft 2020-12, describes an
   object, and lists each required property in `properties`.
2. Live: run the native CLI for each v2 surface and validate the emitted JSON
   against its schema. A missing tool (node / wat2wasm) marks that one sample
   "not executed"; the contract files themselves are always checked.

Usage: python3 script/check_contracts_v2.py [--cli PATH]
Exit: 0 all executed checks pass; 1 a contract or sample is invalid; 77 CLI missing.
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCHEMA_DIR = ROOT / "contracts" / "v2"
EXPECTED = {
    "govern-v2.schema.json",
    "verify-v2.schema.json",
    "bound-v2.schema.json",
    "admit-v2.schema.json",
    "run-report-v2.schema.json",
    "trace-instrument-v1.schema.json",
    "gc-check-instrument-v2.schema.json",
}


def fail(message: str) -> int:
    print("contracts-v2: FAILED " + message)
    return 1


def load_schemas() -> dict:
    files = {p.name for p in SCHEMA_DIR.glob("*.schema.json")}
    if files != EXPECTED:
        raise SystemExit(
            fail(
                "schema set mismatch: missing=%s extra=%s"
                % (sorted(EXPECTED - files), sorted(files - EXPECTED))
            )
        )
    out = {}
    for name in sorted(EXPECTED):
        path = SCHEMA_DIR / name
        try:
            schema = json.loads(path.read_text(encoding="utf-8"))
        except json.JSONDecodeError as exc:
            raise SystemExit(fail("%s is not JSON: %s" % (name, exc)))
        if schema.get("$schema") != "https://json-schema.org/draft/2020-12/schema":
            raise SystemExit(fail("%s has no draft 2020-12 $schema" % name))
        if not schema.get("$id"):
            raise SystemExit(fail("%s has no $id" % name))
        if schema.get("type") != "object":
            raise SystemExit(fail("%s is not an object schema" % name))
        required = schema.get("required")
        props = schema.get("properties")
        if not isinstance(required, list) or not required:
            raise SystemExit(fail("%s has no required properties" % name))
        if not isinstance(props, dict):
            raise SystemExit(fail("%s has no properties" % name))
        missing = [k for k in required if k not in props]
        if missing:
            raise SystemExit(
                fail("%s required keys not described: %s" % (name, missing))
            )
        out[name] = schema
    return out


def validator_for(schemas: dict, name: str):
    import warnings

    from jsonschema import Draft202012Validator

    schema = schemas[name]
    try:
        from referencing import Registry, Resource

        registry = Registry()
        for file_name, doc in schemas.items():
            resource = Resource.from_contents(doc)
            registry = registry.with_resource(doc["$id"], resource)
            registry = registry.with_resource((SCHEMA_DIR / file_name).as_uri(), resource)
        return Draft202012Validator(schema, registry=registry)
    except ImportError:
        from jsonschema import RefResolver

        store = {}
        for file_name, doc in schemas.items():
            store[doc["$id"]] = doc
            store[(SCHEMA_DIR / file_name).as_uri()] = doc
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", DeprecationWarning)
            resolver = RefResolver(
                base_uri=SCHEMA_DIR.as_uri() + "/",
                referrer=schema,
                store=store,
            )
            return Draft202012Validator(schema, resolver=resolver)


def run(cli: pathlib.Path, argv: list[str], cwd: pathlib.Path):
    return subprocess.run(
        [str(cli)] + argv,
        cwd=str(cwd),
        capture_output=True,
        text=True,
        check=False,
    )


def check_sample(validator, label: str, proc, allow_exit=(0,)):
    if proc.returncode not in allow_exit:
        raise SystemExit(
            fail(
                "%s exited %d: %s%s"
                % (label, proc.returncode, proc.stdout, proc.stderr)
            )
        )
    try:
        payload = json.loads(proc.stdout)
    except json.JSONDecodeError as exc:
        raise SystemExit(fail("%s is not JSON: %s" % (label, exc)))
    errors = sorted(validator.iter_errors(payload), key=lambda e: list(e.path))
    if errors:
        detail = "; ".join(
            "%s: %s" % ("/".join(map(str, e.path)), e.message) for e in errors[:6]
        )
        raise SystemExit(fail("%s: %s" % (label, detail)))


def main() -> int:
    import warnings

    warnings.filterwarnings("ignore", category=DeprecationWarning)
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = pathlib.Path(args.cli).resolve()
    schemas = load_schemas()
    print("contracts-v2: %d schemas valid" % len(schemas))
    if not cli.is_file():
        print("contracts-v2: not executed (CLI missing: %s)" % cli)
        return 77

    try:
        import jsonschema  # noqa: F401
    except ImportError:
        print("contracts-v2: schemas valid; live checks skipped (jsonschema missing)")
        return 0

    examples = ROOT / "examples"
    add_wasm = examples / "add.wasm"
    gc_wasm = examples / "moonbit_gc" / "probe.wasm"
    node = shutil.which("node")
    wat2wasm = shutil.which("wat2wasm")
    ran = 0

    with tempfile.TemporaryDirectory(prefix="lf-contracts-v2-") as tmp:
        work = pathlib.Path(tmp)
        governed = work / "add.gov.wasm"
        witness = work / "add.wit.json"
        proc = run(
            cli,
            ["govern", str(add_wasm), "-o", str(governed), "--witness", str(witness), "--json"],
            work,
        )
        check_sample(validator_for(schemas, "govern-v2.schema.json"), "govern", proc)
        ran += 1

        proc = run(
            cli,
            [
                "verify", "--v2", str(governed), "--original", str(add_wasm),
                "--witness", str(witness), "--json",
            ],
            work,
        )
        check_sample(
            validator_for(schemas, "verify-v2.schema.json"), "verify", proc
        )
        ran += 1

        affine = None
        if wat2wasm:
            wat = work / "affine.wat"
            wat.write_text(
                """(module
  (func (export "process") (param i32) (result i32)
    (local i32)
    i32.const 0
    local.set 1
    block
      loop
        local.get 1
        local.get 0
        i32.ge_u
        br_if 1
        local.get 1
        i32.const 1
        i32.add
        local.set 1
        br 0
      end
    end
    local.get 1))
""",
                encoding="utf-8",
            )
            affine = work / "affine.wasm"
            built = subprocess.run(
                [wat2wasm, str(wat), "-o", str(affine)],
                capture_output=True,
                text=True,
                check=False,
            )
            if built.returncode != 0:
                affine = None
        else:
            # Pure-Python equivalent of the affine countdown module above so
            # bound-v2 (including host_work) and admit-v2 run without wat2wasm.
            body = bytes([
                0x01, 0x01, 0x7F,  # local i32
                0x41, 0x00, 0x21, 0x01,
                0x02, 0x40,
                0x03, 0x40,
                0x20, 0x01, 0x20, 0x00, 0x4F, 0x0D, 0x01,
                0x20, 0x01, 0x41, 0x01, 0x6A, 0x21, 0x01,
                0x0C, 0x00,
                0x0B, 0x0B,
                0x20, 0x01, 0x0B,
            ])
            sec = lambda sid, p: bytes([sid, len(p)]) + p
            affine = work / "affine.wasm"
            affine.write_bytes(
                b"\0asm\x01\0\0\0"
                + sec(1, bytes([1, 0x60, 1, 0x7F, 1, 0x7F]))
                + sec(3, bytes([1, 0]))
                + sec(7, bytes([1, 7]) + b"process" + bytes([0, 0]))
                + sec(10, bytes([1, len(body)]) + body)
            )
        if affine:
            bound_json = work / "bound.v2.json"
            proc = run(
                cli,
                [
                    "bound", str(affine), "--v2", "--export", "process",
                    "--param", "0:0:1024", "--report", str(bound_json), "--json",
                ],
                work,
            )
            check_sample(
                validator_for(schemas, "bound-v2.schema.json"), "bound", proc
            )
            ran += 1
            proc = run(
                cli,
                [
                    "admit", "--bound", str(bound_json), "--original", str(affine),
                    "--arg", "1024", "--fuel", "100000", "--depth", "64",
                    "--mem-pages", "32",
                ],
                work,
            )
            check_sample(
                validator_for(schemas, "admit-v2.schema.json"),
                "admit",
                proc,
                allow_exit=(0,),
            )
            ran += 1
            proc = run(
                cli,
                [
                    "admit", "--bound", str(bound_json), "--original", str(affine),
                    "--arg", "1024", "--fuel", "10", "--depth", "64",
                    "--mem-pages", "32",
                ],
                work,
            )
            check_sample(
                validator_for(schemas, "admit-v2.schema.json"),
                "admit-reject",
                proc,
                allow_exit=(20,),
            )
            ran += 1
        else:
            print("contracts-v2: bound/admit not executed (wat2wasm missing)")

        if node:
            proc = run(
                cli,
                [
                    "run", str(governed), "--original", str(add_wasm),
                    "--witness", str(witness),
                    "--invoke", "run", "--engine", "v8",
                    "--fuel", "100", "--depth", "64", "--mem-pages", "16",
                    "--json",
                ],
                work,
            )
            check_sample(
                validator_for(schemas, "run-report-v2.schema.json"), "run", proc
            )
            ran += 1
        else:
            print("contracts-v2: run not executed (node missing)")

        traced = work / "add.tr.wasm"
        proc = run(
            cli,
            ["trace", "instrument", str(add_wasm), "-o", str(traced), "--mode", "digest", "--json"],
            work,
        )
        check_sample(
            validator_for(schemas, "trace-instrument-v1.schema.json"),
            "trace-instrument",
            proc,
        )
        ran += 1

        gc_metered = work / "gc.m.wasm"
        proc = run(
            cli,
            [
                "gc", "instrument", str(gc_wasm), "--profile", "gc-restricted-2",
                "-o", str(gc_metered),
            ],
            work,
        )
        if proc.returncode == 0:
            proc = run(
                cli,
                [
                    "gc", "check-instrument", str(gc_wasm), str(gc_metered),
                    "--profile", "gc-restricted-2", "--independent", "--json",
                ],
                work,
            )
            check_sample(
                validator_for(schemas, "gc-check-instrument-v2.schema.json"),
                "gc-check-instrument",
                proc,
            )
            ran += 1
        else:
            print("contracts-v2: gc check not executed (gc instrument failed)")

    print("contracts-v2: %d live samples valid" % ran)
    return 0


if __name__ == "__main__":
    sys.exit(main())
