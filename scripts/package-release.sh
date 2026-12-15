#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=dist/NahtVeil.app
plist="$app/Contents/Info.plist"
version="$(plutil -extract CFBundleShortVersionString raw "$plist")"
test "$(plutil -extract CFBundleIdentifier raw "$plist")" = vip.melab.nahtsoft.veil
for field in CFBundleVersion CFBundleShortVersionString LSMinimumSystemVersion; do
    test "$(plutil -extract "$field" raw "$plist")" = "$(plutil -extract "$field" raw Resources/Info.plist)"
done
case "$(lipo -archs "$app/Contents/MacOS/NahtVeil")" in
    "arm64 x86_64"|"x86_64 arm64") ;;
    *) echo 'Build with --universal before publishing.' >&2; exit 1 ;;
esac
codesign --verify --deep --strict --all-architectures "$app"
identity="${NAHTVEIL_SIGN_IDENTITY:-$(git config --local --get nahtveil.signingIdentity || true)}"
[[ "$identity" =~ ^[A-Fa-f0-9]{40}$ ]] || { echo 'Configure the release certificate fingerprint in nahtveil.signingIdentity.' >&2; exit 1; }
stage="$(mktemp -d "$PWD/dist/.release-veil.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
for arch in arm64 x86_64; do
    codesign -d --arch "$arch" --extract-certificates="$stage/$arch" "$app" 2>/dev/null
    test "$(shasum -a 1 "$stage/${arch}0" | awk '{print toupper($1)}')" = "$(printf '%s' "$identity" | tr '[:lower:]' '[:upper:]')"
done
archive="NahtVeil-$version-macOS-universal.zip"
ditto -c -k --keepParent --norsrc --noqtn "$app" "$stage/$archive"
(cd "$stage"; shasum -a 256 "$archive" > "$archive.sha256"; shasum -a 256 -c "$archive.sha256")
scripts/sign-appcast.sh "$stage/$archive"
mv "$stage/$archive" "$stage/$archive.sha256" "$stage/appcast.xml" dist/
echo "Ready in dist: $archive, $archive.sha256 and appcast.xml"
