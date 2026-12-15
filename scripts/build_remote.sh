#!/usr/bin/env bash
# Remote/*.c -> 4 段 16KB 位置无关 ARM64 代码（macOS / Linux 通用）
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/remote"
mkdir -p "$OUT"

CLANG="${CLANG:-$(command -v clang || true)}"
if [ -z "$CLANG" ]; then
  echo "!! clang not found (install Xcode Command Line Tools or clang)"
  exit 1
fi

size_of() { wc -c < "$1" | tr -d ' '; }

# 补零到固定长度（用 python，避开 BSD/GNU stat / truncate 差异）
pad_to() {
  python3 - "$1" "$2" <<'PY'
import sys
path, want = sys.argv[1], int(sys.argv[2])
cur = len(open(path, 'rb').read())
if cur > want:
    raise SystemExit(f"!! {path} exceeds {want} ({cur} bytes)")
with open(path, 'r+b') as fh:
    fh.truncate(want)
PY
}

build_one() {
  local name="$1" src="$ROOT/Remote/$2"
  local obj="$OUT/$name.o" bin="$OUT/$name.bin"
  "$CLANG" -target arm64-apple-ios15.0 -arch arm64 -c -O2 -fPIC \
      -fno-stack-protector -fno-asynchronous-unwind-tables \
      -nostdlib -ffreestanding -I"$ROOT/Remote" \
      -o "$obj" "$src"
  rm -f "$bin"
  python3 "$ROOT/scripts/extract_section.py" "$obj" "__text" "$bin" 0x4000
  pad_to "$bin" 16384
  printf "  %-12s %6s bytes\n" "$name" "$(size_of "$bin")"
}

echo "== building remote payloads =="
build_one autofire    remote_autofire.c
build_one ghost       remote_ghost.c
build_one playermodes remote_playermodes.c
build_one silent      remote_silent.c
echo "== done: $OUT =="
