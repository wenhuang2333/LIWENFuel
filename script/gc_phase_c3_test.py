#!/usr/bin/env python3
"""Phase C C3 instrument/erase/independent-check contract test.

`gc-instrument` inserts the static precharge fragment before each
`gc-restricted-1` cast and appends `gc-metering-layout-v1`; `gc-erase` removes
both; `gc-check-instrument` rebuilds the sites from the original module, binds
the report to `gc-cost-v1`, and requires the erased module to be byte-equal to
the original. The layout, cost identity and the one-cast fixture digests are
pinned. Tampered fragments, layouts, reports and mismatched originals must be
rejected with exit 3. Out-of-profile input stays fail-closed with exit 2.
External `wasm-tools validate` confirms every metered and erased artifact.

Usage: python3 script/gc_phase_c3_test.py [--cli PATH] [--wasm-tools PATH]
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

CASTS = (
    (0x14, "ref.test"),
    (0x15, "ref.test null"),
    (0x16, "ref.cast"),
    (0x17, "ref.cast null"),
)
HEAPS = ((0x70, "func"), (0x6F, "extern"))

PROFILE_V1_SHA = "14d52844bcf801e963ace37b92b0a2198f67003a0bd4b64a0900d6b2849150fc"
COST_V1_SHA = "82e36e0f7677dfb2d35ec036b98be575d2fb2bfd9a7ef9474a9779d3b5e90559"
LAYOUT_SHA = "28729867740375861127945a727fb5abe2126bd01d8fe9bf70ff155e731d572e"
ONE_ORIG_SHA = "5db1571dfd1233b7861e20ea01faf765a9e1eddcca51fc1d114b04774b4dae7f"
ONE_METERED_SHA = "ffabdfa6645266d2a1b678f42893ddddecca5733f6c71ec9e101fe436885e987"
ONE_REPORT_SHA = "e78861034b9766db1feea928c74753c2d7a89b12c6f599ac1fd8a869d149a4a9"
START_FUEL = 100000000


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


def module_with_export(body, export_name):
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    raw = export_name.encode()
    exports = section(7, vec([uleb(len(raw)) + raw + bytes([0x00]) + uleb(0)]))
    code = section(10, vec([uleb(len(body)) + body]))
    return b"\0asm\x01\0\0\0" + types + funcs + exports + code


def noncanonical_module(body):
    types = section(1, vec([bytes([0x60, 0x00, 0x00])]))
    funcs = section(3, vec([bytes([0x00])]))
    payload = vec([uleb(len(body)) + body])
    code = bytes([10, 0x80 | len(payload), 0x00]) + payload
    return b"\0asm\x01\0\0\0" + types + funcs + code


def cast_body(sub, heap):
    return bytes([0x00, 0xD0, heap, 0xFB, *uleb(sub), heap, 0x1A, 0x0B])


def run(cli, *argv, stdin=None):
    proc = subprocess.run(
        [str(cli), *map(str, argv)],
        input=stdin,
        capture_output=True,
        text=not isinstance(stdin, bytes),
        check=False,
    )
    return proc.returncode, proc.stdout, proc.stderr


def sha256_bytes(payload):
    return hashlib.sha256(payload).hexdigest()


def main():
    global CASES
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")

    external = shutil.which(args.wasm_tools)
    if os.sep in args.wasm_tools and Path(args.wasm_tools).is_file():
        external = args.wasm_tools

    work = Path(tempfile.mkdtemp(prefix="lf_gc_c3_"))
    validators = {}
    if jsonschema is not None:
        for name, path in (
            ("report", "docs/schema/gc-instrument.schema.json"),
            ("check", "docs/schema/gc-instrument-check.schema.json"),
        ):
            validators[name] = jsonschema.Draft202012Validator(
                json.loads((ROOT / path).read_text())
            )

    def case(label, condition):
        global CASES
        if not condition:
            raise AssertionError(label)
        CASES += 1

    def validate(kind, document, label):
        if kind not in validators:
            return
        errors = sorted(validators[kind].iter_errors(document), key=lambda e: list(e.path))
        if errors:
            detail = "; ".join(f"{list(e.path)}: {e.message}" for e in errors[:4])
            raise AssertionError(f"{label} violates its schema: {detail}")

    def json_command(*argv):
        rc, out, err = run(cli, *argv, "--json")
        try:
            return rc, json.loads(out), out, err
        except json.JSONDecodeError:
            raise AssertionError(
                f"{argv[0]} did not emit JSON: rc={rc} stdout={out[:200]!r} "
                f"stderr={err[:200]!r}"
            )

    def write_bytes(label, payload):
        path = work / f"{label}.wasm"
        path.write_bytes(payload)
        return path

    def write_text(label, text):
        path = work / label
        path.write_text(text)
        return path

    def wasm_tools_accepts(path, label):
        if external is None:
            return
        proc = subprocess.run(
            [str(external), "validate", str(path)],
            capture_output=True, text=True, check=False,
        )
        case(f"wasm-tools accepts {label}", proc.returncode == 0)

    # 1. A canonical one-cast module instruments to the pinned artifact.
    one = write_bytes("one", module_with_body(cast_body(0x14, 0x70)))
    one_metered = work / "one.metered.wasm"
    one_report_file = work / "one.instrument.json"
    rc, report, report_out, err = json_command(
        "gc-instrument", one, "-o", one_metered, "--report", one_report_file
    )
    validate("report", report, "one-cast report")
    case("gc-instrument of one cast exits zero", rc == 0)
    case("one-cast report status", report["status"] == "instrumented-static")
    case("one-cast report binds gc-restricted-1", report["profile_version"] == "gc-restricted-1")
    case("one-cast report binds gc-cost-v1",
         report["cost_model"] == "gc-cost-v1"
         and report["cost_model_sha256"] == COST_V1_SHA)
    case("one-cast report binds gc-metering-layout-v1",
         report["layout_id"] == "gc-metering-layout-v1"
         and report["layout_sha256"] == LAYOUT_SHA)
    case("one-cast original digest is pinned", report["original_sha256"] == ONE_ORIG_SHA)
    case("one-cast instrumented digest is pinned",
         report["instrumented_sha256"] == ONE_METERED_SHA
         and sha256_bytes(one_metered.read_bytes()) == ONE_METERED_SHA)
    case("one-cast erased digest equals the original",
         report["erased_sha256"] == ONE_ORIG_SHA)
    case("one-cast start fuel is 100000000", report["start_fuel"] == START_FUEL)
    case("one-cast counts",
         report["body_count"] == 1
         and report["instruction_count"] == 4
         and report["site_count"] == 1
         and report["charge_points"] == 1
         and report["static_cost_total"] == 2)
    case("one-cast report emits no receipt", report["receipt_ready"] is False)
    case("one-cast site binds ref.test at the original offset",
         report["sites"] == [{
             "body_index": 0, "offset": 25, "subopcode": 20,
             "name": "ref.test", "cost": 2,
         }])
    case("one-cast report digest is pinned", report["report_sha256"] == ONE_REPORT_SHA)
    case("report file equals the emitted JSON",
         one_report_file.read_text().rstrip() == report_out.rstrip())

    # 2. A second run reproduces the artifact and the report byte-for-byte.
    one_metered_b = work / "one.metered-b.wasm"
    one_report_b = work / "one.instrument-b.json"
    rc, _, err = run(cli, "gc-instrument", one, "-o", one_metered_b,
                     "--report", one_report_b, "--json")
    case("gc-instrument is deterministic", rc == 0
         and one_metered_b.read_bytes() == one_metered.read_bytes()
         and one_report_b.read_bytes() == one_report_file.read_bytes())

    # 3. Erasure restores the original byte for byte.
    one_erased = work / "one.erased.wasm"
    rc, out, err = run(cli, "gc-erase", one_metered, "-o", one_erased)
    case("gc-erase exits zero", rc == 0 and "erased_sha256=" + ONE_ORIG_SHA in out)
    case("gc-erase restores the original", one_erased.read_bytes() == one.read_bytes())
    wasm_tools_accepts(one_metered, "the one-cast metered module")
    wasm_tools_accepts(one_erased, "the one-cast erased module")

    # 4. The independent check verifies with and without the report.
    rc, check, _, _ = json_command(
        "gc-check-instrument", one, one_metered, "--report", one_report_file
    )
    validate("check", check, "one-cast check")
    case("one-cast check with report verifies", rc == 0 and check["status"] == "verified")
    case("one-cast check binds the report",
         check["report_bound"] is True
         and check["expected_sites"] == 1
         and check["checked_sites"] == 1)
    case("one-cast check confirms byte-exact erasure",
         check["erased_bytes_equal"] is True
         and check["erased_sha256"] == ONE_ORIG_SHA
         and check["mismatches"] == [])
    case("one-cast check binds the identities",
         check["profile_version"] == "gc-restricted-1"
         and check["cost_model_sha256"] == COST_V1_SHA
         and check["layout_sha256"] == LAYOUT_SHA)
    case("one-cast check digest is a sha256", len(check["check_sha256"]) == 32 * 2)
    rc, check_no_report, _, _ = json_command("gc-check-instrument", one, one_metered)
    validate("check", check_no_report, "one-cast check without report")
    case("one-cast check without report verifies", rc == 0 and check_no_report["status"] == "verified")
    case("check without report does not claim a binding",
         check_no_report["report_bound"] is False)
    rc, check_again, _, _ = json_command(
        "gc-check-instrument", one, one_metered, "--report", one_report_file
    )
    case("the check is deterministic", rc == 0
         and check_again["check_sha256"] == check["check_sha256"])
    check_out_file = work / "one.check.json"
    rc, _, check_file_out, _ = json_command(
        "gc-check-instrument", one, one_metered, "--report", one_report_file,
        "-o", check_out_file,
    )
    case("gc-check-instrument writes the requested report file",
         rc == 0 and check_out_file.read_text().rstrip() == check_file_out.rstrip())

    # 5. All eight positive cast modules round-trip.
    positives = []
    for sub, name in CASTS:
        for heap, heap_name in HEAPS:
            label = f"{name.replace(' ', '-')}-{heap_name}"
            path = write_bytes(label, module_with_body(cast_body(sub, heap)))
            positives.append((label, name, sub, heap_name, path))
            metered = work / f"{label}.metered.wasm"
            report_path = work / f"{label}.instrument.json"
            rc, doc, _, err = json_command(
                "gc-instrument", path, "-o", metered, "--report", report_path
            )
            validate("report", doc, "report-" + label)
            case(f"instrument {label} exits zero", rc == 0)
            case(f"instrument {label} records the cast",
                 doc["site_count"] == 1
                 and doc["static_cost_total"] == 2
                 and doc["sites"][0]["subopcode"] == sub
                 and doc["sites"][0]["name"] == name
                 and doc["sites"][0]["cost"] == 2)
            case(f"instrument {label} binds the module digests",
                 doc["original_sha256"] == sha256_bytes(path.read_bytes())
                 and doc["instrumented_sha256"] == sha256_bytes(metered.read_bytes())
                 and doc["erased_sha256"] == doc["original_sha256"])
            erased = work / f"{label}.erased.wasm"
            rc, _, _ = run(cli, "gc-erase", metered, "-o", erased)
            case(f"erase {label} restores the original",
                 rc == 0 and erased.read_bytes() == path.read_bytes())
            rc, chk, _, _ = json_command(
                "gc-check-instrument", path, metered, "--report", report_path
            )
            validate("check", chk, "check-" + label)
            case(f"check {label} verifies",
                 rc == 0 and chk["status"] == "verified"
                 and chk["erased_bytes_equal"] is True
                 and chk["report_bound"] is True
                 and chk["mismatches"] == [])
            wasm_tools_accepts(metered, f"the {label} metered module")
            wasm_tools_accepts(erased, f"the {label} erased module")

    # 6. A four-site module accumulates one fragment per rule.
    multi_body = bytes([
        0x00,
        0xD0, 0x70, 0xFB, 0x14, 0x70, 0x1A,
        0xD0, 0x6F, 0xFB, 0x16, 0x6F, 0x1A,
        0xD0, 0x70, 0xFB, 0x15, 0x70, 0x1A,
        0xD0, 0x6F, 0xFB, 0x17, 0x6F, 0x1A,
        0x0B,
    ])
    multi = write_bytes("multi", module_with_body(multi_body))
    multi_metered = work / "multi.metered.wasm"
    multi_report_file = work / "multi.instrument.json"
    rc, multi_report, _, _ = json_command(
        "gc-instrument", multi, "-o", multi_metered, "--report", multi_report_file
    )
    validate("report", multi_report, "multi report")
    case("four casts instrument four sites",
         rc == 0 and multi_report["site_count"] == 4
         and multi_report["charge_points"] == 4
         and multi_report["static_cost_total"] == 8)
    case("four casts keep their rule order",
         [s["name"] for s in multi_report["sites"]] == [
             "ref.test", "ref.cast", "ref.test null", "ref.cast null",
         ])
    multi_erased = work / "multi.erased.wasm"
    rc, _, _ = run(cli, "gc-erase", multi_metered, "-o", multi_erased)
    case("four casts erase byte-exactly",
         rc == 0 and multi_erased.read_bytes() == multi.read_bytes())
    rc, multi_check, _, _ = json_command(
        "gc-check-instrument", multi, multi_metered, "--report", multi_report_file
    )
    case("four casts independently verify",
         rc == 0 and multi_check["status"] == "verified"
         and multi_check["expected_sites"] == 4
         and multi_check["checked_sites"] == 4)

    # 7. Tampering with the charge fragment or the layout is a mismatch.
    tampered_amount = bytearray(one_metered.read_bytes())
    marker = b"\x42\x02"
    index = tampered_amount.find(marker)
    case("the charge fragment marker is present", index >= 0)
    tampered_amount[index + 1] = 0x03
    tampered_amount_path = write_bytes("one-amount-tampered", bytes(tampered_amount))
    rc, amount_check, _, _ = json_command(
        "gc-check-instrument", one, tampered_amount_path
    )
    validate("check", amount_check, "amount-tampered check")
    case("a tampered fragment amount is a mismatch",
         rc == 3 and amount_check["status"] == "mismatch"
         and amount_check["erased_bytes_equal"] is False
         and len(amount_check["mismatches"]) > 0)
    rc, _, err = run(cli, "gc-erase", tampered_amount_path, "-o", work / "tampered-erase.wasm")
    case("gc-erase rejects a tampered fragment amount", rc == 2)

    tampered_export = bytearray(one_metered.read_bytes())
    marker = b"__lf_fuel_get"
    index = tampered_export.find(marker)
    case("the layout export name is present", index >= 0)
    tampered_export[index + len(marker) - 1] = ord("h")
    tampered_export_path = write_bytes("one-export-tampered", bytes(tampered_export))
    rc, export_check, _, _ = json_command(
        "gc-check-instrument", one, tampered_export_path
    )
    validate("check", export_check, "export-tampered check")
    case("a tampered layout export is a mismatch",
         rc == 3 and export_check["status"] == "mismatch"
         and len(export_check["mismatches"]) > 0)

    # 8. A report that disagrees with the rebuilt sites is a mismatch.
    published_report = json.loads(one_report_file.read_text())
    forged = json.loads(json.dumps(published_report))
    forged["sites"][0]["cost"] = 3
    forged["static_cost_total"] = 3
    forged_report_file = write_text("one-forged-report.json", json.dumps(forged) + "\n")
    rc, forged_check, _, _ = json_command(
        "gc-check-instrument", one, one_metered, "--report", forged_report_file
    )
    validate("check", forged_check, "forged report check")
    case("a forged report cost is a mismatch",
         rc == 3 and forged_check["status"] == "mismatch"
         and len(forged_check["mismatches"]) > 0)
    forged_digest = json.loads(json.dumps(published_report))
    forged_digest["report_sha256"] = "0" * 64
    forged_digest_file = write_text("one-forged-digest.json", json.dumps(forged_digest) + "\n")
    rc, _, _, _ = json_command(
        "gc-check-instrument", one, one_metered, "--report", forged_digest_file
    )
    case("a forged report digest is a mismatch", rc == 3)
    rc, _, err = run(cli, "gc-check-instrument", one, one_metered,
                     "--report", write_text("one-unknown-schema.json",
                                            json.dumps({**published_report,
                                                        "schema_version": "gc-instrument-v0"}) + "\n"))
    case("an unknown report schema is rejected", rc == 2)

    # 9. A different original cannot bind the metered module.
    rc, wrong_check, _, _ = json_command("gc-check-instrument", multi, one_metered)
    case("a mismatched original is a mismatch",
         rc == 3 and wrong_check["status"] == "mismatch")

    # 10. A module without the layout cannot pass as metered.
    rc, plain_check, _, _ = json_command("gc-check-instrument", one, one)
    case("the original itself does not verify as metered",
         rc == 3 and plain_check["status"] == "mismatch"
         and plain_check["erased_bytes_equal"] is False)

    # 11. Out-of-profile input stays fail-closed.
    for body, name in (
        (bytes([0x00, 0xFB, 0x00, 0x00, 0x0B]), "struct.new"),
        (bytes([0x00, 0xFB, 0x06, 0x00, 0x0B]), "array.new"),
        (bytes([0x00, 0xFB, 0x0B, 0x00, 0x0B]), "array.get"),
        (bytes([0x00, 0xFB, 0x1D, 0x0B]), "i31.get_s"),
    ):
        path = write_bytes("out-" + name.replace(".", "-"), module_with_body(body))
        rc, _, err = run(cli, "gc-instrument", path, "-o", work / "out.wasm")
        case(f"gc-instrument rejects {name}", rc == 2 and "LF-E" in err)

    for heap in (0x6E, 0x6B, 0x69, 0x6D, 0x00):
        path = write_bytes(f"heap-{heap:02x}", module_with_body(cast_body(0x14, heap)))
        rc, _, err = run(cli, "gc-instrument", path, "-o", work / "out.wasm")
        case(f"gc-instrument rejects heap {heap:02x}",
             rc == 2 and "LF-E002" in err)

    rc, _, err = run(cli, "gc-instrument", write_bytes("plain", b"\0asm\x01\0\0\0"),
                     "-o", work / "out.wasm")
    case("gc-instrument rejects a zero-site module",
         rc == 2 and "no gc-restricted-1 cast sites" in err)

    rc, _, err = run(cli, "gc-instrument", write_bytes("malformed", b"not wasm"),
                     "-o", work / "out.wasm")
    case("gc-instrument rejects a malformed module", rc == 2 and "LF-E001" in err)

    body = cast_body(0x14, 0x70)
    rc, _, err = run(cli, "gc-instrument", write_bytes(
        "noncanonical", noncanonical_module(body)), "-o", work / "out.wasm")
    case("gc-instrument rejects a non-canonical encoding",
         rc == 2 and "not canonical" in err)

    rc, _, err = run(cli, "gc-instrument", write_bytes(
        "collision", module_with_export(body, "__lf_fuel_get")),
        "-o", work / "out.wasm")
    case("gc-instrument rejects a reserved export", rc == 2 and "LF-E003" in err)

    rc, _, err = run(cli, "gc-instrument", one, "-o", work / "out.wasm",
                     "--profile", "gc-restricted-0")
    case("gc-instrument rejects another profile", rc == 1 and "gc-restricted-1" in err)
    rc, _, err = run(cli, "gc-instrument", one, "-o", "-", "--report", "-")
    case("gc-instrument refuses two stdout sinks", rc == 1)
    rc, _, err = run(cli, "gc-instrument", one, "-o", "-", "--json")
    case("gc-instrument refuses mixed stdout modes", rc == 1)

    # 12. Schemas reject reports that borrow another identity.
    if jsonschema is not None:
        forged_schema = dict(published_report)
        forged_schema["schema_version"] = "gc-instrument-v0"
        errors = list(validators["report"].iter_errors(forged_schema))
        case("schema rejects a gc-instrument-v0 report", len(errors) > 0)
        forged_layout = dict(check)
        forged_layout["layout_id"] = "gc-metering-layout-v0"
        errors = list(validators["check"].iter_errors(forged_layout))
        case("schema rejects a check bound to another layout", len(errors) > 0)
        forged_verified = json.loads(json.dumps(check))
        forged_verified["erased_bytes_equal"] = False
        errors = list(validators["check"].iter_errors(forged_verified))
        case("schema rejects a verified check that is not byte-equal", len(errors) > 0)

    if external is None:
        print("gc-phase-c3: external differential not run (wasm-tools unavailable)")
    else:
        print(f"gc-phase-c3: external differential {2 * len(positives) + 2}/{2 * len(positives) + 2} modules accepted")
    print(f"gc-phase-c3: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
