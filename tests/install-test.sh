#!/usr/bin/env bash
# Install LeonOS into a disk image with installer/leon-install and verify the
# result. Root only, Linux only (loop devices, LUKS, QEMU).
#
# Usage: install-test.sh [amd64|arm64] [yes|no]
#   amd64 yes  -> install, verify, boot the installed disk
#   arm64 no   -> install and verify only
set -euo pipefail

ARCH=${1:-amd64}
BOOT=${2:-yes}
case "$ARCH" in
    amd64) KERNEL=amd64; GRUB=amd64 ;;
    arm64) KERNEL=arm64; GRUB=arm64 ;;
    *) echo "unknown arch: $ARCH" >&2; exit 2 ;;
esac
[ "$(id -u)" -eq 0 ] || { echo "run as root" >&2; exit 2; }

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d /var/tmp/leon-install-test.XXXXXX)
ROOTFS="$WORK/rootfs"
IMAGE="$WORK/disk.img"
MOUNT="$WORK/mnt"
PASS="$WORK/passphrase"
RECOVERY="$WORK/recovery.txt"
CONFIG="$WORK/install.json"
LOG="$ROOT_DIR/install-test-$ARCH.log"
LOOP=""

fail() {
    echo "install-test FAIL: $*" >&2
    exit 1
}

cleanup() {
    set +e
    umount -R "$MOUNT" 2>/dev/null
    cryptsetup close verifyroot 2>/dev/null
    cryptsetup close verifyrecovery 2>/dev/null
    [ -n "$LOOP" ] && losetup -d "$LOOP" 2>/dev/null
    [ -f "$WORK/debootstrap.log" ] && tail -n 40 "$WORK/debootstrap.log" >&2
    [ -f "$LOG" ] && tail -n 40 "$LOG" >&2
    rm -rf "$WORK"
}
trap cleanup EXIT

echo "install-test: building a Debian trixie rootfs for $ARCH with debootstrap"
mkdir -p "$ROOTFS"
# debootstrap directly on the runner (root). It mounts /proc, /sys and /dev
# in stage 2, so it runs in this shell, not nested further. 20 minutes max.
timeout 1200 debootstrap --arch="$ARCH" --variant=minbase \
  --include=systemd-sysv,initramfs-tools,cryptsetup-initramfs,linux-image-$KERNEL,grub-efi-$GRUB,btrfs-progs,sudo \
  trixie "$ROOTFS" http://deb.debian.org/debian 2>&1 | tee "$WORK/debootstrap.log"

printf '%s' 'leonos-test-pass' > "$PASS"
chmod 600 "$PASS"
timeout 60 truncate -s 10G "$IMAGE" || fail "truncate timed out or failed"

cat > "$CONFIG" <<EOF
{
  "target": "$IMAGE",
  "wipe": true,
  "hostname": "leonos",
  "rootfs": "$ROOTFS",
  "recovery_out": "$RECOVERY",
  "user": {
    "name": "leon",
    "full_name": "Leon Test",
    "password_file": "$PASS"
  }
}
EOF
chmod 600 "$CONFIG"

echo "install-test: running the installer (30 minutes max)"
timeout 1800 python3 "$ROOT_DIR/installer/leon-install" --config "$CONFIG" 2>&1 | tee "$LOG"

# Trace the verify phase: a bare exit 1 after INSTALL OK must name its line.
set -x
echo "install-test: verifying the installed disk"
LOOP=$(timeout 60 losetup --find --partscan --show "$IMAGE") \
    || fail "losetup --partscan timed out or failed"
# udevadm settle can hang when no udev daemon answers (containers, some
# runners). Bound it to 30s and continue; the partition check below is the
# real gate.
timeout 30 udevadm settle || true
# In CI the partition nodes can appear after udevadm returns (run
# 48419484783: p3 missing at cryptsetup). Wait for them; also create any
# missing node from /proc/partitions if udev never does (container).
for _try in $(seq 1 30); do
    ok=1
    for index in 1 2 3; do
        [ -e "${LOOP}p${index}" ] || ok=0
    done
    [ "$ok" -eq 1 ] && break
    [ "$_try" -eq 15 ] && {
        loopnum=${LOOP##*/loop}
        for index in 1 2 3; do
            [ -e "${LOOP}p${index}" ] || {
                minor=$(awk -v n="${loopnum}p${index}" '$2 == n {print $3}' /proc/partitions)
                [ -n "$minor" ] && mknod "${LOOP}p${index}" b 7 "$minor" 2>/dev/null || true
            }
        done
    }
    sleep 1
done
for index in 1 2 3; do
    [ -e "${LOOP}p${index}" ] || fail "missing partition p${index}"
done

# cryptsetup needs the node to be readable; a node created by mknod above
# may still lack permissions in the container. Best effort, then the real
# gate is the isLuks call itself.
chmod 600 "${LOOP}p1" "${LOOP}p2" "${LOOP}p3" 2>/dev/null || true
timeout 60 cryptsetup isLuks "${LOOP}p3" || fail "p3 is not a LUKS volume"
LUKS_DUMP=$(timeout 60 cryptsetup luksDump "${LOOP}p3" 2>/dev/null) || fail "luksDump failed"
# luksDump prints "Version:\t2" (a tab, not a space). Match any space.
if ! grep -Eq '^Version:[[:space:]]+2([[:space:]]|$)' <<< "$LUKS_DUMP"; then
    fail "not LUKS2"
fi

timeout 120 cryptsetup open --key-file "$PASS" "${LOOP}p3" verifyroot \
    || fail "cannot open LUKS volume with the passphrase"
mkdir -p "$MOUNT"
timeout 60 mount -o subvol=@ /dev/mapper/verifyroot "$MOUNT" \
    || fail "cannot mount the installed root (subvol=@)"

grep -q '^NAME="LeonOS"' "$MOUNT/etc/leonos-release" || fail "missing leonos-release"
grep -qx 'leonos' "$MOUNT/etc/hostname" || fail "wrong hostname"
grep -q 'subvol=@home' "$MOUNT/etc/fstab" || fail "fstab lacks @home"
grep -q '^cryptroot UUID=' "$MOUNT/etc/crypttab" || fail "crypttab entry missing"
grep -q '^leon:' "$MOUNT/etc/shadow" || fail "user account missing"
grep -q '^root:!' "$MOUNT/etc/shadow" || fail "root is not locked"
grep -q 'unprivileged_bpf_disabled=2' \
    "$MOUNT/etc/sysctl.d/90-leonos-hardening.conf" || fail "hardening file missing"
grep -q 'console=ttyS0' "$MOUNT/etc/default/grub" || fail "serial console missing"

timeout 60 mount "${LOOP}p2" "$MOUNT/boot" || fail "cannot mount /boot"
ls "$MOUNT"/boot/vmlinuz-* >/dev/null 2>&1 || fail "no kernel on /boot"
ls "$MOUNT"/boot/initrd.img-* >/dev/null 2>&1 || fail "no initramfs on /boot"
grep -q 'cryptroot' "$MOUNT/boot/grub/grub.cfg" || fail "GRUB does not reference cryptroot"

timeout 60 mount "${LOOP}p1" "$MOUNT/boot/efi" || fail "cannot mount ESP"
if [ "$ARCH" = "amd64" ]; then
    [ -f "$MOUNT/boot/efi/EFI/BOOT/BOOTX64.EFI" ] || fail "missing BOOTX64.EFI"
else
    [ -f "$MOUNT/boot/efi/EFI/BOOT/BOOTAA64.EFI" ] || fail "missing BOOTAA64.EFI"
fi

[ "$(stat -c %a "$RECOVERY")" = "600" ] || fail "recovery file mode is not 600"
grep -q '^LEON-' "$RECOVERY" || fail "recovery key missing"

timeout 60 umount "$MOUNT/boot/efi" || fail "cannot unmount ESP"
timeout 60 umount "$MOUNT/boot" || fail "cannot unmount /boot"
timeout 60 umount "$MOUNT" || fail "cannot unmount installed root"
timeout 60 cryptsetup close verifyroot || fail "cannot close verify volume"

timeout 120 cryptsetup open --key-file "$RECOVERY" "${LOOP}p3" verifyrecovery \
    || fail "cannot open LUKS volume with the recovery key"
timeout 60 cryptsetup close verifyrecovery || fail "cannot close the recovery test volume"

timeout 60 losetup -d "$LOOP" || fail "cannot detach loop device"
LOOP=""

echo "install-test: PASS ($ARCH install, verify)"

if [ "$BOOT" = "yes" ]; then
    sh "$ROOT_DIR/tests/installed-boot-test.sh" "$IMAGE" "$PASS" "$ARCH" \
        "$ROOT_DIR/boot-installed-$ARCH.log"
fi

echo "install-test: ALL PASS ($ARCH, boot=$BOOT)"
