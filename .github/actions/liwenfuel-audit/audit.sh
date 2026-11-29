#!/bin/sh
# LIWENFuel consumer audit: bound, instrument and independently verify a module.
# Every invocation owns a fresh run directory and atomically publishes its summary.
set -eu
exec python3 - "$@" <<'PY'
import hashlib
import json
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

STAGES = ("arguments", "preflight", "bound", "instrument", "verify", "decision", "complete")
SHA256 = re.compile(r"[0-9a-f]{64}")
MAX_I64_TEXT = "9223372036854775807"


def parse_budget(text):
    if not text.isascii() or not text.isdigit() or len(text) > 19:
        return None
    if len(text) == 19 and text > MAX_I64_TEXT:
        return None
    return int(text)


values = {
    "module": "",
    "export": "",
    "budget": "",
    "cli": os.environ.get("LIWENFUEL_BIN", "liwenfuel"),
    "out": "liwenfuel-audit",
    "run_id_file": os.environ.get("LIWENFUEL_AUDIT_RUN_ID_FILE", ""),
}
argument_errors = []
argv = sys.argv[1:]
i = 0
while i < len(argv):
    option = argv[i]
    if option not in {f"--{name}" for name in values}:
        argument_errors.append(f"unknown argument: {option}")
        i += 1
        continue
    name = option[2:]
    if i + 1 >= len(argv) or argv[i + 1].startswith("--"):
        argument_errors.append(f"missing value for {option}")
        i += 1
        continue
    values[name] = argv[i + 1]
    i += 2

out = Path(values["out"]).expanduser()
if not values["out"]:
    out = Path("liwenfuel-audit")
    argument_errors.append("--out must not be empty")
try:
    out = out.resolve()
    (out / "runs").mkdir(parents=True, exist_ok=True)
    if not stat.S_ISDIR((out / "runs").lstat().st_mode):
        raise ValueError("runs path is not a real directory")
    run_dir = Path(tempfile.mkdtemp(prefix="run-", dir=out / "runs"))
except (OSError, RuntimeError, ValueError) as error:
    print(f"audit: cannot create report directory: {error}", file=sys.stderr)
    sys.exit(1)

state = {
    "schema_version": "audit-v1",
    "run_id": run_dir.name,
    "run_dir": run_dir.relative_to(out).as_posix(),
    "stage": "arguments",
    "module": values["module"],
    "module_sha256": None,
    "metered_sha256": None,
    "metered_bytes": None,
    "export": values["export"],
    "budget": None,
    "bound": None,
    "verification_ok": False,
    "decision": "fail",
    "problems": list(argument_errors),
    "commands": {
        name: {"status": "not_run", "exit_code": None}
        for name in ("bound", "instrument", "verify")
    },
    "artifacts": {},
}
private_workspace = None
snapshot_fd = None
snapshot_path = None
snapshot_argument = None
metered_fd = None
metered_path = None
metered_argument = None
metered_sha256 = None
metered_size = None
command_reports = {}
command_diagnostics = {}


def atomic_write_bytes(path, data):
    descriptor, temporary = tempfile.mkstemp(prefix=".audit-", dir=path.parent)
    try:
        with os.fdopen(descriptor, "wb") as handle:
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.lexists(temporary):
            os.unlink(temporary)


def atomic_write(path, text):
    atomic_write_bytes(path, text.encode("utf-8"))


def read_regular(path):
    descriptor = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        if not stat.S_ISREG(os.fstat(descriptor).st_mode):
            raise ValueError("not a regular file")
        with os.fdopen(descriptor, "rb", closefd=False) as handle:
            return handle.read()
    finally:
        os.close(descriptor)


def open_report(path):
    descriptor = os.open(path, os.O_RDWR | os.O_CREAT | os.O_TRUNC | os.O_NOFOLLOW, 0o600)
    try:
        if not stat.S_ISREG(os.fstat(descriptor).st_mode):
            raise ValueError("not a regular file")
        return os.fdopen(descriptor, "w+b")
    except Exception:
        os.close(descriptor)
        raise


def hash_descriptor(descriptor):
    digest = hashlib.sha256()
    offset = 0
    while True:
        chunk = os.pread(descriptor, 1024 * 1024, offset)
        if not chunk:
            break
        digest.update(chunk)
        offset += len(chunk)
    return digest.hexdigest(), offset


def hash_file(path):
    descriptor = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        if not stat.S_ISREG(os.fstat(descriptor).st_mode):
            raise ValueError("not a regular file")
        return hash_descriptor(descriptor)
    finally:
        os.close(descriptor)


def same_file(descriptor, path):
    opened = os.fstat(descriptor)
    named = path.lstat()
    return stat.S_ISREG(named.st_mode) and (opened.st_dev, opened.st_ino) == (named.st_dev, named.st_ino)


def archive_descriptor(descriptor, path, expected_sha256, expected_size):
    output, temporary = tempfile.mkstemp(prefix=".audit-", dir=path.parent)
    try:
        offset = 0
        with os.fdopen(output, "wb") as handle:
            while offset < expected_size:
                chunk = os.pread(descriptor, 1024 * 1024, offset)
                if not chunk:
                    raise ValueError("source file ended during archival")
                handle.write(chunk)
                offset += len(chunk)
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(temporary, path)
    finally:
        if os.path.lexists(temporary):
            os.unlink(temporary)
    actual_sha256, actual_size = hash_file(path)
    if actual_sha256 != expected_sha256 or actual_size != expected_size:
        raise ValueError("archived file does not match its verified source")


def is_regular(path):
    try:
        return stat.S_ISREG(path.lstat().st_mode)
    except OSError:
        return False


def publish():
    state["artifacts"] = {
        name: path.relative_to(out).as_posix()
        for name, path in (
            ("bound", run_dir / "bound.json"),
            ("instrument", run_dir / "instrument.json"),
            ("metered_module", run_dir / "module.metered.wasm"),
            ("verify", run_dir / "verify.json"),
        )
        if (name == "metered_module" or name in command_reports) and is_regular(path)
    }
    text = json.dumps(state, ensure_ascii=False, indent=2) + "\n"
    atomic_write(run_dir / "audit-summary.json", text)
    atomic_write(out / "audit-summary.json", text)


def snapshot_unchanged():
    if snapshot_fd is None or snapshot_path is None:
        return False
    try:
        if not stat.S_ISREG(os.fstat(snapshot_fd).st_mode) or not same_file(snapshot_fd, snapshot_path):
            return False
        digest, size = hash_descriptor(snapshot_fd)
        return digest == state["module_sha256"] and size == len(module_bytes)
    except OSError:
        return False


def metered_unchanged():
    if metered_fd is None or metered_path is None:
        return False
    try:
        if not stat.S_ISREG(os.fstat(metered_fd).st_mode) or not same_file(metered_fd, metered_path):
            return False
        digest, size = hash_descriptor(metered_fd)
        return digest == metered_sha256 and size == metered_size
    except OSError:
        return False


def require_snapshot(label):
    if snapshot_unchanged():
        return True
    state["problems"].append(f"original module snapshot changed {label}")
    return False


def require_metered(label):
    if metered_unchanged():
        return True
    state["problems"].append(f"metered module changed {label}")
    return False


def read_report(name):
    data = command_reports.get(name)
    if data is None:
        state["problems"].append(f"{name} report is missing or invalid: no captured report")
        return None
    try:
        document = json.loads(data.decode("utf-8"))
    except (UnicodeError, json.JSONDecodeError) as error:
        state["problems"].append(f"{name} report is missing or invalid: {error}")
        return None
    if not isinstance(document, dict):
        state["problems"].append(f"{name} report must be a JSON object")
        return None
    return document


def require_keys(document, keys, label):
    if set(document) != set(keys):
        state["problems"].append(f"{label} report fields do not match report-v1")
        return False
    return True


def require_int(value, label, minimum=0):
    if type(value) is not int or value < minimum:
        state["problems"].append(f"{label} report has an invalid integer field")
        return False
    return True


def require_string(value, label, pattern=None, nonempty=False):
    if not isinstance(value, str) or (nonempty and not value) or (pattern is not None and pattern.fullmatch(value) is None):
        state["problems"].append(f"{label} report has an invalid string field")
        return False
    return True


def validate_bound(document):
    if not require_keys(document, ("schema_version", "export", "result", "bound", "import_call_cost", "host_work"), "bound"):
        return False
    valid = (
        document.get("schema_version") == "report-v1"
        and document.get("export") == values["export"]
        and document.get("result") == "Bounded"
        and document.get("host_work") == "excluded"
        and type(document.get("bound")) is int
        and document["bound"] >= 0
        and type(document.get("import_call_cost")) is int
        and document["import_call_cost"] >= 0
    )
    if not valid:
        state["problems"].append("bound report does not describe the requested bounded export")
    return valid


def validate_instrument(document):
    keys = ("schema_version", "spec", "tool", "rule_id", "rule_sha256", "policy", "enforcement", "emit", "start_fuel", "input", "output", "plan", "warnings")
    if not require_keys(document, keys, "instrument"):
        return False
    valid = (
        document.get("schema_version") == "report-v1"
        and document.get("spec") == "LFS-1"
        and require_string(document.get("tool"), "instrument", nonempty=True)
        and require_string(document.get("rule_id"), "instrument", re.compile(r"[0-9a-f]{16}"))
        and require_string(document.get("rule_sha256"), "instrument", SHA256)
        and document.get("policy") in ("eager", "lazy")
        and document.get("enforcement") in ("strict", "bounded_lazy")
        and document.get("emit") in ("inline", "call")
        and type(document.get("start_fuel")) is int
    )
    input_report = document.get("input")
    output_report = document.get("output")
    plan = document.get("plan")
    valid = valid and isinstance(input_report, dict) and set(input_report) == {"bytes", "functions", "sha256"}
    valid = valid and isinstance(output_report, dict) and set(output_report) == {"bytes", "growth_permille"}
    valid = valid and isinstance(plan, dict) and set(plan) == {"charge_points", "max_segment_cost", "max_overrun_fuel", "dynamic_sites", "flat_table_ops"}
    if valid:
        dynamic = plan["dynamic_sites"]
        valid = (
            require_int(input_report["bytes"], "instrument input")
            and require_int(input_report["functions"], "instrument input")
            and require_string(input_report["sha256"], "instrument input", SHA256)
            and require_int(output_report["bytes"], "instrument output")
            and require_int(output_report["growth_permille"], "instrument output")
            and require_int(plan["charge_points"], "instrument plan")
            and require_int(plan["max_segment_cost"], "instrument plan")
            and require_int(plan["max_overrun_fuel"], "instrument plan")
            and require_int(plan["flat_table_ops"], "instrument plan")
            and isinstance(dynamic, dict)
            and set(dynamic) == {"grow", "bulk8", "bulk1"}
            and all(require_int(dynamic[name], "instrument dynamic cost") for name in ("grow", "bulk8", "bulk1"))
            and isinstance(document.get("warnings"), list)
            and all(isinstance(item, str) for item in document["warnings"])
        )
    if not valid:
        state["problems"].append("instrument report does not match report-v1")
    return valid


def validate_verify(document):
    if not require_keys(document, ("schema_version", "ok", "verification_level", "erased_sha256", "violations", "stats"), "verify"):
        return False
    stats = document.get("stats")
    valid = (
        document.get("schema_version") == "report-v1"
        and type(document.get("ok")) is bool
        and document.get("verification_level") in ("structural", "original-bound", "conditional-bound")
        and isinstance(document.get("erased_sha256"), str)
        and (document["erased_sha256"] == "" or SHA256.fullmatch(document["erased_sha256"]) is not None)
        and isinstance(document.get("violations"), list)
        and isinstance(stats, dict)
        and set(stats) == {"functions_checked", "charge_points", "max_segment_cost"}
    )
    if valid:
        valid = all(require_int(stats[name], "verify stats") for name in ("functions_checked", "charge_points", "max_segment_cost"))
        for violation in document["violations"]:
            if not isinstance(violation, dict) or set(violation) != {"code", "func", "offset", "message"}:
                valid = False
                break
            if require_string(violation["code"], "verify violation", re.compile(r"VF-[0-9]{3}")) is False:
                valid = False
                break
            if violation["func"] is not None and (type(violation["func"]) is not int or violation["func"] < 0):
                valid = False
                break
            if violation["offset"] is not None and (type(violation["offset"]) is not int or violation["offset"] < 0):
                valid = False
                break
            if not isinstance(violation["message"], str):
                valid = False
                break
        if document["ok"]:
            valid = valid and SHA256.fullmatch(document["erased_sha256"]) is not None and not document["violations"]
        else:
            valid = valid and bool(document["violations"])
    if not valid:
        state["problems"].append("verify report does not match report-v1")
    return valid


def run_command(name, arguments):
    global metered_fd
    state["stage"] = name
    publish()
    report = run_dir / f"{name}.json"
    diagnostics = run_dir / f"{name}.stderr.txt"
    inherited = tuple(fd for fd in (snapshot_fd, metered_fd) if fd is not None)
    try:
        with open_report(report) as stdout, open_report(diagnostics) as stderr:
            process = subprocess.run(arguments, stdout=stdout, stderr=stderr, check=False, pass_fds=inherited)
            stdout.flush()
            stderr.flush()
            os.lseek(stdout.fileno(), 0, os.SEEK_SET)
            os.lseek(stderr.fileno(), 0, os.SEEK_SET)
            command_reports[name] = stdout.read()
            command_diagnostics[name] = stderr.read()
    except OSError as error:
        state["commands"][name] = {"status": "failed", "exit_code": None}
        state["problems"].append(f"{name} command could not start: {error}")
        publish()
        return None
    state["commands"][name] = {
        "status": "ok" if process.returncode == 0 else "failed",
        "exit_code": process.returncode,
    }
    sys.stdout.buffer.write(command_reports[name])
    sys.stdout.buffer.flush()
    if command_diagnostics[name]:
        sys.stderr.buffer.write(command_diagnostics[name])
        sys.stderr.buffer.flush()
    if process.returncode != 0:
        state["problems"].append(f"{name} command exited with status {process.returncode}")
    publish()
    return process.returncode


def create_private_workspace():
    bases = [os.environ.get("RUNNER_TEMP"), tempfile.gettempdir(), str(out.parent)]
    for base in bases:
        if not base:
            continue
        try:
            base_path = Path(base).expanduser().resolve()
            base_path.relative_to(out)
            continue
        except ValueError:
            pass
        except OSError:
            continue
        workspace = None
        try:
            workspace = tempfile.TemporaryDirectory(prefix="liwenfuel-audit-private-", dir=base_path)
            candidate = Path(workspace.name).resolve()
            try:
                candidate.relative_to(out)
            except ValueError:
                candidate.chmod(0o700)
                return workspace
            workspace.cleanup()
        except (OSError, RuntimeError, ValueError):
            if workspace is not None:
                workspace.cleanup()
    raise ValueError("cannot create a private workspace outside the output tree")


def finish(code=0):
    if snapshot_fd is not None:
        if require_snapshot("before final archive"):
            try:
                archive_descriptor(snapshot_fd, run_dir / "module.original.wasm", state["module_sha256"], len(module_bytes))
                if hash_file(run_dir / "module.original.wasm") != (state["module_sha256"], len(module_bytes)):
                    raise ValueError("archived original snapshot failed verification")
            except (OSError, ValueError) as error:
                state["problems"].append(f"cannot archive and verify original module snapshot: {error}")
                code = 1
        else:
            code = 1
    for name, expected in command_reports.items():
        try:
            if read_regular(run_dir / f"{name}.json") != expected:
                raise ValueError("captured report changed before archival")
        except (OSError, ValueError) as error:
            state["problems"].append(f"cannot verify archived {name} report: {error}")
            code = 1
    for name, expected in command_diagnostics.items():
        try:
            if read_regular(run_dir / f"{name}.stderr.txt") != expected:
                raise ValueError("captured diagnostics changed before archival")
        except (OSError, ValueError) as error:
            state["problems"].append(f"cannot verify archived {name} diagnostics: {error}")
            code = 1
    if code == 0 and state["decision"] == "pass" and not state["problems"]:
        if require_metered("before final archive"):
            try:
                archive_descriptor(metered_fd, run_dir / "module.metered.wasm", metered_sha256, metered_size)
            except (OSError, ValueError) as error:
                state["problems"].append(f"cannot archive and verify metered module: {error}")
                code = 1
        else:
            code = 1
    if code != 0 or state["problems"]:
        state["decision"] = "fail"
        if state["stage"] == "complete":
            state["stage"] = "decision"
        code = 1
        metered_output = run_dir / "module.metered.wasm"
        try:
            if os.path.lexists(metered_output):
                metered_output.unlink()
        except OSError as error:
            state["problems"].append(f"cannot remove unapproved metered module: {error}")
    publish()
    print(json.dumps(state, ensure_ascii=False, indent=2))
    return code


publish()
if values["run_id_file"]:
    try:
        metadata = Path(values["run_id_file"]).expanduser()
        atomic_write(metadata, json.dumps({"run_id": state["run_id"], "run_dir": state["run_dir"]}) + "\n")
    except OSError as error:
        state["problems"].append(f"cannot publish audit run identity: {error}")
if argument_errors:
    sys.exit(finish(1))
if not values["module"] or not values["export"]:
    state["problems"].append("--module and --export are required")
budget = parse_budget(values["budget"])
if budget is None:
    state["problems"].append("--budget must be a non-negative 64-bit integer")
else:
    state["budget"] = budget
if state["problems"]:
    sys.exit(finish(1))

state["stage"] = "preflight"
module_path = Path(values["module"]).expanduser()
try:
    if not stat.S_ISREG(module_path.lstat().st_mode):
        raise ValueError("module must be a regular file, not a symbolic link or special file")
    descriptor = os.open(module_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK | os.O_NONBLOCK)
    try:
        if not stat.S_ISREG(os.fstat(descriptor).st_mode):
            raise ValueError("module is not a regular file")
        with os.fdopen(descriptor, "rb", closefd=False) as handle:
            module_bytes = handle.read()
    finally:
        os.close(descriptor)
    state["module_sha256"] = hashlib.sha256(module_bytes).hexdigest()
except (OSError, ValueError) as error:
    state["problems"].append(f"module cannot be read as a regular file: {error}")
cli = shutil.which(values["cli"])
if cli is None:
    state["problems"].append(f"liwenfuel CLI not found: {values['cli']}")
if state["problems"]:
    sys.exit(finish(1))

try:
    private_workspace = create_private_workspace()
    private_dir = Path(private_workspace.name)
    snapshot_path = private_dir / "module.original.wasm"
    descriptor = os.open(snapshot_path, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o400)
    try:
        with os.fdopen(descriptor, "wb", closefd=False) as handle:
            handle.write(module_bytes)
            handle.flush()
            os.fsync(handle.fileno())
    finally:
        os.close(descriptor)
    snapshot_fd = os.open(snapshot_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    if not stat.S_ISREG(os.fstat(snapshot_fd).st_mode):
        raise ValueError("private snapshot is not a regular file")
    snapshot_argument = f"/dev/fd/{snapshot_fd}"
except (OSError, ValueError) as error:
    state["problems"].append(f"cannot create private original module snapshot: {error}")
    sys.exit(finish(1))
publish()

if not require_snapshot("before bound"):
    sys.exit(finish(1))
bound_rc = run_command("bound", [cli, "bound", snapshot_argument, "--export", values["export"], "--json"])
if not require_snapshot("after bound"):
    sys.exit(finish(1))
bound_document = read_report("bound")
if bound_rc != 0 or bound_document is None:
    sys.exit(finish(1))
if not validate_bound(bound_document):
    sys.exit(finish(1))
state["bound"] = bound_document["bound"]
publish()

if not require_snapshot("before instrument"):
    sys.exit(finish(1))
metered_path = private_dir / "module.metered.wasm"
try:
    descriptor = os.open(metered_path, os.O_RDWR | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600)
    os.close(descriptor)
except OSError as error:
    state["problems"].append(f"cannot create private metered module output: {error}")
    sys.exit(finish(1))
instrument_rc = run_command("instrument", [cli, "instrument", snapshot_argument, "-o", str(metered_path), "--json"])
if not require_snapshot("after instrument"):
    sys.exit(finish(1))
instrument_document = read_report("instrument")
if instrument_rc != 0 or instrument_document is None:
    sys.exit(finish(1))
if not validate_instrument(instrument_document):
    sys.exit(finish(1))
try:
    metered_fd = os.open(metered_path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    metered_info = os.fstat(metered_fd)
    if not stat.S_ISREG(metered_info.st_mode) or metered_info.st_size == 0:
        raise ValueError("instrument output is not a non-empty regular file")
    metered_sha256, metered_size = hash_descriptor(metered_fd)
    state["metered_sha256"] = metered_sha256
    state["metered_bytes"] = metered_size
    metered_argument = f"/dev/fd/{metered_fd}"
except (OSError, ValueError) as error:
    state["problems"].append(f"instrument command did not produce a valid module.metered.wasm: {error}")
    sys.exit(finish(1))
input_report = instrument_document["input"]
if input_report["bytes"] != len(module_bytes) or input_report["sha256"] != state["module_sha256"]:
    state["problems"].append("instrument report input identity does not match the original module snapshot")
    sys.exit(finish(1))
if instrument_document["output"]["bytes"] != metered_size:
    state["problems"].append("instrument report output bytes do not match module.metered.wasm")
    sys.exit(finish(1))
publish()

if not require_snapshot("before verify") or not require_metered("before verify"):
    sys.exit(finish(1))
verify_rc = run_command("verify", [cli, "verify", metered_argument, "--original", snapshot_argument, "--json"])
if not require_snapshot("after verify") or not require_metered("after verify"):
    sys.exit(finish(1))
verify_document = read_report("verify")
if verify_document is None:
    sys.exit(finish(1))
if not validate_verify(verify_document):
    sys.exit(finish(1))
state["verification_ok"] = verify_document["ok"]
if verify_rc not in (0, 3) or not state["verification_ok"]:
    state["problems"].append("independent verification rejected the metered module")
    sys.exit(finish(1))
if verify_document["verification_level"] != "original-bound":
    state["problems"].append("admission requires original-bound verification")
    sys.exit(finish(1))
if verify_document["stats"]["charge_points"] != instrument_document["plan"]["charge_points"]:
    state["problems"].append("verify and instrument reports disagree on charge points")
    sys.exit(finish(1))
if verify_document["stats"]["max_segment_cost"] != instrument_document["plan"]["max_segment_cost"]:
    state["problems"].append("verify and instrument reports disagree on maximum segment cost")
    sys.exit(finish(1))

state["stage"] = "decision"
if state["bound"] > state["budget"]:
    state["problems"].append(f"bound {state['bound']} exceeds budget {state['budget']}")
if state["problems"]:
    sys.exit(finish(1))
state["stage"] = "complete"
state["decision"] = "pass"
sys.exit(finish(0))
PY
