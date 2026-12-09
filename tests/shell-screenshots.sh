#!/bin/sh
# Render every shell screenshot with a live privacy feed.
#
# Starts leon-privacy on a private session bus, seeds four events, then runs
# the shell headless for each theme/state/scale. The last step probes the
# client bridge and fails if no data arrives. Linux only (dbus-run-session).

set -eu

if [ "${LEONOS_SHELL_SHOTS_INNER:-0}" != "1" ]; then
    LEONOS_SHELL_SHOTS_INNER=1 exec dbus-run-session -- "$0" "$@"
fi

here=$(cd -- "$(dirname "$0")" && pwd)
root=${LEONOS_ROOT:-$here/..}
out=${1:-"$root/out"}
shell_bin="$root/shell/build/leon-shell"
privacy_bin="$root/services/leon-privacy/build/leon-privacy"
fonts="$root/design/fonts"

[ -x "$shell_bin" ] || { echo "missing binary: $shell_bin" >&2; exit 1; }
[ -x "$privacy_bin" ] || { echo "missing binary: $privacy_bin" >&2; exit 1; }

mkdir -p "$out"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$out/privacy-state}"
export QT_QPA_PLATFORM=offscreen
export QT_QUICK_BACKEND=software

"$privacy_bin" >"$out/privacy-service.log" 2>&1 &
svc_pid=$!
trap 'kill "$svc_pid" 2>/dev/null || true' EXIT

i=0
until gdbus call --session --dest org.leonos.Privacy \
    --object-path /org/leonos/Privacy \
    --method org.leonos.Privacy.ListAccesses >/dev/null 2>&1; do
    i=$((i + 1))
    [ "$i" -lt 100 ] || {
        cat "$out/privacy-service.log" >&2
        echo "privacy service did not start" >&2
        exit 1
    }
    sleep 0.1
done

sh "$root/tests/privacy-seed.sh"

for theme in light dark high-contrast; do
    "$shell_bin" --theme "$theme" --fonts "$fonts" \
        --screenshot "$out/shell-$theme.png"
done

# Revokes Maps through D-Bus; later shots show the revoked row.
"$shell_bin" --theme light --state states --fonts "$fonts" \
    --screenshot "$out/shell-states.png"

"$shell_bin" --theme light --state settings --fonts "$fonts" \
    --screenshot "$out/shell-settings.png"

"$shell_bin" --theme light --scale 1.5 --fonts "$fonts" \
    --screenshot "$out/shell-scale-150.png"

"$shell_bin" --theme light --state settings --scale 1.5 --fonts "$fonts" \
    --screenshot "$out/shell-settings-150.png"

# Installer prototype: Disk, Account, Confirm; dark and high-contrast Confirm,
# and Account at 150% to check density and focus.
"$shell_bin" --theme light --state install --install-step 1 --fonts "$fonts" \
    --screenshot "$out/shell-install-disk.png"
"$shell_bin" --theme light --state install --install-step 2 --fonts "$fonts" \
    --screenshot "$out/shell-install-account.png"
"$shell_bin" --theme light --state install --install-step 3 --fonts "$fonts" \
    --screenshot "$out/shell-install-confirm.png"
"$shell_bin" --theme dark --state install --install-step 3 --fonts "$fonts" \
    --screenshot "$out/shell-install-confirm-dark.png"
"$shell_bin" --theme high-contrast --state install --install-step 3 --fonts "$fonts" \
    --screenshot "$out/shell-install-confirm-hc.png"
"$shell_bin" --theme light --state install --install-step 2 --scale 1.5 --fonts "$fonts" \
    --screenshot "$out/shell-install-account-150.png"

# Fails if the shell cannot read the live feed over D-Bus.
"$shell_bin" --check-privacy

ls -l "$out"
