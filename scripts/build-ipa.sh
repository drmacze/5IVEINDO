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
cp -R "$project/App/Interface" "$app/Interface"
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
source_file="$project/App/main.m"
frameworks=(-framework UIKit -framework Foundation -framework WebKit -framework PhotosUI
    -framework SafariServices -framework LocalAuthentication -framework ImageIO
    -framework CoreGraphics -framework CoreFoundation)

if [[ "$(uname -s)" == Darwin ]]; then
    sdk="$(xcrun --sdk iphoneos --show-sdk-path)"
    xcrun --sdk iphoneos clang -isysroot "$sdk" -arch arm64 -miphoneos-version-min=16.3 \
        "${options[@]}" "$source_file" "${frameworks[@]}" -o "$app/FiveIndo"
    /usr/libexec/PlistBuddy -c "Add :DTPlatformName string iphoneos" "$app/Info.plist"
    /usr/libexec/PlistBuddy -c "Add :DTSDKName string iphoneos$(xcrun --sdk iphoneos --show-sdk-version)" "$app/Info.plist"
else
    zig="${ZIG_BIN:-zig}"
    python3 "$project/scripts/link-ios.py" "$work/CrossSDK"
    "$zig" cc -target aarch64-ios.16.3 "${options[@]}" -DFIVEINDO_CROSS_BUILD -c "$source_file" -o "$work/FiveIndo.o"
    "$zig" cc -target aarch64-ios.16.3 -isysroot "$work/CrossSDK" \
        -F "$work/CrossSDK/Frameworks" -L "$work/CrossSDK/lib" \
        "${frameworks[@]}" -lobjc "$work/FiveIndo.o" -o "$app/FiveIndo"
fi

(
    cd "$work"
    zip -q -r 5IVEINDO-unsigned.ipa Payload
)
python3 "$project/scripts/check-ipa.py" "$work/5IVEINDO-unsigned.ipa"
mv "$work/5IVEINDO-unsigned.ipa" "$destination/"
