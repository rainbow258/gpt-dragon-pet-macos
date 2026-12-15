#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
stage="$(mktemp -d "$PWD/build/stage.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
app="$stage/小龙娘.app"
mkdir -p "$app/Contents/MacOS" "$stage/Resources" "$stage/AppIcon.iconset"
swiftc -parse-as-library Engine/Icon.swift -o "$stage/icon"
"$stage/icon" "$stage"
iconutil -c icns "$stage/AppIcon.iconset" -o "$stage/Resources/AppIcon.icns"
cp Resources/{LICENSE,Rig.metal,使用说明.txt} "$stage/Resources/"
mv "$stage/Resources" "$app/Contents/"
swiftc -target arm64-apple-macos14 -O Sources/*.swift -o "$app/Contents/MacOS/WhiteDragon"
cp Engine/Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict --deep --verbose=2 "$app"
"$app/Contents/MacOS/WhiteDragon" --check
# Replace the bundle as a unit. Merging into an old release leaves stale
# resources behind and invalidates the signature of the new app.
output="build/小龙娘.app"
if [[ -e "$output" ]]; then
    mv "$output" "$stage/old.app"
fi
if ! mv "$app" "$output" || ! codesign --verify --strict --deep "$output"; then
    if [[ -d "$output" ]]; then mv "$output" "$stage/failed.app"; fi
    if [[ -d "$stage/old.app" ]]; then mv "$stage/old.app" "$output"; fi
    exit 1
fi
echo '构建完成。运行 open "build/小龙娘.app" 启动桌宠。'
