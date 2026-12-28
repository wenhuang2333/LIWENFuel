#!/usr/bin/env python3
"""独立复核 identity-manifest-v1。

从命令输出的 JSON 重建规范文本并重算摘要，核对确定性、-o 一致性和
跨命令身份（cost model、GC Profile、GC 成本模型）。
"""
import argparse
import hashlib
import json
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def run(cli, argv):
    proc = subprocess.run([cli, *argv], cwd=ROOT, capture_output=True, text=True)
    return proc.returncode, proc.stdout, proc.stderr


def bool_text(value):
    return "true" if value else "false"


def canonical(doc):
    lines = [
        doc["schema_version"],
        "tool=" + doc["tool"],
        "spec=" + doc["spec"],
    ]
    for item in doc["identities"]:
        lines.append("|".join(["identity", item["kind"], item["id"], item["status"], item["sha256"]]))
    for item in doc["formats"]:
        lines.append("|".join(["format", item["id"], item["purpose"]]))
    for item in doc["verification_levels"]:
        lines.append("|".join(["level", item["id"], item["scope"]]))
    for item in doc["evidence_capabilities"]:
        lines.append("|".join(["evidence", item["id"], item["format"]]))
    for item in doc["adapters"]:
        lines.append("|".join([
            "adapter", item["id"],
            bool_text(item["same_instance_execution"]),
            bool_text(item["pre_execution_budget"]),
            bool_text(item["post_execution_ledger"]),
            bool_text(item["trap_classification"]),
            bool_text(item["memory_limit"]),
            bool_text(item["wall_clock_limit"]),
        ]))
    for phase in doc["observation_phases"]:
        lines.append("phase|" + phase)
    for label in doc["incomparability"]:
        lines.append("incomparable|" + label)
    return "\n".join(lines) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default="_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe",
    )
    args = parser.parse_args()
    cli = str(ROOT / args.cli) if not pathlib.Path(args.cli).is_absolute() else args.cli
    failures = []
    checks = 0

    def check(name, ok, detail=""):
        nonlocal checks
        checks += 1
        if ok:
            print(f"  {name}: ok")
        else:
            failures.append((name, detail))
            print(f"  {name}: FAIL {detail}")

    rc, out, err = run(cli, ["identity-manifest", "--json"])
    check("exit 0", rc == 0, f"exit={rc} stderr={err.strip()[:120]}")
    try:
        doc = json.loads(out)
    except Exception as exc:
        print(f"identity: FAIL stdout is not JSON: {exc}")
        return 1
    check("schema version", doc.get("schema_version") == "identity-manifest-v1")
    checksum = hashlib.sha256(canonical(doc).encode("utf-8")).hexdigest()
    check("digest recomputed from canonical text", checksum == doc.get("manifest_sha256"),
          f"{checksum} != {doc.get('manifest_sha256')}")

    rc2, out2, _ = run(cli, ["identity-manifest", "--json"])
    check("deterministic output", rc2 == 0 and out2 == out)

    with tempfile.TemporaryDirectory() as tmp:
        target = pathlib.Path(tmp) / "identity.json"
        rc3, out3, err3 = run(cli, ["identity-manifest", "--json", "-o", str(target)])
        check("-o writes the same JSON", rc3 == 0 and target.exists() and target.read_text().strip() == out.strip(),
              f"exit={rc3} stderr={err3.strip()[:120]}")

    rc4, _, _ = run(cli, ["identity-manifest", "extra"])
    check("positional rejected", rc4 == 1, f"exit={rc4}")

    kinds = [item["kind"] for item in doc["identities"]]
    check("fifteen distinct kinds", len(kinds) == 15 and len(set(kinds)) == 15, str(kinds))
    by_kind = {item["kind"]: item for item in doc["identities"]}
    check("cost model frozen", by_kind["cost_model"]["status"] == "frozen")
    check("gc profile status", by_kind["gc_profile"]["status"] == "defined-unsupported")
    check("gc cost evaluating", by_kind["gc_cost_model"]["status"] == "evaluating")
    check("every identity digest is 64 hex", all(
        len(item["sha256"]) == 64 and all(c in "0123456789abcdef" for c in item["sha256"])
        for item in doc["identities"]
    ))

    rc5, cap_out, _ = run(cli, ["capabilities"])
    rc6, gp_out, _ = run(cli, ["gc-profile", "--json"])
    rc7, gc_out, _ = run(cli, ["gc-cost", "--json"])
    if rc5 == 0 and rc6 == 0 and rc7 == 0:
        cap = json.loads(cap_out)
        gp = json.loads(gp_out)
        gc = json.loads(gc_out)
        check("cost identity matches capabilities", by_kind["cost_model"]["sha256"] == cap["rule_sha256"])
        check("gc profile identity matches gc-profile", by_kind["gc_profile"]["sha256"] == gp["profile_sha256"])
        check("gc cost identity matches gc-cost", by_kind["gc_cost_model"]["sha256"] == gc["model_sha256"])

    golden = ROOT / "tests/vectors/identity/identity-manifest-v1.json"
    rc8, compat_out, err8 = run(cli, ["check-identity", str(golden), "--json"])
    check("golden vector compatible", rc8 == 0, f"exit={rc8} stderr={err8.strip()[:120]}")
    try:
        compat = json.loads(compat_out)
    except Exception as exc:
        failures.append(("compat-json", str(exc)))
        compat = None
    if compat is not None:
        check("golden reports no incompatible entries",
              compat.get("status") == "compatible" and compat.get("incompatible_entries") == 0)
        check("golden reports no incompatible formats or adapters",
              compat.get("incompatible_formats") == 0
              and compat.get("incompatible_adapters") == 0)

    reference = json.loads(golden.read_text())

    def write_tampered(target, mutate):
        doc = json.loads(json.dumps(reference))
        mutate(doc)
        doc["manifest_sha256"] = hashlib.sha256(canonical(doc).encode("utf-8")).hexdigest()
        target.write_text(json.dumps(doc, indent=2) + "\n", encoding="utf-8")
        return target

    with tempfile.TemporaryDirectory() as tmp:
        tmpdir = pathlib.Path(tmp)
        digest_drift = write_tampered(tmpdir / "digest.json",
            lambda d: d["identities"][0].update(sha256="0" * 64))
        rc9, out9, _ = run(cli, ["check-identity", str(digest_drift), "--json"])
        check("digest drift rejected", rc9 == 3, f"exit={rc9}")
        if rc9 == 3:
            drift = json.loads(out9)
            row = drift["entries"][0]
            check("digest drift classified", "digest-changed" in row["changes"], str(row["changes"]))

        status_drift = write_tampered(tmpdir / "status.json",
            lambda d: d["identities"][0].update(status="evaluating"))
        rc10, out10, _ = run(cli, ["check-identity", str(status_drift), "--json"])
        check("status drift rejected", rc10 == 3, f"exit={rc10}")
        if rc10 == 3:
            check("status drift classified",
                  "status-changed" in json.loads(out10)["entries"][0]["changes"])

        older = write_tampered(tmpdir / "older.json",
            lambda d: d["identities"].pop())
        rc11, out11, _ = run(cli, ["check-identity", str(older), "--json"])
        check("new identity allowed by older vector",
              rc11 == 0 and json.loads(out11)["added_entries"] == 1, f"exit={rc11}")

        legacy_format = write_tampered(tmpdir / "legacy-format.json",
            lambda d: d["formats"].append({"id": "legacy-format-v0", "purpose": "retired"}))
        rc14, out14, _ = run(cli, ["check-identity", str(legacy_format), "--json"])
        check("retired format rejected", rc14 == 3, f"exit={rc14}")
        if rc14 == 3:
            report14 = json.loads(out14)
            row14 = [f for f in report14["formats"] if f["id"] == "legacy-format-v0"]
            check("retired format classified",
                  report14["incompatible_formats"] == 1
                  and row14 and "removed" in row14[0]["changes"],
                  str(row14))

        older_formats = write_tampered(tmpdir / "older-formats.json",
            lambda d: d["formats"].pop())
        rc15, out15, _ = run(cli, ["check-identity", str(older_formats), "--json"])
        check("new format allowed by older vector",
              rc15 == 0 and json.loads(out15)["incompatible_formats"] == 0,
              f"exit={rc15}")

        purpose = write_tampered(tmpdir / "format-purpose.json",
            lambda d: d["formats"][0].update(purpose="renamed description"))
        rc16, _, _ = run(cli, ["check-identity", str(purpose), "--json"])
        check("format purpose ignored", rc16 == 0, f"exit={rc16}")

        adapter_loss = write_tampered(tmpdir / "adapter-loss.json",
            lambda d: d["adapters"][0].update(memory_limit=True))
        rc17, out17, _ = run(cli, ["check-identity", str(adapter_loss), "--json"])
        check("adapter capability drift rejected", rc17 == 3, f"exit={rc17}")
        if rc17 == 3:
            report17 = json.loads(out17)
            row17 = [a for a in report17["adapters"] if a["id"] == "v8-same-instance"]
            check("adapter capability classified",
                  report17["incompatible_adapters"] == 1
                  and row17 and "capability-changed" in row17[0]["changes"]
                  and "memory_limit=true->false" in row17[0]["changed_capabilities"],
                  str(row17))

        older_adapters = write_tampered(tmpdir / "older-adapters.json",
            lambda d: d["adapters"].pop())
        rc18, out18, _ = run(cli, ["check-identity", str(older_adapters), "--json"])
        check("new adapter allowed by older vector",
              rc18 == 0 and json.loads(out18)["incompatible_adapters"] == 0,
              f"exit={rc18}")

        duplicate_format = write_tampered(tmpdir / "duplicate-format.json",
            lambda d: d["formats"].append(dict(d["formats"][0])))
        rc19, _, _ = run(cli, ["check-identity", str(duplicate_format), "--json"])
        check("duplicate format id rejected", rc19 == 2, f"exit={rc19}")

        duplicate_adapter = write_tampered(tmpdir / "duplicate-adapter.json",
            lambda d: d["adapters"].append(dict(d["adapters"][0])))
        rc20, _, _ = run(cli, ["check-identity", str(duplicate_adapter), "--json"])
        check("duplicate adapter id rejected", rc20 == 2, f"exit={rc20}")

        stale = json.loads(golden.read_text())
        stale["manifest_sha256"] = "0" * 64
        stale_path = tmpdir / "stale.json"
        stale_path.write_text(json.dumps(stale, indent=2) + "\n", encoding="utf-8")
        rc12, _, _ = run(cli, ["check-identity", str(stale_path), "--json"])
        check("unrecomputable vector rejected", rc12 == 2, f"exit={rc12}")

        broken = tmpdir / "broken.json"
        broken.write_text("{not json\n", encoding="utf-8")
        rc13, _, _ = run(cli, ["check-identity", str(broken), "--json"])
        check("malformed vector rejected", rc13 == 2, f"exit={rc13}")

    if failures:
        print(f"identity: FAIL {len(failures)}/{checks}")
        return 1
    print(f"identity: {checks}/{checks} checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
