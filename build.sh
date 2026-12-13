#!/bin/zsh
set -euo pipefail
cd "${0:A:h}"
APP="$PWD/dist/Cleaning Helper.app"
mkdir -p "$APP/Contents/MacOS" build/module-cache
swiftc -swift-version 5 -O -target arm64-apple-macos15.0 -module-cache-path "$PWD/build/module-cache" Sources/main.swift Sources/KeyboardAccess.swift Sources/SleepInhibitor.swift Sources/ExitPolicy.swift Sources/PasswordVerifier.swift -o "$APP/Contents/MacOS/CleaningHelper" -framework AppKit -framework ApplicationServices -framework IOKit -framework OpenDirectory
mkdir -p "$APP/Contents/Resources"
xcrun actool Resources/Assets.xcassets --compile "$APP/Contents/Resources" --platform macosx --minimum-deployment-target 15.0 --app-icon AppIcon --output-partial-info-plist "$PWD/build/asset-info.plist" > "$PWD/build/actool.log" 2>&1
cp "$APP/Contents/Resources/AppIcon.icns" Resources/AppIcon.icns
sips -z 128 128 Resources/AppIcon.png --out "$APP/Contents/Resources/StatusIcon.png" > /dev/null
sips -z 256 256 Resources/AppIcon.png --out "$APP/Contents/Resources/PanelIcon.png" > /dev/null
swiftc -module-cache-path "$PWD/build/module-cache" Tools/MakeMenuIcon.swift -o build/make-menu-icon
build/make-menu-icon "$APP/Contents/Resources/MenuIcon.pdf"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign "${SCREEN_CLEAN_SIGNING_IDENTITY:--}" "$APP"
codesign --verify --strict "$APP"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Info.plist)
ditto -c -k --sequesterRsrc --keepParent "$APP" "dist/Cleaning-Helper-$VERSION-macOS15plus-arm64.zip"
