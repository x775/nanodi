#!/bin/bash
# build-app.sh — builds nanodi and wraps it in a .app bundle
set -e

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="nanodi"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "🔨 Building with Swift Package Manager..."
cd "$PROJECT_DIR"
swift build -c release

echo "📦 Creating app bundle at $APP_BUNDLE..."

# Clean up any previous bundle
rm -rf "$APP_BUNDLE"

# Create the app bundle directory structure
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy the compiled binary
cp "$BUILD_DIR/release/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Create Info.plist
# LSUIElement = true hides the app from Dock and App Switcher (menu bar only)
cat > "$APP_BUNDLE/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>nanodi</string>
    <key>CFBundleIdentifier</key>
    <string>com.nanodi.app</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleExecutable</key>
    <string>nanodi</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsArbitraryLoads</key>
        <true/>
    </dict>
</dict>
</plist>
PLIST

echo "✅ App bundle created: $APP_BUNDLE"
echo ""
echo "To run: open $APP_BUNDLE"
echo "Or double-click it in Finder: open $BUILD_DIR"
