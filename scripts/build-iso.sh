#!/bin/sh
# LeonOS ISO build (Phase 1: minimal bootable Trixie image).
# Linux only. Never run on macOS: no GNU userland assumptions, no ISO build on the Mac.
# Delegates all real work to live-build with the config tree in image/config/.
# live-build needs root: in CI run this script via sudo (the runner user has
# passwordless sudo). On a dev VM, run it as root.
set -eu

ARCH="${1:-$(uname -m)}"
case "$ARCH" in
    x86_64|amd64) LB_ARCH=amd64 ;;
    aarch64|arm64) LB_ARCH=arm64 ;;
    *) echo "unknown arch: $ARCH" >&2; exit 2 ;;
esac

if ! command -v lb >/dev/null 2>&1; then
    echo "live-build not found. Install: apt-get install live-build" >&2
    exit 2
fi

# SOURCE_DATE_EPOCH must be a valid non-negative integer; an empty or
# ISO-datetime value makes live-build fail ("invalid time value").
case "${SOURCE_DATE_EPOCH:-}" in
    ''|*[!0-9]*) SOURCE_DATE_EPOCH="$(git log -1 --format=%ct 2>/dev/null || echo 0)" ;;
esac
export SOURCE_DATE_EPOCH

# ISO name uses the release version when provided (release workflow passes
# the tag version); local/main builds keep the legacy phase1 name.
VERSION="${LEONOS_VERSION:-0.1.0-phase1}"
case "$VERSION" in
    v[0-9]*) VERSION="${VERSION#v}" ;;
esac
if [ "$VERSION" = "0.1.0" ]; then
    ISO_NAME="leonos-0.1.0-phase1-${LB_ARCH}.iso"
else
    ISO_NAME="leonos-${VERSION}-${LB_ARCH}.iso"
fi
# /etc/leonos-release inside the ISO reports the same VERSION x.y.z.
RELEASE_VERSION="${VERSION%%-*}"
case "$RELEASE_VERSION" in
    [0-9]*.[0-9]*.[0-9]*) ;;
    *) RELEASE_VERSION="0.1.0" ;;
esac
printf 'NAME="LeonOS"\nVERSION="%s"\nARCH="%s"\n' "$RELEASE_VERSION" "$LB_ARCH" \
    > image/config/includes.chroot/etc/leonos-release
printf 'LeonOS %s (%s)\n' "$RELEASE_VERSION" "$LB_ARCH" \
    > image/config/includes.chroot/etc/motd

case "$LB_ARCH" in
    amd64) LB_FLAVOUR=amd64; LB_BOOTLOADERS="grub-pc,grub-efi" ;;
    arm64) LB_FLAVOUR=arm64; LB_BOOTLOADERS="grub-efi" ;;
esac

echo "Building LeonOS minimal ISO for $LB_ARCH (suite trixie)..."
cd image
lb clean --purge 2>/dev/null || true
lb config \
    --distribution trixie \
    --parent-distribution trixie \
    --mirror-bootstrap http://deb.debian.org/debian \
    --mirror-chroot http://deb.debian.org/debian \
    --mirror-binary http://deb.debian.org/debian \
    --mirror-chroot-security http://security.debian.org/debian-security \
    --mirror-binary-security http://security.debian.org/debian-security \
    --keyring-packages debian-archive-keyring \
    --architecture "$LB_ARCH" \
    --binary-images iso-hybrid \
    --iso-application "LeonOS" \
    --iso-volume "LeonOS" \
    --bootloaders "$LB_BOOTLOADERS" \
    --initsystem systemd \
    --initramfs live-boot \
    --linux-flavours "$LB_FLAVOUR" \
    --linux-packages linux-image \
    --bootappend-live "boot=live components username=demo console=ttyS0,115200n8 console=tty0 earlyprintk=serial,ttyS0,115200" \
    --apt-recommends false \
    --checksums sha256 \
    --memtest none
lb build
cd ..

ISO=""
# shellcheck disable=SC2043 # glob pattern, not a literal single file
for f in image/*.iso; do
    [ -f "$f" ] && ISO="$f"
done
if [ -z "$ISO" ] || [ ! -f "$ISO" ]; then
    echo "ISO not produced" >&2; exit 1
fi
# Live (post v0.1.4): the ISO must carry the GUI binaries. They are built
# by CI (compositor, shell, leon-privacy) and copied into the chroot tree
# by the workflow before `lb build` runs (see .github/workflows/build.yml
# and release.yml). Without them an ISO would boot to a text console only,
# which is the defect fixed here. This check makes that failure loud.
for f in image/config/includes.chroot/usr/bin/leon-compositor image/config/includes.chroot/usr/bin/leon-shell image/config/includes.chroot/usr/bin/leon-privacy; do
    if [ ! -x "$f" ]; then
        echo "GUI binary missing in ISO staging: $f" >&2
        echo "Build compositor/shell/privacy first (see build.yml)." >&2
        exit 1
    fi
done
mkdir -p artifacts
cp "$ISO" "artifacts/$ISO_NAME"
( cd artifacts && sha256sum "$ISO_NAME" > "${ISO_NAME}.sha256" )
echo "OK: artifacts/$ISO_NAME (version $RELEASE_VERSION)"
sha256sum "artifacts/$ISO_NAME"
