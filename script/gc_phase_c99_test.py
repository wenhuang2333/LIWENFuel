#!/usr/bin/env python3
"""Phase C C99 real MoonBit wasm-gc artifact boundary contract test.

C90 lists "real MoonBit wasm-gc artifacts: probe.wasm and other modules with
struct/array construction are still rejected with LF-E002 by gc-restricted-1,
which requires either a Profile extension or a new Profile identity, with a
positive and negative counterpart" with the exit condition "implement or
explicitly record keep-reject/unknown". C99 takes the record exit: the probe
stays rejected, and the supported subset (ref.test/ref.cast with func/extern
heap types) has a positive control.

The probe is a genuine MoonBit wasm-gc artifact: wasm-tools validates it, and
gc-restricted-1 rejects its first GC type form (array) at byte 0xb. The
analysis tools observe the structure without admitting it: gc-type-graph
reports parsed-unsupported with 22 types (4 array, 2 struct, 16 func), and
gc-inventory reports observed-unsupported with 17 bodies and 36 GC
instructions over nine 0xFB subopcodes.

Cases:
- the real artifact: sha256 and size pinned, wasm-tools valid, gc-admit exit 3
  under both profiles with LF-E002 "GC (array type)" at offset 11,
  gc-instrument exit 2 under both profiles with the pinned byte offset and no
  output file, gc-run exit 2, and the type-graph/inventory observation counts;
- four synthetic negatives outside the supported set: an array type form, a
  struct type form, a typed-reference parameter and ref.i31; each is valid
  WebAssembly, rejected at the pinned byte with the pinned feature, and
  produces no output;
- one positive control inside the supported set: a ref.test null body is
  admitted, instruments deterministically, validates, and runs flat with
  static cost 2 and v8 charge 2;
- the external differential over the seven valid modules (probe, four
  synthetics, the positive original and its instrumented module).

Usage: python3 script/gc_phase_c99_test.py [--cli PATH] [--wasm-tools PATH]
Exit: 0 all cases passed; 1 failure; 77 dependency missing.
"""
import argparse
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CASES = 0
FAILURES = []

PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
PROBE_SHA256 = "04ab268be8f47696ae15c0de15d2dfabef49ae1a7cba7f0b55e8747c60039493"
PROBE_SIZE = 4053
PROFILE_V0_SHA256 = "e3b483bd247b9528988e715395df92445ba0863c48121ce5b4ca0bd28aa635cd"
PROFILE_V1_SHA256 = "14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc"
PROBE_OFFSET = 11

MAGIC = b"\0asm\x01\0\0\0"
SITE = bytes([0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A])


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


# Synthetic negatives: each is a valid WebAssembly module outside the
# supported GC subset, rejected at the pinned byte.
SYNTHETIC = (
    (
        "gc-type-array",
        MAGIC + section(1, b"\x01\x5e\x7f\x01"),
        "GC (array type)",
        "at byte 0xb",
    ),
    (
        "gc-type-struct",
        MAGIC + section(1, b"\x01\x5f\x00"),
        "GC (struct type)",
        "at byte 0xb",
    ),
    (
        "gc-refparam",
        MAGIC + section(1, b"\x02\x60\x00\x00\x60\x01\x64\x00\x00"),
        "GC (ref type)",
        "at byte 0x10",
    ),
    (
        "gc-instr-ref-i31",
        MAGIC + section(1, b"\x01\x60\x00\x01\x7f")
        + section(3, b"\x01\x00")
        + section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
        + section(10, b"\x01" + uleb(9) + b"\x00\x41\x00\xfb\x1c\x1a\x41\x00\x0b"),
        "GC ref.i31",
        "at byte 0x23",
    ),
)

POSITIVE_BODY = b"\x00" + SITE + b"\x41\x00\x0b"


def positive_module():
    """A ref.test null body with func heap type, inside the supported set."""
    return (
        MAGIC
        + section(1, b"\x01\x60\x00\x01\x7f")
        + section(3, b"\x01\x00")
        + section(7, b"\x01\x03\x72\x75\x6e\x00\x00")
        + section(10, b"\x01" + uleb(len(POSITIVE_BODY)) + POSITIVE_BODY)
    )


POSITIVE = ("pos-ref-test", positive_module())

INVENTORY_NAMES = {
    "array.set": 16,
    "array.get_u": 6,
    "struct.get": 4,
    "array.new": 3,
    "array.get": 2,
    "struct.new": 2,
    "array.len": 1,
    "array.new_data": 1,
    "array.new_fixed": 1,
}


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def admit(cli, path, profile):
    rc, stdout, stderr = run(cli, "gc-admit", path, "--profile", profile, "--json")
    try:
        return rc, json.loads(stdout), stderr
    except json.JSONDecodeError:
        return rc, None, stderr


def json_stdout(cli, *argv):
    rc, stdout, stderr = run(cli, *argv)
    try:
        return rc, json.loads(stdout), stderr
    except json.JSONDecodeError:
        return rc, None, stderr


def validate(wasm_tools, path):
    proc = subprocess.run(
        [wasm_tools, "validate", str(path)], capture_output=True, text=True,
        check=False,
    )
    return proc.returncode, proc.stderr


def check(name_, condition, detail=""):
    global CASES
    CASES += 1
    if condition:
        return True
    FAILURES.append((name_, detail))
    print(f"  FAIL {name_}: {detail}")
    return False


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        print(f"gc-phase-c99: FAIL CLI not found: {cli}")
        return 1
    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools
    if not external:
        print("gc-phase-c99: not executed: wasm-tools unavailable")
        return 77
    if not os.environ.get("LIWENFUEL_WASM5"):
        print("gc-phase-c99: not executed: LIWENFUEL_WASM5 is not set")
        return 77
    if not PROBE.is_file():
        print(f"gc-phase-c99: FAIL real artifact not found: {PROBE}")
        return 1

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c99_"))
    valid = 0
    invalid = 0

    # 1. The real MoonBit wasm-gc artifact stays rejected before analysis;
    #    both admission profiles pin LF-E002 at the first GC type form.
    probe_sha = sha256(PROBE)
    check("probe sha256 pinned", probe_sha == PROBE_SHA256, probe_sha)
    check("probe size pinned", PROBE.stat().st_size == PROBE_SIZE, str(PROBE.stat().st_size))
    verdict, detail = validate(external, PROBE)
    check(
        "probe is valid WebAssembly",
        verdict == 0, f"exit={verdict} {detail.strip()[:120]}",
    )
    if verdict == 0:
        valid += 1

    for profile, profile_sha in (
        ("gc-restricted-0", PROFILE_V0_SHA256),
        ("gc-restricted-1", PROFILE_V1_SHA256),
    ):
        rc, doc, err = admit(cli, PROBE, profile)
        check(f"probe {profile} admit exit 3", rc == 3, f"exit={rc} {err.strip()[:120]}")
        check(f"probe {profile} admit JSON", doc is not None, err.strip()[:120])
        if doc is not None:
            check(
                f"probe {profile} rejected status",
                doc.get("status") == "rejected", str(doc.get("status")),
            )
            check(
                f"probe {profile} LF-E002",
                doc.get("code") == "LF-E002", str(doc.get("code")),
            )
            check(
                f"probe {profile} array feature",
                doc.get("feature") == "GC (array type)", str(doc.get("feature")),
            )
            check(
                f"probe {profile} offset", doc.get("offset") == PROBE_OFFSET,
                str(doc.get("offset")),
            )
            check(
                f"probe {profile} module sha256",
                doc.get("module_sha256") == PROBE_SHA256, str(doc.get("module_sha256")),
            )
            check(
                f"probe {profile} profile sha256",
                doc.get("profile_sha256") == profile_sha, str(doc.get("profile_sha256")),
            )

    target = work / "probe.metered.wasm"
    rc, _, err = run(
        cli, "gc-instrument", PROBE, "--profile", "gc-restricted-1", "-o", target)
    check("probe gc-instrument exit 2", rc == 2, f"exit={rc}")
    check(
        "probe instrument LF-E002 array type",
        "LF-E002" in err and "GC (array type)" in err and "at byte 0xb" in err,
        err.strip()[:120],
    )
    check("probe no metered output", not target.exists(), str(target))

    rc, _, err = run(cli, "gc-run", PROBE, PROBE, "--export", "run")
    check("probe gc-run exit 2", rc == 2, f"exit={rc}")
    check(
        "probe gc-run LF-E002 array type",
        "LF-E002" in err and "GC (array type)" in err and "at byte 0xb" in err,
        err.strip()[:120],
    )

    rc, graph, err = json_stdout(cli, "gc-type-graph", PROBE, "--json")
    check("probe gc-type-graph exit 0", rc == 0, f"exit={rc} {err.strip()[:120]}")
    check("probe gc-type-graph JSON", graph is not None, err.strip()[:120])
    if graph is not None:
        check(
            "probe type-graph parsed-unsupported",
            graph.get("status") == "parsed-unsupported", str(graph.get("status")),
        )
        check(
            "probe type-graph first GC offset",
            graph.get("first_gc_offset") == PROBE_OFFSET,
            str(graph.get("first_gc_offset")),
        )
        types = graph.get("types", [])
        check("probe type-graph 22 types", len(types) == 22, str(len(types)))
        kinds = {}
        for item in types:
            kinds[item.get("kind")] = kinds.get(item.get("kind"), 0) + 1
        check(
            "probe type-graph kinds",
            kinds == {"array": 4, "struct": 2, "func": 16}, str(kinds),
        )
        check(
            "probe type-graph no rec group",
            all(item.get("rec_group") is None for item in types),
            "rec_group not null",
        )

    rc, inventory, err = json_stdout(
        cli, "gc-inventory", PROBE, "--profile", "gc-restricted-0", "--json")
    check(
        "probe gc-inventory exit 0", rc == 0, f"exit={rc} {err.strip()[:120]}")
    check("probe gc-inventory JSON", inventory is not None, err.strip()[:120])
    if inventory is not None:
        check(
            "probe inventory observed-unsupported",
            inventory.get("status") == "observed-unsupported",
            str(inventory.get("status")),
        )
        check(
            "probe inventory 17 bodies",
            inventory.get("body_count") == 17, str(inventory.get("body_count")),
        )
        check(
            "probe inventory 36 instructions",
            inventory.get("instruction_count") == 36,
            str(inventory.get("instruction_count")),
        )
        names = {}
        for item in inventory.get("instructions", []):
            names[item.get("name")] = names.get(item.get("name"), 0) + 1
        check(
            "probe inventory subopcode counts",
            names == INVENTORY_NAMES, str(names),
        )

    # 2. Four synthetic negatives outside the supported set are valid modules
    #    rejected at pinned bytes with pinned features, and write no output.
    for fixture, payload, feature, position in SYNTHETIC:
        original = work / f"{fixture}.wasm"
        original.write_bytes(payload)
        verdict, detail = validate(external, original)
        check(
            f"{fixture} is valid WebAssembly",
            verdict == 0, f"exit={verdict} {detail.strip()[:120]}",
        )
        if verdict == 0:
            valid += 1

        rc, doc, err = admit(cli, original, "gc-restricted-1")
        check(f"{fixture} admit exit 3", rc == 3, f"exit={rc} {err.strip()[:120]}")
        check(f"{fixture} admit JSON", doc is not None, err.strip()[:120])
        if doc is not None:
            check(
                f"{fixture} rejected status",
                doc.get("status") == "rejected", str(doc.get("status")),
            )
            check(
                f"{fixture} LF-E002",
                doc.get("code") == "LF-E002", str(doc.get("code")),
            )
            check(
                f"{fixture} pinned feature",
                doc.get("feature") == feature, str(doc.get("feature")),
            )
            check(
                f"{fixture} pinned offset",
                position == f"at byte 0x{int(doc.get('offset')):x}",
                f"offset={doc.get('offset')}",
            )

        target = work / f"{fixture}.metered.wasm"
        rc, _, err = run(cli, "gc-instrument", original, "-o", target)
        check(f"{fixture} gc-instrument exit 2", rc == 2, f"exit={rc}")
        check(
            f"{fixture} instrument LF-E002 feature",
            "LF-E002" in err and feature in err, err.strip()[:120],
        )
        check(
            f"{fixture} instrument pinned offset",
            position in err, f"missing {position!r}: {err.strip()[:120]}",
        )
        check(f"{fixture} no metered output", not target.exists(), str(target))

    # 3. The supported subset stays usable: the ref.test null positive is
    #    admitted, instruments deterministically, validates and runs flat.
    fixture, payload = POSITIVE
    original = work / f"{fixture}.wasm"
    original.write_bytes(payload)
    verdict, detail = validate(external, original)
    check(
        f"{fixture} is valid WebAssembly",
        verdict == 0, f"exit={verdict} {detail.strip()[:120]}",
    )
    if verdict == 0:
        valid += 1

    rc, doc, err = admit(cli, original, "gc-restricted-1")
    check(f"{fixture} admitted", rc == 0, f"exit={rc} {err.strip()[:120]}")
    check(f"{fixture} admit JSON", doc is not None, err.strip()[:120])
    if doc is not None:
        check(
            f"{fixture} accepted-analysis status",
            doc.get("status") == "accepted-analysis", str(doc.get("status")),
        )
        check(
            f"{fixture} no admitted feature", doc.get("feature") is None,
            str(doc.get("feature")),
        )

    target = work / f"{fixture}.metered.wasm"
    rc, _, err = run(
        cli, "gc-instrument", original, "--profile", "gc-restricted-1", "-o", target)
    check(f"{fixture} instrumented", rc == 0, f"exit={rc} {err.strip()[:120]}")
    check(f"{fixture} metered output exists", target.exists(), str(target))
    if target.exists():
        verdict, detail = validate(external, target)
        check(
            f"{fixture} metered module validates",
            verdict == 0, f"exit={verdict} {detail.strip()[:120]}",
        )
        if verdict == 0:
            valid += 1
        second = work / f"{fixture}.metered2.wasm"
        rc2, _, _ = run(cli, "gc-instrument", original, "-o", second)
        check(
            f"{fixture} deterministic instrumentation",
            rc2 == 0 and second.exists() and sha256(target) == sha256(second),
            f"second exit={rc2}",
        )
        rc3, report, err3 = json_stdout(
            cli, "gc-run", original, target, "--export", "run",
            "--engine", "both", "--json")
        check(f"{fixture} gc-run passed", rc3 == 0, f"exit={rc3} {err3.strip()[:120]}")
        check(f"{fixture} gc-run JSON", report is not None, err3.strip()[:120])
        if report is not None:
            check(
                f"{fixture} flat shape",
                report.get("shape") == "flat" and report.get("shape_reason") == "straight-line",
                f"{report.get('shape')}/{report.get('shape_reason')}",
            )
            check(
                f"{fixture} run status passed",
                report.get("status") == "passed", str(report.get("status")),
            )
            check(
                f"{fixture} static cost 2",
                report.get("static_cost_total") == 2 and report.get("expected_charge") == 2
                and report.get("bound") == 2
                and report.get("bound_kind") == "static-cost-total",
                f"{report.get('static_cost_total')}/{report.get('expected_charge')}/"
                f"{report.get('bound')}/{report.get('bound_kind')}",
            )
            check(
                f"{fixture} site and body counts",
                report.get("site_count") == 1 and report.get("reachable_body_count") == 1,
                f"{report.get('site_count')}/{report.get('reachable_body_count')}",
            )
            engines = {item.get("engine"): item for item in report.get("engines", [])}
            v8 = engines.get("v8", {})
            check(
                f"{fixture} v8 assessment passed",
                v8.get("assessment") == "passed", str(v8.get("assessment")),
            )
            check(
                f"{fixture} v8 charged 2",
                v8.get("metered", {}).get("charged") == "2",
                str(v8.get("metered", {}).get("charged")),
            )
            wasm5 = engines.get("wasm5", {})
            check(
                f"{fixture} wasm5 assessment passed",
                wasm5.get("assessment") == "passed", str(wasm5.get("assessment")),
            )
    else:
        check(f"{fixture} metered module validates", False, "no output")
        check(f"{fixture} deterministic instrumentation", False, "no output")
        check(f"{fixture} gc-run passed", False, "no output")
        check(f"{fixture} gc-run JSON", False, "no output")

    # 4. The external differential: every module here is valid WebAssembly;
    #    validity is not admission, and the four synthetics plus the probe
    #    stay outside the profile's accepted set.
    total = valid + invalid
    check(
        "external differential complete",
        invalid == 0 and valid == 1 + len(SYNTHETIC) + 2,
        f"invalid={invalid} valid={valid}",
    )

    if FAILURES:
        print(f"gc-phase-c99: {len(FAILURES)} failure(s), "
              f"{CASES - len(FAILURES)}/{CASES} cases passed")
        return 1
    print("gc-phase-c99: real MoonBit wasm-gc artifact stays LF-E002 "
          "'GC (array type)' at byte 0xb under both profiles; four synthetic GC "
          "negatives are pinned; the supported ref.test subset instruments and "
          "runs flat with static cost 2")
    print(f"gc-phase-c99: external wasm-tools validate {total}/{total} modules "
          f"agreed ({valid} valid, {invalid} invalid)")
    print(f"gc-phase-c99: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
