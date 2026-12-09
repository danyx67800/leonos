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

export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-$(git log -1 --format=%ct 2>/dev/null || echo 0)}"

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
    --bootappend-live "boot=live components console=ttyS0,115200n8 console=tty0 earlyprintk=serial,ttyS0,115200" \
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
mkdir -p artifacts
cp "$ISO" "artifacts/leonos-0.1.0-phase1-${LB_ARCH}.iso"
( cd artifacts && sha256sum "leonos-0.1.0-phase1-${LB_ARCH}.iso" > "leonos-0.1.0-phase1-${LB_ARCH}.iso.sha256" )
echo "OK: artifacts/leonos-0.1.0-phase1-${LB_ARCH}.iso"
sha256sum artifacts/leonos-0.1.0-phase1-"${LB_ARCH}".iso
