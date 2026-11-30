# YP-M1-DES-008 / M1.2: prewarmed image so hosted ubuntu-latest can do an
# INCREMENTAL four-step E2E (build -> devtool -> deploy -> gdbserver) instead of
# a forbidden cold build (plan §3.4). Built ONLY on the local 32c/128G host by
# scripts/m1/make-prewarm.sh; pushed to GHCR; pulled by .github/workflows/m1-dev.yml.
#
# Build context layout (staged by make-prewarm.sh, see its header):
#   context/
#     downloads/     <- host DL_DIR (/work/downloads), git2 included
#     sstate-dev/    <- host /work/sstate/dev (dev edition only)
#     yp-sdk-test/   <- installed FULL eSDK, kept at its ORIGINAL absolute path
#                       /work/yp-sdk-test. DO NOT relocate: eSDK sstate sigdata
#                       records this absolute path; relocation makes devtool
#                       build see 0% sstate hit and rebuild from network (hang).
#                       Set: environment-setup-*, site-config-*, version-*,
#                       .devtoolbase, buildtools/, conf/, layers/, workspace/,
#                       tmp/sysroots/, sstate-cache/. tmp/work is NOT needed:
#                       measured devtool-smoke passes in 67s with sstate-cache
#                       alone (tmp/work only adds ~2G for no benefit).
#
# Design deviation (DES-008 §3.1 wanted /opt/yp-sdk): measured on 32c host that
# relocating the eSDK breaks sstate (0% match, devtool build hangs >15min), while
# keeping /work/yp-sdk-test passes devtool-smoke in 66s. Correctness wins; the
# four-step --sdk-env and workflow point at /work/yp-sdk-test accordingly.
#
# Non-root jenkins (UID/GID 1000) kept; /work writable. The build-host hashserve
# socket path in conf/local.conf is reset to "auto" so bitbake self-starts its
# server inside the fresh container instead of dialing a nonexistent /work/s2build sock.
FROM ghcr.io/zeek-zhao/yp-builder:wrynose-m0

USER root

# Host tools for Step3 deploy (qemu/ssh/scp/debugfs) and Step4 (gdb).
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      qemu-system-x86 qemu-system-common openssh-client gdb e2fsprogs \
      rsync tar xz-utils file \
    && rm -rf /var/lib/apt/lists/*

# Warm caches. eSDK staged at its original absolute path to preserve sstate hits.
# COPY --chown avoids a separate `chown -R` layer that would duplicate every byte
# into a second ~20G layer (overlayfs copy-up); measured image size went 40.8G ->
# ~22G with this change. jenkins is pre-created as UID/GID 1000 in the base image.
COPY --chown=1000:1000 downloads/    /work/downloads/
COPY --chown=1000:1000 sstate-dev/   /work/sstate/dev/
COPY --chown=1000:1000 yp-sdk-test/  /work/yp-sdk-test/

# Sanitize for container: self-managed hashserve; drop stale server locks from
# the build host; create jenkins-owned work dirs. No recursive chown here —
# COPY --chown above already set ownership without an extra copy-up layer.
RUN sed -i 's#^BB_HASHSERVE = "unix:///work/s2build/build/hashserve.sock"#BB_HASHSERVE = "auto"#' \
      /work/yp-sdk-test/conf/local.conf && \
    find /work/yp-sdk-test -maxdepth 2 \( -name 'bitbake.lock' -o -name 'bitbake.sock' \) -delete 2>/dev/null; \
    mkdir -p /work/e2e /work/repo

USER jenkins
WORKDIR /work
