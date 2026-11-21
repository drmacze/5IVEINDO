#!/usr/bin/env bash
set -euo pipefail

project="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
destination="${1:-"$project/build"}"
mkdir -p "$destination"
destination="$(cd "$destination" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
app="$work/Payload/5IVEINDO.app"
mkdir -p "$app"
cp "$project/App/Info.plist" "$project/App/BrandLandscape.jpg" "$project/App/"AppIcon*.png "$app/"
cp "$project/App/Native/"* "$app/"
cp -R "$project/App/en.lproj" "$app/"
cp -R "$project/App/Interface/Audio" "$app/Audio"
python3 - "$app/Info.plist" "${FIVEINDO_STATS_URL:-}" <<'PYBUILD'
import plistlib, sys
from urllib.parse import urlsplit
path, base = sys.argv[1:]
if base:
    url = urlsplit(base)
    if url.scheme != "https" or not url.hostname or url.username or url.password or url.query or url.fragment:
        raise SystemExit("FIVEINDO_STATS_URL must be an HTTPS site base URL")
    with open(path, "rb") as src:
        pl = plistlib.load(src)
    pl["FiveIndoStatsURL"] = base.rstrip("/")
    with open(path, "wb") as dst:
        plistlib.dump(pl, dst)
PYBUILD
printf '%s' 'APPL????' > "$app/PkgInfo"
options=(-std=gnu17 -fobjc-arc -fblocks -Os -Wall -Wextra -Werror -Wno-unused-parameter)
if [[ "$(uname -s)" != Darwin ]]; then
    echo "The native launcher requires Xcode 26 or later. The repository workflow builds it on macOS." >&2
    exit 1
fi
if (( $(xcrun --sdk iphoneos --show-sdk-version | cut -d. -f1) < 26 )); then
    for candidate in /Applications/Xcode_26*.app; do
        if [[ -d "$candidate/Contents/Developer" ]]; then
            export DEVELOPER_DIR="$candidate/Contents/Developer"
            break
        fi
    done
fi
sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
frameworks=(-framework UIKit -framework Foundation -framework PhotosUI -framework SafariServices
    -framework LocalAuthentication -framework ImageIO -framework CoreGraphics -framework CoreFoundation)
xcrun --sdk iphoneos clang -isysroot "$sdk" -arch arm64 -miphoneos-version-min=16.3 \
    "${options[@]}" -c "$project/App/main.m" -o "$work/main.o"
xcrun --sdk iphoneos swiftc -swift-version 5 -O -parse-as-library -sdk "$sdk" -target arm64-apple-ios16.3 \
    "$project/App/Launcher.swift" "$project/App/Atlas.swift" "$project/App/Community.swift" "$work/main.o" "${frameworks[@]}" -o "$app/FiveIndo"
/usr/libexec/PlistBuddy -c "Add :DTPlatformName string iphoneos" "$app/Info.plist"
/usr/libexec/PlistBuddy -c "Add :DTSDKName string iphoneos$(xcrun --sdk iphoneos --show-sdk-version)" "$app/Info.plist"

(
    cd "$work"
    zip -q -r 5IVEINDO-unsigned.ipa Payload
)
python3 "$project/scripts/check-ipa.py" "$work/5IVEINDO-unsigned.ipa"
mv "$work/5IVEINDO-unsigned.ipa" "$destination/"
