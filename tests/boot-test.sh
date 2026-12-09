#!/bin/sh
# LeonOS Phase 1 boot test: start the ISO in QEMU, wait for a login prompt
# on the serial console. Result is verified from console content, never assumed.
# QMP screendumps show progress (GRUB menu, kernel decompression, login)
# even when serial output is empty. Linux/CI only.
set -eu

ISO="${1:?usage: boot-test.sh <iso> <arch>}"
ARCH="${2:?usage: boot-test.sh <iso> <arch>}"
# arm64 runs without KVM on the CI runner (TCG only): needs more time.
case "$ARCH" in
    arm64|aarch64) TIMEOUT="${BOOT_TIMEOUT:-600}" ;;
    *)             TIMEOUT="${BOOT_TIMEOUT:-300}" ;;
esac
LOG="boot-$(echo "$ARCH" | tr ':/' '__').log"
SHOT="boot-$(echo "$ARCH" | tr ':/' '__')-shot.ppm"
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

# Monitor socket for QMP. Screenshot at the end shows where boot stopped.
MONSOCK="/tmp/leonos-qmp-${ARCH}.sock"
rm -f "$MONSOCK"
: > "$LOG"

screendump() {
    # QMP screendump via a small python client (socat/nc may be absent).
    # $SHOT is a relative path: QEMU resolves it against its cwd; make it
    # absolute so the file lands next to the log in the workspace.
    ABS_SHOT="$PWD/$SHOT"
    python3 - "$MONSOCK" "$ABS_SHOT" <<'PYEOF'
import socket, json, sys
sock_path, out = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(10)
s.connect(sock_path)
f = s.makefile("rw")
print("greeting:", f.readline().strip()[:200])
def cmd(obj):
    f.write(json.dumps(obj) + "\n"); f.flush()
    line = f.readline()
    print("resp:", line.strip()[:300])
    return json.loads(line) if line else {}
cmd({"execute": "qmp_capabilities"})
r = cmd({"execute": "screendump", "arguments": {"filename": out}})
print("screendump result:", r)
s.close()
PYEOF
}

# Boot the ISO as-is: live-build GRUB entries carry boot=live plus
# console=ttyS0 (see scripts/build-iso.sh --bootappend-live).
# VGA console is kept (-display none still provides a VGA device for
# screendumps) so GRUB/keyboard progress is visible in $SHOT.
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

DEADLINE=$(( $(date +%s) + TIMEOUT ))
FOUND=0
LOGIN_RE="(LeonOS|Debian GNU/Linux|login:)"
SHOT_DONE=0
while [ "$(date +%s)" -lt "$DEADLINE" ]; do
    if grep -Eq "$LOGIN_RE" "$LOG" 2>/dev/null; then
        FOUND=1; break
    fi
    if ! kill -0 "$QPID" 2>/dev/null; then
        break
    fi
    sleep 5
    NOW=$(date +%s)
    LEFT=$((DEADLINE - NOW))
    echo "boot-test: still booting $ARCH ... ${LEFT}s left, serial $(wc -c < "$LOG") bytes"
    # Mid-boot screenshot after ~25% of the budget: shows GRUB menu state.
    if [ "$SHOT_DONE" -eq 0 ] && [ "$LEFT" -lt $((TIMEOUT * 3 / 4)) ]; then
        SHOT_DONE=1
        echo "boot-test: mid-boot screenshot"
        screendump || echo "mid-boot screendump failed"
        ls -l "$SHOT" 2>/dev/null || true
    fi
done

if kill -0 "$QPID" 2>/dev/null; then
    kill "$QPID" 2>/dev/null || true
    sleep 2
    kill -9 "$QPID" 2>/dev/null || true
fi
wait "$QPID" 2>/dev/null || true
rm -f "$MONSOCK"

if [ -f "$SHOT" ]; then
    ls -l "$SHOT"
else
    echo "no screenshot produced"
fi

echo "--- serial console (tail) ---"
tail -n 60 "$LOG" 2>/dev/null || echo "(no log)"
echo "screenshot: $SHOT (upload as artifact for inspection)"

if [ "$FOUND" -eq 1 ]; then
    echo "BOOT OK: login prompt seen for $ARCH (accel: $ACCEL)"
    exit 0
fi

echo "BOOT FAIL: no login prompt within ${TIMEOUT}s for $ARCH (accel: $ACCEL)" >&2
exit 1
