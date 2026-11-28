#!/usr/bin/env bash
# M1-S7 / DES-008: cross-compile yp-demo from scripts/dev/yp-demo.c with the
# eSDK toolchain, emitting a -g -O0 binary with a build-id for Step3 deploy
# (YP_DEMO_MARKER) and Step4 gdbserver (breakpoint + source line).
# Success: YP_DEMO_BUILD_OK. Failure: BUILD_DEMO_FAIL (non-zero).
# Requires a sourced environment-setup-* (CC set) or --cc <compiler>.
set -uo pipefail

OUT=""
SRC=""
CC_OVERRIDE=""
WORKDIR=""

usage() {
  echo "usage: build-demo.sh --output <path> [--src <file>] [--cc <compiler>] [--workdir <dir>]"
  echo "  --output  <path>   output binary path (required)"
  echo "  --src     <file>   C source (default scripts/dev/yp-demo.c next to this script)"
  echo "  --cc      <cmd>    cross compiler (default \$CC from eSDK env)"
  echo "  --workdir <dir>    scratch dir (optional)"
}

while [ $# -gt 0 ]; do
  case "$1" in
    --output)  OUT="${2:-}"; shift 2 ;;
    --src)     SRC="${2:-}"; shift 2 ;;
    --cc)      CC_OVERRIDE="${2:-}"; shift 2 ;;
    --workdir) WORKDIR="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown arg: $1" >&2; usage >&2; exit 2 ;;
  esac
done

fail() { echo "BUILD_DEMO_FAIL reason=$*"; exit 1; }
step() { echo; echo "=== $* ==="; }

[ -n "$OUT" ] || fail "missing --output"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
[ -n "$SRC" ] || SRC="$SCRIPT_DIR/yp-demo.c"
[ -f "$SRC" ] || fail "source not found: $SRC"

CC_BIN="$CC_OVERRIDE"
[ -n "$CC_BIN" ] || CC_BIN="${CC:-}"
[ -n "$CC_BIN" ] || fail "no cross compiler (source eSDK environment-setup-* or pass --cc)"

# Keep the FULL eSDK CC command: it carries -march, -fstack-protector and,
# crucially, --sysroot=<target sysroot>. Taking only the first word drops
# --sysroot and makes the cross-gcc unable to find stdio.h in the target sysroot.
read -r -a CC_ARGS <<< "$CC_BIN"
command -v "${CC_ARGS[0]}" >/dev/null 2>&1 || fail "compiler not in PATH: ${CC_ARGS[0]}"

mkdir -p "$(dirname "$OUT")" || fail "cannot create output dir: $(dirname "$OUT")"

step "compile yp-demo ($SRC -> $OUT)"
# -g -O0 gives source lines for gdb list; build-id for traceability.
# Override eSDK's -O2/-D_FORTIFY_SOURCE with -O0 -U_FORTIFY_SOURCE to avoid
# the 'FORTIFY requires optimization' warning; debug info is the goal here.
"${CC_ARGS[@]}" -g -O0 -U_FORTIFY_SOURCE -Wl,--build-id=sha1 -o "$OUT" "$SRC"
RC=$?
[ "$RC" -eq 0 ] || fail "compile rc=$RC"
[ -f "$OUT" ] && [ -x "$OUT" ] || fail "output binary missing/not executable"

step "assert debug_info and build-id"
readelf -S "$OUT" 2>/dev/null | grep -q '\.debug_info' || fail "no .debug_info section"
readelf -n "$OUT" 2>/dev/null | grep -qi 'Build ID' || fail "no build-id"
BID="$(readelf -n "$OUT" 2>/dev/null | awk '/Build ID/{print $3; exit}')"
echo "BUILD_ID=$BID"
file "$OUT" 2>/dev/null || true

echo
echo "YP_DEMO_BUILD_OK output=$OUT build_id=$BID"
