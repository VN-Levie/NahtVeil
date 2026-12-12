# Building and testing NahtVeil

Use macOS 13 or newer and a Swift 6 toolchain with the macOS SDK. The package builds in Swift 5 language mode.

## Local checks

```sh
swift test --disable-keychain --disable-netrc
./scripts/build-app.sh --universal
codesign --verify --deep --strict --all-architectures dist/NahtVeil.app
dist/NahtVeil.app/Contents/MacOS/NahtVeil --render-previews work/previews
```

The native session test briefly creates real cover windows with injected session events and a temporary state directory. It does not lock the computer or request biometric authentication. Run it on an available desktop. To omit this group use `swift test --skip SessionOverlayTests`.

The test suite covers shortcut conflicts, idle cooldown, display activity, session blocking, cover retention and recovery, animation scheduling, screen crops, clock placement, preview visibility, URL permissions and update eligibility. The reference render test compares a fixed time in all five themes with a small allowance for 8-bit compositing.

## Manual checks before release

- Confirm the hotkey and menu show and dismiss the cover. Confirm the clock and authentication controls stay on the primary display.
- Check the idle timer during video playback, after playback ends and after waking the Mac.
- Test Touch ID, password fallback and cancellation on supported hardware. Confirm a cancelled request leaves the cover active.
- Test an update between two differently numbered builds in the same installation folder. Verify the new app launches once, settings survive, the global shortcut registers and the update check reports the current release.
- Confirm update installation is blocked during a cover, authentication, shortcut recording, display sleep and inactive sessions. Recheck after returning to an available session.
- Check both Universal slices. A successful cross-build on Apple Silicon does not establish Intel runtime compatibility.

## Packaging a release

Use a fixed signing identity for successive releases. The build reads `NAHTVEIL_SIGN_IDENTITY` or the local Git setting `nahtveil.signingIdentity`. Without one, a developer build uses ad-hoc signing. The release script requires the configured release certificate fingerprint and rejects an identity mismatch.

The offline signing tool uses CryptoKit and the macOS Keychain. Its own signing identity is configured with `NAHTSOFT_RELEASE_IDENTITY` or the local Git setting `nahtsoft.releaseIdentity`. Keep the Keychain backed up. Never generate a replacement for an existing release key during a routine upgrade. Only the public verification key belongs in `scripts/sparkle.pub`.

1. Increase both version fields in `Resources/Info.plist`. Run the tests and build from the intended revision.
2. Run `./scripts/package-release.sh` on the signing machine.
3. Attach the ZIP, its SHA-256 file and the signed `appcast.xml` to a draft GitHub release. Use the matching `v<version>` tag. Do not edit a signed feed.
4. Verify the assets, then publish the release as latest. Fetch the feed using `releases/latest/download/appcast.xml` and download its version-specific ZIP.
5. Verify the downloaded pair with `swift scripts/verify-update.swift scripts/sparkle.pub <appcast.xml> <archive.zip>`. Confirm the extracted app signature and both architectures again.

The installer checks signatures before extraction. Signing a release locally does not provide Apple notarization.
