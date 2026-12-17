#!/bin/bash
# Builds build/Hintcap.app and build/Hintcap.zip.
# With --install, also copies the app to ~/Applications and opens it.
#
# VERSION        overrides the version in Info.plist, for example 0.2.0.
# SIGN_IDENTITY  selects the signing identity. By default that is the "Hintcap" release certificate,
#                then an Apple Development certificate. With either one macOS keeps the accessibility
#                permission across rebuilds. Without one the app is signed ad hoc: the permission must be
#                granted again after each build, and the app can't update itself.
set -euo pipefail
cd "$(dirname "$0")/.."

app=build/Hintcap.app

find_identity() { security find-identity -p codesigning | awk -v name="$1" 'index($0, "\"" name) { print $2; exit }'; }
identity=${SIGN_IDENTITY:-$(find_identity 'Hintcap"')}
identity=${identity:-$(find_identity 'Apple Development:')}

swift build -c release
binary=$(swift build -c release --show-bin-path)/Hintcap

rm -rf build
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binary" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp -R Resources/*.lproj "$app/Contents/Resources/"
cp CHANGELOG.md "$app/Contents/Resources/en.lproj/Changelog.md"
xcrun actool Resources/AppIcon.icon --compile "$app/Contents/Resources" --app-icon AppIcon --platform macosx \
    --minimum-deployment-target 27.0 --output-partial-info-plist build/icon.plist --output-format human-readable-text --errors --warnings
if [[ -n ${VERSION:-} ]]; then
    plutil -replace CFBundleShortVersionString -string "$VERSION" "$app/Contents/Info.plist"
    plutil -replace CFBundleVersion -string "$VERSION" "$app/Contents/Info.plist"
fi
codesign --force --options runtime --sign "${identity:--}" "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --noextattr --keepParent "$app" build/Hintcap.zip
echo "Built $app"

if [[ ${1:-} == --install ]]; then
    destination=~/Applications/Hintcap.app
    mkdir -p ~/Applications
    pkill -x Hintcap || true
    while pgrep -xq Hintcap; do sleep 0.1; done
    rm -rf "$destination"
    ditto "$app" "$destination"
    open "$destination"
    echo "Installed $destination"
fi
