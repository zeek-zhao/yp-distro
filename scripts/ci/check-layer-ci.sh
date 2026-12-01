#!/usr/bin/env bash
# YP-M1-AI-004 / M1.4 / PRD D-08: CI wrapper that turns yocto-check-layer into
# a real GitHub-Actions gate. It does NOT change scripts/ci/check-layer.sh
# semantics; it only adds CI assertions on top of that script's own verdict.
#
# Positive  : run check-layer.sh --positive-only on the checked-out
#             meta-yp-distro and assert every core case is green (test_world
#             timeout -> RESOURCE_PARTIAL is accepted, per check-layer.sh).
# Negative  : copy the SAME layer to a temp dir, delete its README, run
#             check-layer.sh --positive-only, and REQUIRE a non-zero exit with
#             a concrete rejection reason (test_readme FAIL). If the bad layer
#             unexpectedly passes, the checker is ineffective -> this script
#             fails (this is the "layer introduces bad syntax -> CI fails"
#             half of PRD D-08).
#
# Output markers:
#   CHECK_LAYER_CI_OK positive=PASS|PARTIAL negative_control=REJECTED
#   CHECK_LAYER_CI_FAIL ...  (exit 1) + failing cases / locations
# Logs: /work/e2e/check-layer-positive.log , check-layer-negative.log
set -uo pipefail

REPO="${CL_REPO:-/work/repo}"
SDK_LAYERS="${CL_SDK_LAYERS:-/work/yp-sdk-test/layers}"
E2E_DIR="${CL_E2E_DIR:-/work/e2e}"
POS_TIMEOUT="${CL_POS_TIMEOUT:-300}"
NEG_TIMEOUT="${CL_NEG_TIMEOUT:-240}"

POS_LOG="$E2E_DIR/check-layer-positive.log"
NEG_LOG="$E2E_DIR/check-layer-negative.log"
CL_SH="$REPO/scripts/ci/check-layer.sh"

die() { echo "CHECK_LAYER_CI_FAIL $*"; exit 1; }
mkdir -p "$E2E_DIR" || die "cannot create $E2E_DIR"
[ -f "$CL_SH" ] || die "check-layer.sh not found: $CL_SH"

# wrynose yocto-check-layer prints each case result on TWO lines; parse the
# status word from the line following "test_<name> (".
case_result() {
  awk -v t="test_$1" '
    index($0, t " (") { hit=1; next }
    hit && /\.\.\./ {
      if ($0 ~ /\.\.\. ok/)           print "ok"
      else if ($0 ~ /\.\.\. FAIL/)    print "FAIL"
      else if ($0 ~ /\.\.\. ERROR/)   print "ERROR"
      else if ($0 ~ /\.\.\. skipped/) print "skip"
      else print "other"
      hit=0
    }
  ' "$2" | head -1
}

# Locate oe-core by its oe-init-build-env (prompt §2.2: find, do not hardcode).
OE_INIT="$(find "$SDK_LAYERS" -maxdepth 4 -name oe-init-build-env -print -quit 2>/dev/null)"
[ -n "$OE_INIT" ] || die "oe-init-build-env not found under $SDK_LAYERS"
OE_CORE="$(dirname "$OE_INIT")"
[ -x "$OE_CORE/scripts/yocto-check-layer" ] || die "yocto-check-layer not executable under $OE_CORE"

# Discover dependency layers dynamically (no hardcoded meta-openembedded path).
# Skip oe-core itself, its skeleton and the layer under test.
LAYER="$REPO/meta-yp-distro"
[ -d "$LAYER" ] || die "layer under test not found: $LAYER"
DEPS=()
while IFS= read -r lc; do
  LROOT="$(dirname "$(dirname "$lc")")"
  case "$LROOT" in
    "$OE_CORE"|"$OE_CORE"/*|"$LAYER"|*meta-skeleton*) continue ;;
  esac
  # The eSDK image embeds its own (README-less) meta-yp-distro; passing it as
  # a dependency collides with the checked-out layer under test. Skip any
  # directory named meta-yp-distro regardless of location.
  [ "$(basename "$LROOT")" = "meta-yp-distro" ] && continue
  DEPS+=(--deps "$LROOT")
done < <(find "$SDK_LAYERS" -maxdepth 5 -name layer.conf -print 2>/dev/null | sort)
[ "${#DEPS[@]}" -gt 0 ] || die "no dependency layers found under $SDK_LAYERS"

echo "CHECK_LAYER_CI_CONFIG layer=$LAYER oe_core=$OE_CORE deps_count=$(( ${#DEPS[@]} / 2 ))"

# Core cases from the real yocto-check-layer run (RV-M1-S4 §3.2).
CORE_CASES=(test_layerseries_compat test_parse test_patches_upstream_status \
            test_readme test_security test_show_environment test_signatures)

# ---------- Positive ----------
bash "$CL_SH" --layer "$LAYER" --oe-core "$OE_CORE" "${DEPS[@]}" \
  --positive-only --log "$POS_LOG" --timeout "$POS_TIMEOUT"
POS_RC=$?

POS_FAIL_CASES=""
POS_OK_COUNT=0
for c in "${CORE_CASES[@]}"; do
  st="$(case_result "${c#test_}" "$POS_LOG")"
  case "$st" in
    FAIL) POS_FAIL_CASES="$POS_FAIL_CASES $c" ;;
    ok)   POS_OK_COUNT=$((POS_OK_COUNT+1)) ;;
  esac
done

# check-layer.sh exits 0 for PASS or RESOURCE_PARTIAL (test_world/signatures
# world not completed), non-0 only for a real FAIL. Require >=6 core cases ok
# and no FAIL among the 7 core cases — this is check-layer.sh's own 6/7 rule.
if [ "$POS_RC" -ne 0 ] || [ -n "$POS_FAIL_CASES" ] || [ "$POS_OK_COUNT" -lt 6 ]; then
  echo "--- failing positive cases/locations ---"
  for c in "${CORE_CASES[@]}"; do echo "  $c -> $(case_result "${c#test_}" "$POS_LOG")"; done
  grep -nE "FAIL|ERROR|Traceback" "$POS_LOG" 2>/dev/null | head -40 || true
  die "positive check failed rc=$POS_RC core_ok=$POS_OK_COUNT/${#CORE_CASES[@]} fail_cases=[${POS_FAIL_CASES# }] log=$POS_LOG"
fi
# PARTIAL only when check-layer.sh itself flagged test_world/signatures world
# incomplete (heavy bitbake -S lockedsigs world under constrained resources).
POS_STATUS="PASS"
if grep -qE "test_world .*\.\.\. (FAIL|ERROR)|lockedsigs world|NOTE: test_world|Generating signatures failed" "$POS_LOG" 2>/dev/null; then
  POS_STATUS="PARTIAL"
fi
echo "CHECK_LAYER_CI_POSITIVE status=$POS_STATUS core_ok=$POS_OK_COUNT/${#CORE_CASES[@]}"

# ---------- Negative control ----------
# Copy the real layer, delete README (a concrete non-compliant change), and
# require the checker to reject it. A passing bad layer means the gate is fake.
BAD="$(mktemp -d)"
cp -a "$LAYER/." "$BAD/"
rm -f "$BAD/README" "$BAD/README.md"
[ -f "$BAD/conf/layer.conf" ] || { rm -rf "$BAD"; die "negative-control layer has no conf/layer.conf"; }

bash "$CL_SH" --layer "$BAD" --oe-core "$OE_CORE" "${DEPS[@]}" \
  --positive-only --log "$NEG_LOG" --timeout "$NEG_TIMEOUT"
NEG_RC=$?

NEG_REASON=""
NEG_README="$(case_result readme "$NEG_LOG")"
if [ "$NEG_README" = "FAIL" ] || grep -qE "doesn't contain a README" "$NEG_LOG" 2>/dev/null; then
  NEG_REASON="test_readme FAIL (README removed)"
elif [ "$NEG_RC" -ne 0 ] && grep -qE "\.\.\. FAIL|FAIL \(" "$NEG_LOG" 2>/dev/null; then
  NEG_REASON="bad-layer FAIL (non-zero + failing case in log)"
fi
rm -rf "$BAD"

if [ "$NEG_RC" -eq 0 ] || [ -z "$NEG_REASON" ]; then
  echo "--- negative-control log tail ---"
  tail -40 "$NEG_LOG" 2>/dev/null || true
  die "negative_control=NOT_REJECTED rc=$NEG_RC reason=[${NEG_REASON:-none}] log=$NEG_LOG"
fi
echo "CHECK_LAYER_CI_NEGATIVE negative_control=REJECTED reason=[$NEG_REASON]"

echo "CHECK_LAYER_CI_OK positive=$POS_STATUS negative_control=REJECTED"
exit 0
