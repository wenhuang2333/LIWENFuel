#!/usr/bin/env python3
import hashlib
import os
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECK = ROOT / "script/check-toolchain.sh"
INSTALL = ROOT / "script/install_moonbit.sh"


def write_manifest(home):
    rows = []
    for directory in (home / "bin", home / "lib"):
        for path in sorted(item for item in directory.rglob("*") if item.is_file() or item.is_symlink()):
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            rows.append(f"{digest}  {path.relative_to(home).as_posix()}\n")
    (home / ".liwenfuel-toolchain.sha256").write_text("".join(sorted(rows)), encoding="utf-8")


def fake_toolchain(home, moon_version, moonc_version):
    bin_dir = home / "bin"
    core = home / "lib" / "core"
    bin_dir.mkdir(parents=True)
    core.mkdir(parents=True)
    moon = bin_dir / "moon"
    moon.write_text(
        "#!/bin/sh\n"
        "printf '%s\\n' "
        f"'moon {moon_version} (fake)' "
        f"'moonc {moonc_version} (fake)' "
        f"'moonrun {moon_version} (fake)'\n",
        encoding="utf-8",
    )
    moon.chmod(0o755)
    moonc = bin_dir / "moonc"
    moonc.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
    moonc.chmod(0o755)
    (core / "core.txt").write_text("locked core\n", encoding="utf-8")


def main():
    lock = (ROOT / "script/toolchain.lock").read_text(encoding="utf-8")
    values = dict(line.split("=", 1) for line in lock.splitlines() if line)
    for name, value in values.items():
        if name.endswith("SHA256"):
            assert re.fullmatch(r"[0-9a-f]{64}", value), (name, value)

    accepted = subprocess.run(["sh", str(CHECK)], capture_output=True, text=True)
    assert accepted.returncode == 0, (accepted.stdout, accepted.stderr)

    with tempfile.TemporaryDirectory(prefix="lf toolchain tests ") as temporary:
        work = Path(temporary)
        fake_bin = work / "bin"
        fake_bin.mkdir()
        moon = fake_bin / "moon"
        moon.write_text(
            "#!/bin/sh\n"
            "printf '%s\\n' "
            "'moon 0.0.0' "
            "'moonc v0.0.0' "
            "'moonrun 0.0.0'\n",
            encoding="utf-8",
        )
        moon.chmod(0o755)
        (fake_bin / "moonc").write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
        (fake_bin / "moonc").chmod(0o755)
        environment = dict(os.environ, PATH=f"{fake_bin}{os.pathsep}{os.environ['PATH']}")
        rejected = subprocess.run(["sh", str(CHECK)], capture_output=True, text=True, env=environment)
        assert rejected.returncode != 0
        assert "does not match" in rejected.stderr

        missing_manifest = work / "missing-manifest"
        fake_toolchain(missing_manifest, values["MOONBIT_VERSION"], values["MOONC_VERSION"])
        environment["MOON_HOME"] = str(missing_manifest)
        refused = subprocess.run(["sh", str(INSTALL)], capture_output=True, text=True, env=environment)
        assert refused.returncode != 0
        assert "content manifest missing" in refused.stderr

        reusable = work / "reusable"
        fake_toolchain(reusable, values["MOONBIT_VERSION"], values["MOONC_VERSION"])
        write_manifest(reusable)
        environment["MOON_HOME"] = str(reusable)
        accepted = subprocess.run(["sh", str(INSTALL)], capture_output=True, text=True, env=environment)
        assert accepted.returncode == 0, (accepted.stdout, accepted.stderr)
        (reusable / "lib" / "core" / "core.txt").write_text("tampered core\n", encoding="utf-8")
        rejected = subprocess.run(["sh", str(INSTALL)], capture_output=True, text=True, env=environment)
        assert rejected.returncode != 0
        assert "does not match its locked manifest" in rejected.stderr

        occupied = work / "occupied"
        occupied.mkdir()
        (occupied / "keep.txt").write_text("keep", encoding="utf-8")
        environment["MOON_HOME"] = str(occupied)
        refused = subprocess.run(["sh", str(INSTALL)], capture_output=True, text=True, env=environment)
        assert refused.returncode != 0
        assert "not empty" in refused.stderr
        assert (occupied / "keep.txt").read_text(encoding="utf-8") == "keep"

    print("toolchain: 6 cases passed (locked hashes, exact versions, manifest refusal, verified reuse, tamper rejection, non-destructive install refusal)")


if __name__ == "__main__":
    main()
