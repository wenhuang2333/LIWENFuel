#!/usr/bin/env python3
"""Contract test for the public GC Phase B vector pack.

Checks the pack itself (schema, profile, case count, source bindings, real
artifacts), replays it through script/gc_vector_v2_test.py, confirms that
instrumentation is deterministic, and revalidates every module with wasm-tools.

Exit: 0 all checks passed; 1 drift; 77 dependency missing.
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PACK = ROOT / "docs/vectors/gc/vector-pack-v2.json"
PROBE = ROOT / "examples/moonbit_gc/probe.wasm"
CORPUS = ROOT / "examples/moonbit_gc/corpus.wasm"
PACK_SHA256 = "d16784d49ec640a807e68218e3b6a00c33f631e10761d41c4a62876584cc5870"
PROFILE = "gc-restricted-2"
CASES = 0
FAILURES = []
SKIPPED = []


def check(label, condition, detail=""):
    global CASES
    CASES += 1
    if not condition:
        FAILURES.append(f"{label}: {detail}" if detail else label)


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)], capture_output=True, text=True, check=False
    )
    return proc.returncode, proc.stdout, proc.stderr


def json_command(cli, *argv):
    rc, out, err = run(cli, *argv, "--json")
    try:
        return rc, json.loads(out) if out.strip() else None, err
    except json.JSONDecodeError:
        return rc, None, err


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def materialize(case, work):
    source = case["source"]
    path = work / f"{case['name']}.wasm"
    if source["kind"] == "hex":
        path.write_bytes(bytes.fromhex(source["bytes"]))
    else:
        path.write_bytes((ROOT / source["path"]).read_bytes())
    return path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"),
    )
    parser.add_argument("--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools"))
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    if not cli.is_file():
        return 77
    wasm_tools = shutil.which(args.wasm_tools) or args.wasm_tools
    if not wasm_tools or not Path(wasm_tools).is_file():
        return 77

    check("pack digest", sha(PACK) == PACK_SHA256, sha(PACK))
    pack = json.loads(PACK.read_text())
    check("pack schema", pack.get("schema_version") == "gc-vector-pack-v2", str(pack.get("schema_version")))
    check("pack profile", pack.get("profile_version") == PROFILE, str(pack.get("profile_version")))
    check("pack case count", len(pack.get("cases", [])) == 11, str(len(pack.get("cases", []))))
    names = [case.get("name") for case in pack.get("cases", [])]
    check("pack unique case names", len(names) == len(set(names)), str(names))
    check("pack real artifacts",
          {case["source"].get("path") for case in pack["cases"]
           if case["source"].get("kind") == "path"}
          == {"examples/moonbit_gc/probe.wasm", "examples/moonbit_gc/corpus.wasm"})

    with tempfile.TemporaryDirectory(prefix="lf_gc_c108_") as tmp:
        work = Path(tmp)
        for case in pack["cases"]:
            name = case["name"]
            path = materialize(case, work)
            check(f"{name} module sha256", sha(path) == case["module_sha256"], sha(path))
            instrumented = "instrument" in case
            refused = "refusals" in case
            check(f"{name} outcome", instrumented != refused,
                  "case must contain either instrument or refusals")
            if instrumented:
                check(f"{name} check and erase", "check" in case and "erase" in case)
            validate = subprocess.run([wasm_tools, "validate", str(path)],
                                      capture_output=True, text=True, check=False)
            check(f"{name} wasm-tools validate", validate.returncode == 0,
                  validate.stderr.strip()[:120])

        replay = subprocess.run(
            [sys.executable, str(ROOT / "script/gc_vector_v2_test.py"), "--cli", str(cli)],
            capture_output=True, text=True, check=False)
        check("replay exit", replay.returncode == 0, replay.stderr.strip()[:160])
        match = re.search(r"gc-vector-v2: (\d+)/(\d+) checks passed \((\d+) cases",
                          replay.stdout)
        check("replay line", match is not None, replay.stdout.strip()[:160])
        if match:
            check("replay checks", match.group(1) == match.group(2) == "718", match.group(0))
            check("replay case count", match.group(3) == "11", match.group(0))

        for module, label in ((PROBE, "probe"), (CORPUS, "corpus")):
            first = work / f"{label}.one.wasm"
            second = work / f"{label}.two.wasm"
            rc1, doc1, err1 = json_command(cli, "gc-instrument", module, "--profile",
                                           PROFILE, "-o", first)
            rc2, doc2, err2 = json_command(cli, "gc-instrument", module, "--profile",
                                           PROFILE, "-o", second)
            check(f"{label} deterministic exit", rc1 == 0 and rc2 == 0, err1.strip()[:120])
            check(f"{label} deterministic report",
                  doc1 is not None and doc2 is not None
                  and doc1.get("report_sha256") == doc2.get("report_sha256"),
                  str((doc1 or {}).get("report_sha256")))
            check(f"{label} deterministic bytes",
                  first.is_file() and second.is_file()
                  and first.read_bytes() == second.read_bytes())

    if FAILURES:
        print(f"gc-phase-c108: {len(FAILURES)} failure(s), "
              f"{CASES - len(FAILURES)}/{CASES} cases passed")
        for item in FAILURES:
            print(f"  FAIL {item}")
        return 1
    print("gc-phase-c108: 11 vector cases replayed; probe and corpus instrument "
          "deterministically")
    print("gc-phase-c108: external wasm-tools validate 11/11 modules accepted")
    print(f"gc-phase-c108: {CASES}/{CASES} cases passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
