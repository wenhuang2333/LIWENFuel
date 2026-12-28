#!/usr/bin/env python3
"""Record a reproducible `perf-baseline-v1` snapshot of CLI stage timings.

The record separates wall clock, peak RSS and the tool/environment identity
that makes timings comparable. It never feeds the cost model: `cost-v1` is a
deterministic logical measure, while these numbers are host observations.
Modules come from the checked-in version vector pack plus deterministic
generated scale modules, so a clean checkout can reproduce the same ids and
digests.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from typing import Any


BASELINE_SCHEMA = "perf-baseline-v1"
STAGES = ("instrument", "verify", "bound")
SCALE_POINTS = (
    ("scale:small", 2, 160),
    ("scale:medium", 8, 160),
    ("scale:large", 2200, 160),
)
VECTOR_PACK = "tests/vectors/version/vector-pack-v1.json"
GENERATOR = "tests/large/gen_large.py"
DEFAULT_CLI = os.environ.get(
    "LIWENFUEL_BIN", "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"
)


class BaselineError(Exception):
    """A missing dependency, unusable module or failed CLI stage."""

    def __init__(self, message: str) -> None:
        super().__init__(message)
        self.message = message


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def display_path(path: Path, root: Path) -> str:
    try:
        return path.resolve().relative_to(root.resolve()).as_posix()
    except ValueError:
        return "<external>/" + path.name


def pct(values: list[float], percent: int) -> float | None:
    if not values:
        return None
    ordered = sorted(values)
    index = max(0, (percent * len(ordered) + 99) // 100 - 1)
    return round(ordered[index], 3)


def bucket(size: int) -> str:
    if size < 1024:
        return "small"
    if size <= 8192:
        return "medium"
    return "large"


def run(args: list[str], label: str) -> subprocess.CompletedProcess[str]:
    result = subprocess.run(args, capture_output=True, text=True, check=False)
    if result.returncode != 0:
        detail = (result.stderr or result.stdout).strip().splitlines()
        reason = detail[0] if detail else f"exit {result.returncode}"
        raise BaselineError(f"{label} failed: {reason}")
    return result


def timed(args: list[str], label: str) -> float:
    started = time.perf_counter()
    run(args, label)
    return round((time.perf_counter() - started) * 1000.0, 3)


def cpu_name() -> str | None:
    if sys.platform == "darwin":
        try:
            result = subprocess.run(
                ["sysctl", "-n", "machdep.cpu.brand_string"],
                capture_output=True,
                text=True,
                check=False,
            )
            if result.returncode == 0 and result.stdout.strip():
                return result.stdout.strip()
        except OSError:
            pass
    try:
        text = Path("/proc/cpuinfo").read_text(encoding="utf-8")
        for line in text.splitlines():
            if line.startswith("model name"):
                return line.split(":", 1)[1].strip()
    except OSError:
        pass
    return None


def moon_version() -> str | None:
    moon = shutil.which("moon")
    if not moon:
        return None
    result = subprocess.run([moon, "version"], capture_output=True, text=True, check=False)
    if result.returncode != 0:
        return None
    lines = [line.strip() for line in result.stdout.splitlines() if line.strip()]
    return lines[0] if lines else None


def first_line(result: subprocess.CompletedProcess[str]) -> str:
    lines = [line.strip() for line in (result.stdout or result.stderr).splitlines() if line.strip()]
    return lines[0] if lines else ""


def build_target(cli: Path) -> str:
    text = cli.as_posix()
    if "/debug/" in text:
        return "debug"
    if "/release/" in text:
        return "release"
    return "unknown"


def peak_rss(args: list[str], label: str) -> tuple[int | None, str | None]:
    time_bin = shutil.which("/usr/bin/time") or shutil.which("time")
    if not time_bin:
        return None, None
    if sys.platform == "darwin":
        result = subprocess.run(
            [time_bin, "-l"] + args, capture_output=True, text=True, check=False
        )
        for line in result.stderr.splitlines():
            stripped = line.strip()
            if stripped.endswith("maximum resident set size"):
                try:
                    return int(stripped.split()[0]), "time-l-bytes"
                except ValueError:
                    return None, None
        return None, None
    result = subprocess.run(
        [time_bin, "-v"] + args, capture_output=True, text=True, check=False
    )
    for line in result.stderr.splitlines():
        stripped = line.strip()
        if stripped.startswith("Maximum resident set size"):
            try:
                return int(stripped.split(":", 1)[1].strip()) * 1024, "time-v-kib"
            except (IndexError, ValueError):
                return None, None
    return None, None


def load_vector_modules(root: Path, pack_path: Path) -> list[dict[str, Any]]:
    try:
        document = json.loads(pack_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        raise BaselineError(f"cannot read vector pack {pack_path}: {exc}") from exc
    vectors = document.get("vectors")
    if not isinstance(vectors, list) or not vectors:
        raise BaselineError(f"vector pack {pack_path} has no vectors")
    modules: list[dict[str, Any]] = []
    seen: set[Path] = set()
    for vector in vectors:
        if not isinstance(vector, dict) or not isinstance(vector.get("module"), str):
            raise BaselineError(f"vector pack {pack_path} has a vector without module")
        path = (root / vector["module"]).resolve()
        if path in seen:
            continue
        seen.add(path)
        modules.append({"id": "vector:" + path.stem, "path": path, "generation": None})
    return modules


def generate_module(
    root: Path, work: Path, module_id: str, functions: int, ops: int
) -> dict[str, Any]:
    generator = (root / GENERATOR).resolve()
    if not generator.is_file():
        raise BaselineError(f"scale generator not found: {GENERATOR}")
    outdir = work / ("gen-" + module_id.replace(":", "-"))
    outdir.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            sys.executable,
            "-B",
            str(generator),
            str(outdir),
            "--functions",
            str(functions),
            "--ops",
            str(ops),
        ],
        capture_output=True,
        check=True,
    )
    produced = outdir / "large_1mib.wasm"
    if not produced.is_file():
        raise BaselineError(f"scale generator produced no module for {module_id}")
    target = work / (module_id.replace(":", "-") + ".wasm")
    shutil.copyfile(produced, target)
    return {
        "id": module_id,
        "path": target,
        "generation": {
            "generator": GENERATOR,
            "arguments": ["--functions", str(functions), "--ops", str(ops)],
        },
    }


def measure_module(
    cli: str, module: dict[str, Any], work: Path, samples: int, warmup: int
) -> dict[str, Any]:
    path: Path = module["path"]
    if not path.is_file():
        raise BaselineError(f"module not found: {path}")
    metered = work / (module["id"].replace(":", "-") + ".metered.wasm")
    commands = {
        "instrument": [cli, "instrument", str(path), "-o", str(metered), "--cert", "off"],
        "verify": [cli, "verify", str(metered), "--original", str(path)],
        "bound": [cli, "bound", str(path)],
    }
    # `verify` needs the instrumented artifact, so warm instrument first.
    run(commands["instrument"], "instrument(warmup)")
    timings: dict[str, list[float]] = {}
    for stage in STAGES:
        for _ in range(warmup):
            timed(commands[stage], stage + "(warmup)")
        values: list[float] = []
        for _ in range(samples):
            values.append(timed(commands[stage], stage))
        timings[stage] = values
    rss: dict[str, int | None] = {}
    rss_method: str | None = None
    for stage in STAGES:
        value, method = peak_rss(commands[stage], stage + "(rss)")
        rss[stage] = value
        if method:
            rss_method = method
    stages: dict[str, Any] = {}
    for stage in STAGES:
        values = timings[stage]
        stages[stage] = {
            "samples_ms": values,
            "p50_ms": round(statistics.median(values), 3),
            "p95_ms": pct(values, 95),
        }
        if stage == "instrument":
            stages[stage]["output_bytes"] = metered.stat().st_size
    original_bytes = path.stat().st_size
    return {
        "id": module["id"],
        "path": module["path_label"],
        "sha256": sha256_file(path),
        "bytes": original_bytes,
        "bucket": bucket(original_bytes),
        "generation": module["generation"],
        "stages": stages,
        "peak_rss": {"method": rss_method, **rss},
    }


def long_run(cli: str, module: dict[str, Any], work: Path, runs: int) -> dict[str, Any] | None:
    if runs <= 0:
        return None
    path: Path = module["path"]
    metered = work / "long-run.metered.wasm"
    args = [cli, "instrument", str(path), "-o", str(metered), "--cert", "off"]
    values = [timed(args, "instrument(long-run)") for _ in range(runs)]
    quarter = max(1, len(values) // 4)
    first = round(statistics.median(values[:quarter]), 3)
    last = round(statistics.median(values[-quarter:]), 3)
    drift = round((last - first) / first * 100.0, 1) if first else 0.0
    return {
        "module": module["id"],
        "runs": runs,
        "first_quarter_p50_ms": first,
        "last_quarter_p50_ms": last,
        "drift_percent": drift,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", default=DEFAULT_CLI)
    parser.add_argument("--root", default=".")
    parser.add_argument("--vector-pack", default=VECTOR_PACK)
    parser.add_argument(
        "--module",
        action="append",
        default=[],
        metavar="ID=PATH",
        help="extra module; repeated; replaces the vector pack when given",
    )
    parser.add_argument("--no-scale", action="store_true", help="skip generated scale modules")
    parser.add_argument("--samples", type=int, default=9)
    parser.add_argument("--warmup", type=int, default=1)
    parser.add_argument("--long-run", type=int, default=40)
    parser.add_argument("--out")
    args = parser.parse_args(argv)
    if args.samples < 1:
        print("perf-baseline: --samples must be positive", file=sys.stderr)
        return 2
    root = Path(args.root).resolve()
    cli = str(Path(args.cli).resolve())
    if not Path(cli).is_file():
        print(f"perf-baseline: CLI not found: {args.cli}", file=sys.stderr)
        return 2
    try:
        version = first_line(run([cli, "--version"], "--version"))
    except BaselineError as exc:
        print(f"perf-baseline: {exc.message}", file=sys.stderr)
        return 2

    with tempfile.TemporaryDirectory(prefix="liwenfuel-perf-baseline-") as directory:
        work = Path(directory)
        try:
            if args.module:
                modules = []
                for item in args.module:
                    if "=" not in item:
                        raise BaselineError(f"--module must be ID=PATH, got {item!r}")
                    module_id, raw_path = item.split("=", 1)
                    path = Path(raw_path)
                    if not path.is_absolute():
                        path = (root / path).resolve()
                    modules.append({"id": module_id, "path": path, "generation": None})
            else:
                modules = load_vector_modules(root, root / args.vector_pack)
            if not args.no_scale:
                for module_id, functions, ops in SCALE_POINTS:
                    modules.append(generate_module(root, work, module_id, functions, ops))
            identifiers = [module["id"] for module in modules]
            if len(set(identifiers)) != len(identifiers):
                raise BaselineError("module ids must be unique")
            prepared = []
            for module in modules:
                prepared.append(
                    {
                        **module,
                        "path_label": (
                            display_path(module["path"], root)
                            if module["generation"] is None
                            else "<generated>/" + module["id"].replace(":", "-") + ".wasm"
                        ),
                    }
                )
            measured = [
                measure_module(cli, module, work, args.samples, args.warmup)
                for module in prepared
            ]
            largest = max(prepared, key=lambda item: item["path"].stat().st_size)
            stability = long_run(cli, largest, work, args.long_run)
        except (BaselineError, subprocess.CalledProcessError) as exc:
            message = getattr(exc, "message", str(exc))
            print(f"perf-baseline: {message}", file=sys.stderr)
            return 2

    record = {
        "schema_version": BASELINE_SCHEMA,
        "generated_at": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "environment": {
            "os": platform.system() + " " + platform.release(),
            "arch": platform.machine(),
            "cpu": cpu_name(),
            "moon": moon_version(),
            "python": platform.python_version(),
        },
        "tool": {
            "version": version,
            "sha256": sha256_file(Path(cli)),
            "build_target": build_target(Path(cli)),
        },
        "settings": {
            "samples": args.samples,
            "warmup": args.warmup,
            "stages": list(STAGES),
            "long_run": args.long_run,
        },
        "modules": measured,
        "long_run": stability,
    }
    text = json.dumps(record, ensure_ascii=False, indent=2) + "\n"
    if args.out:
        out = Path(args.out)
        if not out.parent.is_dir():
            print(f"perf-baseline: output directory does not exist: {out.parent}", file=sys.stderr)
            return 2
        handle = tempfile.NamedTemporaryFile(
            "w", encoding="utf-8", dir=out.parent, prefix=out.name + ".", suffix=".tmp", delete=False
        )
        try:
            handle.write(text)
            handle.flush()
            os.fsync(handle.fileno())
            handle.close()
            os.replace(handle.name, out)
        except OSError as exc:
            try:
                os.unlink(handle.name)
            except OSError:
                pass
            print(f"perf-baseline: cannot write output: {exc}", file=sys.stderr)
            return 2
        stages = len(measured) * len(STAGES)
        print(
            f"perf-baseline: {len(measured)} module(s), {stages} stage comparison(s), "
            f"{args.samples} sample(s) each; wrote {out}",
            file=sys.stderr,
        )
    else:
        print(text, end="")
        print(f"perf-baseline: {len(measured)} module(s) recorded", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
