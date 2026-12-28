#!/usr/bin/env python3
"""Phase B validation baseline probe: mutation differential against wasm-tools.

For every externally rejected mutant that is not a declared stack-type case,
classify which of the six GC commands rejects it:

- gc-admit rejects (LF-E001/LF-E002): admission kept fail-closed;
- gc-type-check reports invalid: semantic rule kept fail-closed;
- any other analysis command rejects: admission gap (the analysis layer
  caught what admission accepted) -- this is a fail-open candidate for the
  admission command and must be fixed;
- all six accept: fail-open.

Usage: python3 script/gc_phase_b_probe.py [--rounds N] [--mutants N]
       [--seed-corpus DIR] [--smith-seeds N]
Exit: 0 no fail-open and no admission gap; 1 otherwise.
"""

import argparse
import json
import os
import random
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "tests/vectors/gc/vector-pack-v1.json"
EXPECTED_WASM_TOOLS_VERSION = "1.263.0"
COMMANDS = (
    "gc-admit",
    "gc-type-graph",
    "gc-type-check",
    "gc-check-type",
    "gc-inventory",
    "gc-metering-plan",
)
STACK_MARKERS = (
    "type mismatch",
    "unknown label",
    "not enough values",
    "unexpected type",
    "operand stack",
    "failed to validate",
)


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.returncode, proc.stdout, proc.stderr


def status(document, stderr):
    for candidate in (document, stderr):
        text = candidate.strip()
        if not text:
            continue
        try:
            return json.loads(text).get("status") or json.loads(text).get(
                "outcome"
            )
        except json.JSONDecodeError:
            continue
    return None


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--cli",
        default=str(
            ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
        ),
    )
    parser.add_argument(
        "--wasm-tools", default=os.environ.get("WASM_TOOLS", "wasm-tools")
    )
    parser.add_argument(
        "--wasm-tools-version",
        default=EXPECTED_WASM_TOOLS_VERSION,
        help="required wasm-tools version; 'any' disables the check",
    )
    parser.add_argument("--rounds", type=int, default=5)
    parser.add_argument("--mutants", type=int, default=800)
    parser.add_argument("--seed", type=int, default=20261204)
    parser.add_argument(
        "--seed-corpus",
        help="directory of extra .wasm seed modules",
    )
    parser.add_argument(
        "--smith-seeds",
        type=int,
        default=0,
        help="generate N deterministic wasm-tools smith seed modules",
    )
    parser.add_argument(
        "--smith-config",
        help="wasm-smith JSON config applied to generated seed modules",
    )
    args = parser.parse_args()
    cli = Path(args.cli).resolve()
    wasm_tools = shutil.which(args.wasm_tools) or args.wasm_tools
    if not cli.exists():
        raise SystemExit(f"CLI not found: {cli}")
    if not shutil.which(wasm_tools):
        raise SystemExit(f"wasm-tools not found: {wasm_tools}")
    version_proc = subprocess.run(
        [wasm_tools, "--version"], capture_output=True, text=True, check=False
    )
    reported = (version_proc.stdout or version_proc.stderr).strip().split()
    actual_version = reported[-1] if reported else ""
    if version_proc.returncode != 0 or not actual_version:
        raise SystemExit(f"cannot read wasm-tools version: {wasm_tools}")
    if (
        args.wasm_tools_version != "any"
        and actual_version != args.wasm_tools_version
    ):
        raise SystemExit(
            "wasm-tools version mismatch: "
            f"expected {args.wasm_tools_version}, got {actual_version}"
        )
    smith_config = (
        Path(args.smith_config).resolve() if args.smith_config else None
    )
    if smith_config is not None and not smith_config.is_file():
        raise SystemExit(f"smith config not found: {smith_config}")

    work = Path(tempfile.mkdtemp(prefix="lf_baseline_"))
    pack = json.loads(PACK.read_text())
    seeds = [
        bytes.fromhex(case["source"]["bytes"])
        for case in pack["cases"]
        if case["source"]["kind"] == "hex"
    ]
    if args.seed_corpus:
        for path in sorted(Path(args.seed_corpus).glob("*.wasm")):
            data = path.read_bytes()
            if 1 < len(data) <= 1048576:
                seeds.append(data)
    for index in range(1, args.smith_seeds + 1):
        out = work / f"smith-{index:03d}.wasm"
        seed = f"liwenfuel-phase-b-smith-{index:03d}".encode()
        smith_command = [wasm_tools, "smith", "-o", str(out)]
        if smith_config is not None:
            smith_command += ["--config", str(smith_config)]
        proc = subprocess.run(
            smith_command,
            input=seed,
            capture_output=True,
            check=False,
        )
        if proc.returncode == 0 and out.exists():
            seeds.append(out.read_bytes())
    totals = {
        "mutants": 0,
        "external_accept": 0,
        "admission_reject": 0,
        "type_invalid": 0,
        "stack_not_checked": 0,
        "admission_gap": 0,
        "fail_open": 0,
    }
    interesting = []
    try:
        for round_index in range(args.rounds):
            rng = random.Random(args.seed + round_index)
            for i in range(args.mutants):
                totals["mutants"] += 1
                data = bytearray(rng.choice(seeds))
                for _ in range(rng.randint(1, 3)):
                    if len(data) < 2:
                        break
                    pos = rng.randrange(len(data))
                    choice = rng.random()
                    if choice < 0.45:
                        data[pos] ^= 1 << rng.randrange(8)
                    elif choice < 0.75:
                        data[pos] = rng.randrange(256)
                    elif choice < 0.9:
                        data.insert(pos, rng.randrange(256))
                    else:
                        del data[pos]
                path = work / f"r{round_index}-m{i}.wasm"
                path.write_bytes(bytes(data))
                ext_rc, _, ext_err = run(wasm_tools, "validate", path)
                if ext_rc == 0:
                    totals["external_accept"] += 1
                    continue
                reason = (ext_err or "").strip().splitlines()
                reason = reason[-1][:200] if reason else ""
                if any(m in reason.lower() for m in STACK_MARKERS):
                    totals["stack_not_checked"] += 1
                    continue
                results = {}
                for command in COMMANDS:
                    rc, out, err = run(cli, command, path, "--json")
                    results[command] = (rc, status(out, err))
                admit_rc, admit_status = results["gc-admit"]
                tcheck_rc, tcheck_status = results["gc-type-check"]
                if admit_rc in (2, 3):
                    totals["admission_reject"] += 1
                    continue
                if tcheck_rc == 3 or tcheck_status == "invalid":
                    totals["type_invalid"] += 1
                    continue
                if any(
                    results[command][0] in (2, 3)
                    for command in COMMANDS
                    if command != "gc-admit"
                ):
                    totals["admission_gap"] += 1
                    interesting.append(
                        (str(path), reason, results)
                    )
                    continue
                totals["fail_open"] += 1
                interesting.append((str(path), reason, results))
    finally:
        for path, reason, results in interesting:
            print(f"candidate {path}: {reason}")
            for command in COMMANDS:
                rc, value = results[command]
                print(f"  {command}: rc={rc} status={value}")
    print(
        "baseline: "
        f"{totals['mutants']} mutants, "
        f"external-accept={totals['external_accept']}, "
        f"admission-reject={totals['admission_reject']}, "
        f"type-invalid={totals['type_invalid']}, "
        f"stack-not-checked={totals['stack_not_checked']}, "
        f"admission-gap={totals['admission_gap']}, "
        f"fail-open={totals['fail_open']}"
    )
    if interesting:
        print(f"baseline: candidates retained in {work}")
    else:
        shutil.rmtree(work, ignore_errors=True)
    return 1 if interesting else 0


if __name__ == "__main__":
    raise SystemExit(main())
