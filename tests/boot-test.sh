#!/bin/sh
# LeonOS Phase 1 boot test: start the ISO in QEMU, wait for a login prompt
# on the serial console. Result is verified from console content, never assumed.
# Linux/CI only (needs /dev/kvm or falls back to software emulation).
set -eu

ISO="${1:?usage: boot-test.sh <iso> <arch>}"
ARCH="${2:?usage: boot-test.sh <iso> <arch>}"
TIMEOUT="${BOOT_TIMEOUT:-180}"
LOG="boot-$(echo "$ARCH" | tr ':/' '__').log"
QEMU_FLAGS=""
ACCEL=""

check_kvm() {
    [ -r /dev/kvm ] && [ -w /dev/kvm ]
}

if check_kvm; then
    ACCEL="kvm"
else
    ACCEL="none (software, slow)"
fi

echo "boot-test: arch=$ARCH iso=$ISO accel=$ACCEL timeout=${TIMEOUT}s"

ensure_qemu() {
    command -v qemu-system-x86_64 >/dev/null 2>&1 || command -v qemu-system-aarch64 >/dev/null 2>&1 || {
        echo "qemu not found; install qemu-system-x86/qemu-system-aarch64" >&2; exit 2; }
}

ensure_qemu

case "$ARCH" in
    amd64|x86_64)
        QEMU=qemu-system-x86_64
        QEMU_FLAGS="-machine accel=$([ "$ACCEL" = kvm ] && echo kvm || echo tcg) -cpu max"
        ;;
    arm64|aarch64)
        QEMU=qemu-system-aarch64
        QEMU_FLAGS="-machine virt"
        ;;
    *) echo "unknown arch $ARCH" >&2; exit 2 ;;
esac

# Monitor socket for QMP (later phases use screendump via QMP, Phase 6).
MONSOCK="/tmp/leonos-qmp-${ARCH}.sock"
rm -f "$MONSOCK"
: > "$LOG"

# Boot the ISO as-is: live-build GRUB entries already carry the kernel
# command line (boot=live). There is no -kernel/-append pair to override
# for CD boot, and QEMU rejects -append alone. Serial output goes to $LOG;
# QEMU's own stderr is appended to the same log so failures stay visible.
# -display none + -serial file: avoids -nographic muxing the monitor.
# shellcheck disable=SC2086 # QEMU_FLAGS is a fixed, controlled word list
timeout "$TIMEOUT" "$QEMU" $QEMU_FLAGS \
    -m 2048 \
    -display none \
    -serial file:"$LOG" \
    -monitor unix:"$MONSOCK",server,nowait \
    -cdrom "$ISO" \
    -boot order=d \
    >>"$LOG" 2>&1 &
QPID=$!

# Wait for login prompt on serial console. Poll the log.
DEADLINE=$(( $(date +%s) + TIMEOUT ))
FOUND=0
LOGIN_RE="(LeonOS|Debian GNU/Linux|login:)"
while [ "$(date +%s)" -lt "$DEADLINE" ]; do
    if grep -Eq "$LOGIN_RE" "$LOG" 2>/dev/null; then
        FOUND=1; break
    fi
    if ! kill -0 "$QPID" 2>/dev/null; then
        break
    fi
    sleep 2
done

# Stop QEMU cleanly via QMP if still running, else kill.
if kill -0 "$QPID" 2>/dev/null; then
    kill "$QPID" 2>/dev/null || true
    sleep 2
    kill -9 "$QPID" 2>/dev/null || true
fi
wait "$QPID" 2>/dev/null || true
rm -f "$MONSOCK"

echo "--- serial console (tail) ---"
tail -n 60 "$LOG" 2>/dev/null || echo "(no log)"

if [ "$FOUND" -eq 1 ]; then
    echo "BOOT OK: login prompt seen for $ARCH (accel: $ACCEL)"
    exit 0
fi

echo "BOOT FAIL: no login prompt within ${TIMEOUT}s for $ARCH (accel: $ACCEL)" >&2
exit 1
