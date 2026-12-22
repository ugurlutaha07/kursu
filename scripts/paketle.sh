#!/bin/bash
# Kürsü.app paketini ve kurulum penceresini (Kursu.dmg) dist klasörüne üretir.
set -euo pipefail
cd "$(dirname "$0")/.."
VERSION="${VERSION:-2.1.0}"
ARGS=(-c release --arch arm64 --arch x86_64)
swift build "${ARGS[@]}"
BIN="$(swift build "${ARGS[@]}" --show-bin-path)/Kursu"
APP="dist/Kürsü.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Kursu"
strip -Sx "$APP/Contents/MacOS/Kursu"
cp build/icon.icns "$APP/Contents/Resources/icon.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Kürsü</string>
<key>CFBundleDisplayName</key><string>Kürsü</string>
<key>CFBundleIdentifier</key><string>io.github.ugurlutaha07.kursu</string>
<key>CFBundleExecutable</key><string>Kursu</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$VERSION</string>
<key>CFBundleDevelopmentRegion</key><string>tr</string>
<key>CFBundleLocalizations</key><array><string>tr</string><string>en</string></array>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSApplicationCategoryType</key><string>public.app-category.education</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSHumanReadableCopyright</key><string>© 2026 Taha Uğurlu, MIT</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"

# Kurulum: pencerede Kürsü'yü Uygulamalar klasörüne sürüklemek yeterli
STAGE="$(mktemp -d)"
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -ov -volname "Kürsü" -srcfolder "$STAGE" -format UDZO dist/Kursu.dmg
rm -rf "$STAGE"
echo "$APP"
echo "dist/Kursu.dmg"
