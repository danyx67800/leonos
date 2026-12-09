#!/usr/bin/env bash
# Phase 7 OTA test with a local HTTP server.
#
# Builds a fake LeonOS root (v0.1.0) and a signed payload for v0.2.0,
# serves them on 127.0.0.1, then checks:
#   1. check/version flow with a valid signature;
#   2. a tampered manifest is rejected and the root is untouched;
#   3. a downgrade manifest is rejected;
#   4. update applies the payload and writes pending state;
#   5. rollback restores the previous tree byte-for-byte;
#   6. record-boot counts attempts and confirm-boot clears pending.
#
# Usage: updater-test.sh [amd64|arm64]
# Root is not required. Requires: python3, minisign, rsync, tar, curl.
set -euo pipefail

ARCH=${1:-$(uname -m)}
case "$ARCH" in
    x86_64|amd64) ARCH=amd64 ;;
    aarch64|arm64) ARCH=arm64 ;;
    *) echo "unknown arch: $ARCH" >&2; exit 2 ;;
esac

ROOT_DIR=$(cd "$(dirname "$0")/.." && pwd)
UPDATER="$ROOT_DIR/services/leon-updater/leon-updater"
WORK=$(mktemp -d "${TMPDIR:-/tmp}/leon-updater-test.XXXXXX")
SERVER_LOG="$WORK/server.log"
SERVER_PID=""
PORT=""

cleanup() {
    set +e
    if [ -n "$SERVER_PID" ]; then
        kill "$SERVER_PID" 2>/dev/null
        wait "$SERVER_PID" 2>/dev/null
    fi
    rm -rf "$WORK"
}
trap cleanup EXIT

fail() {
    echo "updater-test FAIL: $*" >&2
    exit 1
}

command -v minisign >/dev/null 2>&1 || fail "minisign not found"
command -v rsync >/dev/null 2>&1 || fail "rsync not found"
command -v curl >/dev/null 2>&1 || fail "curl not found"
[ -x "$UPDATER" ] || fail "updater not executable: $UPDATER"

SERVE="$WORK/serve"
ROOT="$WORK/root"
SNAP="$WORK/snapshots"
STATE="$WORK/state"
PAYLOAD_SRC="$WORK/payload-src"
mkdir -p "$SERVE" "$ROOT/etc" "$SNAP" "$STATE" "$PAYLOAD_SRC/etc"

# --- fake installed system v0.1.0 -------------------------------------------
printf 'NAME="LeonOS"\nVERSION="0.1.0"\n' > "$ROOT/etc/leonos-release"
echo "hello v1" > "$ROOT/etc/motd"
echo "old-only" > "$ROOT/etc/old-only.txt"
cp -a "$ROOT/etc/leonos-release" "$WORK/root-before-release"

# --- payload v0.2.0 ---------------------------------------------------------
printf 'NAME="LeonOS"\nVERSION="0.2.0"\n' > "$PAYLOAD_SRC/etc/leonos-release"
echo "hello v2" > "$PAYLOAD_SRC/etc/motd"
echo "new-file" > "$PAYLOAD_SRC/etc/new-file.txt"
tar -czf "$SERVE/leonos-0.2.0-$ARCH.tar.gz" -C "$PAYLOAD_SRC" etc

# --- signing keys (test only, generated in the temp dir) --------------------
minisign -G -p "$WORK/release.pub" -s "$WORK/release.sec" -W >/dev/null 2>&1 \
    || fail "minisign key generation failed"
minisign -G -p "$WORK/bad.pub" -s "$WORK/bad.sec" -W >/dev/null 2>&1 \
    || fail "second minisign key generation failed"

write_manifest() {
    # $1 = version, $2 = out path
    local version=$1 out=$2 size sha
    size=$(stat -c %s "$SERVE/leonos-0.2.0-$ARCH.tar.gz")
    sha=$(sha256sum "$SERVE/leonos-0.2.0-$ARCH.tar.gz" | awk '{print $1}')
    python3 - "$version" "$out" "$size" "$sha" "$ARCH" <<'PY'
import json, sys
version, out, size, sha, arch = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]
manifest = {
    "schema": 1,
    "version": version,
    "channel": "stable",
    "arch": arch,
    "release": version,
    "published_at": "2026-12-09T00:00:00Z",
    "changelog": "test payload",
    "artifact": {
        "name": f"leonos-{version}-{arch}.tar.gz",
        "url": f"leonos-0.2.0-{arch}.tar.gz",
        "size": size,
        "sha256": sha,
    },
}
open(out, "w", encoding="utf-8").write(json.dumps(manifest, indent=2) + "\n")
PY
}

MANIFEST="leonos-latest-$ARCH.json"
write_manifest "0.2.0" "$SERVE/$MANIFEST"
minisign -S -s "$WORK/release.sec" -W -m "$SERVE/$MANIFEST" -x "$SERVE/$MANIFEST.minisig" \
    >/dev/null 2>&1 || fail "signing manifest failed"

cp "$SERVE/$MANIFEST" "$WORK/good-manifest.json"
cp "$SERVE/$MANIFEST.minisig" "$WORK/good-manifest.minisig"

# --- local server -----------------------------------------------------------
PORT=$(python3 - <<'PY'
import socket
s = socket.socket()
s.bind(("127.0.0.1", 0))
print(s.getsockname()[1])
s.close()
PY
)
BASE_URL="http://127.0.0.1:$PORT"
python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$SERVE" \
    >"$SERVER_LOG" 2>&1 &
SERVER_PID=$!
for _ in $(seq 1 50); do
    if curl -fsS "$BASE_URL/$MANIFEST" >/dev/null 2>&1; then
        break
    fi
    sleep 0.2
done
curl -fsS "$BASE_URL/$MANIFEST" >/dev/null 2>&1 || fail "local server did not start"

UPDATER_ARGS=(
    --root "$ROOT"
    --base-url "$BASE_URL"
    --public-key "$WORK/release.pub"
    --snapshot-dir "$SNAP"
    --state-dir "$STATE"
    --arch "$ARCH"
    --allow-no-snapshot
)

echo "updater-test: check with valid signature"
python3 "$UPDATER" "${UPDATER_ARGS[@]}" check | tee "$WORK/check.out"
grep -q "available: 0.2.0 (newer)" "$WORK/check.out" || fail "check did not report 0.2.0"

echo "updater-test: tampered manifest must be rejected, root untouched"
cp "$WORK/good-manifest.json" "$SERVE/$MANIFEST"
printf '\n# tamper\n' >> "$SERVE/$MANIFEST"
if python3 "$UPDATER" "${UPDATER_ARGS[@]}" check >/dev/null 2>&1; then
    fail "tampered manifest was accepted"
fi
grep -q 'VERSION="0.1.0"' "$ROOT/etc/leonos-release" || fail "root changed after tamper rejection"
[ "$(cat "$ROOT/etc/motd")" = "hello v1" ] || fail "motd changed after tamper rejection"

echo "updater-test: downgrade must be rejected"
cp "$WORK/good-manifest.json" "$SERVE/$MANIFEST"
cp "$WORK/good-manifest.minisig" "$SERVE/$MANIFEST.minisig"
python3 "$UPDATER" "${UPDATER_ARGS[@]}" update >"$WORK/update.out" 2>&1 \
    || { cat "$WORK/update.out" >&2; fail "valid update failed"; }
grep -q "UPDATE OK: 0.1.0 -> 0.2.0" "$WORK/update.out" || fail "update output missing UPDATE OK"
grep -q 'VERSION="0.2.0"' "$ROOT/etc/leonos-release" || fail "root not updated to 0.2.0"
[ "$(cat "$ROOT/etc/motd")" = "hello v2" ] || fail "motd not updated"
[ -f "$ROOT/etc/new-file.txt" ] || fail "new file missing after update"
[ ! -e "$ROOT/etc/old-only.txt" ] || fail "old-only file not deleted by update"
grep -q '"pending_version": "0.2.0"' "$STATE/.leon-updater-state.json" \
    || fail "pending state missing after update"
[ "$(stat -c %a "$STATE")" = "700" ] || fail "state dir mode is not 700"

write_manifest "0.1.0" "$SERVE/$MANIFEST"
minisign -S -s "$WORK/release.sec" -W -m "$SERVE/$MANIFEST" -x "$SERVE/$MANIFEST.minisig" \
    >/dev/null 2>&1 || fail "signing downgrade manifest failed"
if python3 "$UPDATER" "${UPDATER_ARGS[@]}" update >/dev/null 2>&1; then
    fail "downgrade was accepted"
fi
grep -q 'VERSION="0.2.0"' "$ROOT/etc/leonos-release" || fail "root changed after downgrade rejection"

echo "updater-test: boot counting and confirm"
cp "$WORK/good-manifest.json" "$SERVE/$MANIFEST"
cp "$WORK/good-manifest.minisig" "$SERVE/$MANIFEST.minisig"
python3 "$UPDATER" "${UPDATER_ARGS[@]}" record-boot >/dev/null
grep -q '"boot_attempts": 1' "$STATE/.leon-updater-state.json" \
    || fail "boot attempt not recorded"
python3 "$UPDATER" "${UPDATER_ARGS[@]}" confirm-boot >/dev/null
grep -q '"pending_version": null' "$STATE/.leon-updater-state.json" \
    || fail "confirm-boot did not clear pending"

echo "updater-test: rollback restores the previous tree"
python3 "$UPDATER" "${UPDATER_ARGS[@]}" rollback | tee "$WORK/rollback.out"
grep -q "ROLLBACK OK (version 0.1.0)" "$WORK/rollback.out" || fail "rollback output wrong"
cmp -s "$WORK/root-before-release" "$ROOT/etc/leonos-release" \
    || fail "rollback did not restore leonos-release byte-for-byte"
[ "$(cat "$ROOT/etc/motd")" = "hello v1" ] || fail "rollback did not restore motd"
[ -f "$ROOT/etc/old-only.txt" ] || fail "rollback did not restore old-only file"
[ ! -e "$ROOT/etc/new-file.txt" ] || fail "rollback left the new file behind"

echo "updater-test: ALL PASS ($ARCH)"
