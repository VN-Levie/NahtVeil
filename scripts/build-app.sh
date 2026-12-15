#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
args=(--disable-keychain --disable-netrc -c release)
case "${1:-}" in
    --universal) args+=(--arch arm64 --arch x86_64) ;;
    ""|--native) ;;
    *) echo "Usage: scripts/build-app.sh [--native|--universal]" >&2; exit 2 ;;
esac
swift build "${args[@]}"
bin="$(swift build "${args[@]}" --show-bin-path)/NahtVeil"
mkdir -p dist
stage="$(mktemp -d "$PWD/dist/.build-veil.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
bundle="$stage/NahtVeil.app"
dst="$PWD/dist/NahtVeil.app"
resources="$bundle/Contents/Resources"
exe="$bundle/Contents/MacOS/NahtVeil"
mkdir -p "$bundle/Contents/MacOS" "$resources/Variants"
cp "$bin" "$exe"
cp Resources/Info.plist "$bundle/Contents/"
cp Resources/Brand/Variants/portalN.icns "$resources/AppIcon.icns"
cp Resources/Brand/MenuIcon.png Resources/Brand/MenuIcon@2x.png "$resources/"
cp Resources/Brand/Variants/*.icns Resources/Brand/Variants/*-MenuIcon*.png "$resources/Variants/"
cp LICENSE ARTWORK.md "$resources/"
if codesign -d "$exe" >/dev/null 2>&1; then codesign --remove-signature "$exe"; fi
xcrun strip -S "$exe"
identity="${NAHTVEIL_SIGN_IDENTITY:-$(git config --local --get nahtveil.signingIdentity || true)}"
identity="${identity:--}"
scripts/embed-sparkle.sh "$bundle" "$identity"
if LC_ALL=C grep -aE '/Users/|/home/|/private/var/|/var/folders/' "$exe" >/dev/null; then
    echo 'Build contains a local path. Refusing to package.' >&2
    exit 1
fi
plutil -lint "$bundle/Contents/Info.plist"
runtime=()
# Self-signed fallback builds have no Apple Team ID for library validation.
if codesign -dv "$bundle/Contents/Frameworks/Sparkle.framework" 2>&1 | grep -E '^TeamIdentifier=[A-Z0-9]{10}$' >/dev/null; then
    runtime=(--options runtime)
fi
codesign --force --sign "$identity" ${runtime[@]+"${runtime[@]}"} --identifier vip.melab.nahtsoft.veil "$bundle"
codesign --verify --deep --strict --all-architectures "$bundle"
if [ -e "$dst" ]; then
    test ! -L "$dst"
    case "$(plutil -extract CFBundleIdentifier raw "$dst/Contents/Info.plist")" in
        com.nahtsoft.NahtVeil|vip.melab.nahtsoft.veil) ;;
        *) echo 'Unexpected app in dist.' >&2; exit 1 ;;
    esac
    if ps -axo comm= | grep -Fx "$dst/Contents/MacOS/NahtVeil" >/dev/null; then
        echo 'Build output is running. Quit the development copy first.' >&2; exit 1
    fi
    mv "$dst" "$stage/previous.app"
fi
mv "$bundle" "$dst" || { if [ -d "$stage/previous.app" ]; then mv "$stage/previous.app" "$dst"; fi; exit 1; }
echo "Built $dst"
