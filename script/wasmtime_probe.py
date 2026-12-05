#!/usr/bin/env python3
"""Evaluate Wasmtime same-instance observations using verified LFS-1 fixtures."""
import argparse
from importlib.metadata import version
import json
from pathlib import Path
import subprocess
import tempfile


def cli_report(cli, *args, require_success=True):
    process = subprocess.run(
        [cli, *map(str, args)], capture_output=True, encoding="utf-8", timeout=30,
    )
    if require_success and process.returncode != 0:
        raise RuntimeError(process.stderr.strip() or f"CLI exited {process.returncode}")
    try:
        return json.loads(process.stdout)
    except ValueError as error:
        raise RuntimeError(process.stderr.strip() or "CLI did not produce a JSON report") from error


def observe(wasm, path, budget):
    store = wasm.Store()
    module = wasm.Module.from_file(store.engine, path)
    exports = wasm.Instance(store, module, []).exports(store)
    fuel_set = exports.get("__lf_fuel_set")
    fuel_get = exports.get("__lf_fuel_get")
    status_get = exports.get("__lf_status")
    if budget is not None:
        if fuel_set is None or fuel_get is None or status_get is None:
            raise RuntimeError("verified fixture lacks the LFS-1 ABI")
        fuel_set(store, budget)
    fuel_before = fuel_get(store) if fuel_get else None
    result = None
    trapped = False
    try:
        result = exports["run"](store)
    except wasm.Trap:
        trapped = True
    status = status_get(store) if status_get else None
    fuel_after = fuel_get(store) if fuel_get else None
    classification = "completed" if not trapped else {
        0: "guest_trap", 1: "fuel_exhausted",
    }.get(status, "unclassified_trap")
    return {
        "class": classification,
        "trapped": trapped,
        "status": status,
        "fuel_before": fuel_before,
        "fuel_after": fuel_after,
        "fuel_used": None if fuel_before is None else fuel_before - fuel_after,
        "result": "null" if result is None else str(result),
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=Path, default=Path("_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"))
    parser.add_argument("--add", type=Path, default=Path("examples/add.wasm"))
    parser.add_argument("--trap", type=Path, default=Path("examples/lia/vectors/trap.wasm"))
    args = parser.parse_args()
    try:
        import wasmtime
    except ImportError:
        parser.exit(77, "wasmtime probe not executed: Python wasmtime package is unavailable\n")

    cli = args.cli.resolve(strict=True)
    with tempfile.TemporaryDirectory(prefix="liwenfuel-wasmtime-") as work:
        metered = {}
        rules = set()
        for label, source in (("add", args.add), ("trap", args.trap)):
            artifact = Path(work) / (label + ".wasm")
            instrument = cli_report(cli, "instrument", source, "-o", artifact, "--json")
            verification = cli_report(cli, "verify", artifact, "--original", source, "--json")
            if verification["ok"] is not True or verification["verification_level"] != "original-bound":
                raise RuntimeError(f"{label} fixture failed independent verification")
            rules.add(instrument["rule_sha256"])
            metered[label] = artifact
        if len(rules) != 1:
            raise RuntimeError("probe fixtures have different rule identities")

        cases = (
            ("completed", metered["add"], 3),
            ("fuel_exhausted", metered["add"], 2),
            ("guest_trap", metered["trap"], 100),
            ("unclassified_trap", args.trap, None),
        )
        results = []
        for expected, artifact, budget in cases:
            fuel_args = [] if budget is None else ["--fuel", budget]
            v8 = cli_report(cli, "run", artifact, "--invoke", "run", "--engine", "v8",
                            "--json", *fuel_args, require_success=False)
            observed = observe(wasmtime, artifact, budget)
            reference = {field: v8[field] for field in observed}
            if reference != observed or observed["class"] != expected:
                raise RuntimeError(f"{expected}: V8={reference}, Wasmtime={observed}")
            results.append({"budget": budget, **observed})
    print(json.dumps({
        "wasmtime": version("wasmtime"),
        "observation": "set_invoke_read_same_instance",
        "rule_sha256": rules.pop(),
        "cases": results,
    }, indent=2))


if __name__ == "__main__":
    main()
