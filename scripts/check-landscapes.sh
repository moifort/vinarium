#!/bin/bash
# Compiles the app's VineyardAtlas with scripts/landscapes/main.swift and runs the
# cases against the shipped catalogue: which landscape each origin gives. macOS only
# (Xcode's swiftc); the catalogue's files are checked by scripts/landscapes.unit.test.ts.
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
out="build/landscapes"
mkdir -p "$out"
xcrun swiftc -O -o "$out/check" \
  ios/Vinarium/Shared/Components/VineyardAtlas.swift scripts/landscapes/main.swift
"$out/check" ios/Vinarium/Resources/Landscapes/landscapes.json
