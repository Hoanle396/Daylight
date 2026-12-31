#!/bin/zsh
# Builds Daylight and installs it in Applications, but only if it builds and passes its tests.
# The installed app is therefore always the last version that worked.
# A copy that is open keeps running as it was. Quit and reopen it to get the new one.
cd "${0:A:h}" || exit 1
app=/Applications/Daylight.app
cache="${DAYLIGHT_BUILD_CACHE:-$PWD/build}"
mkdir -p "$cache"
xcodebuild -project Daylight.xcodeproj -scheme Daylight -configuration Debug -derivedDataPath "$cache/test" test >"$cache/test.log" 2>&1 & tests=$!
xcodebuild -project Daylight.xcodeproj -scheme Daylight -configuration Release -derivedDataPath "$cache/release" build >"$cache/release.log" 2>&1 & release=$!
ok=1
wait $release || { ok=0; echo "Build failed:"; grep -E "error:" "$cache/release.log" | sort -u | head -20; }
wait $tests || { ok=0; echo "Tests failed:"; grep -E "✘|error: [^E]" "$cache/test.log" | sort -u | head -20; }
(( ok )) || { echo "$app is still the last working version."; exit 1; }
next="$app.next"
rm -rf "$next" && ditto "$cache/release/Build/Products/Release/Daylight.app" "$next" && rm -rf "$app" && mv "$next" "$app" || exit 1
grep -oE "Test run with [0-9]+ tests.*passed" "$cache/test.log" | tail -1
echo "Installed: $app"
