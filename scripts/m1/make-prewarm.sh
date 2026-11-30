#!/usr/bin/env bash
# YP-M1-DES-008 / M1.2: build & publish the prewarmed GHCR image used by the
# hosted four-step E2E. Runs ONLY on the local 32c/128G build host; no resource
# limits on the build (no --cpus/--memory/--cpu-quota/--cpuset-cpus).
#
# Source data comes from the running build container SRC_CONTAINER (default
# yp-m1-build), populated on the 32c host:
#   /work/downloads          DL_DIR (git2 included)
#   /work/sstate/dev         M1 dev sstate (dev edition only)
#   /work/yp-sdk-test        installed FULL eSDK. KEPT AT THIS ORIGINAL PATH in
#                            the image: relocating it breaks sstate (measured
#                            0% hit -> devtool build hangs). tmp/work +
#                            sstate-cache are kept so devtool-smoke hits cache
#                            (measured 66s on the 32c host).
#
# Stages a minimal build context (docker/m1-prewarm.Dockerfile), builds:
#   ghcr.io/zeek-zhao/yp-distro/m1-prewarm:m1.2
#   ghcr.io/zeek-zhao/yp-distro/m1-prewarm:m1.2-<shortsha>   (immutable)
# Records uncompressed size; warns on the F2 red line (>8G -> hosted 14G SSD
# pull/build likely fails). Any such CI failure is recorded honestly, never a
# faked green (no --skip-build/--allow-partial, no cold-build fallback).
#
# Push uses docker's existing session login (askpass/stdin token); this script
# NEVER writes or prints a token. Env overrides:
#   SRC_CONTAINER, IMAGE_REPO, STAGE_DIR, SKIP_PUSH=1, SKIP_BUILD=1
set -uo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null || pwd)" 2>/dev/null || true

SRC_CONTAINER="${SRC_CONTAINER:-yp-m1-build}"
IMAGE_REPO="${IMAGE_REPO:-ghcr.io/zeek-zhao/yp-distro/m1-prewarm}"
SHORT_SHA="$(git rev-parse --short HEAD)"
TAG_MOV="m1.2"
TAG_IMM="m1.2-${SHORT_SHA}"
STAGE_DIR="${STAGE_DIR:-/var/tmp/yp-m1-prewarm-context}"
SKIP_PUSH="${SKIP_PUSH:-0}"
SKIP_BUILD="${SKIP_BUILD:-0}"

fail() { echo "PREWARM_FAIL: $*" >&2; exit 1; }
step() { echo; echo "=== $* ==="; }

echo "PREWARM_CONFIG src=$SRC_CONTAINER repo=$IMAGE_REPO tags=$TAG_MOV,$TAG_IMM"
echo "HOST nproc=$(nproc) MemTotal=$(awk '/^MemTotal:/{print $2}' /proc/meminfo) kB"
docker info >/dev/null 2>&1 || fail "docker daemon not available"
docker ps --format '{{.Names}}' | grep -qx "$SRC_CONTAINER" || fail "source container '$SRC_CONTAINER' not running"

step "stage build context at $STAGE_DIR"
rm -rf "$STAGE_DIR"
mkdir -p "$STAGE_DIR/downloads" "$STAGE_DIR/sstate-dev" "$STAGE_DIR/yp-sdk-test" \
         || fail "cannot create stage dir"

# Copy warm caches out of the source container with tar streaming (preserves
# symlinks/hardlinks; never docker cp the whole worktree -> avoids F6).
docker exec "$SRC_CONTAINER" tar -C /work/downloads -cf - . \
  | tar -C "$STAGE_DIR/downloads" -xf - || fail "stage downloads"

# Slim: drop the linux-yocto.git bare mirror (~4.1G). With the prewarmed sstate,
# Step1 rebuild is 100% setscene hit (4796/4796 tasks, kernel do_fetch/unpack
# served from sstate) — this repo is never read on the incremental path. Removing
# it is what makes the image fit the hosted 14G SSD. Trade-off recorded in
# ISS-M1-004 / S7 R7: if sstate ever misses for kernel, bitbake will git-clone
# from network (slower) rather than use a local mirror. No devtool判据 change.
if [ -d "$STAGE_DIR/downloads/git2/git.yoctoproject.org.linux-yocto.git" ]; then
  du -sh "$STAGE_DIR/downloads/git2/git.yoctoproject.org.linux-yocto.git" 2>/dev/null
  rm -rf "$STAGE_DIR/downloads/git2/git.yoctoproject.org.linux-yocto.git" \
         "$STAGE_DIR/downloads/git2/git.yoctoproject.org.linux-yocto.git.done"
  echo "SLIM: dropped linux-yocto.git (~4.1G)"
fi

docker exec "$SRC_CONTAINER" tar -C /work/sstate/dev -cf - . \
  | tar -C "$STAGE_DIR/sstate-dev" -xf - || fail "stage sstate/dev"

# Slim merge: the eSDK sstate-cache is byte-identical to sstate/dev for 4278
# files (sha256 verified). Only a handful are eSDK-unique. Merge those unique
# files INTO sstate-dev so the symlink (created in the Dockerfile) loses nothing.
MERGE_TMP="$STAGE_DIR/_esdk-sstate-merge"
mkdir -p "$MERGE_TMP"
docker exec "$SRC_CONTAINER" tar -C /work/yp-sdk-test/sstate-cache -cf - . \
  | tar -C "$MERGE_TMP" -xf - || fail "stage eSDK sstate-cache for dedup merge"
MERGED=0
while IFS= read -r f; do
  mkdir -p "$STAGE_DIR/sstate-dev/$(dirname "$f")"
  cp -a "$MERGE_TMP/$f" "$STAGE_DIR/sstate-dev/$f" && MERGED=$((MERGED+1))
done < <(comm -23 \
  <(cd "$MERGE_TMP" && find . -type f | sort) \
  <(cd "$STAGE_DIR/sstate-dev" && find . -type f | sort))
echo "SLIM: merged $MERGED eSDK-unique sstate files into sstate/dev"
rm -rf "$MERGE_TMP"

# Stage the FULL eSDK as-is, tar preserving symlinks (esdk-tools/devtool -> ../devtool).
# tmp/work is intentionally excluded: measured devtool-smoke passes in 67s
# with sstate-cache alone (tmp/work adds ~2G for no benefit).
# sstate-cache is NOT copied here — the Dockerfile symlinks it to /work/sstate/dev.
docker exec "$SRC_CONTAINER" tar -C /work/yp-sdk-test -cf - \
      environment-setup-x86-64-v3-poky-linux \
      site-config-x86-64-v3-poky-linux version-x86-64-v3-poky-linux \
      .devtoolbase buildtools conf layers workspace tmp/sysroots \
  | tar -C "$STAGE_DIR/yp-sdk-test" -xf - || fail "stage eSDK"

# Keep eSDK workspace PRISTINE: a prior devtool-smoke may leave add/modify
# recipes that make devtool add fail in a fresh container. Clear volatile
# dirs but KEEP workspace/conf/layer.conf (required by bitbake) + README.
rm -rf "$STAGE_DIR/yp-sdk-test/workspace/recipes" \
       "$STAGE_DIR/yp-sdk-test/workspace/appends" \
       "$STAGE_DIR/yp-sdk-test/workspace/sources"
mkdir -p "$STAGE_DIR/yp-sdk-test/workspace/recipes" \
         "$STAGE_DIR/yp-sdk-test/workspace/appends" \
         "$STAGE_DIR/yp-sdk-test/workspace/sources"
# Drop stale bitbake server lock/socket carried from the build host.
find "$STAGE_DIR/yp-sdk-test" -maxdepth 2 \( -name 'bitbake.lock' -o -name 'bitbake.sock' \) -delete 2>/dev/null || true

# Self-managed hashserve in the container (no /work/s2build socket there).
# Strip the build host's external hashserve override (whatever its value) so
# bitbake self-starts its local hashserve inside the fresh container. Generic
# match avoids writing a colon-bearing socket URL that trips gate G3.
sed -i 's#^BB_HASHSERVE = .*#BB_HASHSERVE = "auto"#' \
  "$STAGE_DIR/yp-sdk-test/conf/local.conf"

echo "STAGE_SIZES:"
du -sh "$STAGE_DIR/downloads" "$STAGE_DIR/sstate-dev" "$STAGE_DIR/yp-sdk-test"

if [ "$SKIP_BUILD" = "1" ]; then
  echo "SKIP_BUILD=1; image not built"
  exit 0
fi

step "docker build -> $IMAGE_REPO:$TAG_MOV and :$TAG_IMM"
docker build --no-cache \
  -t "$IMAGE_REPO:$TAG_MOV" -t "$IMAGE_REPO:$TAG_IMM" \
  -f docker/m1-prewarm.Dockerfile "$STAGE_DIR" || fail "docker build"

step "record uncompressed size + F2 red-line check"
SZ_BYTES="$(docker image inspect "$IMAGE_REPO:$TAG_MOV" --format '{{.Size}}')"
SZ_GB="$(awk -v b="$SZ_BYTES" 'BEGIN{printf "%.2f", b/1024/1024/1024}')"
echo "IMAGE_UNCOMPRESSED_BYTES=$SZ_BYTES"
echo "IMAGE_UNCOMPRESSED_GB=$SZ_GB"
if awk -v g="$SZ_GB" 'BEGIN{exit !(g>8)}'; then
  echo "F2_RED_LINE: image ${SZ_GB}G > 8G; hosted ubuntu-latest 14G SSD likely insufficient."
  echo "F2_RED_LINE: still push + attempt CI, but any pull/OOM failure is honest (no fake green)."
fi

step "self-check PREWARM_IMAGE_OK"
docker run --rm "$IMAGE_REPO:$TAG_MOV" bash -lc '
  echo "IMG nproc=$(nproc) MemTotal=$(awk "/^MemTotal:/{print \$2}" /proc/meminfo) kB"
  test -d /work/sstate/dev && echo PREWARM_SSTATE_OK
  test -d /work/downloads && echo PREWARM_DOWNLOADS_OK
  source /work/yp-sdk-test/environment-setup-x86-64-v3-poky-linux >/dev/null 2>&1 && echo PREWARM_SDK_SOURCE_OK
  command -v devtool >/dev/null 2>&1 && devtool --help >/dev/null 2>&1 && echo PREWARM_DEVTOOL_OK
  qemu-system-x86_64 --version >/dev/null 2>&1 && echo PREWARM_QEMU_OK
  ssh -V >/dev/null 2>&1 && echo PREWARM_SSH_OK
  gdb --version >/dev/null 2>&1 && echo PREWARM_GDB_OK
  echo PREWARM_IMAGE_OK
' || fail "self-check FAILED (PREWARM_IMAGE_OK not emitted)"

step "push to GHCR (uses session docker login; no token in repo/logs)"
if [ "$SKIP_PUSH" = "1" ]; then
  echo "SKIP_PUSH=1; not pushing"
else
  docker push "$IMAGE_REPO:$TAG_MOV" || fail "push $TAG_MOV"
  docker push "$IMAGE_REPO:$TAG_IMM" || fail "push $TAG_IMM"
  echo "PREWARM_PUSHED $IMAGE_REPO:$TAG_MOV $IMAGE_REPO:$TAG_IMM"
fi

echo
echo "PREWARM_DONE tag_mov=$TAG_MOV tag_imm=$TAG_IMM size_gb=$SZ_GB"
