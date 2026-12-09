#!/bin/sh
# Test services/leon-privacy on a private session bus.
#
# Checks: empty start, record, invalid input rejection, revoke/restore,
# rejection of old events, retention of revocations across ClearHistory,
# and state file permissions. Linux only (uses dbus-run-session and GNU stat).

set -eu

if [ "${LEONOS_PRIVACY_TEST_INNER:-0}" != "1" ]; then
    LEONOS_PRIVACY_TEST_INNER=1 exec dbus-run-session -- "$0" "$@"
fi

BIN=${1:-services/leon-privacy/build/leon-privacy}
[ -x "$BIN" ] || { echo "missing binary: $BIN" >&2; exit 1; }

workdir=$(mktemp -d)
svc_pid=""
trap 'rm -rf "$workdir"; [ -n "$svc_pid" ] && kill "$svc_pid" 2>/dev/null || true' EXIT

export XDG_STATE_HOME="$workdir/state"

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

"$BIN" >"$workdir/service.log" 2>&1 &
svc_pid=$!

i=0
until gdbus call --session --dest org.leonos.Privacy \
    --object-path /org/leonos/Privacy \
    --method org.leonos.Privacy.ListAccesses >/dev/null 2>&1; do
    i=$((i + 1))
    [ "$i" -lt 100 ] || {
        cat "$workdir/service.log" >&2
        fail "service did not start"
    }
    sleep 0.1
done

call() {
    method=$1
    shift
    gdbus call --session --dest org.leonos.Privacy \
        --object-path /org/leonos/Privacy \
        --method "org.leonos.Privacy.$method" "$@"
}

json_of() {
    call ListAccesses |
        python3 -c 'import ast,json,sys; print(json.dumps(json.loads(ast.literal_eval(sys.stdin.read())[0])))'
}

now=$(date +%s)

check() {
    # Runs a Python assertion against the JSON on stdin.
    python3 -c "$1"
}

# 1. Empty state.
json_of | check 'import json,sys; d=json.load(sys.stdin); assert d["accesses"] == [], d'

# 2. Record one access.
[ "$(call Record Camera camera "uint64 $now")" = "(true,)" ] || fail "record rejected"
json_of | check 'import json,sys; a=json.load(sys.stdin)["accesses"]; assert len(a)==1 and a[0]["app"]=="Camera" and a[0]["kind"]=="camera" and a[0]["allowed"] is True, a'

# 3. Invalid kind and empty app rejected.
[ "$(call Record Camera network "uint64 $now")" = "(false,)" ] || fail "invalid kind accepted"
[ "$(call Record "" camera "uint64 $now")" = "(false,)" ] || fail "empty app accepted"

# 4. Revoke and restore.
call Revoke Camera camera >/dev/null
json_of | check 'import json,sys; a=json.load(sys.stdin)["accesses"]; assert a[0]["allowed"] is False, a'
call Restore Camera camera >/dev/null
json_of | check 'import json,sys; a=json.load(sys.stdin)["accesses"]; assert a[0]["allowed"] is True, a'

# 5. Old and future events rejected.
[ "$(call Record Files files "uint64 $((now - 8 * 24 * 3600))")" = "(false,)" ] || fail "8-day-old event accepted"
[ "$(call Record Files files "uint64 $((now + 3600))")" = "(false,)" ] || fail "future event accepted"

# 6. Clear history keeps revocations.
call Revoke Files files >/dev/null
call ClearHistory >/dev/null
json_of | check 'import json,sys; assert json.load(sys.stdin)["accesses"] == []'
call Record Files files "uint64 $now" >/dev/null
json_of | check 'import json,sys; a=json.load(sys.stdin)["accesses"]; assert a[0]["app"]=="Files" and a[0]["allowed"] is False, a'

# 7. Events are returned newest first even when recorded out of order.
call Restore Files files >/dev/null
call ClearHistory >/dev/null
call Record Files files "uint64 $((now - 120))" >/dev/null
call Record Camera camera "uint64 $((now - 60))" >/dev/null
json_of | check 'import json,sys; a=json.load(sys.stdin)["accesses"]; assert a[0]["app"]=="Camera" and a[1]["app"]=="Files", a'

# 8. State file exists, parses, and is private.
state="$XDG_STATE_HOME/leonos/privacy.json"
[ -f "$state" ] || fail "missing state file $state"
mode=$(stat -c %a "$state")
[ "$mode" = "600" ] || fail "state file mode $mode, expected 600"
dirmode=$(stat -c %a "$XDG_STATE_HOME/leonos")
[ "$dirmode" = "700" ] || fail "state directory mode $dirmode, expected 700"
python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$state"

echo "privacy service: PASS"
