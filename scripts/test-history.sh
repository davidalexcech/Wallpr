#!/bin/bash
set -euo pipefail

cd -- "$(dirname -- "$0")/.."
work="$(mktemp -d)"
trap 'rm -rf -- "$work"' EXIT
xcrun swiftc -module-cache-path "$work/module-cache" Wallpr-Mac/LegacyCatalog.swift Wallpr-Mac/LegacyHistory.swift Tests/HistoryParity.swift \
    -o "$work/history-parity"
"$work/history-parity" "$PWD/Tests/Fixtures"
