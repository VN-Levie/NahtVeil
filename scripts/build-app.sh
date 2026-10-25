#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
swift build -c release
bundle="${PWD}/dist/NahtVeil.app"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources"
mkdir -p "$bundle/Contents/Resources/Variants"
cp .build/release/NahtVeil "$bundle/Contents/MacOS/NahtVeil"
cp Resources/Info.plist "$bundle/Contents/Info.plist"
cp Resources/Brand/Variants/portalN.icns "$bundle/Contents/Resources/AppIcon.icns"
cp Resources/Brand/MenuIcon.png Resources/Brand/MenuIcon@2x.png "$bundle/Contents/Resources/"
cp Resources/Brand/Variants/*.icns Resources/Brand/Variants/*-MenuIcon*.png "$bundle/Contents/Resources/Variants/"
xattr -cr "$bundle"
codesign --force --sign - "$bundle"
codesign --verify --deep --strict "$bundle"
plutil -lint "$bundle/Contents/Info.plist"
