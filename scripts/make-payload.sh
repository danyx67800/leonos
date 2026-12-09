#!/usr/bin/env bash
# Build the LeonOS OTA payload tarball for one architecture (Phase 7).
# Linux only, root required. A Debian trixie rootfs is the payload tree:
# leon-updater verifies its hash from the signed manifest and syncs it
# over the installed root.
#
# Usage: make-payload.sh <amd64|arm64> <version> <outdir>
set -euo pipefail

ARCH=${1:?usage: make-payload.sh <amd64|arm64> <version> <outdir>}
VERSION=${2:?usage: make-payload.sh <amd64|arm64> <version> <outdir>}
OUTDIR=${3:?usage: make-payload.sh <amd64|arm64> <version> <outdir>}
case "$ARCH" in
    amd64) KERNEL=amd64; GRUB=amd64 ;;
    arm64) KERNEL=arm64; GRUB=arm64 ;;
    *) echo "unknown arch: $ARCH" >&2; exit 2 ;;
esac
case "$VERSION" in
    v[0-9]*) VERSION=${VERSION#v} ;;
esac
if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "invalid version: $VERSION" >&2
    exit 2
fi
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 2; }
command -v debootstrap >/dev/null 2>&1 || { echo "debootstrap not found" >&2; exit 2; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
ROOTFS="$WORK/rootfs"
mkdir -p "$ROOTFS" "$OUTDIR"

timeout 1200 debootstrap --arch="$ARCH" --variant=minbase \
  --include=systemd-sysv,initramfs-tools,cryptsetup-initramfs,linux-image-$KERNEL,grub-efi-$GRUB,btrfs-progs,sudo \
  trixie "$ROOTFS" http://deb.debian.org/debian

mkdir -p "$ROOTFS/etc/leonos"
printf 'NAME="LeonOS"\nVERSION="%s"\nARCH="%s"\n' "$VERSION" "$ARCH" \
  > "$ROOTFS/etc/leonos-release"
printf 'LeonOS %s (%s)\n' "$VERSION" "$ARCH" > "$ROOTFS/etc/motd"

OUT="$OUTDIR/leonos-$VERSION-$ARCH.tar.gz"
tar -czf "$OUT" -C "$ROOTFS" .
echo "OK: $OUT"
sha256sum "$OUT"
