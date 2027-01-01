#!/bin/bash
# build-app.sh — builds nanodi as a universal (Apple Silicon + Intel) .app bundle,
# ad-hoc signs it, and zips it for distribution (e.g. as a GitHub release asset).
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="nanodi"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
VERSION="0.1.0"
BUILD_NUMBER="1"
# Keep in step with `platforms` in Package.swift: the app uses @Observable,
# which needs macOS 14, so it must not be offered to anything older.
MIN_MACOS="14.0"
ARCHS=(arm64 x86_64)
ZIP_PATH="$BUILD_DIR/$APP_NAME-$VERSION.zip"

cd "$PROJECT_DIR"

# Build one slice per architecture and merge them with lipo. Building each
# architecture on its own works with just the Command Line Tools; asking SwiftPM
# for several at once (`--arch arm64 --arch x86_64`) requires Xcode.
SLICES=()
for arch in "${ARCHS[@]}"; do
    triple="$arch-apple-macosx$MIN_MACOS"
    echo "Building $arch with Swift Package Manager..."
    swift build -c release --triple "$triple"
    SLICES+=("$(swift build -c release --triple "$triple" --show-bin-path)/$APP_NAME")
done

echo "Creating app bundle at $APP_BUNDLE..."

# Clean up any previous bundle
rm -rf "$APP_BUNDLE"

# Create the app bundle directory structure
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Merge the per-architecture binaries into one universal binary
lipo -create "${SLICES[@]}" -output "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# App icon, shown in Finder, Get Info and the "Open Anyway" prompt
cp "$PROJECT_DIR/assets/AppIcon.icns" "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

# Create Info.plist
# - LSUIElement = true hides the app from Dock and App Switcher (menu bar only).
# - ATS: DI's .pls playlists point at plain-HTTP Icecast servers
#   (http://prem1.di.fm:80 etc.), so insecure loads are allowed for di.fm and
#   its subdomains only. Everything else the app talks to is HTTPS.
# - ITSAppUsesNonExemptEncryption = false: the app's only encryption is HTTPS,
#   which is exempt. Read by App Store Connect; harmless elsewhere.
# - CFBundleIdentifier is nanodi.app reversed. It is also the app's preferences
#   domain, so changing it after a release resets every user's settings.
cat > "$APP_BUNDLE/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>nanodi</string>
    <key>CFBundleIdentifier</key>
    <string>app.nanodi</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUMBER</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleExecutable</key>
    <string>nanodi</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>$MIN_MACOS</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.music</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>ITSAppUsesNonExemptEncryption</key>
    <false/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSExceptionDomains</key>
        <dict>
            <key>di.fm</key>
            <dict>
                <key>NSIncludesSubdomains</key>
                <true/>
                <key>NSExceptionAllowsInsecureHTTPLoads</key>
                <true/>
            </dict>
        </dict>
    </dict>
</dict>
</plist>
PLIST

# Ad-hoc signature ("-"): free, needs no Apple Developer account. Apple Silicon
# Macs refuse to run unsigned arm64 code, and signing the whole bundle seals
# Info.plist so a downloaded copy isn't reported as "damaged". It does not
# satisfy Gatekeeper: downloaded copies still need "Open Anyway" on first launch.
echo "Ad-hoc signing..."
codesign --force --sign - "$APP_BUNDLE"
codesign --verify --strict "$APP_BUNDLE"

echo "Zipping for distribution..."
rm -f "$ZIP_PATH"
ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "App bundle created: $APP_BUNDLE ($(lipo -archs "$APP_BUNDLE/Contents/MacOS/$APP_NAME"))"
echo "Release zip: $ZIP_PATH"
echo ""
echo "To run: open $APP_BUNDLE"
echo "Or double-click it in Finder: open $BUILD_DIR"
