#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
swift build -c release
bin_dir="$(swift build -c release --show-bin-path)"
app="$PWD/.build/Elvish Study.app"
contents="$app/Contents"
resource_bundle="ElvishStudy_ElvishStudy.bundle"

mkdir -p "$contents/MacOS" "$contents/Resources"
install -m 755 "$bin_dir/ElvishStudy" "$contents/MacOS/ElvishStudy"
mkdir -p "$contents/Resources/$resource_bundle"
ditto "$bin_dir/$resource_bundle" "$contents/Resources/$resource_bundle"
icon_source="$PWD/CrossPlatform/assets/icon-1024.png"
if [ -f "$icon_source" ]; then
    icon_work="$(mktemp -d "$PWD/.build/elvish-icon.XXXXXX")"
    trap 'rm -rf "$icon_work"' EXIT
    mkdir "$icon_work/ElvishStudy.iconset"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$icon_source" --out "$icon_work/ElvishStudy.iconset/icon_${size}x${size}.png" >/dev/null
        double=$((size * 2))
        sips -z "$double" "$double" "$icon_source" --out "$icon_work/ElvishStudy.iconset/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$icon_work/ElvishStudy.iconset" -o "$contents/Resources/ElvishStudy.icns"
fi
cat > "$contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>ElvishStudy</string>
    <key>CFBundleIdentifier</key>
    <string>com.elvishstudy.mac</string>
    <key>CFBundleName</key>
    <string>Elvish Study</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST
if [ -f "$contents/Resources/ElvishStudy.icns" ]; then
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string ElvishStudy" "$contents/Info.plist"
fi
plutil -lint "$contents/Info.plist"
codesign --force --sign - "$app"
printf '%s\n' "$app"
