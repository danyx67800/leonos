#!/bin/sh
# Boot an installed LeonOS disk image in QEMU, unlock the LUKS volume with
# the passphrase on the serial console, and wait for a login prompt.
# The result is read from the serial log, never assumed. amd64 only in Phase 6.
set -eu

IMAGE=${1:?usage: installed-boot-test.sh <image> <passphrase-file> [amd64] [log]}
PASSFILE=${2:?usage: installed-boot-test.sh <image> <passphrase-file> [amd64] [log]}
ARCH=${3:-amd64}
LOG=${4:-boot-installed.log}

[ "$ARCH" = "amd64" ] || {
    echo "boot test supports amd64 only in Phase 6 (got $ARCH)" >&2
    exit 2
}
[ -f "$IMAGE" ] || { echo "missing disk image: $IMAGE" >&2; exit 2; }
[ -f "$PASSFILE" ] || { echo "missing passphrase file: $PASSFILE" >&2; exit 2; }
command -v qemu-system-x86_64 >/dev/null 2>&1 || {
    echo "qemu-system-x86_64 not found" >&2
    exit 2
}

CODE=""
for candidate in /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd; do
    if [ -f "$candidate" ]; then
        CODE=$candidate
        break
    fi
done
[ -n "$CODE" ] || { echo "OVMF firmware not found (package ovmf)" >&2; exit 2; }

case "$CODE" in
    *4M*) VARS=/usr/share/OVMF/OVMF_VARS_4M.fd ;;
    *) VARS=/usr/share/OVMF/OVMF_VARS.fd ;;
esac
[ -f "$VARS" ] || { echo "OVMF variables not found: $VARS" >&2; exit 2; }

WORK=$(mktemp -d /var/tmp/leon-boot-test.XXXXXX)
VARS_COPY="$WORK/vars.fd"
SOCK="$WORK/serial.sock"
QPID=""

# shellcheck disable=SC2329
cleanup() {
    set +e
    [ -n "$QPID" ] && kill "$QPID" 2>/dev/null
    [ -n "$QPID" ] && wait "$QPID" 2>/dev/null
    rm -rf "$WORK"
}
trap cleanup EXIT

cp "$VARS" "$VARS_COPY"
: > "$LOG"

ACCEL=tcg
if [ -r /dev/kvm ] && [ -w /dev/kvm ]; then
    ACCEL=kvm
fi
TIMEOUT=${BOOT_TIMEOUT:-480}
echo "boot-installed: image=$IMAGE accel=$ACCEL timeout=${TIMEOUT}s"

qemu-system-x86_64 -machine "accel=$ACCEL" -cpu max -m 2048 -display none \
    -drive if=pflash,format=raw,readonly=on,file="$CODE" \
    -drive if=pflash,format=raw,file="$VARS_COPY" \
    -drive file="$IMAGE",format=raw,if=virtio \
    -serial "unix:$SOCK,server,nowait,logfile=$LOG" \
    -no-reboot >>"$LOG" 2>&1 &
QPID=$!

deadline=$(( $(date +%s) + TIMEOUT ))
unlocked=0
while [ "$(date +%s)" -lt "$deadline" ]; do
    if grep -Eqi 'unlock|passphrase' "$LOG" 2>/dev/null; then
        unlocked=1
        break
    fi
    if grep -Eqi 'kernel panic|failed to mount|not found' "$LOG" 2>/dev/null; then
        echo "boot-installed: early boot failure" >&2
        break
    fi
    if ! kill -0 "$QPID" 2>/dev/null; then
        break
    fi
    sleep 2
done

if [ "$unlocked" -ne 1 ]; then
    tail -n 40 "$LOG" >&2 || true
    echo "boot-installed FAIL: no LUKS prompt on serial" >&2
    exit 1
fi

python3 - "$SOCK" "$PASSFILE" <<'PY'
import socket
import sys
import time

path, keyfile = sys.argv[1], sys.argv[2]
with open(keyfile, encoding="utf-8") as handle:
    key = handle.read().rstrip("\r\n")

sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
sock.settimeout(10)
for _ in range(50):
    try:
        sock.connect(path)
        break
    except OSError:
        time.sleep(0.2)
else:
    raise SystemExit("cannot connect to the serial socket")

sock.sendall((key + "\n").encode())
time.sleep(1)
sock.close()
print("boot-installed: passphrase sent")
PY

found=0
while [ "$(date +%s)" -lt "$deadline" ]; do
    if grep -Eq 'login:' "$LOG" 2>/dev/null; then
        found=1
        break
    fi
    if ! kill -0 "$QPID" 2>/dev/null; then
        break
    fi
    sleep 2
done

if [ "$found" -eq 1 ]; then
    echo "BOOT OK: installed system reached a login prompt"
    exit 0
fi

tail -n 60 "$LOG" >&2 || true
echo "boot-installed FAIL: no login prompt after unlock" >&2
exit 1
