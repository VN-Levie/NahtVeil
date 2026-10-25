# NahtVeil

A native macOS pixel-art veil for quiet screens while local desktop automation continues working.

## Use

Open **NahtVeil**, choose a scene, and press **Control + Command + S** to show or hide the veil. The shortcut is registered by the app itself; NahtVeil must be running. **Launch at login** keeps it available after signing in. **Hide from Dock** leaves only the menu-bar icon.

The **Preview** tab plays the scene inside the app without blocking desktop interaction. Enable **Display layout** to see the scene clipped to the arrangement of connected displays. All actual cover windows share one scene, time and cached frame, allowing fish and meteors to cross display boundaries.

Five scenes are included: Moonlit Pond, Midnight Rain, Firefly Forest, Star Voyage and Meteor Shower. Their effective art grid is 1280×720, with slow camera drift, animated details and environmental light changes. Brightness, scene, icon, language and idle delay are saved locally. English is the default; Vietnamese is available in Settings.

Four N icon variants can be selected in Settings: Moon N, Portal N, Comet N and Tide N. Portal N is the selected default for the shipped bundle.

## Inactivity and power

Auto-start supports Never, 1, 3, 5, 10, 15, 30 or 60 minutes of inactivity. Manually dismissing the veil starts a fresh cooldown. A locked or inactive session is never automatically unlocked by this app.

While the veil is visible, it holds public macOS IOKit assertions against idle display sleep and idle system sleep, using the same power-management pattern as video playback. Both are released on dismissal, quit, manual OS lock, session deactivation or sleep. The app does not change the system's password policy, screen-saver preferences or login authorization rules. Manual Lock Screen, forced sleep, lid close and system power policy remain authoritative.

## Input and authentication

Cover windows absorb clicks, scrolling and typing directed at the veil. Escape and Control + Command + S request dismissal. An optional **Authenticate to dismiss** setting uses macOS LocalAuthentication (`deviceOwnerAuthentication`) for Touch ID or the Mac account password. NahtVeil does not receive or store the password. App-level Quit, Settings and public URL dismissal routes use the same gate. Cancelling authentication retains the veil. OS lock/sleep/logout teardown is not blocked.

**This is not a macOS security lock.** It is an application-level cover and accidental-input guard. A process with the ability to force-quit apps, an administrator, OS-level switching, or trusted automation can bypass an ordinary app. Use macOS Lock Screen for a real security boundary. Compatibility with Codex Computer Use is scoped to the tested native macOS per-app control route; it is not a promise for arbitrary global pointer-injection tools.

## Build

Requires Xcode command-line tools, Swift 6 tooling (Swift 5 language mode), and macOS 13 or later. The installed development build was checked on Apple Silicon.

```sh
swift test
./scripts/build-app.sh
ditto dist/NahtVeil.app "$HOME/Applications/NahtVeil.app"
```

The script produces a locally ad-hoc-signed app. It is not a notarized distribution release. Quit an older running copy before replacing it. Settings are stored separately in the app's user defaults.

Regenerate the original vector/pixel icons with `swift scripts/make-icons.swift`. Use `--variants-only` to regenerate alternative icons without replacing the default icon.

To render still scene previews without opening application windows:

```sh
dist/NahtVeil.app/Contents/MacOS/NahtVeil --render-previews work/previews
```

## Diagnostics

`~/Library/Application Support/NahtVeil/state.json` contains only app-state diagnostics: scene, display rectangles, visible window count, assertion count, idle duration, input-block count, hotkey registration result and authentication state. It contains no screenshots, typed characters or credentials. Input-event updates are coalesced, and state is refreshed periodically.

See [QA.md](QA.md) for the scope and limits of validation.
