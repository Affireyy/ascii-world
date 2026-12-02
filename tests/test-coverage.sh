#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
trap 'rm -f "$WORK/main.swift" "$WORK/coverage-check"; rmdir "$WORK"' EXIT

awk '/^let app = NSApplication.shared$/ {exit} {print}' main.swift > "$WORK/main.swift"
cat tests/coverage.swift >> "$WORK/main.swift"
swiftc -O -D CONTROL_PANEL "$WORK/main.swift" control-panel.swift updater.swift -o "$WORK/coverage-check"
"$WORK/coverage-check"
