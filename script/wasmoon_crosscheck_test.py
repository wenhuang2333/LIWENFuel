#!/usr/bin/env python3
"""wasmoon crosscheck: run the GC vector pack on V8 and on wasmoon.

The pack is extended with an acyclic branch and an acyclic direct call fixture,
so the differential covers flat, branch, call and unresolved shapes.
Both engines see the same original module and the same gc-restricted-2 metered
module.  V8 reports the ledger through `liwenfuel gc-run`; wasmoon has no fuel
ledger exposed by its CLI, so it contributes the second runtime's semantics:
stdout, completion and trap classification.  The component fixture is parsed,
validated and invoked by wasmoon as well.

Exit codes: 0 all executed cases agree, 1 mismatch, 77 tool unavailable.
"""

import argparse
import hashlib
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path.cwd()
DEFAULT_CLI = ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
DEFAULT_PACK = ROOT / "tests/vectors/gc/vector-pack-v2.json"
DEFAULT_COMPONENT = ROOT / "examples/component/moonbit-add.component.wasm"


def sha256_file(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(argv, env=None):
    return subprocess.run(
        [str(x) for x in argv], capture_output=True, text=True, check=False, env=env
    )


def wasmoon_exec_flags(wasmoon):
    help_proc = run([wasmoon, "run", "--help"])
    help_text = (help_proc.stdout or "") + "\n" + (help_proc.stderr or "")
    if "--engine" in help_text:
        return ["--engine", "interp"]
    return ["--no-jit"]


def wasmoon_invoke(wasmoon, path, export, args, engine_flags):
    argv = [wasmoon, "run", *engine_flags, path, "--invoke", export]
    for value in args:
        argv += ["--arg", value]
    proc = run(argv)
    failed = proc.returncode != 0 or proc.stderr.startswith("Error:")
    return {
        "ok": not failed,
        "stdout": proc.stdout,
        "stderr": proc.stderr.strip(),
        "returncode": proc.returncode,
    }


def normalize(text):
    return text[:-1] if text.endswith("\n") else text


def v8_text(value):
    if value is None or value == "null":
        return None
    return normalize(
        value.replace("\\n", "\n").replace("\\r", "\r").replace("\\t", "\t")
    )


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--cli", default=str(DEFAULT_CLI))
    parser.add_argument(
        "--wasmoon",
        default=os.environ.get("LIWENFUEL_WASMOON", shutil.which("wasmoon") or ""),
    )
    parser.add_argument("--pack", default=str(DEFAULT_PACK))
    parser.add_argument("--component", default=str(DEFAULT_COMPONENT))
    parser.add_argument("--json", action="store_true")
    parser.add_argument("--out")
    args = parser.parse_args()

    cli = pathlib.Path(args.cli).resolve()
    wasmoon = pathlib.Path(args.wasmoon).resolve() if args.wasmoon else None
    pack_path = pathlib.Path(args.pack).resolve()
    if not cli.is_file() or wasmoon is None or not wasmoon.is_file():
        print("wasmoon-crosscheck: not executed (CLI or wasmoon unavailable)")
        return 77

    version_proc = run([wasmoon, "--version"])
    wasmoon_version = (version_proc.stdout or version_proc.stderr).splitlines()[0].strip()
    engine_flags = wasmoon_exec_flags(wasmoon)

    # The src/engine adapter must declare wasmoon as process-per-call with no
    # budget, ledger or trap-classification capability.
    env = dict(os.environ, LIWENFUEL_WASMOON=str(wasmoon))
    cap_proc = run([cli, "capabilities"], env=env)
    if cap_proc.returncode != 0:
        print("wasmoon-crosscheck: capabilities failed: " + cap_proc.stderr.strip()[:200])
        return 1
    capabilities = json.loads(cap_proc.stdout)
    adapters = {item["adapter_id"]: item["capabilities"] for item in capabilities["adapters"]}
    engine_rows = {item["name"]: item for item in capabilities["engines"]}
    expected = adapters.get("wasmoon-process-per-call")
    if (
        expected is None
        or any(expected.values())
        or engine_rows.get("wasmoon", {}).get("capability") != "no_budget"
    ):
        print("wasmoon-crosscheck: wasmoon adapter capability declaration is wrong")
        return 1
    print(
        "wasmoon-crosscheck: adapter wasmoon-process-per-call reported with no "
        "budget/ledger/trap capabilities"
    )

    pack = json.loads(pack_path.read_text())
    # Two shapes added after the frozen vector pack: an acyclic branch and an
    # acyclic direct call. Both carry one ref.test site so they instrument.
    pack["cases"].extend([
        {
            "name": "acyclic-branch",
            "source": {
                "kind": "hex",
                "bytes": "0061736d01000000010401600000030201000707010372756e00"
                         "000a0e010c000240d070fb14700d000b0b",
            },
            "admission": {"status": "accepted-decode"},
        },
        {
            "name": "acyclic-call",
            "source": {
                "kind": "hex",
                "bytes": "0061736d0100000001040160000003030200000707010372756e00"
                         "000a0f02040010010b0800d070fb14701a0b",
            },
            "admission": {"status": "accepted-decode"},
        },
    ])
    records = []
    mismatches = []
    executed = 0
    skipped = 0

    with tempfile.TemporaryDirectory(prefix="liwenfuel_wasmoon_") as tmp:
        tmpdir = pathlib.Path(tmp)
        for case in pack["cases"]:
            name = case["name"]
            source = case["source"]
            admission = case.get("admission", {}).get("status", "")
            record = {"case": name, "admission": admission}

            if admission != "accepted-decode":
                record["status"] = "skipped"
                record["detail"] = "admission=" + admission
                skipped += 1
                records.append(record)
                continue

            if source["kind"] == "path":
                original = (ROOT / source["path"]).resolve()
                export = "_start"
            else:
                original = tmpdir / (name + ".wasm")
                original.write_bytes(bytes.fromhex(source["bytes"]))
                export = "run"
            metered = tmpdir / (name + ".metered.wasm")
            call_args = ["0"] if name == "unresolved-new" else []

            inst = run(
                [cli, "gc-instrument", original, "-o", metered,
                 "--profile", "gc-restricted-2", "--json"]
            )
            if inst.returncode != 0:
                detail = (inst.stderr or inst.stdout).strip().splitlines()
                record["status"] = "skipped"
                record["detail"] = "instrument refused: " + (detail[0] if detail else "")
                skipped += 1
                records.append(record)
                continue

            wm_orig = wasmoon_invoke(wasmoon, original, export, call_args, engine_flags)
            if not wm_orig["ok"] and "arguments" in wm_orig["stderr"]:
                record["status"] = "skipped"
                record["detail"] = "reference parameters: " + wm_orig["stderr"]
                skipped += 1
                records.append(record)
                continue
            wm_met = wasmoon_invoke(wasmoon, metered, export, call_args, engine_flags)

            gc_argv = [
                cli, "gc-run", original, metered,
                "--profile", "gc-restricted-2",
                "--export", export, "--engine", "v8", "--json",
            ]
            for value in call_args:
                gc_argv += ["--arg", value]
            gc = run(gc_argv)
            if gc.returncode != 0:
                record["status"] = "mismatch"
                record["detail"] = "gc-run failed: " + (gc.stderr or gc.stdout).strip()
                mismatches.append(record)
                executed += 1
                records.append(record)
                continue
            report = json.loads(gc.stdout)
            engine = report["engines"][0]
            v8_original = engine["original"]
            v8_metered = engine["metered"]

            wm_orig_text = normalize(wm_orig["stdout"])
            wm_met_text = normalize(wm_met["stdout"])
            problems = []
            if report["status"] != "passed":
                problems.append("gc-run status=" + str(report["status"]))
            if not report.get("erased_bytes_equal"):
                problems.append("erasure is not byte-equal")
            if v8_original["result"] != v8_metered["result"]:
                problems.append("V8 original/metered results differ")
            if not wm_orig["ok"] or not wm_met["ok"]:
                problems.append("wasmoon did not complete")
            if wm_orig_text != wm_met_text:
                problems.append("wasmoon original/metered output differ")

            v8_result = v8_text(v8_original["result"])
            typed_prefix = wm_orig_text.split(":", 1)[0] in (
                "array", "i31", "struct", "extern", "any", "eq", "ref"
            )
            if v8_result is not None and v8_result == wm_orig_text:
                agreement = "text"
            elif v8_result is None and typed_prefix:
                agreement = "typed-ref"
            elif v8_result is None and wm_orig_text == "":
                agreement = "void"
            elif typed_prefix and wm_orig_text.split(":", 1)[1] == v8_result:
                agreement = "typed-ref"
            else:
                agreement = "mismatch"
                problems.append("V8 result %r vs wasmoon %r" % (v8_result, wm_orig_text))

            record.update(
                {
                    "status": "agree" if not problems else "mismatch",
                    "agreement": agreement,
                    "v8_result": v8_result,
                    "wasmoon_output": wm_orig_text,
                    "charged": engine["metered"].get("charged"),
                    "detail": "; ".join(problems),
                }
            )
            executed += 1
            if problems:
                mismatches.append(record)
            records.append(record)

    component_record = None
    component_path = pathlib.Path(args.component)
    if component_path.is_file():
        comp = run([wasmoon, "component", component_path, "--validate"])
        invoke = run(
            [wasmoon, "component", component_path, "--invoke", "add3",
             "--arg", "1", "--arg", "2", "--arg", "3"]
        )
        validated = "component validated ok" in comp.stdout
        invoked = invoke.returncode == 0 and invoke.stdout.strip() == "[6]"
        try:
            shown = component_path.resolve().relative_to(ROOT.resolve()).as_posix()
        except ValueError:
            shown = component_path.as_posix()
        component_record = {
            "path": shown,
            "sha256": sha256_file(component_path),
            "validate": "ok" if validated else "failed",
            "invoke": invoke.stdout.strip() if invoked else "failed",
        }
        if not (validated and invoked):
            mismatches.append({"case": "component", "status": "mismatch"})

    summary = {
        "schema_version": "wasmoon-crosscheck-1",
        "wasmoon_version": wasmoon_version,
        "wasmoon_sha256": sha256_file(wasmoon),
        "executed": executed,
        "skipped": skipped,
        "mismatches": len(mismatches),
        "cases": records,
        "component": component_record,
    }

    if args.json:
        text = json.dumps(summary, indent=2, ensure_ascii=False) + "\n"
    else:
        lines = [
            "wasmoon-crosscheck: wasmoon-crosscheck-1",
            "wasmoon: %s sha256=%s mode=interpreter" % (wasmoon_version, summary["wasmoon_sha256"]),
            "cases: %d executed, %d skipped, %d mismatch" % (executed, skipped, len(mismatches)),
        ]
        for row in records:
            if row["status"] == "agree":
                lines.append(
                    "%s: %s agreement=%s charged=%s"
                    % (row["case"], row["status"], row["agreement"], row.get("charged"))
                )
            else:
                lines.append("%s: %s %s" % (row["case"], row["status"], row.get("detail", "")))
        if component_record:
            lines.append(
                "component: %s sha256=%s validate=%s invoke=%s"
                % (
                    component_record["path"],
                    component_record["sha256"],
                    component_record["validate"],
                    component_record["invoke"],
                )
            )
        lines.append(
            "summary: %d/%d executed cases agree on V8 and wasmoon"
            % (executed - len(mismatches), executed)
        )
        text = "\n".join(lines) + "\n"

    if args.out:
        pathlib.Path(args.out).write_text(text)
    sys.stdout.write(text)
    return 1 if mismatches else 0


if __name__ == "__main__":
    sys.exit(main())
