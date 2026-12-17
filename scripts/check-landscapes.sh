#!/bin/bash
# Check the app’s wine origin matcher, non-wine artwork keys and bundled templates
# against the shipped catalogues. macOS only (Xcode’s swiftc and ImageIO).
set -euo pipefail
cd "$(dirname "$0")/.."
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
out="build/landscapes"
mkdir -p "$out"
xcrun swiftc -O -o "$out/check" \
  ios/Vinarium/Shared/{BeverageType,BeverageSubtype}.swift \
  ios/Vinarium/Shared/Components/{BeverageArtwork,VineyardAtlas}.swift scripts/landscapes/main.swift
"$out/check" ios/Vinarium/Resources/Landscapes/landscapes.json
