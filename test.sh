#!/bin/bash
# Runs the HUD tests, or takes a snapshot of the panel:
#   ./test.sh                                         the tests in tests/hud-tests.swift
#   ./test.sh snapshot <main.swift> <out.png> <dB> [muted]
# Either way the program is the given main.swift up to its startup, with the
# test or snapshot code appended, so it can reach everything main.swift declares.
set -euo pipefail
cd "$(dirname "$0")"

STARTUP='^let volumeKeys = VolumeKeys()'
OUT=build/tests
mkdir -p "$OUT"

assemble() {  # <main.swift> <appended.swift> <program>
    grep -q "$STARTUP" "$1" || { echo "test.sh: no startup line ('let volumeKeys = VolumeKeys()') in $1" >&2; exit 1; }
    sed "/$STARTUP/,\$d" "$1" > "$OUT/main.swift"
    cat "$2" >> "$OUT/main.swift"
    swiftc "$OUT/main.swift" -o "$3"
}

if [ "${1:-}" = snapshot ]; then
    assemble "$2" tests/hud-snapshot.swift "$OUT/hud-snapshot"
    "$OUT/hud-snapshot" "${@:3}"
else
    assemble main.swift tests/hud-tests.swift "$OUT/hud-tests"
    "$OUT/hud-tests"
fi
