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
install -m 644 "$bin_dir/$resource_bundle/eldamo.json" "$contents/Resources/$resource_bundle/eldamo.json"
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
plutil -lint "$contents/Info.plist"
codesign --force --sign - "$app"
printf '%s\n' "$app"
