#!/bin/sh
# Compositor smoke test (Phase 3, docs/DEVELOPMENT.md).
#
# Starts leon-compositor nested in the current display server (X11 via
# Xvfb in CI, any display on a dev machine), waits for its Wayland socket,
# then connects a real client (wayland-info) and checks that the core
# globals every desktop session needs are exported.
#
# Usage: ./tests/compositor-smoke.sh [path-to-binary]
# Exit 0 = socket up and all required globals present.
set -eu

BIN=${1:-./target/release/leon-compositor}
WORK=$(mktemp -d)
export XDG_RUNTIME_DIR="$WORK/runtime"
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

LOG="$WORK/compositor.log"
"$BIN" >"$LOG" 2>&1 &
PID=$!

cleanup() {
    kill "$PID" 2>/dev/null || true
    wait "$PID" 2>/dev/null || true
    rm -rf "$WORK"
}
trap cleanup EXIT INT TERM

i=0
SOCK=""
while [ "$i" -lt 60 ]; do
    SOCK=$(sed -n 's/^LEONOS_SOCKET=//p' "$LOG" | head -1)
    [ -n "$SOCK" ] && break
    if ! kill -0 "$PID" 2>/dev/null; then
        echo "FAIL: compositor exited before creating a socket" >&2
        cat "$LOG" >&2
        exit 1
    fi
    sleep 1
    i=$((i + 1))
done

if [ -z "$SOCK" ]; then
    echo "FAIL: no Wayland socket after 60s" >&2
    cat "$LOG" >&2
    exit 1
fi
echo "socket: $SOCK"

export WAYLAND_DISPLAY="$SOCK"
if ! wayland-info >"$WORK/info.txt" 2>"$WORK/info.err"; then
    echo "FAIL: wayland-info could not connect" >&2
    cat "$WORK/info.err" >&2
    cat "$LOG" >&2
    exit 1
fi

for g in wl_compositor wl_shm xdg_wm_base wl_output wl_seat wl_data_device_manager; do
    if ! grep -q "interface: '$g'" "$WORK/info.txt"; then
        echo "FAIL: missing global $g" >&2
        cat "$WORK/info.txt" >&2
        cat "$LOG" >&2
        exit 1
    fi
done

echo "globals exported: $(grep -c "interface: '" "$WORK/info.txt")"
echo "PASS: compositor socket up and required globals present"
