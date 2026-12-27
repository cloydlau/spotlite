#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
icons="$work/Spotlite.iconset"
mkdir "$icons"
for size in 16 32 128 256 512; do
    name="$icons/icon_${size}x${size}"
    sips -Z "$size" assets/brand/logo.png --out "$name.png" >/dev/null
    sips -Z "$((size * 2))" assets/brand/logo.png --out "$name@2x.png" >/dev/null
done
iconutil -c icns "$icons" -o "$work/app-icon-macos.icns"
mv "$work/app-icon-macos.icns" assets/brand/
