#!/usr/bin/env python3
"""Evidence manifest generator / verifier (P0-3, plan 4.1).

Records the source SHA, toolchain, dependency lock, commands, executed/skipped
counts and a SHA-256 of every evidence file, so any published number can be
traced back to the tree and environment that produced it.

File mtimes are recorded only as auxiliary information and are never compared
during verification.

Generate after a gate run:
    python3 script/evidence_manifest.py --command "sh script/check.sh" --gate-exit 0

Verify a manifest against the files on disk:
    python3 script/evidence_manifest.py --verify _build/evidence/evidence-manifest.json
"""
import argparse
from collections import Counter
import hashlib
import json
import os
import platform
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

import release_assets

def sha256_bytes(data):
    return hashlib.sha256(data).hexdigest()

def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()

def run(cmd, cwd):
    try:
        p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, timeout=60)
        return p.returncode, p.stdout.decode("utf-8", "replace").rstrip()
    except Exception as e:
        return 127, str(e)

def redact_paths(text, root):
    """Replace absolute paths with repo-relative ones or an `<external>` marker."""
    pattern = re.compile(r"(?<![\w.])[~/](?:[^\s()]+)")

    def replace(match):
        token = match.group(0)
        expanded = Path(token).expanduser()
        try:
            return expanded.resolve().relative_to(root.resolve()).as_posix()
        except ValueError:
            return "<external>/" + expanded.name

    return pattern.sub(replace, text)


def toolchain(root):
    _, out = run(["moon", "version", "--all"], root)
    lines = [redact_paths(l, root) for l in out.splitlines() if l.strip()]
    parsed = {}
    for line in lines:
        m = re.match(r"^(moon|moonc|moonrun)\s+(\S+)", line)
        if m:
            parsed[m.group(1)] = m.group(2)
    return {
        "raw": lines,
        "moon": parsed.get("moon", ""),
        "moonc": parsed.get("moonc", ""),
        "moonrun": parsed.get("moonrun", ""),
        "platform": platform.platform(),
        "machine": platform.machine(),
    }

def dependencies(root):
    mod_path = root / "moon.mod"
    text = mod_path.read_text(encoding="utf-8")
    declared = sorted(re.findall(r'"([^"]+@[^"]+)"', text))
    resolved = []
    for p in sorted((root / ".mooncakes").rglob("moon.mod")):
        t = p.read_text(encoding="utf-8", errors="replace")
        name_m = re.search(r'name\s*=\s*"([^"]+)"', t)
        ver_m = re.search(r'version\s*=\s*"([^"]+)"', t)
        if name_m and ver_m:
            resolved.append(f"{name_m.group(1)}@{ver_m.group(1)}")
    resolved = sorted(set(resolved))
    lock_material = "\n".join(resolved) if resolved else "\n".join(declared)
    return {
        "declared": declared,
        "resolved": resolved,
        "moon_mod_sha256": sha256_file(mod_path),
        "lock_digest_sha256": sha256_bytes(lock_material.encode()),
        "lock_digest_basis": "sorted resolved moon.mod name@version lines",
    }

def git_state(root):
    _, sha = run(["git", "rev-parse", "HEAD"], root)
    _, branch = run(["git", "rev-parse", "--abbrev-ref", "HEAD"], root)
    trc, tag = run(["git", "describe", "--tags", "--exact-match"], root)
    _, status = run(["git", "status", "--porcelain"], root)
    # _build/evidence/ 是门禁自己的输出目录：其中文件在生成清单时必然与
    # HEAD 不同。它们由 evidence[*].sha256 记录，不应把源码身份标成 dirty。
    def is_evidence_output(line):
        stripped = line.strip()
        path = stripped[2:].strip().strip('"') if len(stripped) > 2 else ""
        return path.startswith("_build/evidence/")
    dirty_paths = [l for l in status.splitlines()
                   if l.strip() and not is_evidence_output(l)]
    return {
        "git_sha": sha,
        "branch": branch,
        "tag": tag if trc == 0 else "",
        "dirty": bool(dirty_paths),
        "dirty_paths": dirty_paths,
    }

def parse_summary(path):
    if not path.exists():
        return {"present": False}
    text = path.read_text(encoding="utf-8", errors="replace")
    out = {"present": True}
    m = re.search(r"rule_id=([0-9a-f]{16})", text)
    if m:
        out["rule_id"] = m.group(1)
    goldens = re.findall(r"^(wasm(?:-gc)?|js|native)\s+([0-9a-f]{64})$", text, re.M)
    if goldens:
        values = [v for _, v in goldens]
        out["goldens"] = {
            "count": len(goldens),
            "unique": len(set(values)),
            "value": values[0] if len(set(values)) == 1 else None,
        }
    for key, label in (("total", "total"), ("not_executed", "not executed"),
                       ("executed_passed", "executed and passed")):
        m = re.search(rf"- {label}: (\d+)", text)
        if m:
            out.setdefault("integration", {})[key] = int(m.group(1))
    m = re.search(r"spec: (.+)", text)
    if m:
        out["spec_suite"] = m.group(1).strip()
    m = re.search(r"schema: (.+)", text)
    if m:
        out["schema_contract"] = m.group(1).strip()
    for key, label in (("toolchain_lock", "toolchain-test"), ("consumer_audit", "audit"),
                       ("feature_profile", "feature-profile"), ("wasm5_engine", "wasm5-engine"),
                       ("cli_identity", "cli-identity"), ("lia", "lia"),
                       ("moonbit_example", "moonbit-example"), ("corpus", "corpus"),
                       ("release_assets", "release-assets"), ("external_validator", "external-validator")):
        m = re.search(rf"^{label}: (.+)", text, re.M)
        if m:
            out[key] = m.group(1).strip()
    # 未执行项：只保留原文，不做改写。
    sec = re.search(r"## 未执行项\n\n([^#]*)", text)
    if sec:
        out["not_executed_notes"] = [
            l[2:].strip() for l in sec.group(1).splitlines() if l.startswith("- ")
        ]
    return out

def load_report(root, relative, errors):
    path = root / relative
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        errors.append(f"{relative}: {error}")
        return None


def validate_lia(root, errors):
    relative = "examples/lia/public-vectors.json"
    report = load_report(root, relative, errors)
    if report is None:
        return None
    vectors = report.get("vectors")
    if not isinstance(vectors, list):
        errors.append(f"{relative}: invalid vectors")
        return None
    cases = [case for vector in vectors for case in vector.get("cases", [])]
    manifests = [case.get("manifest") for case in cases]
    actual = {
        "vector_families": len(vectors),
        "cases": len(cases),
        "adapter_manifests": len(manifests),
        "schema_validated_manifests": len(manifests),
    }
    if report.get("schema_version") != "lia-vector-report-v1":
        errors.append(f"{relative}: unsupported schema")
    if report.get("denominator") != actual:
        errors.append(f"{relative}: denominator does not match vectors and manifests")
    try:
        import jsonschema
        validator = jsonschema.Draft202012Validator(
            json.loads((root / report["manifest_schema"]).read_text(encoding="utf-8")))
        for index, manifest in enumerate(manifests):
            schema_errors = sorted(validator.iter_errors(manifest), key=lambda error: list(error.path))
            if schema_errors:
                errors.append(f"{relative}: manifest {index} fails schema: {schema_errors[0].message}")
    except (ImportError, KeyError, OSError, UnicodeError, json.JSONDecodeError) as error:
        errors.append(f"{relative}: cannot validate manifests: {error}")
    resolved_root = root.resolve()
    for vector in vectors:
        artifact = (root / vector.get("artifact", "")).resolve()
        if (not vector.get("artifact") or not artifact.is_relative_to(resolved_root)
                or not artifact.is_file() or sha256_file(artifact) != vector.get("sha256")
                or artifact.stat().st_size != vector.get("bytes")):
            errors.append(f"{vector.get('artifact')}: artifact digest or size does not match the public vector")
    expected_statuses = {
        "complete": {0}, "fuel-exhausted": {20}, "runtime-trap": {21, 22}
    }
    for case in cases:
        manifest = case.get("manifest", {})
        status = manifest.get("status")
        exit_code = manifest.get("exit_code")
        if exit_code not in expected_statuses.get(status, set()):
            errors.append(f"{relative}: incomplete or inconsistent adapter manifest")
        if case.get("expected_adapter_exit") != case.get("adapter_exit"):
            errors.append(f"{relative}: adapter exit does not match the expected observation")
        if manifest.get("module", {}).get("sha256") != case.get("module", {}).get("sha256"):
            errors.append(f"{relative}: case and manifest module identities differ")
        conclusions = case.get("conclusions", {})
        if conclusions.get("fuel_values") != "not-comparable":
            errors.append(f"{relative}: incomparable cost models were marked comparable")
    return {"path": relative, "denominator": actual}


def validate_corpus(root, errors):
    relative = "_build/evidence/corpus.json"
    report = load_report(root, relative, errors)
    if report is None:
        return None
    if report.get("schema_version") != "mwcb-report-v1" or report.get("gate", {}).get("ok") is not True:
        errors.append(f"{relative}: report schema or gate status is invalid")
    cases = report.get("cases", [])
    summary = report.get("summary", {})
    counts = Counter(case.get("disposition") for case in cases)
    actual = {
        "case_count": len(cases),
        "total": len(cases),
        "ok": counts["ok"],
        "declared_unsupported": counts["declared-unsupported"],
        "regression": counts["regression"],
    }
    for key, value in actual.items():
        if summary.get(key) != value:
            errors.append(f"{relative}: summary {key} does not match cases")
    statuses = ("pass", "fail", "not_executed", "not_applicable", "unsupported", "not_comparable")
    dimensions = {}
    for name in ("binary_validation", "control_flow", "trap_semantics", "resource_metering",
                 "performance", "differential_testing"):
        observed = Counter(case["dimensions"][name]["status"] for case in cases)
        row = {status: observed[status] for status in statuses}
        row.update({
            "total": len(cases),
            "executed": observed["pass"] + observed["fail"],
            "excluded": len(cases) - observed["pass"] - observed["fail"] - observed["not_executed"],
            "denominator": observed["pass"] + observed["fail"],
        })
        dimensions[name] = row
        for key, value in row.items():
            if summary.get("dimensions", {}).get(name, {}).get(key) != value:
                errors.append(f"{relative}: {name} {key} does not match cases")
    for case in cases:
        if case.get("new"):
            for key in ("source_path", "version", "license", "source_sha256", "original_sha256",
                        "feature_profile"):
                if not case.get(key):
                    errors.append(f"{relative}: {case.get('id')} lacks {key}")
            for key in ("source_sha256", "original_sha256"):
                if not re.fullmatch(r"[0-9a-f]{64}", case.get(key, "")):
                    errors.append(f"{relative}: {case.get('id')} has invalid {key}")
    return {
        "path": relative,
        "case_count": len(cases),
        "ok": actual["ok"],
        "declared_unsupported": actual["declared_unsupported"],
        "regression": actual["regression"],
        "dimensions": dimensions,
        "comparability": report.get("comparability"),
    }


def validate_release_assets(root, summary, errors, source_commit=None):
    if not str(summary.get("release_assets", "")).startswith("ok"):
        return None, []
    relative = "_build/evidence/release-assets.json"
    document = load_report(root, relative, errors)
    if document is None:
        return None, []
    errors.extend(f"{relative}: {error}" for error in
                  release_assets.verify(root, document, root / relative,
                                        expected_source=source_commit, check_worktree=True))
    assets = [asset for asset in document.get("assets", [])
              if not asset.get("path", "").startswith("_build/evidence/")]
    return {
        "path": relative,
        "asset_count": len(document.get("assets", [])),
        "external_asset_count": len(assets),
        "source": document.get("source"),
    }, assets


def structured_reports(root, summary, source_commit=None):
    errors = []
    reports = {"lia": None, "corpus": None, "release_assets": None}
    if str(summary.get("lia", "")).startswith("ok"):
        reports["lia"] = validate_lia(root, errors)
    if str(summary.get("corpus", "")).startswith("ok"):
        reports["corpus"] = validate_corpus(root, errors)
    reports["release_assets"], assets = validate_release_assets(root, summary, errors, source_commit)
    return reports, assets, errors


EXCLUDED_EVIDENCE = {"evidence-manifest.json", "release-identity.json"}


def evidence_files(root):
    ev = root / "_build/evidence"
    rows = []
    for p in sorted(ev.rglob("*")):
        if not p.is_file() or p.relative_to(ev).as_posix() in EXCLUDED_EVIDENCE:
            continue
        st = p.stat()
        rows.append({
            "path": p.relative_to(root).as_posix(),
            "bytes": st.st_size,
            "sha256": sha256_file(p),
            "mtime": datetime.fromtimestamp(st.st_mtime, timezone.utc).isoformat(),
        })
    return rows


def artifact_rows(root, assets):
    rows = []
    for asset in sorted(assets, key=lambda item: item["path"]):
        path = root / asset["path"]
        if path.is_symlink() or not path.is_file():
            continue
        rows.append({
            "path": asset["path"],
            "role": asset["role"],
            "bytes": path.stat().st_size,
            "sha256": sha256_file(path),
        })
    return rows


def build(root, command, gate_exit):
    summary = parse_summary(root / "_build/evidence/check-summary.md")
    source = git_state(root)
    reports, assets, report_errors = structured_reports(root, summary, source["git_sha"])
    manifest = {
        "manifest_version": "evidence-v1",
        "generated_at": datetime.now(timezone.utc).astimezone().isoformat(),
        "source": source,
        "toolchain": toolchain(root),
        "dependencies": dependencies(root),
        "gate": {
            "command": command,
            "exit_code": gate_exit,
            "evidence": "_build/evidence/check-summary.md",
        },
        "summary": summary,
        "report_validation": {"reports": reports, "errors": report_errors},
        "evidence": evidence_files(root),
        "release_artifacts": artifact_rows(root, assets),
        "auxiliary": {
            "note": "mtime is recorded for humans; verification compares sha256 and bytes only",
        },
    }
    return manifest

def verify(root, manifest_path):
    m = json.loads(manifest_path.read_text(encoding="utf-8"))
    errors = []
    if m.get("manifest_version") != "evidence-v1":
        errors.append(f"manifest_version is {m.get('manifest_version')!r}, expected 'evidence-v1'")
    evidence = m.get("evidence")
    artifacts = m.get("release_artifacts")
    if not isinstance(evidence, list) or not isinstance(artifacts, list):
        return ["evidence and release_artifacts must be lists"]
    for row in evidence + artifacts:
        if not isinstance(row, dict) or not isinstance(row.get("path"), str):
            errors.append("invalid evidence record")
            continue
        p = root / row["path"]
        if not p.exists():
            errors.append(f"{row['path']}: missing")
            continue
        if sha256_file(p) != row["sha256"]:
            errors.append(f"{row['path']}: sha256 mismatch")
        elif p.stat().st_size != row["bytes"]:
            errors.append(f"{row['path']}: size mismatch")
    listed_evidence = {row["path"] for row in evidence if isinstance(row.get("path"), str)}
    listed_artifacts = {row["path"] for row in artifacts if isinstance(row.get("path"), str)}
    on_disk = {p.relative_to(root).as_posix() for p in (root / "_build/evidence").rglob("*")
               if p.is_file() and p.relative_to(root / "_build/evidence").as_posix() not in EXCLUDED_EVIDENCE}
    for missing in sorted(on_disk - listed_evidence):
        errors.append(f"{missing}: present on disk but absent from the manifest")
    for unexpected in sorted(listed_evidence - on_disk):
        errors.append(f"{unexpected}: evidence path is outside the current evidence inventory")
    if listed_evidence & listed_artifacts:
        errors.append("evidence and release artifact inventories overlap")
    if any(not path.startswith("_build/evidence/") for path in listed_evidence):
        errors.append("evidence inventory contains a non-evidence path")
    if any(path.startswith("_build/evidence/") for path in listed_artifacts):
        errors.append("release artifact inventory contains an evidence-directory path")
    summary = parse_summary(root / "_build/evidence/check-summary.md")
    reports, assets, report_errors = structured_reports(root, summary, m.get("source", {}).get("git_sha"))
    errors.extend(report_errors)
    expected_artifacts = {asset["path"] for asset in assets}
    for missing in sorted(expected_artifacts - listed_artifacts):
        errors.append(f"{missing}: release asset absent from the manifest")
    for unexpected in sorted(listed_artifacts - expected_artifacts):
        errors.append(f"{unexpected}: not selected by the release asset inventory")
    if m.get("summary") != summary:
        errors.append("summary does not match the current gate summary")
    if m.get("report_validation", {}).get("reports") != reports:
        errors.append("structured report summary does not match current reports")
    if m.get("source", {}).get("dirty") and not m.get("source", {}).get("dirty_paths"):
        errors.append("source.dirty is true but dirty_paths is empty")
    if errors:
        for e in errors:
            print(f"  FAIL {e}")
        return 1
    print(f"  ok: {len(evidence)} evidence file(s) and {len(artifacts)} release artifact(s) match sha256; "
          f"source {m['source']['git_sha'][:12]}")
    return 0

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=None)
    ap.add_argument("--verify", default=None)
    ap.add_argument("--command", default="sh script/check.sh")
    ap.add_argument("--gate-exit", type=int, default=0)
    ap.add_argument("--repo", default=None)
    args = ap.parse_args()

    root = Path(args.repo).resolve() if args.repo else Path(__file__).resolve().parent.parent
    if args.verify:
        return verify(root, Path(args.verify).resolve())

    out = Path(args.out).resolve() if args.out else root / "_build/evidence/evidence-manifest.json"
    manifest = build(root, args.command, args.gate_exit)
    if manifest["report_validation"]["errors"]:
        for error in manifest["report_validation"]["errors"]:
            print(f"  FAIL {error}", file=sys.stderr)
        return 1
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"  wrote {out.relative_to(root)} ({len(manifest['evidence'])} evidence file(s), "
          f"{len(manifest['release_artifacts'])} release artifact(s))")
    print(f"  source={manifest['source']['git_sha'][:12]} moonc={manifest['toolchain']['moonc']} dirty={manifest['source']['dirty']}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
