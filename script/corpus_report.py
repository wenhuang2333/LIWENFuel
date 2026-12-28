#!/usr/bin/env python3
"""Build and audit the reproducible MWCBS corpus.

The corpus is deliberately source-pinned: the 28 wasm5 0.1.1 binaries, six
upstream WAT benchmarks, one real MoonBit example, and two modules extracted
from upstream WebAssembly spec assets all have pinned source/artifact hashes.
Only the four explicitly declared LF-E002 cases are accepted rejections.
"""

from __future__ import annotations

import argparse
import collections
import datetime as dt
import hashlib
import json
import os
import platform
import re
import shutil
import signal
import statistics
import subprocess
import sys
import tempfile
import time
import unittest
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any, Iterable
from unittest import mock


DIMENSIONS = (
    "binary_validation",
    "memory_boundary",
    "control_flow",
    "trap_semantics",
    "resource_metering",
    "performance",
    "differential_testing",
)
STATUSES = (
    "pass",
    "fail",
    "not_executed",
    "not_applicable",
    "unsupported",
    "not_comparable",
)
COUNTED_STATUSES = {"pass", "fail"}

WASM5_UPSTREAM = "https://github.com/moonbitlang/wasm5"
SPEC_UPSTREAM = "https://github.com/WebAssembly/spec"
PROJECT_UPSTREAM = "https://github.com/wenhuang2333/LIWENFuel"

BASELINE_SHA256 = {
    ".mooncakes/moonbitlang/wasm5/smith/coverage_control.wasm": "c49be082de30525035b4f7d1642fbcdd431397db2a391630d5a9898136919633",
    ".mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm": "1865a10e611422b6b4fc7643ac003473ffb9381f8589a2df90eec69d09cb2cde",
    ".mooncakes/moonbitlang/wasm5/smith/coverage_memory.wasm": "8482b250b82163ce1368222208be524eb15627fe00d12968984e23943c9e7f27",
    ".mooncakes/moonbitlang/wasm5/smith/coverage_numeric.wasm": "172949bf6c4bb6a9ae49cd5abeee05cd79b20fafff0e8e178830e3a439173cde",
    ".mooncakes/moonbitlang/wasm5/smith/coverage_reference.wasm": "d01cbcd6980806aeda22c806b2e229b60fcd10416b2c12a691b6271a5732b426",
    ".mooncakes/moonbitlang/wasm5/smith/coverage_table.wasm": "770c164dc8c75a48da74416ff84f89d60e01bd0b104ec8ca561b13852adea5dc",
    ".mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm": "b34d8e6fcde110d801c966e97cb5505d22d61f0c0a1145300ba39dcfe555efd5",
    ".mooncakes/moonbitlang/wasm5/smith/global_counter.wasm": "d5869992fc028af646a59347699c3cc80cb1859a70fb53e07f4188f1e1364f7e",
    ".mooncakes/moonbitlang/wasm5/smith/memory_hello.wasm": "7e82fe0e74758562bd7a49d5fcfb8427ebe68f1f56110b03a3fa2f3cebdd92e0",
    ".mooncakes/moonbitlang/wasm5/smith/simple_add.wasm": "2e03a76e12f017a35deb7d81d5866a73ab1ac8984722f18f06ab3238a97b0bc1",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_alpha.wasm": "6905de86c84ff4a0350ddcb301f616d881d364e1c45a209b1f41b87cb612de1a",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_bravo.wasm": "c6ef23c75b45d3634f9631381928a21a35bb6fdbf908fe7d1b6dd7f8b2aa673e",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_charlie.wasm": "d1df833f300e9ef204f5916a7e38f734c26585e7e36a9654c2a40f76eebd16a9",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_delta.wasm": "9b107c70df3a17bd67b76e02b0e60101ab4a327f0ebf78ae9560bd6ca0fa3c09",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_echo.wasm": "0672e9ff7ec1940f8e49645856be5ea9d92259cf2a2269099d5acda09919b2f8",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_foxtrot.wasm": "8157f7fd8f68b255ada4283c5ee8586e7fc242e1635ba1335b05cf900944aee0",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_golf.wasm": "e365c049b6a5204b36e6de80d4868300f05d52287c52381e54ff8b7a8623332c",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_hotel.wasm": "7f23eaf0802e7040ff45c829e6d2cb8211420edd3b7cf543bb2a184859392030",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_india.wasm": "c20edcd2c16d8a469865de9562524132f7d3321ed0ca11a94cf48893a9438e0e",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_juliet.wasm": "c8c3963c0729c3a6c7b20d50e78eb90e3786ac0978eef483ad53b6da3a18fd66",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_kilo.wasm": "982ff4ca3327ea4cc89c3fd6e9b56fd16a2b309e0d41d0f218218adace2c5903",
    ".mooncakes/moonbitlang/wasm5/smith/validate_smith_lima.wasm": "60f1e80c8759bd9f28e8c46ef7f7e4fcf95ce35c7f9979adc3d5c37d99de415d",
    ".mooncakes/moonbitlang/wasm5/test/simple/add42.wasm": "4b034a853ea4bdbde1152e05ef84c8eba2f2c7fc3112c4dc39002a0b30ea4962",
    ".mooncakes/moonbitlang/wasm5/test/simple/fib.wasm": "26f6d7d48b45b27013ebb470b0d8a49aa8939952cf5f160b7a7b2c9c3e852ea1",
    ".mooncakes/moonbitlang/wasm5/test/simple/fib_slow.wasm": "fc2889b7e9dd2102d206c0d29e45ef2c9cf1ec0f7d8415ada42899e51ee4cee5",
    ".mooncakes/moonbitlang/wasm5/test/simple/import_side_effect.wasm": "db44590f0d7cb92c9dca312da9f746fec0f13e1dd6a8477306ea71b9bf4b3f33",
    ".mooncakes/moonbitlang/wasm5/test/simple/print42.wasm": "72ea13ae8f3ad177be189434c4facf014785610694fc49b89e9b5d6855b00585",
    ".mooncakes/moonbitlang/wasm5/test/simple/print_str.wasm": "e03b9852bc8fb28204aad9dab23c3199c1d282dd6bcdd1196f2790943411b71a",
}

DECLARED = {
    ".mooncakes/moonbitlang/wasm5/smith/coverage_import_export.wasm": {
        "reason": "exception handling (tag import)",
        "pattern": r"exception handling \(tag import\)",
    },
    ".mooncakes/moonbitlang/wasm5/smith/coverage_reference.wasm": {
        "reason": "GC (any heap type)",
        "pattern": r"GC \(any heap type\)",
    },
    ".mooncakes/moonbitlang/wasm5/smith/coverage_valtypes.wasm": {
        "reason": "GC (rec group)",
        "pattern": r"GC \(rec group\)",
    },
    ".mooncakes/moonbitlang/wasm5/test/reference_tests/type-rec.wast": {
        "reason": "GC (ref type)",
        "pattern": r"GC \(ref type\)",
    },
}

WAT_ARTIFACTS = {
    "bulk-ops": ("cf01d10f7044c05cbdc8f7d4c5706ea83a1131e5cd577230b608db14cff0748f", "35c3830b29ed88f79b169e40c603373319e1c2bd3619840529de8a11eed515fb"),
    "counter": ("d25ca610c86107a151d6a9fc90d44473da3875c92527d39345d8c4444780d2f7", "da5c23244f29b495978dd4057dd5769304d6862295e28740848b6cf693461f10"),
    "fib.iterative": ("caa04ca9ccfb7bb071d13ba836482b7b1b85ee64a2ff2c4592c95801dadd0735", "fccba94b37f09d606a038f349392f189fefd6d754da258fb47264a73cab74bd7"),
    "fib.recursive": ("640dd08a3cf9608d857958541ce21aca9f5a999f4f3ee7a39838fcaefa08b4a6", "4854ad8641cea4a06110a6cf4a7e2a6d0bb9127c35c97b559e69615f47b1e7f8"),
    "matmul": ("141131c144f817fab2cded3060f050e95031785f8cd4e7c02c9a1da08349fe66", "015a459136354112555679e364f278041f61f200348a2d1addbbe5d7111cf722"),
    "primes": ("e64b05ec6d3c97917d6e376b19d19decb1c384ee9c94c6e5fb1a603e7d97abae", "f5ffc63bbd3560573b4d44cbde2ff180f24e62accb650b2da575b774886839f3"),
}

SPEC_ARTIFACTS = {
    "unreachable": ("3b0e72fa44e458e563e9bcba58332af31a21a7e7a1cd5857a6cab94c87a80481", "5ec91fd3df1ab694c77eb8d3e693d4e137fb96026d1c7f1b5bfd391cdaf6c89f"),
    "type-rec": ("105206200dc23984983fb05c25da70059391885c0c4dff15b9905e74d0bd699e", "490fcb220f3dea47f5c41bd1971bd5f89a849071f34aeeb32c0a1bc7c85779a4"),
}

MOONBIT_SOURCE_SHA = "62571e1e6a161bef3b1a29ea526a01bf3ccb0fe8f93c6582d827515d7c865645"

VECTORS: dict[str, dict[str, Any]] = {
    "wasm5:smith:simple_add": {
        "invoke": "add", "args": ["2", "3"], "types": ["i32", "i32"], "result": "5",
    },
    "wasm5:smith:global_counter": {
        "invoke": "inc", "args": [], "types": [], "result": "8",
    },
    "moonbit:example:add3": {
        "invoke": "add3", "args": ["1", "2", "3"], "types": ["i32", "i32", "i32"], "result": "6",
    },
    "wasm5:bench:bulk-ops": {
        "invoke": "run", "args": ["0"], "types": ["i64"], "result": "0",
    },
    "wasm5:bench:counter": {
        "invoke": "run", "args": ["4"], "types": ["i64"], "result": "4",
    },
    "wasm5:bench:fib.iterative": {
        "invoke": "run", "args": ["10"], "types": ["i64"], "result": "55",
    },
    "wasm5:bench:fib.recursive": {
        "invoke": "run", "args": ["10"], "types": ["i64"], "result": "55",
    },
    "wasm5:bench:matmul": {
        "invoke": "run", "args": ["2"], "types": ["i64"], "result": "0",
    },
    "wasm5:bench:matmul.boundary": {
        "invoke": "run", "args": ["250"], "types": ["i64"], "trap": True,
        "trap_reason": "out of bounds memory access",
    },
    "wasm5:bench:primes": {
        "invoke": "run", "args": ["5"], "types": ["i64"], "result": "11",
    },
    "wasm5:spec:unreachable:first-module": {
        "invoke": "type-i32", "args": [], "types": [], "trap": True,
    },
}

NODE_RUNNER = r"""
const fs = require('fs');
const [wasmPath, invoke, argsJson, typesJson, budgetText] = process.argv.slice(1);
const out = {engine: 'v8', engineVersion: process.versions.v8, ok: false};
const scalar = (v) => typeof v === 'bigint' ? v.toString() : v === undefined ? null : String(v);
try {
  const bytes = fs.readFileSync(wasmPath);
  const mod = new WebAssembly.Module(bytes);
  const inst = new WebAssembly.Instance(mod, {});
  out.ok = true;
  out.exported = Object.keys(inst.exports);
  let fuelBefore = null;
  if (typeof inst.exports.__lf_fuel_get === 'function') {
    fuelBefore = String(inst.exports.__lf_fuel_get());
  }
  if (budgetText !== '') {
    if (typeof inst.exports.__lf_fuel_set !== 'function') throw new Error('missing __lf_fuel_set');
    inst.exports.__lf_fuel_set(BigInt(budgetText));
    out.budgetSet = true;
    fuelBefore = String(inst.exports.__lf_fuel_get());
  } else {
    out.budgetSet = false;
  }
  out.fuelBefore = fuelBefore;
  const args = JSON.parse(argsJson);
  const types = JSON.parse(typesJson);
  const fn = inst.exports[invoke];
  if (typeof fn !== 'function') throw new Error('export not found: ' + invoke);
  let trapped = false;
  try {
    const value = fn(...args.map((a, i) => types[i] === 'i64' ? BigInt(a) : Number(a)));
    out.result = Array.isArray(value) ? value.map(scalar) : scalar(value);
  } catch (e) {
    trapped = true;
    out.error = String(e);
    out.callError = !(e instanceof WebAssembly.RuntimeError);
  }
  out.trapped = trapped;
  let status = null;
  let fuelAfter = null;
  if (typeof inst.exports.__lf_status === 'function') status = inst.exports.__lf_status();
  if (typeof inst.exports.__lf_fuel_get === 'function') fuelAfter = String(inst.exports.__lf_fuel_get());
  out.status = status;
  out.fuelAfter = fuelAfter;
  out.fuelUsed = out.budgetSet && fuelBefore !== null && fuelAfter !== null
    ? String(BigInt(fuelBefore) - BigInt(fuelAfter)) : null;
  out.class = !trapped ? 'completed' : status === 1 ? 'fuel_exhausted'
    : status === 0 ? 'guest_trap' : 'unclassified_trap';
} catch (e) {
  out.stage = 'setup';
  out.error = String(e);
}
console.log(JSON.stringify(out));
"""


class CorpusError(Exception):
    def __init__(self, code: str, message: str):
        super().__init__(message)
        self.code = code
        self.message = message


@dataclass
class CaseSpec:
    case_id: str
    source_path: str
    kind: str
    artifact_sha256: str
    source_sha256: str
    upstream: str
    version: str
    license: str
    new: bool = False
    declared: dict[str, str] | None = None
    vector: dict[str, Any] | None = None
    build_inputs: list[str] = field(default_factory=list)
    origin: str | None = None
    expected_external_error: str | None = None


@dataclass
class CommandResult:
    returncode: int
    stdout: str
    stderr: str
    timed_out: bool = False
    wall_ms: float | None = None
    peak_rss_bytes: int | None = None

    @property
    def output(self) -> str:
        return (self.stdout + self.stderr).strip()


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def moonbit_source_sha256(path: Path) -> str:
    return sha256_bytes(path.read_bytes().replace(b"\r\n", b"\n"))


def relpath(path: Path, root: Path) -> str:
    return path.resolve().relative_to(root.resolve()).as_posix()


def path_label(path: Path, root: Path) -> str:
    try:
        return relpath(path, root)
    except ValueError:
        return str(path.resolve())


def source_tree_sha256(root: Path) -> str:
    rows: list[tuple[str, str]] = []
    for path in sorted(root.rglob("*")):
        if not path.is_file():
            continue
        relative = path.relative_to(root)
        if any(part in {".git", ".mooncakes", "_build"} for part in relative.parts):
            continue
        rows.append((relative.as_posix(), moonbit_source_sha256(path)))
    digest = hashlib.sha256()
    for name, digest_hex in rows:
        digest.update(name.encode("utf-8") + b"\0" + digest_hex.encode("ascii") + b"\n")
    return digest.hexdigest()


def windows_peak_working_set(process: subprocess.Popen) -> int | None:
    import ctypes
    from ctypes import wintypes

    class Counters(ctypes.Structure):
        _fields_ = [
            ("cb", wintypes.DWORD), ("page_faults", wintypes.DWORD),
            ("peak_working_set", ctypes.c_size_t), ("other_counters", ctypes.c_size_t * 7),
        ]

    # CPython retains the CreateProcess handle after communicate() reaps the child.
    handle = getattr(process, "_handle", None)
    if handle is None:
        return None
    query = ctypes.WinDLL("psapi").GetProcessMemoryInfo
    query.argtypes = [wintypes.HANDLE, ctypes.POINTER(Counters), wintypes.DWORD]
    query.restype = wintypes.BOOL
    counters = Counters()
    counters.cb = ctypes.sizeof(counters)
    if query(int(handle), ctypes.byref(counters), counters.cb):
        return counters.peak_working_set or None
    return None


def peak_rss_method() -> str | None:
    if sys.platform == "win32":
        return "win32_peak_working_set"
    if sys.platform == "linux" and Path("/usr/bin/time").is_file():
        return "gnu_time_max_rss"
    return None


def run_command(argv: list[str], *, cwd: Path | None = None, timeout: int = 60, profile: bool = False) -> CommandResult:
    started = time.perf_counter()
    method = peak_rss_method() if profile else None
    if method == "gnu_time_max_rss":
        with tempfile.TemporaryDirectory(prefix="mwcbs-rss-") as temporary:
            sample = Path(temporary) / "rss-kib"
            result = run_child(["/usr/bin/time", "-q", "-f", "%M", "-o", str(sample), "--", *argv], cwd, timeout, method)
            if sample.is_file():
                value = sample.read_text(encoding="ascii", errors="replace").strip()
                if value.isascii() and value.isdecimal():
                    result.peak_rss_bytes = int(value) * 1024 or None
    else:
        result = run_child(argv, cwd, timeout, method)
    result.wall_ms = (time.perf_counter() - started) * 1000
    return result


def run_child(argv: list[str], cwd: Path | None, timeout: int, method: str | None) -> CommandResult:
    in_group = method == "gnu_time_max_rss"
    try:
        with subprocess.Popen(
            argv,
            cwd=str(cwd) if cwd else None,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            start_new_session=in_group,
        ) as process:
            try:
                stdout, stderr = process.communicate(timeout=timeout)
            except subprocess.TimeoutExpired:
                try:
                    if in_group:
                        os.killpg(process.pid, signal.SIGKILL)
                    else:
                        process.kill()
                except ProcessLookupError:
                    pass
                stdout, stderr = process.communicate()
                return CommandResult(124, stdout, stderr, True)
            peak = windows_peak_working_set(process) if method == "win32_peak_working_set" else None
            return CommandResult(process.returncode, stdout, stderr, peak_rss_bytes=peak)
    except OSError as exc:
        return CommandResult(127, "", str(exc))


def resolve_tool(value: str, root: Path) -> str | None:
    candidate = Path(value)
    if candidate.is_absolute():
        return str(candidate) if candidate.is_file() and os.access(candidate, os.X_OK) else None
    if "/" in value:
        path = root / candidate
        return str(path) if path.is_file() and os.access(path, os.X_OK) else None
    return shutil.which(value)


def first_line(text: str) -> str:
    return next((line.strip() for line in text.splitlines() if line.strip()), "")


def stable_error_code(text: str, fallback: str) -> str:
    match = re.search(r"\b(?:LF|VF)-[A-Z0-9]+\b", text)
    return match.group(0) if match else fallback


def utc_now() -> str:
    return dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def strip_wast_comments(text: str) -> str:
    """Blank comments while preserving offsets, newlines and string contents."""
    chars = list(text)
    i = 0
    in_string = False
    escaped = False
    while i < len(chars):
        char = chars[i]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            i += 1
            continue
        if char == '"':
            in_string = True
            i += 1
            continue
        if text.startswith(";;", i):
            end = text.find("\n", i)
            if end < 0:
                end = len(chars)
            for j in range(i, end):
                chars[j] = " "
            i = end
            continue
        if text.startswith("(;", i):
            depth = 1
            chars[i] = chars[i + 1] = " "
            i += 2
            while i < len(chars) and depth:
                if text.startswith("(;", i):
                    depth += 1
                    chars[i] = chars[i + 1] = " "
                    i += 2
                    continue
                if text.startswith(";)", i):
                    depth -= 1
                    chars[i] = chars[i + 1] = " "
                    i += 2
                    continue
                if chars[i] not in "\r\n":
                    chars[i] = " "
                i += 1
            continue
        i += 1
    return "".join(chars)


def extract_first_module(text: str) -> tuple[str, int]:
    clean = strip_wast_comments(text)
    match = re.search(r"\(module\b", clean)
    if not match:
        raise CorpusError("CORPUS-NO-MODULE", "upstream WAST has no module")
    start = match.start()
    depth = 0
    in_string = False
    escaped = False
    for index in range(start, len(clean)):
        char = clean[index]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            continue
        if char == '"':
            in_string = True
        elif char == "(":
            depth += 1
        elif char == ")":
            depth -= 1
            if depth == 0:
                line = clean.count("\n", 0, start) + 1
                return clean[start:index + 1] + "\n", line
    raise CorpusError("CORPUS-BAD-WAST", "upstream WAST module is unbalanced")


def module_fields(wat: str) -> list[tuple[str, str]]:
    """Return direct module fields from normalized WAT, ignoring strings/comments."""
    clean = strip_wast_comments(wat)
    tokens = re.findall(r'"(?:\\.|[^"\\])*"|[()]|[^\s()]+', clean)
    fields: list[tuple[str, str]] = []
    index = 0
    while index + 1 < len(tokens) and not (tokens[index] == "(" and tokens[index + 1] == "module"):
        index += 1
    index += 2
    while index < len(tokens):
        if tokens[index] == ")":
            break
        if tokens[index] != "(":
            index += 1
            continue
        start = index
        depth = 0
        while index < len(tokens):
            if tokens[index] == "(":
                depth += 1
            elif tokens[index] == ")":
                depth -= 1
                if depth == 0:
                    break
            index += 1
        if index >= len(tokens):
            raise CorpusError("CORPUS-BAD-WAT", "normalized WAT module is unbalanced")
        if start + 1 < len(tokens):
            fields.append((tokens[start + 1], " ".join(tokens[start:index + 1])))
        index += 1
    return fields


def detect_feature_profile(wat: str) -> dict[str, Any]:
    observed: set[str] = set()
    unsupported: set[str] = set()
    scan = re.sub(r'"(?:\\.|[^"\\])*"', '""', strip_wast_comments(wat))

    def add(name: str) -> None:
        observed.add(name)

    if re.search(r"\b(?:block|loop|if|br|br_if|br_table|return|call|call_indirect)\b", scan):
        add("control-flow")
    if re.search(r"\b(?:local\.get|local\.set|local\.tee|global\.get|global\.set)\b", scan):
        add("variables")
    if re.search(r"\(memory\b|\bmemory\.(?:size|grow|load|store|fill|copy|init)\b", scan):
        add("memory")
    if re.search(r"\(table\b|\btable\.(?:get|set|size|grow|fill|copy|init)\b", scan):
        add("table")
    if re.search(r"\(global\b", scan):
        add("globals")
    if re.search(r"\b(?:i32|i64|f32|f64)\.[a-z_]", scan):
        add("numeric")
    if re.search(r"\b(?:funcref|externref|ref\.null|ref\.func|ref\.is_null|ref\.as_non_null)\b", scan):
        add("reference-types")
    if re.search(r"\bmemory\.(?:copy|fill|init)\b|\bdata\.drop\b|\btable\.(?:copy|fill|init)\b", scan):
        add("bulk-memory")
    if re.search(r"\breturn_call(?:_indirect|_ref)?\b", scan):
        add("tail-call")
    if re.search(r"\(result(?:\s+[^\s()]+){2,}\)", scan):
        add("multi-value")
    if re.search(r"\b(?:i32|i64)\.extend(?:8|16)_s\b", scan):
        add("sign-extension")
    if re.search(r"\b(?:i32|i64)\.trunc_(?:sat|f)", scan):
        add("nontrapping-float-conversion")

    if re.search(r"\(tag\b", scan):
        unsupported.add("exception-handling")
    if re.search(r"\(rec\b|\(array\b|\(struct\b|\b(?:array|struct)\.[a-z_]", scan) or re.search(
        r"\(ref(?:\s+null)?\s+(?:func|[0-9]+|\$[A-Za-z0-9_.-]+)\b", scan
    ):
        unsupported.add("gc")
    if re.search(r"\bv128\b|\b(?:i|f)\d+x\d+\.", scan):
        unsupported.add("simd")
    if re.search(r"\b[a-z0-9_]+\.atomic\.", scan):
        unsupported.add("atomics")
    if re.search(r"\bshared\b", scan):
        unsupported.add("threads")
    fields = module_fields(wat)
    memory_count = sum(
        1 for name, text in fields
        if name == "memory" or (name == "import" and re.search(r"\(\s*memory\b", text))
    )
    if memory_count > 1:
        unsupported.add("multi-memory")
    if re.search(r"\(memory\s+i64\b", scan):
        unsupported.add("memory64")

    ordered = sorted(observed)
    unsupported_ordered = sorted(unsupported)
    profile_id = "core-mvp" + ("+" + "+".join(ordered) if ordered else "")
    if unsupported_ordered:
        profile_id += "+unsupported:" + "+".join(unsupported_ordered)
    return {
        "profile_id": profile_id,
        "observed": ordered,
        "unsupported_detected": unsupported_ordered,
        "derivation": "wasm-tools print normalized WAT; CLI inspect is the acceptance authority",
    }


def status_counts(statuses: Iterable[str]) -> dict[str, int]:
    counts = collections.Counter(statuses)
    result = {status: counts.get(status, 0) for status in STATUSES}
    result["total"] = sum(result.values())
    result["executed"] = result["pass"] + result["fail"]
    result["not_executed"] = result["not_executed"]
    result["excluded"] = result["total"] - result["executed"] - result["not_executed"]
    result["denominator"] = result["executed"]
    result["pass_rate"] = (result["pass"] / result["denominator"]) if result["denominator"] else None
    return result


def disposition_counts(dispositions: Iterable[str]) -> dict[str, int]:
    counts = collections.Counter(dispositions)
    return {
        "total": sum(counts.values()),
        "ok": counts.get("ok", 0),
        "declared_unsupported": counts.get("declared-unsupported", 0),
        "regression": counts.get("regression", 0),
    }


def aggregate_status(statuses: Iterable[str]) -> str:
    values = list(statuses)
    if not values:
        return "not_executed"
    if "fail" in values:
        return "fail"
    if "pass" in values:
        return "pass"
    if all(value == "not_comparable" for value in values):
        return "not_comparable"
    if all(value == "not_applicable" for value in values):
        return "not_applicable"
    if all(value == "unsupported" for value in values):
        return "unsupported"
    return "not_executed"


def dimension(status: str, reason: str, **evidence: Any) -> dict[str, Any]:
    return {
        "status": status,
        "counted_in_denominator": status in COUNTED_STATUSES,
        "reason": reason,
        "evidence": evidence,
    }


def expected_summary(spec: CaseSpec) -> str:
    if spec.declared:
        return "LF-E002 " + spec.declared["reason"]
    if spec.vector:
        vector = spec.vector
        call = vector["invoke"] + "(" + ",".join(vector["args"]) + ")"
        return "instrument+verify; " + ("trap" if vector.get("trap") else call + "=" + vector["result"])
    return "instrument+verify"


def make_specs() -> list[CaseSpec]:
    specs: list[CaseSpec] = []
    for source_path, digest in sorted(BASELINE_SHA256.items()):
        case_id = source_path.removeprefix(".mooncakes/moonbitlang/").removesuffix(".wasm").replace("/", ":")
        declared = DECLARED.get(source_path)
        specs.append(CaseSpec(
            case_id=case_id,
            source_path=source_path,
            kind="locked-wasm",
            artifact_sha256=digest,
            source_sha256=digest,
            upstream=WASM5_UPSTREAM,
            version="0.1.1",
            license="Apache-2.0",
            declared=declared,
            vector=VECTORS.get(case_id),
            expected_external_error=("type mismatch: expected i32" if case_id == "wasm5:smith:coverage_table" else None),
        ))

    for name, (artifact_digest, source_digest) in sorted(WAT_ARTIFACTS.items()):
        case_id = "wasm5:bench:" + name
        specs.append(CaseSpec(
            case_id=case_id,
            source_path=f".mooncakes/moonbitlang/wasm5/bench/wat/{name}.wat",
            kind="wat",
            artifact_sha256=artifact_digest,
            source_sha256=source_digest,
            upstream=WASM5_UPSTREAM,
            version="0.1.1",
            license="Apache-2.0",
            new=True,
            vector=VECTORS[case_id],
        ))

    artifact_digest, source_digest = WAT_ARTIFACTS["matmul"]
    specs.append(CaseSpec(
        case_id="wasm5:bench:matmul.boundary",
        source_path=".mooncakes/moonbitlang/wasm5/bench/wat/matmul.wat",
        kind="wat",
        artifact_sha256=artifact_digest,
        source_sha256=source_digest,
        upstream=WASM5_UPSTREAM,
        version="0.1.1",
        license="Apache-2.0",
        new=True,
        vector=VECTORS["wasm5:bench:matmul.boundary"],
    ))

    specs.append(CaseSpec(
        case_id="moonbit:example:add3",
        source_path="examples/moonbit_add/lib/lib.mbt",
        kind="moonbit",
        artifact_sha256="c5011e098659353a6e19fa6e3e9ec6d65a71d3fc77f5bfb52fecbec45ee3f3b4",
        source_sha256=MOONBIT_SOURCE_SHA,
        upstream=PROJECT_UPSTREAM,
        version="0.2.0",
        license="Apache-2.0",
        new=True,
        vector=VECTORS["moonbit:example:add3"],
        build_inputs=[
            "examples/moonbit_add/moon.mod",
            "examples/moonbit_add/lib/moon.pkg",
            "examples/moonbit_add/lib/lib.mbt",
        ],
    ))

    for name, (artifact_digest, source_digest) in sorted(SPEC_ARTIFACTS.items()):
        case_id = f"wasm5:spec:{name}:first-module"
        specs.append(CaseSpec(
            case_id=case_id,
            source_path=f".mooncakes/moonbitlang/wasm5/test/reference_tests/{name}.wast",
            kind="wast",
            artifact_sha256=artifact_digest,
            source_sha256=source_digest,
            upstream=WASM5_UPSTREAM,
            origin=SPEC_UPSTREAM,
            version="0.1.1",
            license="Apache-2.0",
            new=True,
            declared=DECLARED.get(f".mooncakes/moonbitlang/wasm5/test/reference_tests/{name}.wast"),
            vector=VECTORS.get(case_id),
        ))
    return specs


def prepare_artifact(spec: CaseSpec, root: Path, work: Path, tools: dict[str, str | None]) -> tuple[Path | None, dict[str, Any], CorpusError | None]:
    case_dir = case_directory(work, spec)
    case_dir.mkdir(parents=True, exist_ok=True)
    original = case_dir / "original.wasm"
    build: dict[str, Any] = {"kind": spec.kind, "command": None}
    try:
        source = root / spec.source_path
        if not source.is_file():
            raise CorpusError("CORPUS-SOURCE-MISSING", f"missing source {spec.source_path}")
        actual_source_sha = moonbit_source_sha256(source) if spec.kind == "moonbit" else sha256_file(source)
        if actual_source_sha != spec.source_sha256:
            raise CorpusError("CORPUS-SOURCE-DRIFT", f"source SHA-256 mismatch for {spec.source_path}")
        build["source_sha256"] = actual_source_sha

        if spec.kind == "locked-wasm":
            shutil.copyfile(source, original)
        elif spec.kind == "wat":
            tool = tools.get("wat2wasm")
            if not tool:
                raise CorpusError("CORPUS-TOOL-MISSING", "wat2wasm is required for WAT assets")
            build["command"] = ["wat2wasm", spec.source_path, "-o", "<temporary>/original.wasm"]
            result = run_command([tool, str(source), "-o", str(original)])
            if result.returncode != 0:
                raise CorpusError("CORPUS-WAT-BUILD", first_line(result.output) or "wat2wasm failed")
        elif spec.kind == "wast":
            tool = tools.get("wasm-tools")
            if not tool:
                raise CorpusError("CORPUS-TOOL-MISSING", "wasm-tools is required for WAST assets")
            module_wat, line = extract_first_module(source.read_text(encoding="utf-8"))
            module_path = case_dir / "first-module.wat"
            module_path.write_text(module_wat, encoding="utf-8")
            build["command"] = ["wasm-tools", "parse", "<temporary>/first-module.wat", "-o", "<temporary>/original.wasm"]
            build["selection"] = {"first_module": True, "source_line": line}
            result = run_command([tool, "parse", str(module_path), "-o", str(original)])
            if result.returncode != 0:
                raise CorpusError("CORPUS-WAST-BUILD", first_line(result.output) or "wasm-tools parse failed")
        elif spec.kind == "moonbit":
            tool = tools.get("moon")
            if not tool:
                raise CorpusError("CORPUS-TOOL-MISSING", "moon is required for the MoonBit example")
            project = root / "examples/moonbit_add"
            copied = case_dir / "moonbit_add"
            build["command"] = ["moon", "build", "--target", "wasm"]
            build["cwd"] = "<temporary>/examples/moonbit_add"
            build["inputs"] = []
            for input_path in spec.build_inputs:
                path = root / input_path
                digest = moonbit_source_sha256(path)
                build["inputs"].append({"path": input_path, "sha256": digest})
                copied_input = copied / path.relative_to(project)
                copied_input.parent.mkdir(parents=True, exist_ok=True)
                copied_input.write_bytes(path.read_bytes().replace(b"\r\n", b"\n"))
            build["source_tree_sha256"] = source_tree_sha256(copied)
            result = run_command([tool, "build", "--target", "wasm"], cwd=copied)
            build["stdout"] = result.stdout.strip()
            if result.returncode != 0:
                raise CorpusError("CORPUS-MOONBIT-BUILD", first_line(result.output) or "moon build failed")
            built = copied / "_build/wasm/debug/build/lib/lib.wasm"
            if not built.is_file():
                raise CorpusError("CORPUS-MOONBIT-OUTPUT", "MoonBit did not produce lib.wasm")
            shutil.copyfile(built, original)
        else:
            raise CorpusError("CORPUS-BUILD-KIND", f"unknown artifact kind {spec.kind}")

        data = original.read_bytes()
        artifact_sha = sha256_bytes(data)
        build["artifact_sha256"] = artifact_sha
        build["artifact_bytes"] = len(data)
        if artifact_sha != spec.artifact_sha256:
            raise CorpusError("CORPUS-ARTIFACT-DRIFT", f"artifact SHA-256 mismatch for {spec.case_id}")
        return original, build, None
    except CorpusError as exc:
        return None, build, exc
    except OSError as exc:
        return None, build, CorpusError("CORPUS-BUILD-IO", str(exc))


def case_directory(work: Path, spec: CaseSpec) -> Path:
    return work / "cases" / spec.case_id.replace(":", "_")


def profile_for(path: Path, wasm_tools: str | None) -> tuple[dict[str, Any], CorpusError | None]:
    if not wasm_tools:
        return {"profile_id": "unknown", "observed": [], "unsupported_detected": []}, CorpusError("CORPUS-TOOL-MISSING", "wasm-tools is required for Feature Profiles")
    result = run_command([wasm_tools, "print", str(path)])
    if result.returncode != 0:
        return {"profile_id": "unknown", "observed": [], "unsupported_detected": []}, CorpusError("CORPUS-FEATURE-PROFILE", first_line(result.output) or "wasm-tools print failed")
    return detect_feature_profile(result.stdout), None


def validate_binary(path: Path, validator: str | None) -> dict[str, Any]:
    if validator is None:
        return {"accepted": None, "returncode": None, "diagnostic": "wasm-tools is unavailable"}
    result = run_command([validator, "validate", str(path)])
    return {
        "accepted": result.returncode == 0 if result.returncode in (0, 1) and not result.timed_out else None,
        "returncode": result.returncode,
        "diagnostic": first_line(result.output),
    }


def run_v8(node: str, path: Path, vector: dict[str, Any], budget: int | None, *, profile: bool = False) -> dict[str, Any]:
    argv = [
        node, "-e", NODE_RUNNER, str(path), vector["invoke"],
        json.dumps(vector["args"], separators=(",", ":")),
        json.dumps(vector["types"], separators=(",", ":")),
        "" if budget is None else str(budget),
    ]
    result = run_command(argv, profile=profile)
    if result.returncode != 0:
        return {"ok": False, "stage": "node", "error": first_line(result.output), "returncode": result.returncode}
    try:
        payload = json.loads(result.stdout)
    except json.JSONDecodeError:
        return {"ok": False, "stage": "json", "error": first_line(result.output)}
    payload["returncode"] = result.returncode
    if profile:
        payload.update(wall_ms=result.wall_ms, peak_rss_bytes=result.peak_rss_bytes)
    return payload


def run_wasm5(wasm5: str, path: Path, vector: dict[str, Any], *, profile: bool = False) -> dict[str, Any]:
    result = run_command([wasm5, str(path), "--invoke", vector["invoke"], *vector["args"]], profile=profile)
    stdout = result.stdout.strip()
    stderr = result.stderr.strip()
    output = (stdout + "\n" + stderr).lower()
    trap_markers = (
        "unreachable",
        "integer divide by zero",
        "integer overflow",
        "out of bounds memory access",
        "undefined element",
        "uninitialized element",
        "indirect call type mismatch",
        "call stack exhausted",
    )
    trapped = any(marker in output for marker in trap_markers)
    memory_trap = stderr == "MemoryOutOfBounds" or "out of bounds memory access" in output
    trapped = trapped or memory_trap
    error_call = stdout.startswith("Error:")
    execution_error = (
        result.timed_out
        or result.returncode not in (0, 1)
        or error_call
        or (result.returncode != 0 and not trapped)
    )
    completed = result.returncode == 0 and not error_call and not trapped and not execution_error
    lines = [line.strip() for line in stdout.splitlines() if line.strip()]
    return {
        "engine": "wasm5",
        **({"wall_ms": result.wall_ms, "peak_rss_bytes": result.peak_rss_bytes} if profile else {}),
        "adapter_capability": "process_per_call",
        "observation_stage": "process_exit",
        "ok": completed or trapped,
        "returncode": result.returncode,
        "stdout": stdout,
        "stderr": stderr,
        "trapped": trapped,
        "trap_reason": "out of bounds memory access" if memory_trap else None,
        "result": lines[-1] if completed and lines else None,
        "class": "unclassified_trap" if trapped else "execution_error" if execution_error else "completed",
        "execution_error": execution_error,
    }


def outcome_matches(observation: dict[str, Any], vector: dict[str, Any]) -> bool:
    if not observation.get("ok") or observation.get("execution_error") or observation.get("callError"):
        return False
    if vector.get("trap"):
        return bool(observation.get("trapped"))
    return not observation.get("trapped") and str(observation.get("result")) == vector["result"]


def outcome_signature(observation: dict[str, Any]) -> tuple[bool, Any]:
    return bool(observation.get("trapped")), observation.get("result")


def timing_stats(values: list[float]) -> dict[str, float | int | None]:
    ordered = sorted(values)
    return {
        "sample_count": len(ordered),
        "median_ms": statistics.median(ordered) if ordered else None,
        "p95_ms": ordered[(95 * len(ordered) + 99) // 100 - 1] if ordered else None,
        "min_ms": ordered[0] if ordered else None,
        "max_ms": ordered[-1] if ordered else None,
    }


def measure_performance(runtime: str, tool: str, original: Path, metered: Path, vector: dict[str, Any], fuel: int, runs: int) -> dict[str, Any]:
    timings: dict[str, list[float]] = {"original": [], "metered": []}
    rss: dict[str, list[int]] = {"original": [], "metered": []}
    errors: list[str] = []

    for _ in range(runs):
        for label, path, budget in (
            ("original", original, None),
            ("metered", metered, fuel),
        ):
            started = time.perf_counter()
            if runtime == "v8":
                observation = run_v8(tool, path, vector, budget, profile=True)
            else:
                observation = run_wasm5(tool, path, vector, profile=True)
            elapsed_ms = observation.get("wall_ms")
            timings[label].append(elapsed_ms if elapsed_ms is not None else (time.perf_counter() - started) * 1000)
            if peak := observation.get("peak_rss_bytes"):
                rss[label].append(peak)
            if not outcome_matches(observation, vector):
                errors.append(f"{label}: {observation.get('error') or observation.get('stdout') or 'unexpected outcome'}")

    summary: dict[str, Any] = {
        "runs_per_artifact": runs,
        "scope": "process startup + instantiate + invoke, including measurement wrapper when used",
        "samples_ms": timings,
        "peak_rss_method": peak_rss_method(),
        "samples_peak_rss_bytes": rss,
    }
    for label, values in timings.items():
        summary[label] = {
            **timing_stats(values),
            "peak_rss_bytes": max(rss[label], default=None),
            "rss_sample_count": len(rss[label]),
        }
    if timings["original"] and timings["metered"]:
        summary["metered_over_original_median"] = (
            summary["metered"]["median_ms"] / summary["original"]["median_ms"]
            if summary["original"]["median_ms"] else None
        )
    summary["errors"] = errors
    return summary


def evaluate_runtime(
    runtime: str,
    tool: str,
    original: Path,
    metered: Path,
    vector: dict[str, Any],
    bound: dict[str, Any],
    fuel: int,
    perf_runs: int,
) -> dict[str, Any]:
    if runtime == "v8":
        original_obs = run_v8(tool, original, vector, None)
        metered_obs = run_v8(tool, metered, vector, fuel)
        adapter = "same_instance"
        stage = "same_instance_post_call"
    else:
        original_obs = run_wasm5(tool, original, vector)
        metered_obs = run_wasm5(tool, metered, vector)
        adapter = "process_per_call"
        stage = "process_exit"

    original_ok = outcome_matches(original_obs, vector)
    metered_ok = outcome_matches(metered_obs, vector)
    control_status = "pass" if original_ok and metered_ok else "fail"
    differential_status = "pass" if original_ok and metered_ok and outcome_signature(original_obs) == outcome_signature(metered_obs) else "fail"

    memory_boundary = dimension("not_applicable", "the selected vector has no memory-boundary expectation")
    if trap_reason := vector.get("trap_reason"):
        def matches_boundary(obs):
            diagnostic = " ".join(str(obs.get(key, "")) for key in ("error", "stdout", "stderr"))
            text = diagnostic.lower()
            return obs.get("trapped") is True and (
                obs.get("trap_reason") == trap_reason or trap_reason in text or "memory access out of bounds" in text
            )

        matches = matches_boundary(original_obs) and matches_boundary(metered_obs)
        memory_boundary = dimension(
            "pass" if matches else "fail",
            "original and metered modules report the expected memory trap" if matches else "expected memory trap differs",
            expected_trap=trap_reason,
        )

    if not vector.get("trap"):
        trap_status = "not_applicable"
        trap_reason = "the selected vector completes and does not target trap semantics"
    elif runtime == "wasm5":
        trap_status = "not_comparable"
        trap_reason = "process-per-call cannot read the trapped instance status"
    elif metered_obs.get("class") == "guest_trap":
        trap_status = "pass"
        trap_reason = "metered trap classifies as guest_trap on the same instance; the unmetered trap outcome agrees"
    else:
        trap_status = "fail"
        trap_reason = "expected guest_trap classification was not observed"

    within_bound = None
    if runtime == "wasm5":
        resource_status = "not_comparable"
        resource_reason = "process-per-call has no pre-execution budget or post-call ledger"
        ledger_ok = None
    else:
        before = metered_obs.get("fuelBefore")
        after = metered_obs.get("fuelAfter")
        used = metered_obs.get("fuelUsed")
        try:
            ledger_ok = (
                metered_obs.get("budgetSet") is True
                and before is not None and after is not None and used is not None
                and int(used) == int(before) - int(after)
                and int(used) >= 0
            )
        except (TypeError, ValueError):
            ledger_ok = False
        within_bound = None
        if ledger_ok and bound.get("result") == "Bounded" and not vector.get("trap"):
            within_bound = int(used) <= int(bound["bound"])
        elif ledger_ok and bound.get("result") == "Unbounded":
            within_bound = "not_comparable"
        resource_status = "pass" if ledger_ok and within_bound is not False else "fail"
        resource_reason = "same-instance budget and ledger close" if resource_status == "pass" else "budget/ledger missing, inconsistent, or above a bounded claim"

    if vector.get("trap"):
        performance = {
            "status": "not_applicable",
            "reason": "the selected vector intentionally traps; no throughput claim is made",
        }
    else:
        perf = measure_performance(runtime, tool, original, metered, vector, fuel, perf_runs)
        performance = {
            "status": "pass" if not perf["errors"] else "fail",
            "reason": "timing samples completed with expected semantics" if not perf["errors"] else "a timing sample changed semantics",
            "measurement": perf,
        }

    return {
        "runtime": runtime,
        "adapter_capability": adapter,
        "observation_stage": stage,
        "original": original_obs,
        "metered": metered_obs,
        "dimensions": {
            "memory_boundary": memory_boundary,
            "control_flow": dimension(control_status, "selected branch/call/loop path matches the expected outcome" if control_status == "pass" else "selected path outcome differs"),
            "trap_semantics": dimension(trap_status, trap_reason),
            "resource_metering": dimension(resource_status, resource_reason, ledger_consistent=ledger_ok, static_bound=bound, within_static_bound=within_bound),
            "performance": performance,
            "differential_testing": dimension(differential_status, "original and metered outcomes agree within this runtime/stage" if differential_status == "pass" else "original and metered outcomes differ"),
        },
    }


def process_case(
    spec: CaseSpec,
    root: Path,
    work: Path,
    cli: str,
    tools: dict[str, str | None],
    fuel: int,
    perf_runs: int,
    *,
    prepared: tuple[Path, dict[str, Any]] | None = None,
) -> dict[str, Any]:
    if prepared is None:
        original, build, build_error = prepare_artifact(spec, root, work, tools)
    else:
        original, build = prepared
        build_error = None
    case: dict[str, Any] = {
        "id": spec.case_id,
        "new": spec.new,
        "upstream": spec.upstream,
        "origin": spec.origin,
        "version": spec.version,
        "license": spec.license,
        "source_path": spec.source_path,
        "source_sha256": spec.source_sha256,
        "original_sha256": spec.artifact_sha256,
        "bytes": None,
        "feature_profile": "unknown",
        "feature_profile_detail": {"profile_id": "unknown", "observed": [], "unsupported_detected": []},
        "expected": expected_summary(spec),
        "expected_execution": spec.vector,
        "build": build,
        "inspect": None,
        "instrument": None,
        "verify": None,
        "analysis": None,
        "observations": {},
        "disposition": "regression",
        "error_code": build_error.code if build_error else None,
        "error": build_error.message if build_error else None,
    }
    if build_error:
        case["dimensions"] = {
            name: dimension("fail" if name == "binary_validation" else "not_executed", build_error.message)
            for name in DIMENSIONS
        }
        return case

    assert original is not None
    data = original.read_bytes()
    case["bytes"] = len(data)
    case["original_sha256"] = sha256_bytes(data)
    profile, profile_error = profile_for(original, tools.get("wasm-tools"))
    case["feature_profile"] = profile["profile_id"]
    case["feature_profile_detail"] = profile
    original_validation = validate_binary(original, tools.get("wasm-tools"))
    case["external_validation"] = {
        "original": original_validation,
        "metered": None,
        "expected_original_rejection": spec.expected_external_error,
    }

    inspect = run_command([cli, "inspect", str(original)])
    case["inspect"] = {"returncode": inspect.returncode, "stdout": inspect.stdout.strip(), "stderr": inspect.stderr.strip()}
    declared_match = False
    if spec.declared and inspect.returncode == 2 and "LF-E002" in inspect.output and re.search(spec.declared["pattern"], inspect.output):
        declared_match = True

    original_diagnostic = original_validation["diagnostic"]
    if spec.expected_external_error:
        external_matches = original_validation["accepted"] is False and spec.expected_external_error in original_diagnostic
    else:
        external_matches = original_validation["accepted"] is True
    if not external_matches or (spec.declared and not declared_match):
        message = (f"external validator outcome differs from expectation: {original_diagnostic or 'module accepted'}"
                   if not external_matches else f"expected pinned LF-E002 rejection: {spec.declared['reason']}")
        case["error_code"] = "CORPUS-VALIDATION-EXPECTATION"
        case["error"] = message
        case["dimensions"] = {
            name: dimension("fail" if name == "binary_validation" else "not_executed", message)
            for name in DIMENSIONS
        }
        return case

    if declared_match:
        case["disposition"] = "declared-unsupported"
        case["error_code"] = "LF-E002"
        case["error"] = first_line(inspect.output)
        case["dimensions"] = {
            name: dimension("unsupported", spec.declared["reason"], observed_error=first_line(inspect.output))
            for name in DIMENSIONS
        }
        return case

    if inspect.returncode != 0:
        code = profile_error.code if profile_error else stable_error_code(inspect.output, "CORPUS-INSPECT")
        message = first_line(inspect.output) or (profile_error.message if profile_error else "inspect failed")
        case["error_code"] = code
        case["error"] = message
        case["dimensions"] = {
            name: dimension("fail" if name == "binary_validation" else "not_executed", message)
            for name in DIMENSIONS
        }
        return case

    metered = case_directory(work, spec) / "metered.wasm"
    instrument = run_command([cli, "instrument", str(original), "-o", str(metered), "--cert", "off"])
    case["instrument"] = {"returncode": instrument.returncode, "stdout": instrument.stdout.strip(), "stderr": instrument.stderr.strip(), "wall_ms": instrument.wall_ms}
    if instrument.returncode != 0 or not metered.is_file():
        code = stable_error_code(instrument.output, "CORPUS-INSTRUMENT")
        message = first_line(instrument.output) or "instrument produced no module"
        case["error_code"] = code
        case["error"] = message
        case["dimensions"] = {
            name: dimension("fail" if name == "binary_validation" else "not_executed", message)
            for name in DIMENSIONS
        }
        return case

    verify = run_command([cli, "verify", str(metered), "--original", str(original)])
    case["verify"] = {"returncode": verify.returncode, "stdout": verify.stdout.strip(), "stderr": verify.stderr.strip(), "wall_ms": verify.wall_ms}
    if verify.returncode != 0:
        code = stable_error_code(verify.output, "CORPUS-VERIFY")
        message = first_line(verify.output) or "verify failed"
        case["error_code"] = code
        case["error"] = message
        case["dimensions"] = {
            name: dimension("fail" if name == "binary_validation" else "not_executed", message)
            for name in DIMENSIONS
        }
        return case

    if original_validation["accepted"]:
        metered_validation = validate_binary(metered, tools.get("wasm-tools"))
        case["external_validation"]["metered"] = metered_validation
        if metered_validation["accepted"] is not True:
            reason = metered_validation["diagnostic"] or "external validator rejected the metered module"
            case["error_code"] = "CORPUS-METERED-VALIDATION"
            case["error"] = reason
            case["dimensions"] = {
                name: dimension("fail" if name == "binary_validation" else "not_executed", reason)
                for name in DIMENSIONS
            }
            return case

    case["disposition"] = "ok"
    case["dimensions"] = {
        "binary_validation": dimension(
            "pass",
            ("pinned invalid-input diagnostic observed; LIWENFuel structural checks passed"
             if spec.expected_external_error else
             "internal structural checks and external validation of original and metered modules passed"),
            inspect_returncode=inspect.returncode,
            instrument_returncode=instrument.returncode,
            verify_returncode=verify.returncode,
            metered_sha256=sha256_file(metered),
            metered_bytes=metered.stat().st_size,
        ),
    }
    for name in DIMENSIONS[1:]:
        case["dimensions"][name] = dimension("not_executed", "no declared deterministic execution vector")

    if profile_error:
        case["dimensions"]["binary_validation"] = dimension("fail", profile_error.message)
        case["disposition"] = "regression"
        case["error_code"] = profile_error.code
        case["error"] = profile_error.message
        return case

    if spec.vector:
        bound_result = run_command([cli, "bound", str(original), "--export", spec.vector["invoke"], "--json"])
        bound_error: str | None = None
        try:
            bound = json.loads(bound_result.stdout)
            if not isinstance(bound, dict) or bound.get("result") not in {"Bounded", "Unbounded"}:
                raise ValueError("bound report has an invalid result")
            if bound["result"] == "Bounded":
                value = bound.get("bound")
                if not isinstance(value, int) or isinstance(value, bool) or value < 0:
                    raise ValueError("bounded report has an invalid bound")
        except (json.JSONDecodeError, ValueError) as exc:
            bound = {"result": "Unbounded", "reason": "bound report unavailable"}
            bound_error = f"invalid bound report: {exc}"
        if bound_result.returncode != 0:
            bound_error = first_line(bound_result.output) or "bound failed"
        case["analysis"] = {
            "returncode": bound_result.returncode,
            "wall_ms": bound_result.wall_ms,
            "report": bound,
            "stderr": bound_result.stderr.strip(),
        }
        if bound_error:
            case["dimensions"]["resource_metering"] = dimension("fail", bound_error)
            case["disposition"] = "regression"
            case["error_code"] = stable_error_code(bound_result.output, "CORPUS-BOUND")
            case["error"] = bound_error
            return case

        for runtime, tool_key in (("v8", "node"), ("wasm5", "wasm5")):
            tool = tools.get(tool_key)
            if not tool:
                case["observations"][runtime] = {
                    "runtime": runtime,
                    "adapter_capability": "same_instance" if runtime == "v8" else "process_per_call",
                    "observation_stage": "same_instance_post_call" if runtime == "v8" else "process_exit",
                    "dimensions": {
                        name: dimension("not_executed", f"{runtime} is not configured")
                        for name in DIMENSIONS[1:]
                    },
                }
                continue
            observation = evaluate_runtime(runtime, tool, original, metered, spec.vector, bound, fuel, perf_runs)
            case["observations"][runtime] = observation
            if any(item["status"] == "fail" for item in observation["dimensions"].values()):
                case["disposition"] = "regression"
                case["error_code"] = case["error_code"] or "CORPUS-RUNTIME"
                failures = [name for name, item in observation["dimensions"].items() if item["status"] == "fail"]
                case["error"] = f"{runtime} failed: {', '.join(failures)}"

        for name in DIMENSIONS[1:]:
            statuses = [obs["dimensions"][name]["status"] for obs in case["observations"].values()]
            status = aggregate_status(statuses)
            case["dimensions"][name] = dimension(
                status,
                "aggregated across available runtime/stage observations",
                by_runtime={runtime: obs["dimensions"][name] for runtime, obs in case["observations"].items()},
            )
    return case


def build_matrix(cases: list[dict[str, Any]]) -> list[dict[str, Any]]:
    stages = (
        ("liwenfuel", "static", "instrument_verify", ("binary_validation",)),
        ("v8", "same_instance", "same_instance_post_call", DIMENSIONS[1:]),
        ("wasm5", "process_per_call", "process_exit", DIMENSIONS[1:]),
    )
    matrix: list[dict[str, Any]] = []
    for runtime, adapter, stage, applicable in stages:
        dimensions: dict[str, Any] = {}
        for name in DIMENSIONS:
            if name not in applicable:
                dimensions[name] = status_counts(["not_applicable"] * len(cases))
                continue
            statuses: list[str] = []
            for case in cases:
                if case["disposition"] == "declared-unsupported":
                    statuses.append("unsupported")
                elif runtime == "liwenfuel":
                    statuses.append(case["dimensions"][name]["status"])
                else:
                    statuses.append(case["observations"].get(runtime, {}).get("dimensions", {}).get(name, {}).get("status", "not_executed"))
            dimensions[name] = status_counts(statuses)
        matrix.append({
            "runtime": runtime,
            "adapter_capability": adapter,
            "observation_stage": stage,
            "case_count": len(cases),
            "dimensions": dimensions,
        })
    return matrix


def build_comparability(cases: list[dict[str, Any]]) -> dict[str, Any]:
    completed = 0
    completed_pass = 0
    traps = 0
    ledgers = 0
    for case in cases:
        if not case.get("expected_execution"):
            continue
        v8 = case["observations"].get("v8", {})
        w5 = case["observations"].get("wasm5", {})
        if not v8.get("dimensions") or not w5.get("dimensions"):
            continue
        if case["expected_execution"].get("trap"):
            traps += 1
        else:
            completed += 1
            if v8["dimensions"]["differential_testing"]["status"] == "pass" and w5["dimensions"]["differential_testing"]["status"] == "pass":
                completed_pass += 1
        if v8["dimensions"]["resource_metering"]["status"] == "pass":
            ledgers += 1
    return {
        "cross_runtime_return_values": {
            "status": "pass" if completed and completed_pass == completed else "fail" if completed else "not_comparable",
            "passed": completed_pass,
            "denominator": completed,
            "reason": "only completed scalar/void outcomes with the same invocation and arguments are compared",
        },
        "cross_runtime_trap_classification": {
            "status": "not_comparable",
            "passed": 0,
            "denominator": 0,
            "observed_trap_vectors": traps,
            "reason": "same_instance_post_call can classify traps; process_exit cannot",
        },
        "cross_runtime_fuel_ledger": {
            "status": "not_comparable",
            "passed": 0,
            "denominator": 0,
            "observed_v8_ledgers": ledgers,
            "reason": "wasm5 process-per-call exposes no post-call ledger",
        },
    }


def markdown_cell(value: Any) -> str:
    return str(value).replace("|", "\\|").replace("\n", " ")


def compact_counts(counts: dict[str, Any]) -> str:
    parts = [f"{name}={counts[name]}" for name in STATUSES if counts.get(name)]
    return "; ".join(parts) if parts else "—"


def render_markdown(report: dict[str, Any]) -> str:
    summary = report["summary"]
    tools = report["environment"]["tools"]
    lines = [
        "# MWCBS 语料实测",
        "",
        f"生成时间：`{report['generated_at']}`。本文件由 `script/corpus_report.py` 从同次 JSON 观测生成。",
        "",
        "## 摘要",
        "",
        f"`{summary['stdout']}`",
        "",
        f"原始 28 条保持为 {summary['baseline']['ok']} ok + {summary['baseline']['declared_unsupported']} declared-unsupported；新增 {summary['new_cases']} 条，其中 {summary['new_ok']} 条通过、{summary['new_declared_unsupported']} 条为固定拒绝例。最终 Binary Validation 分母为 {summary['dimensions']['binary_validation']['denominator']}。",
        "",
        "## 资产范围与复现",
        "",
        "- `wasm5/smith` 与 `wasm5/test/simple`：锁定 wasm5 0.1.1 的 28 个原始二进制，逐路径锁定 SHA-256。",
        f"- `wasm5/bench`：同一依赖完整源码树中的 6 个 WAT 基准，用 WABT {markdown_cell(tools['wat2wasm'])} 在临时目录编译。",
        "- `moonbit:example:add3`：真实 `examples/moonbit_add` MoonBit 项目，用锁定 MoonBit 工具链构建 Wasm。",
        f"- `wasm5/spec`：从 wasm5 0.1.1 附带的 WebAssembly 官方 spec 资产抽取首个模块，用 wasm-tools {markdown_cell(tools['wasm-tools'])} 编译；包含 1 个 trap 向量与 1 个 GC 拒绝例。",
        ("- 语料包已通过成员清单和逐文件摘要校验。"
         if "corpus_pack" in report else
         "- 依赖全深度 `.wasm` 清单双向闭合：缺失与意外文件均为空。"),
        "",
        "```sh",
        "sh script/corpus.sh",
        "# 或直接运行报告器",
        "python3 script/corpus_report.py --out _build/evidence/corpus.json",
        "```",
        "",
        "`LIWENFUEL_BIN`、`LIWENFUEL_CORPUS_REPORT`、`LIWENFUEL_CORPUS_MIN`、",
        "`LIWENFUEL_WASM5`、`LIWENFUEL_CORPUS_PERF_RUNS` 可覆盖默认值。",
        "",
        "## 七维状态",
        "",
        "| 维度 | pass | fail | not_executed | not_applicable | unsupported | not_comparable | 执行数 | 未执行数 | 排除数 | 分母 |",
        "| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |",
    ]
    if "corpus_pack" in report:
        lines[6:6] = [f"语料包 SHA-256：`{report['corpus_pack']['archive_sha256']}`。", ""]
    for name in DIMENSIONS:
        counts = summary["dimensions"][name]
        lines.append(
            f"| {name} | {counts['pass']} | {counts['fail']} | {counts['not_executed']} | "
            f"{counts['not_applicable']} | {counts['unsupported']} | {counts['not_comparable']} | "
            f"{counts['executed']} | {counts['not_executed']} | {counts['excluded']} | {counts['denominator']} |"
        )
    lines.extend([
        "",
        "## Feature Profile",
        "",
        "| Feature Profile | 维度 | 状态计数 | 分母 |",
        "| --- | --- | --- | ---: |",
    ])
    for profile, dimensions in report["by_profile"].items():
        for name, counts in dimensions.items():
            lines.append(f"| {markdown_cell(profile)} | {name} | {markdown_cell(compact_counts(counts))} | {counts['denominator']} |")
    performance = report["performance"]
    lines.extend([
        "",
        "## 性能样本",
        "",
        f"峰值 RSS 采样方式为 `{performance['peak_rss_method'] or 'unavailable'}`。运行时耗时覆盖进程启动、实例化和调用。",
        "",
        "| Runtime | 制品 | 规模 | 工作负载 | 模块字节数 | 耗时样本 | p50 (ms) | p95 (ms) | RSS 样本 | 峰值 RSS (B) |",
        "| --- | --- | --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |",
    ])
    for item in performance["runtime"]:
        sizes = ", ".join(str(size) for size in item["module_bytes"])
        lines.append(
            f"| {item['runtime']} | {item['artifact']} | {item['size_band']} | {markdown_cell(item['workload'])} | "
            f"{sizes} | {item['sample_count']} | {item['median_ms']:.2f} | {item['p95_ms']:.2f} | "
            f"{item['rss_sample_count']} | {item['peak_rss_bytes'] or '—'} |"
        )
    lines.extend([
        "",
        "| CLI 阶段 | 原始模块规模 | 工作负载 | 耗时样本 | p50 (ms) | p95 (ms) |",
        "| --- | --- | --- | ---: | ---: | ---: |",
    ])
    for item in performance["cli_stages"]:
        lines.append(
            f"| {item['stage']} | {item['size_band']} | {markdown_cell(item['workload'])} | "
            f"{item['sample_count']} | {item['median_ms']:.2f} | {item['p95_ms']:.2f} |"
        )
    lines.extend([
        "",
        "`pass`/`fail` 是实测并进入分母；`not_executed`、`not_applicable`、`unsupported`、`not_comparable` 都不进入通过分母。案例级聚合先保留任一 `fail`，否则保留可比运行时的 `pass`；矩阵逐单元格保留 `not_comparable`。Performance 的 pass 只表示采样完成且语义不变，不表示达到性能目标。",
        "",
        "## runtime / adapter / observation_stage 矩阵",
        "",
        "| runtime | adapter_capability | observation_stage | 维度 | 状态计数 | 分母 |",
        "| --- | --- | --- | --- | --- | ---: |",
    ])
    for row in report["matrix"]:
        for name in DIMENSIONS:
            counts = row["dimensions"][name]
            lines.append(
                f"| {row['runtime']} | {row['adapter_capability']} | {row['observation_stage']} | "
                f"{name} | {markdown_cell(compact_counts(counts))} | {counts['denominator']} |"
            )
    lines.extend([
        "",
        "跨运行时比较：",
        "",
    ])
    for name, item in report["comparability"].items():
        lines.append(f"- `{name}`：{item['status']}，passed={item['passed']}，denominator={item['denominator']}；{item['reason']}。")
    lines.extend([
        "",
        "## 逐条来源与摘要",
        "",
        "| case | source_path | upstream / version / license | original SHA256 | bytes | Feature Profile | expected | disposition |",
        "| --- | --- | --- | --- | ---: | --- | --- | --- |",
    ])
    for case in report["cases"]:
        upstream = f"{case['upstream']} / {case['version']} / {case['license']}"
        lines.append(
            f"| {markdown_cell(case['id'])} | `{markdown_cell(case['source_path'])}` | {markdown_cell(upstream)} | "
            f"`{case['original_sha256']}` | {case['bytes'] if case['bytes'] is not None else '—'} | "
            f"{markdown_cell(case['feature_profile'])} | {markdown_cell(case['expected'])} | {case['disposition']} |"
        )
    lines.extend([
        "",
        "## 逐条结果",
        "",
        "| case | " + " | ".join(DIMENSIONS) + " |",
        "| " + " | ".join("---" for _ in range(len(DIMENSIONS) + 1)) + " |",
    ])
    for case in report["cases"]:
        lines.append("| " + markdown_cell(case["id"]) + " | " + " | ".join(case["dimensions"][name]["status"] for name in DIMENSIONS) + " |")
    lines.extend([
        "",
        "## wasm-tools 外部验证",
        "",
        "| case | 原始模块 | 插桩模块 |",
        "| --- | --- | --- |",
    ])
    for case in report["cases"]:
        external = case.get("external_validation", {})
        cells = []
        for target in ("original", "metered"):
            outcome = external.get(target) or {}
            if outcome.get("accepted") is True:
                cells.append("pass")
            elif outcome.get("accepted") is False:
                cells.append(markdown_cell(outcome["diagnostic"]))
            else:
                cells.append("not_executed")
        lines.append(f"| {markdown_cell(case['id'])} | {' | '.join(cells)} |")
    lines.extend([
        "",
        "## 固定回归资产",
        "",
        "| case | source_path | 原因 | 稳定错误码 | 当次观测 |",
        "| --- | --- | --- | --- | --- |",
    ])
    for asset in report["regression_assets"]:
        lines.append(
            f"| {markdown_cell(asset['id'])} | `{markdown_cell(asset['source_path'])}` | "
            f"{markdown_cell(asset['reason'])} | {asset['error_code']} | {markdown_cell(asset['observed'])} |"
        )
    lines.extend([
        "",
        "只有表中三例接受 `LF-E002`；错误码或原因漂移、其它拒绝、插桩/验证/执行差异都会使 Gate 失败。",
        "",
        "## 工具链与身份",
        "",
        f"- CLI：`{report['environment']['cli']['version']}`，SHA256 `{report['environment']['cli']['sha256']}`。",
        f"- 成本模型：`{report['environment']['cli']['cost_model']}`，rule_id `{report['environment']['cli']['rule_id']}`。",
        f"- MoonBit：`{markdown_cell(tools['moon'])}`。",
        f"- WABT：`{report['environment']['tools']['wat2wasm']}`；wasm-tools：`{report['environment']['tools']['wasm-tools']}`。",
        f"- Node/V8：`{report['environment']['tools']['node']}` / `{report['environment']['tools']['v8']}`；wasm5：`{report['environment']['tools']['wasm5']}`。",
        "",
        "## 中期边界",
        "",
        "本轮形成可继承的公开语料资产，不建设完整 MWCBS 平台。V8 的 `same_instance_post_call` 与 wasm5 的 `process_exit` 不比较 trap 分类和燃料账本；不同 Cost Model 的数值不直接比较。Wasm-GC、Component Model、SIMD、异常处理、多内存、memory64 等仍按当前 Feature Profile 拒绝或未验证，燃料也不替代 CPU、内存或 I/O 的统一度量。",
        "",
    ])
    return "\n".join(lines)


def atomic_write(path: Path, content: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary: str | None = None
    try:
        with tempfile.NamedTemporaryFile("w", encoding="utf-8", dir=path.parent, prefix=path.name + ".", suffix=".tmp", delete=False) as handle:
            temporary = handle.name
            handle.write(content)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(temporary, 0o644)
        os.replace(temporary, path)
        temporary = None
    finally:
        if temporary:
            try:
                os.unlink(temporary)
            except FileNotFoundError:
                pass


def collect_environment(root: Path, cli: Path, tools: dict[str, str | None], started_at: str) -> dict[str, Any]:
    version = run_command([str(cli), "--version"])
    capabilities = run_command([str(cli), "capabilities"])
    try:
        payload = json.loads(capabilities.stdout)
        capability_json = payload if capabilities.returncode == 0 and isinstance(payload, dict) else {}
    except json.JSONDecodeError:
        capability_json = {}

    moon_all = run_command([tools["moon"], "version", "--all"]) if tools.get("moon") else CommandResult(127, "", "not configured")
    wat_version = run_command([tools["wat2wasm"], "--version"]) if tools.get("wat2wasm") else CommandResult(127, "", "not configured")
    wasm_tools_version = run_command([tools["wasm-tools"], "--version"]) if tools.get("wasm-tools") else CommandResult(127, "", "not configured")
    node_version = run_command([tools["node"], "--version"]) if tools.get("node") else CommandResult(127, "", "not configured")
    v8_version = run_command([tools["node"], "-p", "process.versions.v8"]) if tools.get("node") else CommandResult(127, "", "not configured")
    return {
        "started_at": started_at,
        "platform": platform.platform(),
        "machine": platform.machine(),
        "processor": platform.processor() or None,
        "logical_cpus": os.cpu_count(),
        "python": platform.python_version(),
        "cli": {
            "path": path_label(cli, root),
            "version": first_line(version.stdout) or first_line(version.stderr),
            "sha256": sha256_file(cli),
            "cost_model": capability_json.get("cost_model"),
            "rule_id": capability_json.get("rule_id"),
            "rule_sha256": capability_json.get("rule_sha256"),
            "capabilities": capability_json,
        },
        "tools": {
            "moon": moon_all.stdout.strip() or "not configured",
            "wat2wasm": first_line(wat_version.stdout) or "not configured",
            "wasm-tools": first_line(wasm_tools_version.stdout) or "not configured",
            "node": first_line(node_version.stdout) or "not configured",
            "v8": first_line(v8_version.stdout) or "not configured",
            "wasm5": f"SHA-256 {sha256_file(Path(tools['wasm5']))}" if tools.get("wasm5") else "not configured",
        },
        "dependencies": [
            {"name": "moonbitlang/wasm5", "version": "0.1.1", "license": "Apache-2.0", "upstream": WASM5_UPSTREAM},
            {"name": "moonbitlang/x", "version": "0.5.6", "license": "Apache-2.0"},
            {"name": "moonbitlang/async", "version": "0.22.10", "license": "Apache-2.0"},
        ],
    }


def inventory(root: Path, source_root: Path) -> dict[str, Any]:
    expected = set(BASELINE_SHA256)
    found = {
        path.relative_to(root).as_posix()
        for path in source_root.rglob("*.wasm")
        if path.is_file()
    }
    return {
        "scope": "full-depth wasm5 0.1.1 dependency tree",
        "expected": len(expected),
        "found": len(found),
        "missing": sorted(expected - found),
        "unexpected": sorted(found - expected),
        "source_tree_sha256": source_tree_sha256(source_root),
        "closed": expected == found,
    }


def regression_assets(cases: list[dict[str, Any]]) -> list[dict[str, Any]]:
    assets: list[dict[str, Any]] = []
    for case in cases:
        if case["disposition"] != "declared-unsupported":
            continue
        assets.append({
            "id": case["id"],
            "source_path": case["source_path"],
            "original_sha256": case["original_sha256"],
            "reason": case["dimensions"]["binary_validation"]["reason"],
            "error_code": case["error_code"],
            "expected_exit": 2,
            "observed": case["error"],
        })
    return assets


def module_size_band(size: int) -> str:
    if size < 1024:
        return "<1 KiB"
    if size < 65536:
        return "1–<64 KiB"
    return "≥64 KiB"


def performance_summary(cases: list[dict[str, Any]]) -> dict[str, Any]:
    runtime_groups = {}
    stage_groups = {}
    for case in cases:
        if case["bytes"] is None:
            continue
        size_band = module_size_band(case["bytes"])
        workload = case["id"] if case["expected_execution"] else "structural-only"
        for stage in ("instrument", "verify", "analysis"):
            result = case[stage]
            if result and result["returncode"] == 0 and result["wall_ms"] is not None:
                key = ("bound" if stage == "analysis" else stage, size_band, workload)
                stage_groups.setdefault(key, []).append(result["wall_ms"])
        for runtime, observation in case["observations"].items():
            performance = observation["dimensions"]["performance"]
            if performance["status"] != "pass":
                continue
            measurement = performance["measurement"]
            sizes = {
                "original": case["bytes"],
                "metered": case["dimensions"]["binary_validation"]["evidence"]["metered_bytes"],
            }
            for artifact, size in sizes.items():
                key = (runtime, artifact, module_size_band(size), workload)
                bucket = runtime_groups.setdefault(key, {"wall": [], "rss": [], "bytes": []})
                bucket["wall"].extend(measurement["samples_ms"][artifact])
                bucket["rss"].extend(measurement["samples_peak_rss_bytes"][artifact])
                bucket["bytes"].append(size)
    return {
        "runtime": [
            {"runtime": runtime, "artifact": artifact, "size_band": band, "workload": workload,
             "module_bytes": sorted(set(bucket["bytes"])), **timing_stats(bucket["wall"]),
             "peak_rss_bytes": max(bucket["rss"], default=None), "rss_sample_count": len(bucket["rss"])}
            for (runtime, artifact, band, workload), bucket in sorted(runtime_groups.items())
        ],
        "cli_stages": [
            {"stage": stage, "size_band": band, "workload": workload, **timing_stats(wall)}
            for (stage, band, workload), wall in sorted(stage_groups.items())
        ],
        "peak_rss_method": peak_rss_method(),
    }


def run_report(args: argparse.Namespace, root: Path, *, replay=None) -> int:
    started_at = utc_now()
    cli = Path(args.cli)
    if not cli.is_absolute():
        cli = root / cli
    if not cli.is_file() or not os.access(cli, os.X_OK):
        print(f"corpus: missing executable CLI {args.cli}", file=sys.stderr)
        return 1

    tools = {
        "moon": resolve_tool(args.moon, root),
        "wat2wasm": resolve_tool(args.wat2wasm, root),
        "wasm-tools": resolve_tool(args.wasm_tools, root),
        "node": resolve_tool(args.node, root),
        "wasm5": resolve_tool(args.wasm5, root) if args.wasm5 else None,
    }
    environment = collect_environment(root, cli, tools, started_at)
    if replay is not None and any(environment["cli"].get(key) != value for key, value in replay.manifest["rule"].items()):
        print("corpus: CLI cost rule is incompatible with the corpus pack", file=sys.stderr)
        return 1
    inv = inventory(root, root / args.source_root) if replay is None else replay.inventory()
    specs = make_specs()
    cases: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="liwenfuel-corpus-") as temporary:
        work = Path(temporary)
        for spec in specs:
            prepared = replay.materialize(spec, work) if replay is not None else None
            cases.append(process_case(spec, root, work, str(cli), tools, args.fuel, args.perf_runs, prepared=prepared))

    dimensions = {
        name: status_counts(case["dimensions"][name]["status"] for case in cases)
        for name in DIMENSIONS
    }
    profiles = {
        profile: {
            name: status_counts(case["dimensions"][name]["status"] for case in cases if case["feature_profile"] == profile)
            for name in DIMENSIONS
        }
        for profile in sorted({case["feature_profile"] for case in cases})
    }
    baseline = [case for case in cases if not case["new"]]
    new_cases = [case for case in cases if case["new"]]
    baseline_counts = disposition_counts(case["disposition"] for case in baseline)
    new_counts = disposition_counts(case["disposition"] for case in new_cases)
    ok = sum(case["disposition"] == "ok" for case in cases)
    declared = sum(case["disposition"] == "declared-unsupported" for case in cases)
    regression = sum(case["disposition"] == "regression" for case in cases)
    gate_errors: list[str] = []
    if not inv["closed"]:
        gate_errors.append(f"dependency Wasm inventory is not closed: missing={inv['missing']} unexpected={inv['unexpected']}")
    required_tools = tools if replay is None else ("wasm-tools", "node", "wasm5")
    for tool_name in required_tools:
        if not tools[tool_name]:
            gate_errors.append(f"required tool is not configured: {tool_name}")
    if not all(environment["cli"][key] for key in ("version", "cost_model", "rule_id", "rule_sha256")):
        gate_errors.append("CLI identity/capabilities could not be recorded")
    if baseline_counts["ok"] != 25 or baseline_counts["declared_unsupported"] != 3:
        gate_errors.append("the original 25 ok + 3 declared-unsupported baseline changed")
    if new_counts["ok"] < 4:
        gate_errors.append("fewer than four new real modules passed")
    if ok < args.min_total:
        gate_errors.append(f"only {ok} modules instrumented+verified; floor is {args.min_total}")
    if regression:
        gate_errors.append(f"{regression} case regressions")
    stdout = f"corpus: {ok} ok, {declared} declared-unsupported, {regression} regression (total {ok + declared + regression}, floor {args.min_total})"
    report = {
        "schema_version": "mwcb-report-v1",
        "spec": "LFS-1",
        "generated_at": utc_now(),
        "summary": {
            "stdout": stdout,
            "total": ok + declared + regression,
            "case_count": len(cases),
            "ok": ok,
            "declared_unsupported": declared,
            "regression": regression,
            "floor": args.min_total,
            "binary_validation_denominator": dimensions["binary_validation"]["denominator"],
            "new_cases": len(new_cases),
            "new_ok": new_counts["ok"],
            "new_declared_unsupported": new_counts["declared_unsupported"],
            "baseline": {
                "total": len(baseline),
                "ok": baseline_counts["ok"],
                "declared_unsupported": baseline_counts["declared_unsupported"],
                "regression": baseline_counts["regression"],
            },
            "dimensions": dimensions,
        },
        "environment": environment,
        "inventory": inv,
        "cases": cases,
        "matrix": build_matrix(cases),
        "by_profile": profiles,
        "performance": performance_summary(cases),
        "comparability": build_comparability(cases),
        "regression_assets": regression_assets(cases),
        "gate": {"ok": not gate_errors, "errors": gate_errors},
    }
    if replay is not None:
        report["corpus_pack"] = replay.identity()

    out = Path(args.out)
    if not out.is_absolute():
        out = root / out
    markdown = Path(args.markdown) if args.markdown else out.with_suffix(".md")
    if not markdown.is_absolute():
        markdown = root / markdown
    try:
        atomic_write(out, json.dumps(report, ensure_ascii=False, indent=2, sort_keys=False) + "\n")
        atomic_write(markdown, render_markdown(report))
    except OSError as exc:
        print(f"corpus: cannot write report: {exc}", file=sys.stderr)
        return 1

    print(stdout)
    if gate_errors:
        for error in gate_errors:
            print(f"corpus: FAIL {error}", file=sys.stderr)
        return 1
    return 0


class CorpusReportTests(unittest.TestCase):
    def test_extract_first_module_handles_nested_comments_and_strings(self) -> None:
        source = '(; outer (; inner ;) ;)\n(module (data (i32.const 0) ") ;;"))\n(module)'
        module, line = extract_first_module(source)
        self.assertEqual(line, 2)
        self.assertIn('") ;;"', module)
        self.assertNotIn("(module)\n", module)

    def test_feature_profile_separates_bulk_memory_and_gc(self) -> None:
        profile = detect_feature_profile('(module (memory 1) (func memory.fill memory.copy (type (array i32))))')
        self.assertIn("bulk-memory", profile["observed"])
        self.assertIn("gc", profile["unsupported_detected"])
        self.assertIn("+unsupported:gc", profile["profile_id"])

    def test_wasm5_requires_a_known_trap_marker(self) -> None:
        vector = {"invoke": "run", "args": [], "types": []}
        with mock.patch(__name__ + ".run_command", return_value=CommandResult(1, "", "module load failed")):
            failed = run_wasm5("wasm5", Path("module.wasm"), vector)
        self.assertFalse(failed["trapped"])
        self.assertTrue(failed["execution_error"])
        self.assertFalse(failed["ok"])
        with mock.patch(__name__ + ".run_command", return_value=CommandResult(1, "", "Unreachable")):
            trapped = run_wasm5("wasm5", Path("module.wasm"), vector)
        self.assertTrue(trapped["trapped"])
        self.assertFalse(trapped["execution_error"])
        self.assertTrue(trapped["ok"])

    def test_feature_profile_counts_memory_definitions_not_exports_or_strings(self) -> None:
        single = '(module (memory 1) (export "mem" (memory 0)) (data (memory 0) (i32.const 0) "v128 i32.add"))'
        profile = detect_feature_profile(single)
        self.assertNotIn("multi-memory", profile["unsupported_detected"])
        self.assertNotIn("simd", profile["unsupported_detected"])
        multiple = detect_feature_profile('(module (import "m" "mem" (memory 1)) (memory 1))')
        self.assertIn("multi-memory", multiple["unsupported_detected"])

    def test_only_pass_and_fail_enter_denominator(self) -> None:
        counts = status_counts(["pass", "fail", "not_executed", "not_applicable", "unsupported", "not_comparable"])
        self.assertEqual(counts["denominator"], 2)
        self.assertEqual(counts["executed"], 2)
        self.assertEqual(counts["excluded"], 3)

    def test_aggregate_prefers_failure_then_pass(self) -> None:
        self.assertEqual(aggregate_status(["pass", "not_comparable"]), "pass")
        self.assertEqual(aggregate_status(["pass", "fail"]), "fail")
        self.assertEqual(aggregate_status(["not_comparable", "not_comparable"]), "not_comparable")

    def test_trap_classification_uses_the_metered_same_instance(self) -> None:
        original = {
            "ok": True, "trapped": True, "result": None,
            "class": "unclassified_trap", "status": None,
        }
        metered = {
            "ok": True, "trapped": True, "result": None,
            "class": "guest_trap", "status": 0, "budgetSet": True,
            "fuelBefore": "100", "fuelAfter": "99", "fuelUsed": "1",
        }
        process_trap = {
            "ok": True, "trapped": True, "result": None,
            "class": "unclassified_trap",
        }
        vector = {"invoke": "trap", "args": [], "types": [], "trap": True}
        with tempfile.TemporaryDirectory(prefix="corpus-test-") as temporary:
            artifact = Path(temporary) / "module.wasm"
            artifact.write_bytes(b"not executed by mocked adapters")
            with mock.patch(__name__ + ".run_v8", side_effect=[original, metered]), \
                 mock.patch(__name__ + ".run_wasm5", return_value=process_trap):
                v8 = evaluate_runtime("v8", "node", artifact, artifact, vector, {"result": "Bounded", "bound": 1}, 100, 1)
                wasm5 = evaluate_runtime("wasm5", "wasm5", artifact, artifact, vector, {"result": "Bounded", "bound": 1}, 100, 1)
        self.assertEqual(v8["dimensions"]["trap_semantics"]["status"], "pass")
        self.assertEqual(v8["dimensions"]["differential_testing"]["status"], "pass")
        self.assertEqual(wasm5["dimensions"]["trap_semantics"]["status"], "not_comparable")
        self.assertEqual(wasm5["dimensions"]["resource_metering"]["status"], "not_comparable")

    def test_declared_rejections_are_exact(self) -> None:
        spec = next(item for item in make_specs() if item.source_path.endswith("coverage_valtypes.wasm"))
        self.assertTrue(spec.declared)
        self.assertRegex("LF-E002 GC (rec group) (at byte 0x1)", spec.declared["pattern"])
        self.assertNotRegex("LF-E002 GC instruction", spec.declared["pattern"])
        reference = next(item for item in make_specs() if item.source_path.endswith("coverage_reference.wasm"))
        self.assertTrue(reference.declared)
        self.assertRegex("LF-E002 GC (any heap type) (at byte 0x25)", reference.declared["pattern"])
        type_rec = next(item for item in make_specs() if item.source_path.endswith("type-rec.wast"))
        self.assertTrue(type_rec.declared)
        self.assertRegex("LF-E002 GC (ref type) (at byte 0xd)", type_rec.declared["pattern"])
        self.assertNotRegex("LF-E002 value type 0x64", type_rec.declared["pattern"])

    def test_corpus_includes_memory_boundary_vector(self) -> None:
        specs = make_specs()
        self.assertEqual(len(specs), 38)
        self.assertEqual(len([item for item in specs if item.new]), 10)
        self.assertEqual(len(BASELINE_SHA256), 28)
        boundary = next(item for item in specs if item.case_id == "wasm5:bench:matmul.boundary")
        self.assertEqual(boundary.vector["trap_reason"], "out of bounds memory access")
        example = next(item for item in specs if item.case_id == "moonbit:example:add3")
        self.assertEqual(example.version, "0.2.0")


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=os.environ.get("LIWENFUEL_ROOT", "."))
    parser.add_argument("--cli", default=os.environ.get("LIWENFUEL_BIN", "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe"))
    parser.add_argument("--out", default=os.environ.get("LIWENFUEL_CORPUS_REPORT", "_build/evidence/corpus.json"))
    parser.add_argument("--markdown", default=os.environ.get("LIWENFUEL_CORPUS_MARKDOWN"))
    parser.add_argument("--min-total", type=int, default=int(os.environ.get("LIWENFUEL_CORPUS_MIN", "32")))
    parser.add_argument("--perf-runs", type=int, default=int(os.environ.get("LIWENFUEL_CORPUS_PERF_RUNS", "5")))
    parser.add_argument("--fuel", type=int, default=int(os.environ.get("LIWENFUEL_CORPUS_FUEL", "100000000")))
    parser.add_argument("--source-root", default=os.environ.get("LIWENFUEL_CORPUS_SOURCE_ROOT", ".mooncakes/moonbitlang/wasm5"))
    parser.add_argument("--moon", default=os.environ.get("MOON", "moon"))
    parser.add_argument("--wat2wasm", default=os.environ.get("WAT2WASM", "wat2wasm"))
    parser.add_argument("--wasm-tools", default=(os.environ.get("WASM_TOOLS") or "wasm-tools"))
    parser.add_argument("--node", default=os.environ.get("NODE", "node"))
    parser.add_argument("--wasm5", default=os.environ.get("LIWENFUEL_WASM5", "_build/wasm5/wasm5"))
    parser.add_argument("--self-test", action="store_true")
    return parser


def main() -> int:
    parser = build_parser()
    args = parser.parse_args()
    if args.self_test:
        suite = unittest.defaultTestLoader.loadTestsFromTestCase(CorpusReportTests)
        result = unittest.TextTestRunner(verbosity=2).run(suite)
        print(f"corpus-report: {result.testsRun} unit tests, {len(result.failures)} failures, {len(result.errors)} errors")
        return 0 if result.wasSuccessful() else 1
    if args.perf_runs < 1 or args.perf_runs > 100:
        parser.error("--perf-runs must be between 1 and 100")
    if args.fuel < 0:
        parser.error("--fuel must be non-negative")
    root = Path(args.root).resolve()
    return run_report(args, root)


if __name__ == "__main__":
    raise SystemExit(main())
