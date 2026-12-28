#!/usr/bin/env python3
"""Report the composition of the Phase B seed corpus.

The byte and structure probes accept the published vector hex seeds plus
deterministic wasm-smith seeds. A probe with zero gaps is only meaningful
when the corpus actually exercises GC constructs, so this script reproduces
the seed-level classification used by the Phase B baseline:

- how many published hex seeds are rejected by `gc-admit` for a GC feature,
  parsed as a GC type graph, or reported as not-gc;
- how many smith seeds are externally accepted, rejected for an abstract GC
  heap type, or reported as not-gc.

Usage: python3 script/gc_phase_b_corpus.py [--smith-seeds N]
       [--smith-config PATH] [--wasm-tools-version VERSION]
"""

import argparse
import collections
import json
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PACK = ROOT / "tests/vectors/gc/vector-pack-v1.json"
DEFAULT_SMITH_CONFIG = ROOT / "tests/vectors/gc/smith-gc-config-v1.json"
EXPECTED_WASM_TOOLS_VERSION = "1.263.0"


def run(cli, *argv):
    proc = subprocess.run(
        [str(cli), *map(str, argv)],
        capture_output=True,
        text=True,
        check=False,
    )
    return proc.returncode, proc.stdout, proc.stderr


def parse_json(text):
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return {}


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
    parser.add_argument("--smith-seeds", type=int, default=100)
    parser.add_argument(
        "--smith-config",
        default=str(DEFAULT_SMITH_CONFIG) if DEFAULT_SMITH_CONFIG.is_file() else None,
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

    work = Path(tempfile.mkdtemp(prefix="lf_corpus_"))
    try:
        pack = json.loads(PACK.read_text())
        pack_counts = collections.Counter()
        pack_features = collections.Counter()
        pack_graph = collections.Counter()
        pack_kinds = collections.Counter()
        for case in pack["cases"]:
            if case["source"]["kind"] != "hex":
                continue
            data = bytes.fromhex(case["source"]["bytes"])
            path = work / (case["name"].replace("/", "-") + ".wasm")
            path.write_bytes(data)
            ext_rc, _, _ = run(wasm_tools, "validate", path)
            pack_counts["external_accept" if ext_rc == 0 else "external_reject"] += 1
            admit_rc, admit_out, _ = run(cli, "gc-admit", path, "--json")
            admit = parse_json(admit_out)
            admit_status = admit.get("status") or f"rc{admit_rc}"
            pack_counts[admit_status] += 1
            if admit.get("feature"):
                pack_features[admit["feature"]] += 1
            graph_rc, graph_out, _ = run(cli, "gc-type-graph", path, "--json")
            graph = parse_json(graph_out)
            graph_status = graph.get("status") or f"rc{graph_rc}"
            pack_graph[graph_status] += 1
            if graph_status == "parsed-unsupported":
                for type_row in graph.get("types", []):
                    pack_kinds[type_row.get("kind")] += 1

        smith_counts = collections.Counter()
        smith_features = collections.Counter()
        smith_graph = collections.Counter()
        for index in range(1, args.smith_seeds + 1):
            out = work / f"smith-{index:03d}.wasm"
            seed = f"liwenfuel-phase-b-smith-{index:03d}".encode()
            command = [wasm_tools, "smith", "-o", str(out)]
            if smith_config is not None:
                command += ["--config", str(smith_config)]
            proc = subprocess.run(command, input=seed, capture_output=True, check=False)
            if proc.returncode != 0 or not out.exists():
                smith_counts["smith_failed"] += 1
                continue
            ext_rc, _, _ = run(wasm_tools, "validate", out)
            smith_counts["external_accept" if ext_rc == 0 else "external_reject"] += 1
            admit_rc, admit_out, _ = run(cli, "gc-admit", out, "--json")
            admit = parse_json(admit_out)
            smith_counts[admit.get("status") or f"rc{admit_rc}"] += 1
            if admit.get("feature"):
                smith_features[admit["feature"]] += 1
            graph_rc, graph_out, _ = run(cli, "gc-type-graph", out, "--json")
            graph = parse_json(graph_out)
            smith_graph[graph.get("status") or f"rc{graph_rc}"] += 1

        print("corpus-pack-hex:", pack_counts["external_accept"] + pack_counts["external_reject"], "seeds")
        for key in (
            "external_accept",
            "external_reject",
            "rejected",
            "not-gc",
            "malformed",
        ):
            if pack_counts[key]:
                print(f"  {key}={pack_counts[key]}")
        print("  graph-parsed-unsupported=", pack_graph["parsed-unsupported"], sep="")
        print("  graph-no-gc-types=", pack_graph["no-gc-types"], sep="")
        print("  type-kinds=", dict(pack_kinds), sep="")
        print("  features=", dict(pack_features), sep="")

        print("corpus-smith-gc:", args.smith_seeds, "seeds")
        for key in (
            "external_accept",
            "external_reject",
            "rejected",
            "not-gc",
            "smith_failed",
        ):
            if smith_counts[key]:
                print(f"  {key}={smith_counts[key]}")
        print("  graph-status=", dict(smith_graph), sep="")
        print("  features=", dict(smith_features), sep="")
    finally:
        shutil.rmtree(work, ignore_errors=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
