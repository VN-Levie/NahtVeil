# NahtVeil

**Keep your desktop private while your AI agents keep working.**

Step away from your Mac without interrupting desktop automation. NahtVeil covers all your displays with one animated pixel-art scene and blocks accidental clicks and keystrokes.

Show the time, date or a short message, and choose whether dismissing the cover requires Touch ID or your Mac password.

**[Download NahtVeil for Mac](https://github.com/VN-Levie/NahtVeil/releases/latest)** · macOS 13 or later · Apple Silicon and Intel · English and Vietnamese

![Moonlit Pond, with koi and reflections under a full moon](docs/previews/moonPond.png)

| Midnight Rain | Firefly Forest |
| --- | --- |
| ![Midnight Rain](docs/previews/rainCity.png) | ![Firefly Forest](docs/previews/fireflyForest.png) |
| **Star Voyage** | **Meteor Shower** |
| ![Star Voyage](docs/previews/starVoyage.png) | ![Meteor Shower](docs/previews/meteorShower.png) |

## Install and update

1. Download the Universal ZIP from [GitHub Releases](https://github.com/VN-Levie/NahtVeil/releases/latest). Extract it and move **NahtVeil.app** to your Applications folder.
2. For an upgrade from 1.0.x, dismiss the veil, quit the old app from its menu, and replace it in the same folder. Keep a single installed copy. Check **Launch at login** after this first upgrade.
3. Open NahtVeil. The published app is signed with Apple Development and has no Apple notarization. macOS may require first-open confirmation. See [Apple’s guidance](https://support.apple.com/102445). Managed Macs may restrict installation.

From 1.1.0, use **Check for Updates…** in the menu bar or Settings. The app checks GitHub daily unless you turn off **Check Automatically**. Installation requires confirmation. Dismiss the veil and finish authentication or shortcut recording first. If the session becomes unavailable during an update, check again once you return.

Version 1.1.2 imports saved settings on first launch and preserves your MeLab choices. Check **Launch at login**, **Authenticate to dismiss** and your shortcut after updating. An unreadable authentication setting defaults to requiring authentication.

**Tiếng Việt** — Bản 1.1.2 tự chuyển cài đặt trước khi bật lớp phủ. Kiểm tra lại phím tắt và tùy chọn xác thực khi tắt lớp phủ. Tải ZIP, giải nén và kéo ứng dụng vào Applications. Nếu đang dùng 1.0.x, tắt lớp phủ và thoát bản cũ trước khi thay. Chọn **Settings → Language → Tiếng Việt**. Từ 1.1.0, chọn **Kiểm tra cập nhật…** trong menu hoặc Cài đặt.

## Use the veil

- Press **Control + Command + S** to show or dismiss the veil. Change the shortcut in Settings. Press **Esc** to dismiss the cover or cancel shortcut recording.
- Choose a scene and adjust brightness. **Preview → Display layout** shows how the scene spans your displays.
- In **Clock & message**, choose a clock style and date format, add up to 200 characters, and drag the group vertically. The clock, message and authentication controls stay on the primary display.
- **Hide from Dock** leaves the menu bar icon available. **Launch at login** starts without opening Settings.
- The scene runs at 12 frames per second, or 6 in Low Power Mode. Animation pauses while the session is locked or the display sleeps. Hidden and fully covered previews stop rendering.

## Inactivity and authentication

Auto-start supports Never or a delay of 1, 3, 5, 10, 15, 30 or 60 minutes. The delay restarts after dismissal, unlocking or the end of a display-awake request. Apps that play video without requesting display wakefulness may not be detected.

The active cover prevents idle display and system sleep in an available session. Explicit system sleep and Lock Screen still take priority. An existing cover stays in place across lock and wake. Unlocking macOS does not dismiss it.

**Use macOS Lock Screen for security.** NahtVeil is a visual cover and an accidental-input guard. It does not secure your account against someone who can terminate applications or control the computer.

With **Authenticate to dismiss** enabled, use Touch ID or the system password prompt. In **Click / any key first** mode, interact with the cover before touching the sensor. **Always ready** starts biometric authentication when the cover appears. **Shortcut only** opens the system prompt when you request dismissal. Cancelling authentication leaves the cover in place. NahtVeil does not receive your password or fingerprint.

## Optional URL controls

Both settings default to off on new installations. Existing show-only preferences are preserved. A custom URL does not authenticate the calling application. Enable these controls only if you want other apps to request the corresponding actions.

| Setting | Accepted commands |
| --- | --- |
| Allow NahtHub to turn it on | `nahtveil://show-remote` only. Other local apps can also call this URL. |
| Allow URL commands | `nahtveil://show`, `nahtveil://hide`, `nahtveil://toggle`, `nahtveil://settings` |

A show-only request cannot dismiss the cover. Dismissal through a URL still follows your authentication settings. NahtHub is optional and is not used for updates.

## Privacy

Settings and the optional message are stored locally. NahtVeil reads session state, idle duration and display-awake requests. Its local diagnostic file at `~/Library/Application Support/NahtVeil/state.json` records display geometry, shortcut, status, idle time and a count of blocked inputs. It excludes typed characters, screenshots, passwords and the message text.

Update checks and downloads contact GitHub over HTTPS. The update feed and ZIP have separate Ed25519 signatures. System profile reporting is disabled. NahtVeil does not upload your scene, message or local diagnostics.

## Build and license

Build with Xcode and Swift 6 using `./scripts/build-app.sh --universal`. See [build and test instructions](QA.md) for local signing, packaging and verification.

The application code is available under the [MIT license](LICENSE), with [exceptions for artwork, scene definitions and branding](ARTWORK.md). The app bundles [Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0) and its [license notices](https://github.com/sparkle-project/Sparkle/blob/2.11.0/LICENSE).
