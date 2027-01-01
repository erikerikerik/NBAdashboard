#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
export CLANG_MODULE_CACHE_PATH="$PWD/.build/modules"
swift build --disable-sandbox -c release
app="$PWD/outputs/Fieldline NBA.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
cp .build/release/Courtside "$app/Contents/MacOS/"
cp courts.tsv whistle.tsv calls.tsv l2m.tsv "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
if [ -f Fieldline.icns ]; then cp Fieldline.icns "$app/Contents/Resources/"; fi
codesign --force --sign - "$app"
if [[ "${1:-}" != --build ]]; then
  pkill -x Courtside || true
  open -n "$app"
fi
