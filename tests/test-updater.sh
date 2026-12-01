#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
trap 'rm -f "$WORK/main.swift" "$WORK/updater-check"; rmdir "$WORK"' EXIT

cat updater.swift > "$WORK/main.swift"
printf '\n' >> "$WORK/main.swift"
cat tests/updater.swift >> "$WORK/main.swift"
swiftc -O "$WORK/main.swift" -o "$WORK/updater-check"
"$WORK/updater-check"
