#!/usr/bin/env python3
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

try:
    from jsonschema import Draft202012Validator
except ImportError:
    Draft202012Validator = None

ROOT = Path(__file__).resolve().parent.parent
ACTION = ROOT / ".github/actions/liwenfuel-audit/audit.sh"
ACTION_YML = ROOT / ".github/actions/liwenfuel-audit/action.yml"
CLI = next((Path(path).resolve() for path in sys.argv[1:] if not path.startswith("--")),
           ROOT / "_build/native/debug/build/cmd/liwenfuel/liwenfuel.exe")
MODULE = ROOT / "examples/add.wasm"
FILL_MODULE = ROOT / "examples/lia/vectors/fill.wasm"
OTHER_MODULE = ROOT / "examples/moonbit_add/_build/wasm/debug/build/lib/lib.wasm"
AUDIT_VALIDATOR = (
    Draft202012Validator(json.loads((ROOT / "contracts/schemas/audit-summary.schema.json").read_text(encoding="utf-8")))
    if Draft202012Validator is not None
    else None
)


def validate_summary(document):
    if AUDIT_VALIDATOR is not None:
        AUDIT_VALIDATOR.validate(document)


def invoke(arguments, expected, stage, out):
    process = subprocess.run(["sh", str(ACTION), *arguments, "--out", str(out)], capture_output=True, text=True)
    assert process.returncode == expected, (process.returncode, process.stdout, process.stderr)
    summary = json.loads((out / "audit-summary.json").read_text(encoding="utf-8"))
    validate_summary(summary)
    assert summary["schema_version"] == "audit-v1"
    assert summary["decision"] == ("pass" if expected == 0 else "fail")
    assert summary["stage"] == stage, summary
    run_dir = out / summary["run_dir"]
    assert (run_dir / "audit-summary.json").is_file()
    assert json.loads((run_dir / "audit-summary.json").read_text(encoding="utf-8")) == summary
    return summary, run_dir


def action_codes():
    action = ACTION_YML.read_text(encoding="utf-8")
    section = action.split("    - name: Run audit\n", 1)[1].split("\n    - name: ", 1)[0]
    run_code = textwrap.dedent(section.split("      run: |\n", 1)[1])
    python_code = textwrap.dedent(
        action.split('if python3 - "$AUDIT_OUT" "$RUN_ID_FILE" <<\'PY\'\n', 1)[1].split("\n        PY", 1)[0]
    )
    return run_code, python_code


def test_budget_decision():
    body = ACTION.read_text(encoding="utf-8").split("<<'PY'\n", 1)[1].rsplit("\nPY", 1)[0]
    prefix = body.split("\npublish()\nif values[\"run_id_file\"]:", 1)[0]
    compile(body, str(ACTION), "exec")
    compile(action_codes()[1], str(ACTION_YML), "exec")
    with tempfile.TemporaryDirectory(prefix="lf audit decision ") as temporary:
        root = Path(temporary)
        previous = sys.argv
        try:
            sys.argv = ["audit.sh", "--out", str(root / "runs")]
            namespace = {}
            exec(compile(prefix, str(ACTION), "exec"), namespace)
        finally:
            sys.argv = previous
        namespace["read_regular"] = Path.read_bytes
        state = namespace["state"]
        values = namespace["values"]
        values["export"] = state["export"] = "run"
        identity = {
            "rule_id": "a" * 16, "rule_sha256": "a" * 64, "module_sha256": "b" * 64,
            "comparison_basis": "lfs-1/strict/inline/constant-bound",
        }
        state.update(identity, bound=3, budget=3, growth_permille=2000)
        decide = namespace["apply_budget_decision"]
        baseline = root / "baseline.json"
        baseline_document = dict(state, run_id="run-baseline", stage="complete", decision="pass",
                                 verification_ok=True, bound=2, growth_permille=1800, problems=[])
        baseline.write_text(json.dumps(baseline_document), encoding="utf-8")
        values.update({"baseline": str(baseline), "require-baseline": "true"})

        decide(2000)
        assert state["problems"] == []
        assert state["baseline"]["status"] == "comparable"
        assert (state["baseline"]["bound_delta"], state["baseline"]["growth_delta"]) == (1, 200)
        state["budget"] = 2
        decide(1999)
        assert len(state["problems"]) == 2

        state.update(budget=3, problems=[])
        baseline_document.update(rule_id="c" * 16, rule_sha256="c" * 64)
        baseline.write_text(json.dumps(baseline_document), encoding="utf-8")
        decide(None)
        assert state["baseline"]["status"] == "incomparable"
        assert state["baseline"]["bound_delta"] is None and len(state["problems"]) == 1

        state["problems"] = []
        assert not namespace["validate_bound"]({"bound_type": "conditional", "export": "run",
                                                "expression": "n0", "constraints": "n0 in [0, 3]"})
        assert "requires verified invocation arguments" in state["problems"][0]
        state["problems"] = []
        parse_invocation = namespace["parse_invocation"]
        assert parse_invocation("[]") == [] and parse_invocation("[0,4294967295]") == [0, 4294967295]
        assert all(parse_invocation(text) is None for text in ("[true]", "[1.0]", "[-1]", "[4294967296]", "{}"))
        test_cli_admission(root, namespace)
    print("audit: absolute budget, growth, baseline and verified invocation evidence passed")


def test_cli_admission(work, namespace):
    claim_file = work / "claim.json"
    metered = work / "metered.wasm"

    def run_cli(*args, expected=0):
        result = subprocess.run([str(CLI), *map(str, args)], capture_output=True, encoding="utf-8", timeout=30)
        assert result.returncode == expected, (result.returncode, result.stdout, result.stderr)
        return json.loads(result.stdout)

    claim = run_cli("bound", FILL_MODULE, "--export", "run", "--symbolic",
                    "--param", "0:0:1024", "--report", claim_file, "--json")
    instrument = run_cli("instrument", FILL_MODULE, "-o", metered, "--json")
    state = namespace["state"]
    state.update(module_sha256=hashlib.sha256(FILL_MODULE.read_bytes()).hexdigest(),
                 metered_sha256=hashlib.sha256(metered.read_bytes()).hexdigest(),
                 rule_sha256=instrument["rule_sha256"])
    assert namespace["validate_bound"](claim, [1024]), state["problems"]
    common = ("run", metered, "--original", FILL_MODULE, "--under-bound", claim_file,
              "--engine", "v8", "--invoke", "run", "--arg", "1024", "--admission-only", "--json")
    for budget, status in ((142, 0), (141, 20)):
        state["budget"] = budget
        admission = run_cli(*common, "--fuel", budget, expected=status)
        assert namespace["validate_admission"](admission, claim, [1024], status), state["problems"]
        assert admission["bound"] == admission["recomputed_bound"] == 142
        assert not namespace["validate_admission"](admission, claim, [1023], status)
        state["problems"].clear()


def test_snapshot_replacement():
    body = ACTION.read_text(encoding="utf-8").split("<<'PY'\n", 1)[1].rsplit("\nPY", 1)[0]
    prefix = body.split("\npublish()\nif values[\"run_id_file\"]:", 1)[0]
    with tempfile.TemporaryDirectory(prefix="lf snapshot test ") as temporary:
        root = Path(temporary)
        previous = sys.argv
        try:
            sys.argv = ["audit.sh", "--module", str(MODULE), "--export", "run",
                        "--budget", "3", "--out", str(root / "reports")]
            namespace = {"__name__": "audit_snapshot_test"}
            exec(compile(prefix, str(ACTION), "exec"), namespace)
        finally:
            sys.argv = previous
        snapshot = root / "module.original.wasm"
        snapshot.write_bytes(MODULE.read_bytes())
        replacement = root / "replacement.wasm"
        replacement.write_bytes(OTHER_MODULE.read_bytes())
        descriptor = os.open(snapshot, os.O_RDONLY | os.O_NOFOLLOW)
        try:
            namespace["snapshot_fd"] = descriptor
            namespace["snapshot_path"] = snapshot
            namespace["module_bytes"] = MODULE.read_bytes()
            namespace["state"]["module_sha256"] = hashlib.sha256(MODULE.read_bytes()).hexdigest()
            os.replace(replacement, snapshot)
            assert namespace["require_snapshot"]("test replacement") is False
            assert any("snapshot changed" in problem
                       for problem in namespace["state"]["problems"])
        finally:
            os.close(descriptor)


def test_archive_failures(work):
    common = ["--module", str(MODULE), "--export", "run", "--budget", "3", "--cli", str(CLI)]

    summary, run_dir = invoke(common, 0, "complete", work / "archive pass")
    metered = run_dir / "module.metered.wasm"
    metered_data = metered.read_bytes()
    assert summary["metered_sha256"] == hashlib.sha256(metered_data).hexdigest()
    assert summary["metered_bytes"] == len(metered_data) > 0
    metadata = work / "archive-pass-run-id.json"
    metadata.write_text(json.dumps({
        "run_id": summary["run_id"], "run_dir": summary["run_dir"],
    }), encoding="utf-8")
    metered.write_bytes(b"replacement module")
    artifact_dir, _, rejected = run_parser(
        work / "archive pass", metadata, 0, work / "runner metered replacement", 1,
    )
    assert rejected["decision"] == "fail"
    assert rejected["stage"] == "decision"
    assert rejected["run_id"] == summary["run_id"]
    assert rejected["metered_sha256"] == summary["metered_sha256"]
    assert rejected["metered_bytes"] == summary["metered_bytes"]
    assert rejected["commands"] == summary["commands"]
    assert any("metered module identity" in problem for problem in rejected["problems"])
    assert (artifact_dir / "reports" / "bound.json").is_file()
    assert (artifact_dir / "reports" / "verify.json").is_file()
    assert not (artifact_dir / "reports" / "module.metered.wasm").exists()

    summary, run_dir = invoke(common, 0, "complete", work / "archive malformed")
    metadata = work / "archive-malformed-run-id.json"
    metadata.write_text(json.dumps({
        "run_id": summary["run_id"], "run_dir": summary["run_dir"],
    }), encoding="utf-8")
    (run_dir / "bound.json").write_text("{malformed", encoding="utf-8")
    artifact_dir, _, rejected = run_parser(
        work / "archive malformed", metadata, 0, work / "runner malformed report", 1,
    )
    assert rejected["decision"] == "fail"
    assert rejected["stage"] == "decision"
    assert rejected["run_id"] == summary["run_id"]
    assert any("archived bound report is invalid" in problem for problem in rejected["problems"])
    assert (artifact_dir / "reports" / "bound.json").read_text(encoding="utf-8") == "{malformed"
    assert (artifact_dir / "reports" / "instrument.json").is_file()
    assert (artifact_dir / "reports" / "verify.json").is_file()
    assert not (artifact_dir / "reports" / "module.metered.wasm").exists()


def test_consumer_workflow():
    workflow = (ROOT / "examples/ci_action_demo/.github/workflows/audit.yml").read_text(encoding="utf-8")
    action_ref = re.search(r"LIWENFUEL_ACTION_REF: (\S+)", workflow)
    assert action_ref is not None
    ref_name = action_ref.group(1)
    assert f"liwenfuel-audit@{ref_name}" in workflow
    resolved = subprocess.run(
        ["git", "rev-parse", "--verify", f"{ref_name}^{{commit}}"],
        cwd=ROOT, capture_output=True, text=True,
    )
    assert resolved.returncode == 0, resolved.stderr
    ref = resolved.stdout.strip()
    assert "actions/checkout@11bd71901bbe5b1630ceea73d27597364c9af683" in workflow
    assert "cli.moonbitlang.com/install/unix.sh" not in workflow
    assert "sh toolchain/script/install_moonbit.sh" in workflow
    assert 'cli-version: "0.5.1"' in workflow
    for name in ("install_moonbit.sh", "check-toolchain.sh", "toolchain.lock"):
        assert (ROOT / "script" / name).read_bytes() == (
            ROOT / "examples/ci_action_demo/toolchain/script" / name
        ).read_bytes(), name
    pinned_action = subprocess.run(
        ["git", "show", f"{ref}:.github/actions/liwenfuel-audit/action.yml"],
        cwd=ROOT, capture_output=True, text=True,
    )
    assert pinned_action.returncode == 0, pinned_action.stderr
    for token in (
        "run-id:", "run-dir:", "stage:", "install_moonbit.sh", "moon install",
        "ACTUAL_VERSION", "LIWENFUEL_AUDIT_RUN_ID_FILE", "archive_run_tree",
    ):
        assert token in pinned_action.stdout, f"pinned Action lacks {token}"
    action_diff = subprocess.run(
        ["git", "diff", "--quiet", ref, "--", ".github/actions/liwenfuel-audit"],
        cwd=ROOT,
    )
    assert action_diff.returncode == 0, (
        "consumer workflow does not pin the reviewed candidate Action; "
        "commit the candidate and update LIWENFUEL_ACTION_REF"
    )


def test_ci_cache_contract():
    full_workflow = (ROOT / ".github/workflows/ci.yml").read_text(encoding="utf-8")
    gate_match = re.search(r"(?ms)^  gate:\n(.*?)(?=^  [A-Za-z0-9_-]+:\n|\Z)", full_workflow)
    assert gate_match is not None, "gate job not found in ci.yml"
    workflow = gate_match.group(1)
    cache_ref = "5a3ec84eff668545956fd18022155c47e93e2684"
    assert workflow.count(f"actions/cache@{cache_ref}") == 2
    steps = (
        ("Cache locked MoonBit toolchain", "${{ runner.temp }}/liwenfuel-moonbit", False),
        ("Cache MoonCakes dependencies", ".mooncakes", True),
    )
    for name, cache_path, allow_restore_keys in steps:
        section = workflow.split(f"      - name: {name}\n", 1)[1].split("\n      - name:", 1)[0]
        assert f"path: {cache_path}" in section
        for token in (
            "runner.os", "runner.arch", "hashFiles('script/toolchain.lock')",
            "hashFiles('moon.mod')",
        ):
            assert token in section, f"{name} cache key lacks {token}"
        if allow_restore_keys:
            assert "restore-keys:" in section, f"{name} cache key lacks restore-keys:"
        else:
            assert "restore-keys:" not in section, f"{name} must not restore a stale locked toolchain"
    assert workflow.index("Cache locked MoonBit toolchain") < workflow.index("Install locked MoonBit toolchain")
    assert workflow.index("Cache MoonCakes dependencies") < workflow.index("Update registry index")


def output_values(path):
    return dict(line.split("=", 1) for line in path.read_text(encoding="utf-8").splitlines())


def run_action(out, runner_temp, budget="3", ready="true", expected=0, home=None,
               module=MODULE, symbolic_params="", invocation=""):
    run_code, _ = action_codes()
    runner_temp.mkdir(parents=True, exist_ok=True)
    if ready == "true":
        bin_dir = runner_temp / "liwenfuel-bin"
        bin_dir.mkdir(exist_ok=True)
        cli_path = bin_dir / "liwenfuel"
        if cli_path.exists() or cli_path.is_symlink():
            cli_path.unlink()
        cli_path.symlink_to(CLI)
    output = runner_temp / "github-output.txt"
    if output.exists():
        output.unlink()
    environment = dict(
        os.environ,
        RUNNER_TEMP=str(runner_temp),
        GITHUB_OUTPUT=str(output),
        GITHUB_ACTION_PATH=str(ACTION.parent),
        GITHUB_RUN_ID="123",
        GITHUB_RUN_ATTEMPT="1",
        ACTION_READY=ready,
        AUDIT_MODULE=str(module),
        AUDIT_EXPORT="run",
        AUDIT_BUDGET=budget,
        AUDIT_OUT=str(out),
        AUDIT_SYMBOLIC_PARAMS=symbolic_params,
        AUDIT_INVOKE_ARGS=invocation,
    )
    if home is not None:
        environment["HOME"] = str(home)
    process = subprocess.run(["bash", "-e", "-o", "pipefail", "-c", run_code], capture_output=True, text=True, env=environment)
    assert process.returncode == expected, (process.returncode, process.stdout, process.stderr)
    values = output_values(output)
    artifact_dir = Path(values["artifact-dir"])
    summary = json.loads((artifact_dir / "audit-summary.json").read_text(encoding="utf-8"))
    validate_summary(summary)
    assert values["run-id"] == summary["run_id"]
    return artifact_dir, values, summary


def run_parser(out, run_id_file, audit_rc, runner_temp, expected):
    _, python_code = action_codes()
    runner_temp.mkdir(parents=True, exist_ok=True)
    output = runner_temp / "github-output.txt"
    if output.exists():
        output.unlink()
    environment = dict(
        os.environ,
        RUNNER_TEMP=str(runner_temp),
        GITHUB_OUTPUT=str(output),
        GITHUB_RUN_ID="123",
        GITHUB_RUN_ATTEMPT="1",
        AUDIT_MODULE=str(MODULE),
        AUDIT_EXPORT="run",
        AUDIT_BUDGET="3",
        AUDIT_RC=str(audit_rc),
    )
    process = subprocess.run(
        ["python3", "-c", python_code, str(out), str(run_id_file)],
        capture_output=True,
        text=True,
        env=environment,
    )
    assert process.returncode == expected, (process.returncode, process.stdout, process.stderr)
    values = output_values(output)
    summary = json.loads((Path(values["artifact-dir"]) / "audit-summary.json").read_text(encoding="utf-8"))
    validate_summary(summary)
    return Path(values["artifact-dir"]), values, summary


def fake_cli(path, mode):
    path.write_text(
        "#!/usr/bin/env python3\n"
        "import json, os, shutil, subprocess, sys\n"
        "from pathlib import Path\n"
        "mode = os.environ['FAKE_MODE']\n"
        "real = os.environ['FAKE_REAL_CLI']\n"
        "args = sys.argv[1:]\n"
        "fds = tuple(int(arg[8:]) for arg in args if arg.startswith('/dev/fd/') and arg[8:].isdigit())\n"
        "if mode == 'bound-fail':\n"
        "    print('diagnostic', file=sys.stderr)\n"
        "    sys.exit(9)\n"
        "if mode == 'invalid-bound':\n"
        "    print(json.dumps({'schema_version':'report-v1','result':'Bounded','bound':7}))\n"
        "    sys.exit(0)\n"
        "if args[0] == 'bound':\n"
        "    result = subprocess.run([real, *args], pass_fds=fds)\n"
        "    sys.exit(result.returncode)\n"
        "if args[0] == 'instrument':\n"
        "    if mode == 'instrument-fail':\n"
        "        sys.exit(8)\n"
        "    if mode == 'missing-module':\n"
        "        sys.exit(0)\n"
        "    if mode == 'invalid-instrument':\n"
        "        output = Path(args[args.index('-o') + 1])\n"
        "        shutil.copyfile(args[1], output)\n"
        "        print(json.dumps({'schema_version':'report-v1','input':{'sha256':'0'*64},'output':{'bytes':output.stat().st_size}}))\n"
        "        sys.exit(0)\n"
        "    result = subprocess.run([real, *args], capture_output=True, text=True, pass_fds=fds)\n"
        "    if result.returncode == 0 and mode == 'wrong-bytes':\n"
        "        document = json.loads(result.stdout)\n"
        "        document['output']['bytes'] = 1\n"
        "        print(json.dumps(document))\n"
        "    else:\n"
        "        sys.stdout.write(result.stdout)\n"
        "        sys.stderr.write(result.stderr)\n"
        "    sys.exit(result.returncode)\n"
        "if args[0] == 'verify':\n"
        "    if mode == 'invalid-verify':\n"
        "        print(json.dumps({'schema_version':'report-v1','ok':True,'verification_level':'original-bound'}))\n"
        "        sys.exit(0)\n"
        "    result = subprocess.run([real, *args], capture_output=True, text=True, pass_fds=fds)\n"
        "    if result.returncode == 0 and mode == 'replace-metered':\n"
        "        Path(f'/dev/fd/{fds[0]}').resolve().write_bytes(b'replacement module')\n"
        "    if result.returncode == 0 and mode == 'verify-fail':\n"
        "        document = json.loads(result.stdout)\n"
        "        document['ok'] = False\n"
        "        document['erased_sha256'] = ''\n"
        "        document['violations'] = [{'code':'VF-301','func':0,'offset':0,'message':'tampered'}]\n"
        "        print(json.dumps(document))\n"
        "        sys.exit(3)\n"
        "    sys.stdout.write(result.stdout)\n"
        "    sys.stderr.write(result.stderr)\n"
        "    sys.exit(result.returncode)\n"
        "sys.exit(2)\n",
        encoding="utf-8",
    )
    path.chmod(0o755)


def test_cli_security(work):
    tmpdir = work / "private tmp"
    tmpdir.mkdir()
    metered = work / "security.metered.wasm"
    subprocess.run(
        [str(CLI), "instrument", str(MODULE), "-o", str(metered), "--json"],
        capture_output=True,
        text=True,
        check=True,
    )
    malicious_dir = work / "untrusted checkout"
    (malicious_dir / "script").mkdir(parents=True)
    marker = malicious_dir / "executed.txt"
    malicious = malicious_dir / "script" / "v8_exec.mjs"
    malicious.write_text(
        "import fs from 'node:fs';\n"
        f"fs.writeFileSync({json.dumps(str(marker))}, 'executed');\n"
        "process.exit(77);\n",
        encoding="utf-8",
    )
    real_node = shutil.which("node")
    if real_node is not None:
        environment = dict(os.environ, TMPDIR=str(tmpdir))
        environment.pop("LIWENFUEL_V8_EXEC", None)
        process = subprocess.run(
            [str(CLI), "run", str(metered), "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json"],
            cwd=malicious_dir,
            env=environment,
            capture_output=True,
            text=True,
        )
        assert process.returncode == 0, (process.stdout, process.stderr)
        assert not marker.exists()
        environment["LIWENFUEL_V8_EXEC"] = str(malicious)
        process = subprocess.run(
            [str(CLI), "run", str(metered), "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json"],
            cwd=malicious_dir,
            env=environment,
            capture_output=True,
            text=True,
        )
        assert process.returncode == 4, (process.stdout, process.stderr)
        assert not marker.exists()

        bin_dir = work / "node wrapper"
        bin_dir.mkdir()
        record = work / "v8-stage.json"
        wrapper = bin_dir / "node"
        wrapper.write_text(
            "#!/usr/bin/env python3\n"
            "import hashlib, json, os, stat, sys\n"
            "script, module = sys.argv[1:3]\n"
            "record = {\n"
            "  'script': script, 'module': module,\n"
            "  'sha256': hashlib.sha256(open(module, 'rb').read()).hexdigest(),\n"
            "  'script_mode': stat.S_IMODE(os.stat(script).st_mode),\n"
            "  'module_mode': stat.S_IMODE(os.stat(module).st_mode),\n"
            "  'dir_mode': stat.S_IMODE(os.stat(os.path.dirname(script)).st_mode),\n"
            "}\n"
            "open(os.environ['LF_SECURITY_RECORD'], 'w').write(json.dumps(record))\n"
            "real = os.environ['LF_REAL_NODE']\n"
            "os.execv(real, [real, *sys.argv[1:]])\n",
            encoding="utf-8",
        )
        wrapper.chmod(0o755)
        environment = dict(
            os.environ,
            TMPDIR=str(tmpdir),
            PATH=str(bin_dir) + os.pathsep + os.environ["PATH"],
            LF_SECURITY_RECORD=str(record),
            LF_REAL_NODE=real_node,
        )
        environment.pop("LIWENFUEL_V8_EXEC", None)
        process = subprocess.run(
            [str(CLI), "run", str(metered), "--invoke", "run", "--engine", "v8", "--fuel", "100", "--json"],
            env=environment,
            capture_output=True,
            text=True,
        )
        assert process.returncode == 0, (process.stdout, process.stderr)
        staged = json.loads(record.read_text(encoding="utf-8"))
        assert staged["script_mode"] == 0o600
        assert staged["module_mode"] == 0o600
        assert staged["dir_mode"] == 0o700
        assert Path(staged["script"]).parent == Path(staged["module"]).parent
        assert Path(staged["script"]).parent.parent == tmpdir

    wasm5_record = work / "wasm5-stage.json"
    fake_wasm5 = work / "fake wasm5"
    fake_wasm5.write_text(
        "#!/usr/bin/env python3\n"
        "import hashlib, json, os, stat, sys\n"
        "module = sys.argv[1]\n"
        "data = open(module, 'rb').read()\n"
        "record = {\n"
        "  'module': module,\n"
        "  'sha256': hashlib.sha256(data).hexdigest(),\n"
        "  'module_mode': stat.S_IMODE(os.stat(module).st_mode),\n"
        "  'dir_mode': stat.S_IMODE(os.stat(os.path.dirname(module)).st_mode),\n"
        "}\n"
        "open(os.environ['LF_SECURITY_RECORD'], 'w').write(json.dumps(record))\n",
        encoding="utf-8",
    )
    fake_wasm5.chmod(0o755)
    environment = dict(os.environ, TMPDIR=str(tmpdir), LIWENFUEL_WASM5=str(fake_wasm5), LF_SECURITY_RECORD=str(wasm5_record))
    process = subprocess.run(
        [str(CLI), "run", str(MODULE), "--invoke", "run", "--engine", "wasm5", "--json"],
        env=environment,
        capture_output=True,
        text=True,
    )
    assert process.returncode == 0, (process.stdout, process.stderr)
    staged = json.loads(wasm5_record.read_text(encoding="utf-8"))
    assert Path(staged["module"]) != MODULE
    assert Path(staged["module"]).parent.parent == tmpdir
    assert staged["sha256"] == hashlib.sha256(MODULE.read_bytes()).hexdigest()
    assert staged["module_mode"] == 0o600
    assert staged["dir_mode"] == 0o700

    if real_node is not None:
        lab_vectors = work / "lab vectors"
        lab_vectors.mkdir()
        shutil.copyfile(metered, lab_vectors / "input.wasm")
        (lab_vectors / "vector.json").write_text(json.dumps({
            "module": "input.wasm", "invoke": "run",
        }), encoding="utf-8")
        lab_record = work / "lab-wasm5-stage.json"
        environment = dict(
            os.environ,
            TMPDIR=str(tmpdir),
            LIWENFUEL_WASM5=str(fake_wasm5),
            LF_SECURITY_RECORD=str(lab_record),
        )
        environment.pop("LIWENFUEL_V8_EXEC", None)
        process = subprocess.run(
            [str(CLI), "conformance", "--vectors", str(lab_vectors), "--json"],
            env=environment,
            capture_output=True,
            text=True,
        )
        assert process.returncode in (0, 3), (process.stdout, process.stderr)
        staged = json.loads(lab_record.read_text(encoding="utf-8"))
        assert Path(staged["module"]) != lab_vectors / "input.wasm"
        assert Path(staged["module"]).parent.parent == tmpdir
        assert staged["sha256"] == hashlib.sha256(metered.read_bytes()).hexdigest()
        assert staged["module_mode"] == 0o600
        assert staged["dir_mode"] == 0o700

        level_vectors = work / "level vectors"
        level_vectors.mkdir()
        shutil.copyfile(metered, level_vectors / "input.wasm")
        (level_vectors / "c0.json").write_text(json.dumps({
            "level": "C0", "module": "input.wasm", "invoke": "run",
            "expect": {"loads": True},
        }), encoding="utf-8")
        level_record = work / "level-v8-stage.json"
        environment = dict(
            os.environ,
            TMPDIR=str(tmpdir),
            PATH=str(bin_dir) + os.pathsep + os.environ["PATH"],
            LF_SECURITY_RECORD=str(level_record),
            LF_REAL_NODE=real_node,
        )
        environment.pop("LIWENFUEL_V8_EXEC", None)
        process = subprocess.run(
            [str(CLI), "conformance-levels", "--vectors", str(level_vectors), "--json"],
            env=environment,
            capture_output=True,
            text=True,
        )
        assert process.returncode == 6, (process.stdout, process.stderr)
        staged = json.loads(level_record.read_text(encoding="utf-8"))
        assert Path(staged["module"]) != level_vectors / "input.wasm"
        assert Path(staged["module"]).parent.parent == tmpdir
        assert staged["sha256"] == hashlib.sha256(metered.read_bytes()).hexdigest()
        assert staged["script_mode"] == 0o600
        assert staged["module_mode"] == 0o600
        assert staged["dir_mode"] == 0o700

    print("cli-security: embedded executor, private stages, and wasm5 snapshot passed")

def main():
    if not CLI.is_file():
        raise SystemExit(f"missing CLI: {CLI}")
    test_budget_decision()
    if "--decision-only" in sys.argv:
        return
    version = subprocess.run([str(CLI), "--version"], capture_output=True, text=True, check=True).stdout.strip()
    package_version = next(
        line.split("=", 1)[1].strip().strip('"')
        for line in (ROOT / "moon.mod").read_text(encoding="utf-8").splitlines()
        if line.startswith("version =")
    )
    match = re.fullmatch(r"([0-9]+)\.([0-9]+)\.([0-9]+)", package_version)
    assert match is not None, f"unexpected package version: {package_version}"
    semver = tuple(int(part) for part in match.groups())
    expected_spec = "LFS-1/LFS-2" if semver >= (0, 5, 1) else "LFS-1"
    assert version == f"liwenfuel {package_version} ({expected_spec})", version
    with tempfile.TemporaryDirectory(prefix="lf audit tests ") as temporary:
        work = Path(temporary)
        test_cli_security(work)
        spaced_module = work / "module with spaces.wasm"
        shutil.copyfile(MODULE, spaced_module)
        common = ["--module", str(spaced_module), "--export", "run", "--cli", str(CLI)]

        out = work / "reports with spaces"
        summary, run_dir = invoke([*common, "--budget", "3"], 0, "complete", out)
        assert summary["bound"] == 3
        assert summary["verification_ok"] is True
        conditional = ["--module", str(FILL_MODULE), "--export", "run", "--cli", str(CLI),
                       "--symbolic-params", "0:0:1024", "--invoke-args-json", "[1024]"]
        admitted, admitted_dir = invoke([*conditional, "--budget", "142"], 0, "complete", work / "admit")
        assert admitted["bound"] == 142 and admitted["conditional_admission"]["guest_executed"] is False
        assert admitted["report_sha256"]["admit"] == hashlib.sha256((admitted_dir / "admit.json").read_bytes()).hexdigest()
        refused, _ = invoke([*conditional, "--budget", "141"], 1, "decision", work / "admit over budget")
        assert refused["conditional_admission"]["decision"] == "fail"
        action_dir, action_output, action_admission = run_action(
            work / "action admit", work / "runner admit", budget="142", module=FILL_MODULE,
            symbolic_params="0:0:1024", invocation="[1024]",
        )
        assert action_output["decision"] == "pass"
        assert action_admission["invocation_arguments"] == [1024]
        assert action_admission["report_sha256"]["admit"] == hashlib.sha256(
            (action_dir / "reports" / "admit.json").read_bytes()
        ).hexdigest()
        assert (run_dir / "module.original.wasm").is_file()
        assert (run_dir / "module.metered.wasm").is_file()
        first_run = summary["run_id"]
        artifact_dir, action_output, action_summary = run_action(out, work / "runner pass")
        assert action_output["decision"] == "pass"
        assert action_summary["run_id"] != first_run
        assert (artifact_dir / "reports" / "module.metered.wasm").is_file()
        assert not list(artifact_dir.glob("runs/*"))

        _, _, concurrent_summary = run_action(out, work / "runner concurrent writer")
        assert concurrent_summary["decision"] == "pass"
        assert concurrent_summary["run_id"] != action_summary["run_id"]
        first_metadata = work / "first-run-id.json"
        first_metadata.write_text(json.dumps({
            "run_id": action_summary["run_id"], "run_dir": action_summary["run_dir"],
        }), encoding="utf-8")
        artifact_dir, action_output, selected_summary = run_parser(
            out, first_metadata, 0, work / "runner concurrent reader", 0,
        )
        assert action_output["decision"] == "pass"
        assert selected_summary["run_id"] == action_summary["run_id"]
        assert json.loads((out / "audit-summary.json").read_text(encoding="utf-8"))["run_id"] == concurrent_summary["run_id"]
        assert (artifact_dir / "reports" / "module.metered.wasm").is_file()

        summary, _ = invoke([*common, "--budget", "2"], 1, "decision", out)
        assert summary["run_id"] != first_run
        assert any("exceeds budget" in problem for problem in summary["problems"])
        assert (out / "runs" / first_run / "audit-summary.json").is_file()
        artifact_dir, action_output, action_summary = run_action(out, work / "runner fail", budget="2", expected=1)
        assert action_output["decision"] == "fail"
        assert action_summary["run_id"] != summary["run_id"]
        assert (artifact_dir / "audit-summary.json").is_file()
        assert (artifact_dir / "reports" / "audit-summary.json").is_file()
        assert not (artifact_dir / "reports" / "module.metered.wasm").exists()

        summary, _ = invoke([*common, "--budget", "0"], 1, "decision", out)
        assert summary["budget"] == 0
        assert any("exceeds budget" in problem for problem in summary["problems"])

        summary, run_dir = invoke(["--module", str(work / "missing.wasm"), "--export", "run", "--budget", "3"], 1, "preflight", work / "missing")
        assert summary["module_sha256"] is None
        assert not (run_dir / "bound.json").exists()

        invoke(["--module", str(MODULE), "--export", "run", "--budget", "bad"], 1, "arguments", work / "bad-budget")
        oversized_budget = "9" * 5000
        summary, _ = invoke(
            ["--module", str(MODULE), "--export", "run", "--budget", oversized_budget],
            1, "arguments", work / "oversized-budget",
        )
        assert summary["budget"] is None
        assert any("64-bit" in problem for problem in summary["problems"])
        artifact_dir, action_output, fallback = run_action(
            work / "oversized action", work / "runner oversized", budget=oversized_budget, expected=1,
        )
        assert action_output["decision"] == "fail"
        assert fallback["stage"] == "arguments"
        assert fallback["budget"] is None
        assert (artifact_dir / "audit-summary.json").is_file()
        invoke(["--module", str(MODULE), "--export", "run"], 1, "arguments", work / "missing-budget")
        invoke(["--module", str(MODULE), "--export", "run", "--budget", "3", "--cli", str(work / "no-cli")], 1, "preflight", work / "missing-cli")

        cases = (
            ("bound-fail", "bound"),
            ("instrument-fail", "instrument"),
            ("missing-module", "instrument"),
            ("wrong-bytes", "instrument"),
            ("verify-fail", "verify"),
            ("replace-metered", "verify"),
            ("invalid-bound", "bound"),
            ("invalid-instrument", "instrument"),
            ("invalid-verify", "verify"),
        )
        for mode, stage in cases:
            fake = work / f"fake {mode}"
            fake_cli(fake, mode)
            environment = dict(os.environ, FAKE_MODE=mode, FAKE_REAL_CLI=str(CLI))
            out = work / mode
            process = subprocess.run(
                ["sh", str(ACTION), "--module", str(MODULE), "--export", "run", "--budget", "3", "--cli", str(fake), "--out", str(out)],
                capture_output=True,
                text=True,
                env=environment,
            )
            assert process.returncode == 1, (mode, process.stdout, process.stderr)
            document = json.loads((out / "audit-summary.json").read_text(encoding="utf-8"))
            validate_summary(document)
            assert document["stage"] == stage, (mode, document)
            assert document["decision"] == "fail"
            assert document["problems"]
            if mode == "verify-fail":
                assert document["commands"]["verify"]["exit_code"] == 3
                assert document["verification_ok"] is False
        test_snapshot_replacement()
        test_archive_failures(work)

        artifact_dir, action_output, fallback = run_action(work / "setup failure", work / "runner setup", ready="false", expected=1)
        assert action_output["decision"] == "fail"
        assert fallback["stage"] == "preflight"
        assert fallback["run_dir"]
        assert (artifact_dir / "audit-summary.json").is_file()

        artifact_dir, action_output, fallback = run_parser(work / "missing-summary", work / "missing-run-id", 1, work / "runner fallback", 1)
        assert action_output["decision"] == "fail"
        assert fallback["run_dir"] == ""
        assert fallback["budget"] == 3
        assert fallback["problems"]
        assert not (artifact_dir / "reports").exists()

        stale_metadata = work / "stale-run-id.json"
        stale_metadata.write_text(json.dumps({"run_id": "run-stale", "run_dir": "runs/run-stale"}), encoding="utf-8")
        artifact_dir, _, fallback = run_parser(out, stale_metadata, 0, work / "runner stale", 1)
        assert fallback["run_id"] == "unavailable-123-1"
        assert fallback["run_dir"] == ""
        assert fallback["problems"]
        assert not (artifact_dir / "reports").exists()

        malformed_out = work / "malformed-summary"
        malformed_out.mkdir()
        (malformed_out / "audit-summary.json").write_text("[]", encoding="utf-8")
        metadata = work / "malformed-run-id.json"
        metadata.write_text(json.dumps({"run_id": "run-malformed", "run_dir": "runs/run-malformed"}), encoding="utf-8")
        _, _, fallback = run_parser(malformed_out, metadata, 1, work / "runner malformed", 1)
        assert fallback["decision"] == "fail"
        assert fallback["problems"]

        artifact_dir, action_output, tilde_summary = run_action("~/audit home", work / "runner tilde", home=work)
        assert action_output["decision"] == "pass"
        assert tilde_summary["run_id"].startswith("run-")
        assert (work / "audit home" / tilde_summary["run_dir"] / "module.metered.wasm").is_file()
        assert (artifact_dir / "reports" / "module.metered.wasm").is_file()

    schema_status = "validated" if AUDIT_VALIDATOR is not None else "not executed (jsonschema unavailable)"
    print(f"audit: local Action contract passed; audit-v1 schema: {schema_status}")
    test_consumer_workflow()
    test_ci_cache_contract()
    print(f"audit: contract cases passed (consumer workflow, CI cache contract, run identity, snapshots, archive integrity, report contracts, setup failure, fallback, tilde paths, oversized budgets, concurrent summaries, CLI security); audit-v1 schema: {schema_status}")


if __name__ == "__main__":
    main()
