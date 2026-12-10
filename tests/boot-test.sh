#!/bin/sh
# LeonOS boot test: start the ISO in QEMU, wait for a login prompt
# on the serial console, log in as demo, and verify the live GUI session
# (privacy service over D-Bus + QMP screenshot of the graphical console).
# Result is verified from console content, never assumed.
# QMP screendumps show progress (GRUB menu, kernel decompression, login,
# shell) even when serial output is empty. Linux/CI only.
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
        QEMU_FLAGS="-machine virt -cpu max"
        # arm64 live ISOs boot via UEFI only: QEMU virt needs firmware,
        # otherwise it drops to the UEFI shell ("parallel0 console").
        for fw in /usr/share/qemu-efi-aarch64/QEMU_EFI.fd /usr/share/AAVMF/AAVMF_CODE.fd /usr/share/qemu-efi-arm/QEMU_EFI.fd; do
            if [ -f "$fw" ]; then
                QEMU_FLAGS="$QEMU_FLAGS -bios $fw"
                break
            fi
        done
        ;;
    *) echo "unknown arch $ARCH" >&2; exit 2 ;;
esac

# Monitor socket for QMP. Screenshot at the end shows where boot stopped.
MONSOCK="/tmp/leonos-qmp-${ARCH}.sock"
SERIAL_SOCK="/tmp/leonos-serial-${ARCH}.sock"
rm -f "$MONSOCK" "$SERIAL_SOCK"
: > "$LOG"

screendump() {
    # QMP screendump. $SHOT is absolute: QEMU writes it into the workspace.
    ABS_SHOT="$PWD/$SHOT"
    python3 - "$MONSOCK" "$ABS_SHOT" <<'PYEOF'
import socket, json, sys
sock_path, out = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(15)
s.connect(sock_path)
f = s.makefile("rw")
print("greeting:", f.readline().strip()[:200])
def cmd(obj):
    f.write(json.dumps(obj) + "\n"); f.flush()
    while True:
        line = f.readline()
        if not line:
            raise RuntimeError("QMP closed")
        msg = json.loads(line)
        if "return" in msg or "error" in msg:
            print("resp:", json.dumps(msg)[:300])
            return msg
cmd({"execute": "qmp_capabilities"})
r = cmd({"execute": "screendump", "arguments": {"filename": out}})
print("screendump result:", r)
s.close()
PYEOF
}

send_enter() {
    # GRUB menu waits for Enter on this config (no boot timeout set).
    # amd64 GRUB reads the graphical keyboard; arm64 GRUB has serial
    # console only. Send both: QMP send-key (ret) and serial '\r'.
    python3 - "$MONSOCK" "$SERIAL_SOCK" <<'PYEOF'
import socket, json, sys, time
qmp_path, ser_path = sys.argv[1], sys.argv[2]
s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
s.settimeout(15)
s.connect(qmp_path)
f = s.makefile("rw")
f.readline()
def cmd(obj):
    f.write(json.dumps(obj) + "\n"); f.flush()
    while True:
        msg = json.loads(f.readline())
        if "return" in msg or "error" in msg:
            return msg
cmd({"execute": "qmp_capabilities"})
for _ in range(3):
    r = cmd({"execute": "send-key", "arguments": {"keys": [{"type": "qcode", "data": "ret"}]}})
    print("send-key ret:", json.dumps(r)[:200])
    time.sleep(0.3)
s.close()
# Serial GRUB console (arm64): write Enter to the chardev socket.
try:
    ss = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    ss.settimeout(5)
    ss.connect(ser_path)
    ss.sendall(b"\r")
    ss.close()
    print("serial enter sent")
except Exception as e:
    print("serial enter failed:", e)
PYEOF
}

try_demo_login() {
    # Log in on the serial console as the live demo user and run `id`.
    # The marker proves authentication really succeeded: a login prompt
    # alone is not proof (v0.1.1 had a prompt but no usable account).
    # Expect-based: blind timed sends lose lines while getty or the
    # shell is not reading yet (seen on arm64/TCG: the command line
    # arrived truncated as a bare `i`). Wait for each real prompt.
    python3 - "$SERIAL_SOCK" <<'PYEOF'
import socket, sys
sock_path = sys.argv[1]
ss = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
ss.settimeout(180)
ss.connect(sock_path)
buf = b""
def read_until(needle, timeout=180):
    global buf
    ss.settimeout(timeout)
    while needle not in buf:
        try:
            chunk = ss.recv(4096)
        except socket.timeout:
            print("timeout waiting for:", needle, flush=True)
            return False
        if not chunk:
            print("serial closed waiting for:", needle, flush=True)
            return False
        buf += chunk
    return True
def send(line):
    print("serial send:", line, flush=True)
    ss.sendall((line + "\r").encode())
# Username: getty is already waiting (the caller saw `login:` in the log).
send("demo")
if not read_until(b"Password:"):
    sys.exit(1)
buf = b""
send("demo")
if not read_until(b"demo@"):
    sys.exit(1)
buf = b""
send("id; echo LEONOS_LOGIN_OK; getent passwd user || echo LEONOS_NO_DEFAULT_USER")
ok = read_until(b"LEONOS_LOGIN_OK") and read_until(b"LEONOS_NO_DEFAULT_USER")
ss.close()
print("login marker:", "seen" if ok else "missing", flush=True)
sys.exit(0 if ok else 1)
PYEOF
}

try_gui_check() {
    # The live GUI is the login session of `demo` on tty1: Xorg :99,
    # a private session bus, leon-privacy and the compositor (nested in
    # Xorg) with the shell, all started by the login shell script.
    # This check proves the GUI really runs: ask the user session
    # journal for its markers. The `journalctl -g` probe below is the
    # source of truth; the serial-console guest user cannot read the
    # system journal, so the probe uses the per-user journal, which
    # needs no adm/systemd-journal group membership.
    python3 - "$SERIAL_SOCK" <<'PYEOF'
import socket, sys
sock_path = sys.argv[1]
ss = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
ss.settimeout(180)
ss.connect(sock_path)
buf = b""
def read_until(needle, timeout=180):
    global buf
    ss.settimeout(timeout)
    while needle not in buf:
        try:
            chunk = ss.recv(4096)
        except socket.timeout:
            print("timeout waiting for:", needle, flush=True)
            return False
        if not chunk:
            print("serial closed waiting for:", needle, flush=True)
            return False
        buf += chunk
    return True
def send(line):
    print("serial send:", line, flush=True)
    ss.sendall((line + "\r").encode())
# The serial login is a normal bash shell (the GUI is a systemd
# service). Ask systemd for the GUI service markers in the journal.
# The marker names are split with '' in the sent commands so the echoed
# command line cannot match read_until by itself: only a real journal
# line, printed by the guest, contains the full marker.
send("")
if not read_until(b"demo@"):
    ss.close(); sys.exit(1)
buf = b""
# Diagnostics first: print service states and last journal lines so a
# failure shows why, in the serial log uploaded as an artifact.
for cmd in [
    "systemctl is-active leon-xorg.service; echo LEONOS_XACTIVE_$?",
    "loginctl list-sessions --no-legend; echo LEONOS_XSESS_$?",
    "cat /run/user/1000/leonos-gui.markers /tmp/leonos-gui.markers 2>&1",
    "journalctl --no-pager -n 40 | tail -40",
    "cat /run/user/1000/leonos-xorg.log /tmp/leonos-xorg.log /tmp/leonos-privacy.log 2>&1 | tail -40",
    "ls -l /tmp/.X11-unix/ /run/user/1000/ 2>&1 | head -20",
    "pgrep -a leon-compositor; pgrep -a leon-shell; echo LEONOS_PROC_DONE",
]:
    send(cmd)
    okd = read_until(b"demo@", timeout=60)
    buf = b""
    if not okd:
        print("diag timeout:", cmd[:40], flush=True)
        break
send("cat /run/user/1000/leonos-gui.markers 2>/dev/null || cat /tmp/leonos-gui.markers 2>/dev/null; echo LEONOS_MARKER_READ")
ok = read_until(b"LEONOS_PRIVACY_OK")
ok2 = read_until(b"LEONOS_GUI_STARTING")
if not (ok and ok2):
    send("journalctl --no-pager -g LEONOS_PRIVA''CY_OK | tail -1")
    ok = read_until(b"LEONOS_PRIVACY_OK")
    send("journalctl --no-pager -g LEONOS_GUI_START''ING | tail -1")
    ok2 = read_until(b"LEONOS_GUI_STARTING")
ss.close()
print("gui marker:", "seen" if (ok and ok2) else "missing", flush=True)
sys.exit(0 if (ok and ok2) else 1)
PYEOF
}

save_tree() {
    # Record what live-build put on the ISO, for boot diagnosis.
    # osirrox and isoinfo may exist; fall back to strings for GRUB config.
    echo "--- ISO file list ---"
    if command -v osirrox >/dev/null 2>&1; then
        osirrox -indev "$ISO" -contents 2>/dev/null | head -60 || true
    elif command -v isoinfo >/dev/null 2>&1; then
        isoinfo -d -i "$ISO" 2>/dev/null || true
        isoinfo -R -l -i "$ISO" 2>/dev/null | head -60 || true
    fi
    echo "--- GRUB config (strings, first matches) ---"
    strings "$ISO" 2>/dev/null | grep -E 'menuentry|linux.*vmlinuz|initrd|set root|search.*label|timeout|LeonOS|boot=live' | head -30 || true
}

save_tree
# Boot the ISO as-is: live-build GRUB entries carry boot=live plus
# console=ttyS0 (see scripts/build-iso.sh --bootappend-live).
# VGA console is kept (-display none still provides a VGA device for
# screendumps) so GRUB/keyboard progress is visible in $SHOT.
# shellcheck disable=SC2086 # QEMU_FLAGS is a fixed, controlled word list
timeout "$TIMEOUT" "$QEMU" $QEMU_FLAGS \
    -m 3072 \
    -display none \
    -serial unix:"$SERIAL_SOCK",server,nowait,logfile="$LOG" \
    -qmp unix:"$MONSOCK",server,nowait \
    -cdrom "$ISO" \
    -boot order=d \
    >>"$LOG" 2>&1 &
QPID=$!

DEADLINE=$(( $(date +%s) + TIMEOUT ))
FOUND=0
LOGIN_OK=0
GUI_OK=0
SHOT_DONE=0
LOGIN_DONE=0
while [ "$(date +%s)" -lt "$DEADLINE" ]; do
    if grep -Fq 'LEONOS_PRIVACY_OK' "$LOG" 2>/dev/null && grep -Fq 'LEONOS_GUI_STARTING' "$LOG" 2>/dev/null; then
        GUI_OK=1; LOGIN_OK=1; FOUND=1; break
    fi
    if grep -Fq 'LEONOS_LOGIN_OK' "$LOG" 2>/dev/null && [ "$LOGIN_DONE" -eq 0 ]; then
        # Login proven on the serial bash shell. The GUI is a separate
        # systemd service (leonos-gui.service) started at boot; probe its
        # journal markers and take a final screenshot of the GUI console.
        LOGIN_OK=1; FOUND=1; LOGIN_DONE=4
        echo "boot-test: login OK, checking live GUI service"
        try_gui_check || echo "GUI check failed (markers or timeout)"
        screendump || echo "final screendump failed"
        ls -l "$SHOT" 2>/dev/null || true
        if grep -Fq 'LEONOS_PRIVACY_OK' "$LOG" 2>/dev/null && grep -Fq 'LEONOS_GUI_STARTING' "$LOG" 2>/dev/null; then
            GUI_OK=1
        fi
        break
    fi
    if grep -Eq 'login:' "$LOG" 2>/dev/null && [ "$LOGIN_DONE" -eq 0 ]; then
        LOGIN_DONE=1
        echo "boot-test: login prompt seen, trying demo login"
        # Login gets its own budget on top of the boot timeout: on
        # arm64/TCG the boot itself eats most of the 600s, and getty
        # plus PAM are slow. try_demo_login waits for real prompts.
        try_demo_login 180 || echo "demo login attempt failed"
        if grep -Fq 'LEONOS_LOGIN_OK' "$LOG" 2>/dev/null; then
            LOGIN_OK=1; FOUND=1; LOGIN_DONE=4
            echo "boot-test: login OK, checking live GUI service"
            try_gui_check || echo "GUI check failed (markers or timeout)"
            screendump || echo "final screendump failed"
            ls -l "$SHOT" 2>/dev/null || true
            # The GUI markers also land in the serial log when the
            # journal mirrors stdout; accept either proof.
            if [ -f "$LOG" ] && grep -Fq 'LEONOS_PRIVACY_OK' "$LOG" 2>/dev/null && grep -Fq 'LEONOS_GUI_STARTING' "$LOG" 2>/dev/null; then
                GUI_OK=1
            fi
            break
        else
            # One retry: a stray Enter or a slow shell must not fail a
            # good login. The loop then keeps watching the marker.
            LOGIN_DONE=2
        fi
    elif grep -Eq 'login:' "$LOG" 2>/dev/null && [ "$LOGIN_DONE" -eq 2 ]; then
        LOGIN_DONE=1
        echo "boot-test: retrying demo login"
        try_demo_login 180 || echo "demo login retry failed"
        if grep -Fq 'LEONOS_LOGIN_OK' "$LOG" 2>/dev/null; then
            LOGIN_OK=1; FOUND=1; LOGIN_DONE=4
            echo "boot-test: login OK (retry), checking live GUI service"
            try_gui_check || echo "GUI check failed (markers or timeout)"
            screendump || echo "final screendump failed"
            ls -l "$SHOT" 2>/dev/null || true
            if [ -f "$LOG" ] && grep -Fq 'LEONOS_PRIVACY_OK' "$LOG" 2>/dev/null && grep -Fq 'LEONOS_GUI_STARTING' "$LOG" 2>/dev/null; then
                GUI_OK=1
            fi
            break
        fi
        LOGIN_DONE=3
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
        echo "boot-test: pressing Enter to boot the first GRUB entry"
        send_enter || echo "send-enter failed"
        echo "boot-test: mid-boot screenshot"
        screendump || echo "mid-boot screendump failed"
        ls -l "$SHOT" 2>/dev/null || true
    fi
    # Re-press Enter occasionally until the kernel takes the console:
    # while GRUB owns it, Enter boots. After that, serial input would
    # reach the login prompt (auto-login typed as usernames -> failure).
    if grep -Eq '\[[[:space:]][0-9]+\.[0-9]+\]' "$LOG" 2>/dev/null; then
        : # kernel messages on serial: stop pressing Enter
    elif [ $((LEFT % 60)) -lt 5 ]; then
        send_enter >/dev/null 2>&1 || true
    fi
done

if kill -0 "$QPID" 2>/dev/null; then
    kill "$QPID" 2>/dev/null || true
    sleep 2
    kill -9 "$QPID" 2>/dev/null || true
fi
wait "$QPID" 2>/dev/null || true
rm -f "$MONSOCK" "$SERIAL_SOCK"

if [ -f "$SHOT" ]; then
    ls -l "$SHOT"
else
    echo "no screenshot produced"
fi

echo "--- serial console (tail) ---"
tail -n 60 "$LOG" 2>/dev/null || echo "(no log)"
echo "screenshot: $SHOT (upload as artifact for inspection)"

if [ "$GUI_OK" -eq 1 ]; then
    echo "BOOT OK GUI: demo login and live session verified for $ARCH (accel: $ACCEL)"
    exit 0
fi

if [ "$LOGIN_OK" -eq 1 ]; then
    echo "BOOT FAIL (GUI): demo login OK but live GUI session not verified for $ARCH" >&2
    exit 1
fi

if [ "$FOUND" -eq 1 ]; then
    echo "BOOT FAIL: login prompt seen but demo login not verified for $ARCH" >&2
    exit 1
fi

echo "BOOT FAIL: no login prompt within ${TIMEOUT}s for $ARCH (accel: $ACCEL)" >&2
exit 1
