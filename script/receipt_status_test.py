#!/usr/bin/env python3
"""Integration test for `receipt-status` (long-term plan §6.3).

The command separates a certificate's recorded declarations from the current
verifier's admission decision. Tests cover the structural and original-bound
paths, a stale rule digest, an unsupported cost model, a module without a
certificate, malformed and duplicate certificate sections, and output
determinism.

Usage: python3 script/receipt_status_test.py [--cli PATH]
"""
import argparse
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CERT_NAME = b"liwenfuel.cert"
CHECKS = 0


def case(label, condition, detail=""):
    global CHECKS
    if not condition:
        raise AssertionError(f"{label}: {detail}" if detail else label)
    CHECKS += 1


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


def custom_section(name, payload):
    raw = name.encode() if isinstance(name, str) else name
    body = uleb(len(raw)) + raw + payload
    return b"\x00" + uleb(len(body)) + body


def run(cli, *argv):
    return subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, check=False
    )


def parse(result):
    return json.loads(result.stdout.decode("utf-8"))


def instrument(cli, source, target):
    result = run(cli, "instrument", source, "-o", target)
    if result.returncode != 0:
        raise SystemExit(
            "instrument failed: " + result.stderr.decode("utf-8", "replace")
        )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        raise SystemExit(f"CLI not found: {cli}")

    with tempfile.TemporaryDirectory(prefix="liwenfuel-receipt-status-") as directory:
        work = Path(directory)
        metered = work / "add.metered.wasm"
        instrument(cli, ROOT / "examples/add.wasm", metered)
        metered_bytes = metered.read_bytes()
        original = ROOT / "examples/add.wasm"

        # Structural status: the current rule matches, but no original module
        # means erase equivalence was not checked.
        result = run(cli, "receipt-status", metered, "--json")
        case("structural status exits 3", result.returncode == 3, result.stderr.decode())
        report = parse(result)
        case("structural schema version", report["schema_version"] == "receipt-status-v1")
        case(
            "artifact digest binds the file",
            report["artifact_sha256"] == hashlib.sha256(metered_bytes).hexdigest(),
        )
        case("structural decision", report["current_admission"]["decision"] == "structural-only")
        case("structural check passed", report["current_admission"]["check_ok"] is True)
        case(
            "structural level is structural",
            report["current_admission"]["verification_level"] == "structural",
        )
        case(
            "structural did not claim an original",
            report["current_admission"]["original_checked"] is False,
        )
        case("structural has no violations", report["current_admission"]["violations"] == [])
        case("declared rule is current", report["declared_rule_is_current"] is True)
        case("declared cost model is supported", report["declared_cost_model_supported"] is True)
        case("no identity mismatches", report["mismatches"] == [])
        case("historical result is a record", report["historical"]["result"] == "recorded-not-reverified")
        case("historical reader is cert-v1", report["historical"]["checker"] == "cert-v1")
        case(
            "declared rule id is echoed",
            report["declared"]["rule_id"] == "29c4f2e4f979920a",
            report["declared"]["rule_id"],
        )
        case(
            "declared ruleset digest is echoed",
            report["declared"]["ruleset_sha256"] == report["current"]["ruleset_sha256"],
        )
        case(
            "structural reason names the missing original",
            len(report["current_admission"]["reasons"]) == 1
            and "--original" in report["current_admission"]["reasons"][0],
            str(report["current_admission"]["reasons"]),
        )

        # Original-bound admission.
        result = run(cli, "receipt-status", metered, "--original", original, "--json")
        case("original-bound exits 0", result.returncode == 0, result.stderr.decode())
        admitted = parse(result)
        case("original-bound decision is admitted", admitted["current_admission"]["decision"] == "admitted")
        case("original was checked", admitted["current_admission"]["original_checked"] is True)
        case(
            "original-bound level",
            admitted["current_admission"]["verification_level"] == "original-bound",
        )
        case("admitted has no violations", admitted["current_admission"]["violations"] == [])
        case("admitted has no reasons", admitted["current_admission"]["reasons"] == [])
        case(
            "admission only changes the original flag and decision",
            admitted["declared"] == report["declared"]
            and admitted["current"] == report["current"]
            and admitted["artifact_sha256"] == report["artifact_sha256"],
        )

        # A wrong original keeps the declared rule current but fails admission.
        wrong_original = work / "add-custom-original.wasm"
        wrong_original.write_bytes(
            original.read_bytes() + custom_section(b"unused", b"x")
        )
        result = run(cli, "receipt-status", metered, "--original", wrong_original, "--json")
        case("wrong original exits 3", result.returncode == 3, result.stderr.decode())
        rejected = parse(result)
        case("wrong original decision is rejected", rejected["current_admission"]["decision"] == "rejected")
        case("wrong original is not historical-only", rejected["declared_rule_is_current"] is True)
        case("wrong original is checked", rejected["current_admission"]["original_checked"] is True)
        case("wrong original check fails", rejected["current_admission"]["check_ok"] is False)
        case(
            "wrong original names the original digest",
            any("orig_sha256 mismatch" in v["message"] for v in rejected["current_admission"]["violations"]),
            str(rejected["current_admission"]["violations"]),
        )
        case(
            "wrong original reason counts violations",
            any("current verifier reported" in reason for reason in rejected["current_admission"]["reasons"]),
        )

        # -o writes the same bytes and the human summary states both sides.
        out_path = work / "status report.json"
        result = run(
            cli, "receipt-status", metered, "--original", original, "--json", "-o", out_path
        )
        case("-o exits 0", result.returncode == 0, result.stderr.decode())
        case("-o writes the report", out_path.is_file())
        case(
            "-o and stdout carry identical JSON",
            out_path.read_text(encoding="utf-8") == result.stdout.decode("utf-8"),
        )
        human = run(cli, "receipt-status", metered, "--original", original)
        text = human.stdout.decode("utf-8")
        case("human summary states admitted", "receipt-status: admitted" in text)
        case("human summary states the historical side", "historical: recorded-not-reverified" in text)
        case("human summary states the current side", "current: cost-v1" in text)
        case("human summary echoes the artifact digest", report["artifact_sha256"] in text)

        # Determinism: two runs produce identical reports.
        again = run(cli, "receipt-status", metered, "--original", original, "--json")
        case(
            "report is deterministic",
            again.stdout.decode("utf-8") == out_path.read_text(encoding="utf-8"),
        )

        # A stale rule digest still parses; historical and current diverge.
        declared_rule = report["declared"]["rule_sha256"].encode()
        needle = b'"' + declared_rule + b'"'
        case("rule digest occurs once in the module", metered_bytes.count(needle) == 1)
        stale = work / "stale.metered.wasm"
        stale.write_bytes(metered_bytes.replace(needle, b'"' + b"0" * 64 + b'"'))
        result = run(cli, "receipt-status", stale, "--json")
        case("stale rule exits 3", result.returncode == 3, result.stderr.decode())
        stale_report = parse(result)
        case("stale rule decision is historical-only", stale_report["current_admission"]["decision"] == "historical-only")
        case("stale rule is not current", stale_report["declared_rule_is_current"] is False)
        case("stale rule keeps the historical record", stale_report["historical"]["result"] == "recorded-not-reverified")
        case(
            "stale rule names the mismatched field",
            [entry["field"] for entry in stale_report["mismatches"]] == ["rule_sha256"],
            str(stale_report["mismatches"]),
        )
        case(
            "stale declared value is the zero digest",
            stale_report["mismatches"][0]["declared"] == "0" * 64,
        )
        case(
            "stale current value is the real digest",
            stale_report["mismatches"][0]["current"] == report["declared"]["rule_sha256"],
        )
        case("stale check fails", stale_report["current_admission"]["check_ok"] is False)
        case(
            "stale violation names rule_sha256",
            any("rule_sha256 mismatch" in v["message"] for v in stale_report["current_admission"]["violations"]),
            str(stale_report["current_admission"]["violations"]),
        )
        case(
            "stale reason repeats the mismatch",
            any("rule_sha256 differs" in reason for reason in stale_report["current_admission"]["reasons"]),
            str(stale_report["current_admission"]["reasons"]),
        )

        # An unsupported declared cost model: the verifier must not reinterpret it.
        model_needle = b'"cost-v1"'
        case("cost model id occurs once in the module", metered_bytes.count(model_needle) == 1)
        unsupported = work / "unsupported-model.metered.wasm"
        unsupported.write_bytes(metered_bytes.replace(model_needle, b'"cost-v9"'))
        result = run(cli, "receipt-status", unsupported, "--json")
        case("unsupported model exits 3", result.returncode == 3, result.stderr.decode())
        unsupported_report = parse(result)
        case("unsupported model decision is historical-only", unsupported_report["current_admission"]["decision"] == "historical-only")
        case("unsupported model is flagged", unsupported_report["declared_cost_model_supported"] is False)
        case(
            "unsupported model is mismatched",
            [entry["field"] for entry in unsupported_report["mismatches"]] == ["cost_model_id"],
            str(unsupported_report["mismatches"]),
        )
        case(
            "unsupported model reason names the verifier",
            any("not supported by this verifier" in reason for reason in unsupported_report["current_admission"]["reasons"]),
        )
        case(
            "unsupported model violation is explicit",
            any("unsupported by this verifier" in v["message"] for v in unsupported_report["current_admission"]["violations"]),
        )

        # No certificate on an uninstrumented module.
        result = run(cli, "receipt-status", original, "--json")
        case("no certificate exits 2", result.returncode == 2, result.stderr.decode())
        case(
            "no certificate names the section",
            "no liwenfuel.cert custom section" in result.stderr.decode(),
        )

        # A malformed certificate payload in its own module.
        malformed = work / "malformed-cert.wasm"
        malformed.write_bytes(
            (ROOT / "examples/add.wasm").read_bytes() + custom_section(CERT_NAME, b"{")
        )
        result = run(cli, "receipt-status", malformed, "--json")
        case("malformed certificate exits 2", result.returncode == 2, result.stderr.decode())
        case(
            "malformed certificate is reported",
            "certificate rejected" in result.stderr.decode(),
            result.stderr.decode(),
        )

        # Two certificate sections are ambiguous; refuse before parsing policy.
        duplicate = work / "duplicate-cert.wasm"
        duplicate.write_bytes(metered_bytes + custom_section(CERT_NAME, b"{}"))
        result = run(cli, "receipt-status", duplicate, "--json")
        case("duplicate certificate exits 2", result.returncode == 2, result.stderr.decode())
        case(
            "duplicate certificate counts sections",
            "2 liwenfuel.cert sections found" in result.stderr.decode(),
            result.stderr.decode(),
        )

        # Truncated module and usage errors.
        truncated = work / "truncated.wasm"
        truncated.write_bytes(metered_bytes[:7])
        result = run(cli, "receipt-status", truncated)
        case("truncated module exits 2", result.returncode == 2, result.stderr.decode())
        case("truncated module is named", "cannot decode module" in result.stderr.decode())

        result = run(cli, "receipt-status")
        case("missing positional exits 1", result.returncode == 1)
        case("usage names receipt-status", "receipt-status" in result.stderr.decode())
        result = run(cli, "receipt-status", metered, original)
        case("extra positional exits 1", result.returncode == 1)

        result = run(cli, "receipt-status", metered, "--original", work / "absent.wasm")
        case("missing original exits 2", result.returncode == 2, result.stderr.decode())

        # Required-field self-check and optional schema validation.
        for field in (
            "schema_version", "spec", "artifact_sha256", "declared", "current",
            "declared_cost_model_supported", "declared_rule_is_current", "mismatches",
            "historical", "current_admission",
        ):
            case(f"report declares {field}", field in admitted)
        case("declared lists the certificate format", admitted["declared"]["schema_version"] == "cert-v1")
        case("declared carries the tool version", admitted["declared"]["tool"].startswith("liwenfuel@"))
        case("declared carries recorded stats", admitted["declared"]["charge_points"] >= 1)

        schema_path = ROOT / "contracts/schemas/receipt-status.schema.json"
        case("schema file exists", schema_path.is_file())
        try:
            from jsonschema import Draft202012Validator
        except ImportError:
            Draft202012Validator = None
        if Draft202012Validator is not None:
            schema = json.loads(schema_path.read_text(encoding="utf-8"))
            Draft202012Validator.check_schema(schema)
            for label, document in (
                ("structural", report),
                ("admitted", admitted),
                ("rejected", rejected),
                ("stale", stale_report),
                ("unsupported", unsupported_report),
            ):
                errors = list(Draft202012Validator(schema).iter_errors(document))
                case(f"{label} report matches the schema", not errors, str(errors[:1]))

    print(f"receipt-status: {CHECKS}/{CHECKS} checks passed")


if __name__ == "__main__":
    main()
