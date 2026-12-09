#!/bin/sh
# Insert four sample access events for the shell screenshots.
# Test data only: this is not how real access reaches the service yet.
# Requires leon-privacy on the session bus (shell-screenshots.sh starts it).

set -eu

record() {
    gdbus call --session --dest org.leonos.Privacy \
        --object-path /org/leonos/Privacy \
        --method org.leonos.Privacy.Record "$1" "$2" "uint64 $3" >/dev/null
}

now=$(date +%s)

record Camera camera $((now - 1200))
record Files files $((now - 2700))
record Maps location $((now - 93600))
record Recorder microphone $((now - 100800))

echo "privacy seed: 4 events"
