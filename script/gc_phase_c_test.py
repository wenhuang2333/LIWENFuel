#!/usr/bin/env python3
"""Phase C Wasm-GC analysis-admission contract test.

`gc-restricted-1` admits the four Core-typed cast instructions (`ref.test`,
`ref.test null`, `ref.cast`, `ref.cast null`) with `func` or `extern` heap
types for feature-level analysis. The test pins the profile identity, the
eight positive admission outcomes, the default-profile rejection of the same
modules, and the fail-closed boundary for other GC instructions, heap types
and type forms. When `wasm-tools` is available, the positive modules are also
validated externally.

This is an analysis admission, not a stack-type validity claim; the profile
binds the analysis-only `gc-cost-v1` identity with zero receipt-ready rules,
and the reason must say what was not checked.

Usage: python3 script/gc_phase_c_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

try:
    import jsonschema
except ImportError:
    jsonschema = None

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
EXTERNAL = 0

CASTS = (
    (0x14, "ref.test"),
    (0x15, "ref.test null"),
    (0x16, "ref.cast"),
    (0x17, "ref.cast null"),
)
HEAPS = ((0x70, "func"), (0x6F, "extern"))


def uleb(n):
    out = bytearray()
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out.append(b | 0x80)
        else:
            out.append(b)
            return bytes(out)


def section(sid, payload):
    return bytes([sid]) + uleb(len(payload)) + payload


def vec(items):
    return uleb(len(items)) + b"".join(items)


def module_with_body(body):
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + code


def type_only(entry):
    return b"\0asm\x01\0\0\0" + section(1, vec([entry]))


def cast_body(sub, heap, operand=None):
    if operand is None:
        operand = heap
    return bytes([0x00, 0xD0, operand, 0xFB, *uleb(sub), heap, 0x1A, 0x0B])


def gc_body(sub):
    return bytes([0x00, 0xFB, *uleb(sub), 0x0B])


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def main():
    global CASES, EXTERNAL
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument(
        "--wasm-tools",
        default=os.environ.get("WASM_TOOLS", "wasm-tools"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    wasm_tools = args.wasm_tools
    if os.sep in wasm_tools:
        external = Path(wasm_tools) if Path(wasm_tools).is_file() else None
    else:
        external = shutil.which(wasm_tools)

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c_"))
    schemas = {}
    if jsonschema is not None:
        for name, path in (
            ("profile", "docs/schema/gc-profile.schema.json"),
            ("admission", "docs/schema/gc-admission.schema.json"),
        ):
            schemas[name] = jsonschema.Draft202012Validator(
                json.loads((ROOT / path).read_text())
            )

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def external_case(label, condition):
        global EXTERNAL
        if not condition:
            raise AssertionError(label)
        EXTERNAL += 1

    def validate(kind, document, label):
        if kind not in schemas:
            return
        errors = sorted(
            schemas[kind].iter_errors(document), key=lambda e: list(e.path)
        )
        if errors:
            detail = "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])
            raise AssertionError(f"{label} violates its schema: {detail}")

    def json_command(*argv):
        rc, out, err = run(cli, *argv, "--json")
        try:
            return rc, json.loads(out), out
        except json.JSONDecodeError:
            raise AssertionError(
                f"{argv[0]} did not emit JSON: rc={rc} stdout={out[:200]!r} "
                f"stderr={err[:200]!r}"
            )

    def write_module(label, payload):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        return path

    def wasm_tools_accepts(path, label):
        if external is None:
            return
        proc = subprocess.run(
            [str(external), "validate", str(path)],
            capture_output=True, text=True, check=False,
        )
        external_case(
            f"wasm-tools accepts {label}",
            proc.returncode == 0,
        )
        if proc.returncode != 0:
            raise AssertionError(
                f"wasm-tools rejected {label}: {proc.stderr[:400]!r}"
            )

    # 1. The default profile remains the closed Phase A profile.
    rc, v0, v0_out = json_command("gc-profile")
    validate("profile", v0, "gc-profile-default")
    case("default gc-profile exits zero", rc == 0)
    case("default profile stays gc-restricted-0",
         v0["profile_version"] == "gc-restricted-0")
    case("default profile stays defined-unsupported",
         v0["status"] == "defined-unsupported")
    case("default profile supports nothing",
         v0["supported_instructions"] == [] and v0["supported_types"] == [])
    rc, explicit0, explicit0_out = json_command(
        "gc-profile", "--profile", "gc-restricted-0"
    )
    case("explicit gc-restricted-0 matches the default",
         rc == 0 and explicit0_out == v0_out)

    # 2. The Phase C profile publishes a versioned, closed analysis identity.
    rc, v1, v1_out = json_command(
        "gc-profile", "--profile", "gc-restricted-1"
    )
    validate("profile", v1, "gc-profile-v1")
    case("gc-restricted-1 exits zero", rc == 0)
    case("profile version is gc-restricted-1",
         v1["profile_version"] == "gc-restricted-1")
    case("profile is defined-analysis", v1["status"] == "defined-analysis")
    case("four cast instructions are supported",
         v1["supported_instructions"] == [
             "ref.test", "ref.test null", "ref.cast", "ref.cast null"
         ])
    case("func and extern are the only supported types",
         v1["supported_types"] == ["func", "extern"])
    case("thirty-one GC instructions remain catalogued",
         len(v1["instructions"]) == 31)
    case("seven GC type forms remain catalogued",
         len(v1["type_forms"]) == 7)
    case("phase C binds its own GC cost identity",
         v1["cost_model"] == "gc-cost-v1")
    case("phase C cost is defined for analysis",
         v1["cost_status"] == "defined-analysis")
    case("phase C declares its module shape",
         v1["module_shape"] == [
             "core-module-version-1",
             "gc-casts-func-extern-only",
             "no-other-0xfb-instructions",
             "no-gc-type-forms",
             "no-gc-reference-types",
             "no-gc-heap-types",
         ])
    case("phase C profile digest differs from phase A",
         v1["profile_sha256"] != v0["profile_sha256"])

    canonical = [
        "gc-profile-v1",
        "profile_version=gc-restricted-1",
        "status=defined-analysis",
        "cost_model=gc-cost-v1",
        "cost_status=defined-analysis",
    ]
    canonical.extend(
        f"op|0x{item['subopcode']:02x}|{item['name']}|{item['immediate']}"
        for item in v1["instructions"]
    )
    canonical.extend(
        f"type|0x{item['tag']:02x}|{item['name']}"
        for item in v1["type_forms"]
    )
    canonical.extend(f"shape|{line}" for line in v1["module_shape"])
    canonical.append("supported_instructions=ref.test,ref.test null,ref.cast,ref.cast null")
    canonical.append("supported_types=func,extern")
    digest = hashlib.sha256(("\n".join(canonical) + "\n").encode()).hexdigest()
    case("phase C profile digest recomputes", v1["profile_sha256"] == digest)
    case("phase C profile digest is the C1 identity",
         v1["profile_sha256"]
         == "14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc")

    profile_file = work / "profile-v1.json"
    rc, document, out = json_command(
        "gc-profile", "--profile", "gc-restricted-1", "-o", profile_file
    )
    case("phase C profile output file matches stdout",
         json.loads(profile_file.read_text()) == document)
    rc2, document2, out2 = json_command(
        "gc-profile", "--profile", "gc-restricted-1"
    )
    case("repeated phase C profile runs are deterministic",
         rc2 == 0 and out2 == out)

    rc, _, err = run(cli, "gc-profile", "--profile", "gc-restricted-9", "--json")
    case("unknown gc-profile version exits one",
         rc == 1 and "unknown GC profile" in err)
    rc, _, err = run(
        cli, "gc-admit", write_module("unknown-profile", b"\0asm\x01\0\0\0"),
        "--profile", "gc-restricted-9", "--json",
    )
    case("unknown gc-admit version exits one",
         rc == 1 and "unknown GC profile" in err)

    # 3. All eight supported cast forms are admitted at feature level.
    for sub, name in CASTS:
        for heap, heap_name in HEAPS:
            label = f"{name.replace(' ', '-')}-{heap_name}"
            path = write_module(label, module_with_body(cast_body(sub, heap)))
            offset = path.read_bytes().index(b"\xfb")

            rc, rejected, _ = json_command("gc-admit", path)
            validate("admission", rejected, "default-" + label)
            case(f"default profile rejects {label}",
                 rc == 3 and rejected["status"] == "rejected")
            case(f"default profile names {label}",
                 rejected["feature"] == "GC " + name)
            case(f"default profile locates {label}",
                 rejected["offset"] == offset and rejected["code"] == "LF-E002")
            case(f"default profile keeps gc-restricted-0 for {label}",
                 rejected["profile_version"] == "gc-restricted-0")

            rc, admitted, _ = json_command(
                "gc-admit", path, "--profile", "gc-restricted-1"
            )
            validate("admission", admitted, "v1-" + label)
            case(f"phase C admits {label}",
                 rc == 0 and admitted["status"] == "accepted-analysis")
            case(f"phase C admission of {label} clears code, feature and offset",
                 admitted["code"] is None
                 and admitted["feature"] is None
                 and admitted["offset"] is None)
            case(f"phase C admission of {label} binds the module digest",
                 admitted["module_sha256"]
                 == hashlib.sha256(path.read_bytes()).hexdigest())
            case(f"phase C admission of {label} binds the profile",
                 admitted["profile_version"] == "gc-restricted-1"
                 and admitted["profile_sha256"] == v1["profile_sha256"])
            case(f"phase C admission of {label} states its boundary",
                 "feature-level admission only" in admitted["reason"]
                 and "stack-type validity is not checked" in admitted["reason"]
                 and "1 supported ref.test/ref.cast instruction(s)" in admitted["reason"])
            wasm_tools_accepts(path, label)

    sample = write_module(
        "ref-test-func", module_with_body(cast_body(0x14, 0x70))
    )
    proc = subprocess.run(
        [str(cli), "gc-admit", "-", "--profile", "gc-restricted-1", "--json"],
        input=sample.read_bytes(),
        capture_output=True,
        check=False,
    )
    case("phase C standard input is accepted",
         proc.returncode == 0
         and json.loads(proc.stdout)["status"] == "accepted-analysis")

    # 4. A Core module without a cast stays not-gc under both profiles.
    core = write_module("core", b"\0asm\x01\0\0\0")
    for profile in (None, "gc-restricted-0", "gc-restricted-1"):
        argv = ("gc-admit", core)
        if profile is not None:
            argv = ("gc-admit", core, "--profile", profile)
        rc, admission, _ = json_command(*argv)
        validate("admission", admission, f"core-{profile}")
        case(f"Core module is not-gc under {profile or 'default'}",
             rc == 0 and admission["status"] == "not-gc"
             and admission["code"] is None and admission["feature"] is None)
    ref_only = write_module("ref-only", module_with_body(bytes([0x00, 0xD0, 0x70, 0x1A, 0x0B])))
    rc, admission, _ = json_command(
        "gc-admit", ref_only, "--profile", "gc-restricted-1"
    )
    case("a Core ref.null func without cast is not-gc",
         rc == 0 and admission["status"] == "not-gc"
         and admission["profile_version"] == "gc-restricted-1")

    # 5. The admission counts every supported cast in the code section.
    multi_body = bytes([
        0x00,
        0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0xD0, 0x6F, 0xFB, 0x16, 0x6F, 0x1A,
        0xD0, 0x70, 0xFB, 0x15, 0x70, 0x1A,
        0xD0, 0x6F, 0xFB, 0x17, 0x6F, 0x1A,
        0x0B,
    ])
    multi = write_module("multi-cast", module_with_body(multi_body))
    rc, admission, _ = json_command(
        "gc-admit", multi, "--profile", "gc-restricted-1"
    )
    validate("admission", admission, "multi-cast")
    case("four supported casts are admitted",
         rc == 0 and admission["status"] == "accepted-analysis")
    case("the admission reason counts four supported instructions",
         "the module uses 4 supported ref.test/ref.cast instruction(s)"
         in admission["reason"])

    # 6. Every other 0xFB instruction stays fail-closed.
    for sub, name in (
        (0x00, "struct.new"),
        (0x06, "array.new"),
        (0x18, "br_on_cast"),
        (0x19, "br_on_cast_fail"),
        (0x1A, "any.convert_extern"),
        (0x1B, "extern.convert_any"),
        (0x1C, "ref.i31"),
        (0x1D, "i31.get_s"),
        (0x1E, "i31.get_u"),
        (0x7F, "unknown opcode 0xfb 127"),
    ):
        path = write_module(
            "instr-" + name.replace(" ", "-"),
            module_with_body(gc_body(sub)),
        )
        rc, admission, _ = json_command(
            "gc-admit", path, "--profile", "gc-restricted-1"
        )
        validate("admission", admission, "v1-" + name)
        case(f"phase C rejects {name}",
             rc == 3 and admission["status"] == "rejected"
             and admission["code"] == "LF-E002"
             and admission["feature"] == "GC " + name)
        case(f"phase C locates {name} at the prefix",
             admission["offset"] == path.read_bytes().index(b"\xfb"))

    # 7. Cast heap types outside func/extern stay fail-closed.
    for sub, heap, feature in (
        (0x14, 0x6E, "GC (any heap type)"),
        (0x16, 0x6B, "GC (struct heap type)"),
        (0x15, 0x69, "GC (exn heap type)"),
        (0x17, 0x6D, "GC (eq heap type)"),
        (0x14, 0x00, "GC (heap type operand is not func or extern)"),
    ):
        path = write_module(
            f"heap-{sub:02x}-{heap:02x}",
            module_with_body(cast_body(sub, heap, 0x70)),
        )
        rc, admission, _ = json_command(
            "gc-admit", path, "--profile", "gc-restricted-1"
        )
        validate("admission", admission, f"heap-{sub:02x}-{heap:02x}")
        case(f"phase C rejects cast heap 0x{heap:02x} for 0x{sub:02x}",
             rc == 3 and admission["status"] == "rejected"
             and admission["code"] == "LF-E002"
             and admission["feature"] == feature)
        case(f"phase C locates cast heap 0x{heap:02x} at the prefix",
             admission["offset"] == path.read_bytes().index(b"\xfb"))

    # 8. GC type forms and heap types remain rejected under phase C.
    for label, entry, feature in (
        ("rec", bytes([0x4E]), "GC (rec group)"),
        ("struct-type", bytes([0x5F]), "GC (struct type)"),
        ("array-type", bytes([0x5E]), "GC (array type)"),
        ("sub-type", bytes([0x50]), "GC (sub type)"),
        ("ref-null-type", bytes([0x60, 0x01, 0x63, 0x00]), "GC (ref null type)"),
    ):
        path = write_module("v1-" + label, type_only(entry))
        rc, admission, _ = json_command(
            "gc-admit", path, "--profile", "gc-restricted-1"
        )
        validate("admission", admission, "v1-" + label)
        case(f"phase C rejects the {label} type form",
             rc == 3 and admission["status"] == "rejected"
             and admission["feature"] == feature)

    ref_null_any = write_module(
        "v1-ref-null-any", module_with_body(bytes([0x00, 0xD0, 0x6E, 0x0B]))
    )
    rc, admission, _ = json_command(
        "gc-admit", ref_null_any, "--profile", "gc-restricted-1"
    )
    case("phase C rejects ref.null any",
         rc == 3 and admission["feature"] == "GC (any heap type)")

    any_table = write_module(
        "v1-any-table",
        b"\0asm\x01\0\0\0" + section(4, vec([bytes([0x6E, 0x00, 0x01])])),
    )
    rc, admission, _ = json_command(
        "gc-admit", any_table, "--profile", "gc-restricted-1"
    )
    case("phase C rejects an anyref table",
         rc == 3 and admission["feature"] == "GC (any heap type)")

    # 9. Non-GC unsupported features keep their own diagnosis.
    simd = write_module("simd", module_with_body(bytes([0x00, 0xFD, 0x0C, 0x0B])))
    rc, admission, _ = json_command(
        "gc-admit", simd, "--profile", "gc-restricted-1"
    )
    validate("admission", admission, "simd")
    case("phase C rejects SIMD before a GC verdict",
         rc == 3 and admission["status"] == "rejected"
         and admission["feature"] == "SIMD"
         and "non-GC feature" in admission["reason"])

    # 10. Malformed bytes stay LF-E001 under both profiles.
    malformed = write_module("malformed", b"\0asm\x01\0\0\0\x01")
    for profile in (None, "gc-restricted-1"):
        argv = ("gc-admit", malformed)
        if profile is not None:
            argv = ("gc-admit", malformed, "--profile", profile)
        rc, admission, _ = json_command(*argv)
        validate("admission", admission, f"malformed-{profile}")
        case(f"malformed module under {profile or 'default'} exits two",
             rc == 2 and admission["status"] == "malformed"
             and admission["code"] == "LF-E001")

    # 11. A GC module outside the profile is still a valid module for an
    # external validator; the profile rejection is not a malformedness claim.
    if external is not None:
        gc_any = write_module(
            "gc-ref-test-any",
            module_with_body(bytes([0x00, 0xD0, 0x6E, 0xFB, 0x14, 0x6E, 0x1A, 0x0B])),
        )
        proc = subprocess.run(
            [str(external), "validate", str(gc_any)],
            capture_output=True, text=True, check=False,
        )
        external_case("wasm-tools accepts ref.test any", proc.returncode == 0)
        rc, admission, _ = json_command(
            "gc-admit", gc_any, "--profile", "gc-restricted-1"
        )
        case("ref.test any is rejected by profile, not called malformed",
             rc == 3 and admission["status"] == "rejected"
             and admission["feature"] == "GC (any heap type)")

    if external is None:
        print("gc-phase-c: external differential not run (wasm-tools unavailable)")
    else:
        print(f"gc-phase-c: external differential {EXTERNAL}/{EXTERNAL} modules agreed")
    print(f"gc-phase-c: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
