#!/bin/bash
# Builds Hintcap.app into ./build. With --install, also copies it to ~/Applications.
#
# SIGN_IDENTITY selects the signing identity. By default the first Apple Development
# certificate is used, so macOS keeps the accessibility permission across rebuilds.
# Without one the app is signed ad hoc, and the permission must be granted again each time.
set -euo pipefail
cd "$(dirname "$0")/.."

app=build/Hintcap.app
identity=${SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk '/"Apple Development:/ { print $2; exit }')}

swift build -c release
binary=$(swift build -c release --show-bin-path)/Hintcap

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
codesign --force --options runtime --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
echo "Built $app"

if [[ ${1:-} == --install ]]; then
    destination=~/Applications/Hintcap.app
    mkdir -p ~/Applications
    pkill -x Hintcap || true
    rm -rf "$destination"
    cp -R "$app" "$destination"
    open "$destination"
    echo "Installed $destination"
fi
