#!/bin/sh
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
. "$ROOT/script/toolchain.lock"
HOME_DIR=${MOON_HOME:-$HOME/.moon}
case "$HOME_DIR" in
  /*) ;;
  *) HOME_DIR="$PWD/$HOME_DIR" ;;
esac
BIN_DIR="$HOME_DIR/bin"
MANIFEST="$HOME_DIR/.liwenfuel-toolchain.sha256"
TEMP_DIR=$(mktemp -d "${TMPDIR:-/tmp}/liwenfuel-moonbit.XXXXXX")
trap 'rm -rf "$TEMP_DIR"' EXIT HUP INT TERM

manifest_rows() {
  python3 - "$HOME_DIR" <<'PY'
import hashlib
import os
import stat
import sys
from pathlib import Path

home = Path(sys.argv[1]).resolve()
rows = []


def hash_regular(path):
    descriptor = os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    try:
        if not stat.S_ISREG(os.fstat(descriptor).st_mode) or os.fstat(descriptor).st_mode & 0o444 == 0:
            raise ValueError("not a readable regular file")
        digest = hashlib.sha256()
        while True:
            chunk = os.read(descriptor, 1024 * 1024)
            if not chunk:
                break
            digest.update(chunk)
        return digest.hexdigest()
    finally:
        os.close(descriptor)


try:
    for name in ("bin", "lib"):
        root = home / name
        if not stat.S_ISDIR(root.lstat().st_mode):
            raise ValueError(f"{name} is not a real directory")
        pending = [root]
        while pending:
            directory = pending.pop()
            with os.scandir(directory) as entries:
                children = sorted(entries, key=lambda entry: entry.name)
            for entry in children:
                path = Path(entry.path)
                relative = path.relative_to(home).as_posix()
                info = entry.stat(follow_symlinks=False)
                if stat.S_ISDIR(info.st_mode):
                    pending.append(path)
                    continue
                if stat.S_ISREG(info.st_mode):
                    digest = hash_regular(path)
                elif stat.S_ISLNK(info.st_mode):
                    target = path.resolve(strict=True)
                    try:
                        target.relative_to(home)
                    except ValueError as error:
                        raise ValueError(f"symbolic link escapes MoonBit home: {relative}") from error
                    if not stat.S_ISREG(target.lstat().st_mode):
                        raise ValueError(f"symbolic link does not target a regular file: {relative}")
                    digest = hash_regular(target)
                else:
                    raise ValueError(f"special file in MoonBit installation: {relative}")
                rows.append(f"{digest}  {relative}\n")
    sys.stdout.write("".join(sorted(rows)))
except (OSError, RuntimeError, ValueError) as error:
    print(f"install: cannot inventory MoonBit content: {error}", file=sys.stderr)
    sys.exit(1)
PY
}

verify_installation() {
  if [ -L "$MANIFEST" ] || [ ! -f "$MANIFEST" ]; then
    echo "install: content manifest missing: $MANIFEST; use a fresh MOON_HOME" >&2
    exit 1
  fi
  if ! manifest_rows > "$TEMP_DIR/current.sha256"; then
    echo "install: cannot inventory the existing MoonBit installation" >&2
    exit 1
  fi
  if ! cmp -s "$MANIFEST" "$TEMP_DIR/current.sha256"; then
    echo "install: existing MoonBit content does not match its locked manifest" >&2
    exit 1
  fi
  PATH="$BIN_DIR:$PATH" sh "$ROOT/script/check-toolchain.sh"
  echo "install: verified locked content and versions in $HOME_DIR"
}

if [ -x "$BIN_DIR/moon" ]; then
  verify_installation
  exit 0
fi
if [ -e "$HOME_DIR" ]; then
  if ! find "$HOME_DIR" -mindepth 1 -print -quit > "$TEMP_DIR/occupied"; then
    echo "install: cannot inspect $HOME_DIR" >&2
    exit 1
  fi
  if [ -s "$TEMP_DIR/occupied" ]; then
    echo "install: $HOME_DIR is not empty; set MOON_HOME to a fresh directory" >&2
    exit 1
  fi
fi

case "$(uname -ms)" in
  'Darwin arm64')
    TARGET=darwin-aarch64
    ARCHIVE_SHA256=$DARWIN_AARCH64_SHA256
    ;;
  'Linux x86_64')
    TARGET=linux-x86_64
    ARCHIVE_SHA256=$LINUX_X86_64_SHA256
    ;;
  'Linux aarch64')
    TARGET=linux-aarch64
    ARCHIVE_SHA256=$LINUX_AARCH64_SHA256
    ;;
  *)
    echo "install: unsupported platform: $(uname -ms)" >&2
    exit 1
    ;;
esac

ARCHIVE="$TEMP_DIR/moonbit.tar.gz"
CORE="$TEMP_DIR/core.tar.gz"
curl -fsSL --retry 3 --retry-all-errors "https://cli.moonbitlang.com/binaries/latest/moonbit-$TARGET.tar.gz" -o "$ARCHIVE"
printf '%s  %s\n' "$ARCHIVE_SHA256" "$ARCHIVE" | shasum -a 256 -c -
curl -fsSL --retry 3 --retry-all-errors "https://cli.moonbitlang.com/cores/core-latest.tar.gz" -o "$CORE"
printf '%s  %s\n' "$CORE_SHA256" "$CORE" | shasum -a 256 -c -

mkdir -p "$HOME_DIR/lib"
tar -xzf "$ARCHIVE" -C "$HOME_DIR"
tar -xzf "$CORE" -C "$HOME_DIR/lib"
ln -sfn moon "$BIN_DIR/moonx"
chmod +x "$BIN_DIR"/* "$BIN_DIR/internal/tcc"
PATH="$BIN_DIR:$PATH" "$BIN_DIR/moon" -C "$HOME_DIR/lib/core" bundle --warn-list -a --all
PATH="$BIN_DIR:$PATH" "$BIN_DIR/moon" -C "$HOME_DIR/lib/core" bundle --warn-list -a --target wasm-gc --quiet
PATH="$BIN_DIR:$PATH" sh "$ROOT/script/check-toolchain.sh"
if ! manifest_rows > "$TEMP_DIR/install.sha256"; then
  echo "install: cannot inventory the new MoonBit installation" >&2
  exit 1
fi
mv "$TEMP_DIR/install.sha256" "$MANIFEST"
chmod 444 "$MANIFEST"
echo "install: $HOME_DIR"
