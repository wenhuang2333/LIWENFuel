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
    python3 script/evidence_manifest.py --verify docs/evidence/evidence-manifest.json
"""
import argparse
import hashlib
import json
import os
import platform
import re
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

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
        return p.returncode, p.stdout.decode("utf-8", "replace").strip()
    except Exception as e:
        return 127, str(e)

def toolchain(root):
    _, out = run(["moon", "version", "--all"], root)
    lines = [l for l in out.splitlines() if l.strip()]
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
    # docs/evidence/ 是门禁自己的输出目录：其中文件在生成清单时必然与
    # HEAD 不同。它们由 evidence[*].sha256 记录，不应把源码身份标成 dirty。
    def is_evidence_output(line):
        stripped = line.strip()
        path = stripped[2:].strip().strip('"') if len(stripped) > 2 else ""
        return path.startswith("docs/evidence/")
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
    # 未执行项：只保留原文，不做改写。
    sec = re.search(r"## 未执行项\n\n([^#]*)", text)
    if sec:
        out["not_executed_notes"] = [
            l[2:].strip() for l in sec.group(1).splitlines() if l.startswith("- ")
        ]
    return out

def evidence_files(root):
    ev = root / "docs/evidence"
    rows = []
    for p in sorted(ev.iterdir()):
        if not p.is_file():
            continue
        if p.name == "evidence-manifest.json":
            continue
        st = p.stat()
        rows.append({
            "path": str(p.relative_to(root)),
            "bytes": st.st_size,
            "sha256": sha256_file(p),
            "mtime": datetime.fromtimestamp(st.st_mtime, timezone.utc).isoformat(),
        })
    return rows

def build(root, command, gate_exit):
    summary = parse_summary(root / "docs/evidence/check-summary.md")
    manifest = {
        "manifest_version": "evidence-v1",
        "generated_at": datetime.now(timezone.utc).astimezone().isoformat(),
        "source": git_state(root),
        "toolchain": toolchain(root),
        "dependencies": dependencies(root),
        "gate": {
            "command": command,
            "exit_code": gate_exit,
            "evidence": "docs/evidence/check-summary.md",
        },
        "summary": summary,
        "evidence": evidence_files(root),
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
    for row in m.get("evidence", []):
        p = root / row["path"]
        if not p.exists():
            errors.append(f"{row['path']}: missing")
            continue
        if sha256_file(p) != row["sha256"]:
            errors.append(f"{row['path']}: sha256 mismatch")
        elif p.stat().st_size != row["bytes"]:
            errors.append(f"{row['path']}: size mismatch")
    # 磁盘上新增的证据文件也必须被发现，否则清单会漏项。
    listed = {r["path"] for r in m.get("evidence", [])}
    on_disk = {str(p.relative_to(root)) for p in sorted((root / "docs/evidence").iterdir())
               if p.is_file() and p.name != "evidence-manifest.json"}
    for missing in sorted(on_disk - listed):
        errors.append(f"{missing}: present on disk but absent from the manifest")
    if m.get("source", {}).get("dirty") and not m.get("source", {}).get("dirty_paths"):
        errors.append("source.dirty is true but dirty_paths is empty")
    if errors:
        for e in errors:
            print(f"  FAIL {e}")
        return 1
    n = len(m.get("evidence", []))
    print(f"  ok: {n} evidence file(s) match sha256; source {m['source']['git_sha'][:12]}")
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

    out = Path(args.out).resolve() if args.out else root / "docs/evidence/evidence-manifest.json"
    manifest = build(root, args.command, args.gate_exit)
    out.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"  wrote {out.relative_to(root)} ({len(manifest['evidence'])} evidence file(s))")
    print(f"  source={manifest['source']['git_sha'][:12]} moonc={manifest['toolchain']['moonc']} dirty={manifest['source']['dirty']}")
    return 0

if __name__ == "__main__":
    sys.exit(main())
