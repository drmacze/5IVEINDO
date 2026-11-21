#!/usr/bin/env bash
set -euo pipefail
project="$(cd "$(dirname "$0")/.." && pwd)"
destination="${1:-"$project/build/previews"}"
mkdir -p "$destination"
work="$(mktemp -d)"
device=""
cleanup() {
    if [[ -n "$device" ]]; then
        xcrun simctl shutdown "$device" >/dev/null 2>&1 || true
        xcrun simctl delete "$device" >/dev/null 2>&1 || true
    fi
    rm -rf "$work"
}
trap cleanup EXIT
if (( $(xcrun --sdk iphonesimulator --show-sdk-version | cut -d. -f1) < 26 )); then
    for candidate in /Applications/Xcode_26*.app; do
        if [[ -d "$candidate/Contents/Developer" ]]; then export DEVELOPER_DIR="$candidate/Contents/Developer"; break; fi
    done
fi
runtime="$(xcrun simctl list runtimes -j | python3 -c 'import sys,json; r=[i for i in json.load(sys.stdin)["runtimes"] if i["isAvailable"] and ".iOS-" in i["identifier"] and int(i["version"].split(".")[0])>=26]; print(max(r,key=lambda x:tuple(map(int,x["version"].split("."))))["identifier"] if r else "")')"
if [[ -z "$runtime" ]]; then echo "No installed iOS 26+ simulator runtime"; exit 2; fi
kind="$(xcrun simctl list devicetypes -j | python3 -c 'import sys,json; a=json.load(sys.stdin)["devicetypes"]; print(next(d["identifier"] for d in a if d["name"]=="iPhone 16"))')"
device="$(xcrun simctl create FiveIndoPreview "$kind" "$runtime")"
xcrun simctl boot "$device"
app="$work/5IVEINDO.app"
mkdir -p "$app"
cp "$project/App/Info.plist" "$project/App/BrandLandscape.jpg" "$project/App/"AppIcon*.png "$project/App/Native/"* "$app/"
cp -R "$project/App/en.lproj" "$app/"
cp -R "$project/App/Interface/Audio" "$app/Audio"
/usr/libexec/PlistBuddy -c 'Set :CFBundleSupportedPlatforms:0 iPhoneSimulator' "$app/Info.plist"
sdk="$(xcrun --sdk iphonesimulator --show-sdk-path)"
target="$(uname -m)-apple-ios16.3-simulator"
xcrun clang -target "$target" -isysroot "$sdk" -fobjc-arc -fblocks -Os -c "$project/App/main.m" -o "$work/main.o"
xcrun swiftc -swift-version 5 -parse-as-library -sdk "$sdk" -target "$target" \
    "$project/App/Launcher.swift" "$project/App/Atlas.swift" "$project/App/Community.swift" "$work/main.o" -framework UIKit -framework Foundation \
    -framework PhotosUI -framework SafariServices -framework LocalAuthentication -framework ImageIO -framework CoreGraphics -o "$app/FiveIndo"
codesign -s - --force "$app"
xcrun simctl bootstatus "$device" -b
xcrun simctl install "$device" "$app"
for page in Beranda Maps Pengaturan Dukungan Social Profil; do
    SIMCTL_CHILD_FIVEINDO_PREVIEW_PAGE="$page" xcrun simctl launch "$device" id.fiveindo.rp
    sleep 4
    xcrun simctl io "$device" screenshot "$destination/$page.png"
    # simctl captures the physical display buffer in portrait on some runtimes.
    size="$(sips -g pixelWidth -g pixelHeight "$destination/$page.png")"
    if (( $(awk '/pixelHeight/{print $2}' <<<"$size") > $(awk '/pixelWidth/{print $2}' <<<"$size") )); then
        sips -r 270 "$destination/$page.png" >/dev/null
    fi
    xcrun simctl terminate "$device" id.fiveindo.rp
done
