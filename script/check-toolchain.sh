#!/bin/sh
# Toolchain floor (plan 4.1): moonc must be >= 1.0.0-rc1.
#
# The upstream installer only serves the `latest` nightly for this channel
# (pinned 0.1.20261126 artifacts return 403), so CI records and enforces a
# floor instead of silently trusting an unbounded version.
set -eu
command -v moon >/dev/null 2>&1 || { echo "toolchain: moon not found" >&2; exit 1; }
command -v moonc >/dev/null 2>&1 || { echo "toolchain: moonc not found" >&2; exit 1; }

MOON_VER=$(moon version 2>/dev/null | head -1)
MOONC_VER=$(moonc -v 2>/dev/null | head -1)
[ -n "$MOONC_VER" ] || { echo "toolchain: cannot read moonc version" >&2; exit 1; }

# 取 moonc 版本里的主版本号：v1.0.0-rc1+... -> 1
MAJOR=$(echo "$MOONC_VER" | sed -n 's/.*v\([0-9][0-9]*\)\..*/\1/p' | head -1)
if [ -z "$MAJOR" ]; then
  echo "toolchain: FAIL cannot parse a major version from '$MOONC_VER'" >&2
  exit 1
fi
if [ "$MAJOR" -lt 1 ]; then
  echo "toolchain: FAIL moonc $MOONC_VER is below the 1.0.0-rc1 floor" >&2
  exit 1
fi
echo "toolchain: $MOON_VER"
echo "toolchain: $MOONC_VER (major $MAJOR >= 1)"
