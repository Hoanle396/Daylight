#!/bin/zsh
# Makes dist/Daylight.dmg, with the app for both Apple silicon and Intel Macs.
cd "${0:A:h}" || exit 1
cache="${DAYLIGHT_BUILD_CACHE:-$PWD/build}"
mkdir -p "$cache" dist
xcodebuild -project Daylight.xcodeproj -scheme Daylight -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$cache/universal" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build >"$cache/universal.log" 2>&1 \
  || { echo "Build failed:"; grep -E "error:" "$cache/universal.log" | sort -u | head -20; exit 1; }
folder="$(mktemp -d)"
trap 'rm -rf "$folder"' EXIT
ditto "$cache/universal/Build/Products/Release/Daylight.app" "$folder/Daylight.app" && ln -s /Applications "$folder/Applications" || exit 1
hdiutil create -volname Daylight -srcfolder "$folder" -format UDZO -ov dist/Daylight.dmg >/dev/null || exit 1
echo "Made dist/Daylight.dmg ($(du -h dist/Daylight.dmg | cut -f1 | tr -d ' '), $(lipo -archs "$folder/Daylight.app/Contents/MacOS/Daylight"))"
