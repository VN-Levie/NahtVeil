# NahtVeil

A native macOS pixel-art veil for quiet screens while local desktop automation continues working.

## Use

Open **NahtVeil**, choose a scene, and press **Control + Command + S** to show or hide the veil. Change it in **Settings → Keyboard shortcut**: click the shortcut, press a new combination, or press Esc to cancel. **Reset** restores Control + Command + S. A conflicting global registration keeps the previous working shortcut; shortcuts local to another app cannot all be detected. The shortcut is registered by the app itself; NahtVeil must be running. **Launch at login** keeps it available after signing in. **Hide from Dock** leaves only the menu-bar icon.

The **Preview** tab plays the scene inside the app without blocking desktop interaction. Enable **Display layout** to see the scene clipped to the arrangement of connected displays. All actual cover windows share one scene, time and cached frame, allowing fish and meteors to cross display boundaries.

Five scenes are included: Moonlit Pond, Midnight Rain, Firefly Forest, Star Voyage and Meteor Shower. Their effective art grid is 1280×720, with slow camera drift, animated details and environmental light changes. Brightness, scene, icon, language and idle delay are saved locally. English is the default; Vietnamese is available in Settings.

## Clock, date and message

The **Clock & message** tab adds information to the veil, with a live preview:

- **Clock:** on or off, four styles (Digital, Minimal, Pixel, Analog), 24-hour or AM/PM, optional seconds (second hand on Analog).
- **Date:** on or off, eight formats (full, long, short, weekday with numbers, weekday with day and month, numeric, dotted, ISO). Follows the app language.
- **Custom message:** on or off, up to 200 characters, edited directly in the tab.
- **Position:** align left, center or right. Drag the clock in the preview to move it up or down, or choose Top, Middle, Bottom or Default. When Touch ID unlocking is on, the clock always stays above the Touch ID card.

The clock, date and message appear only on the primary display (the one with the menu bar). The Touch ID card and the password sheet also stay on that display. Clicking another display does not move them.

The clock and date are shown by default; the message is off until enabled.

Four N icon variants can be selected in Settings: Moon N, Portal N, Comet N and Tide N. Portal N is the selected default for the shipped bundle.

## Inactivity and power

Auto-start supports Never, 1, 3, 5, 10, 15, 30 or 60 minutes of inactivity. Manually dismissing the veil starts a fresh cooldown. A locked or inactive session is never automatically unlocked by this app.

No new veil is shown while the Mac is locked, asleep, in another user's session, or its session state cannot be established. A veil already visible before locking stays in place. Unlocking the Mac does not dismiss that veil; normal NahtVeil dismissal still applies. If the veil was hidden, the full idle delay starts again after the session becomes available.

Auto-start also pauses while macOS reports an active request to keep the display awake, as used by video players, browser video playback, presentations and display-awake utilities. When that request ends, the full selected idle delay starts again. Background work or audio that only prevents system sleep does not pause auto-start. Manual activation still works. Players that do not request display wakefulness cannot be detected by this mechanism.

While the veil is visible in an available session, it holds public macOS IOKit assertions against idle display sleep and idle system sleep, using the same power-management pattern as video playback. Both are released on dismissal, quit, manual OS lock, session deactivation or sleep. Lock and sleep preserve the existing cover while pausing NahtVeil authentication; its power assertions and authentication controls resume when the session is available again. The app does not change the system's password policy, screen-saver preferences or login authorization rules. Manual Lock Screen, forced sleep, lid close and system power policy remain authoritative.

## NahtHub

With **Allow NahtHub to turn it on** (Settings, off by default), the owner's devices paired in NahtHub can show the veil remotely through `nahtveil://show-remote`. That route only shows the veil; it never dismisses it, so dismissal still follows the settings below. NahtHub reads whether the veil is up from NahtVeil's state file.

## Input and authentication

Cover windows absorb clicks, scrolling and typing directed at the veil. Escape and the configured shortcut request dismissal. An optional **Authenticate to dismiss** setting uses macOS LocalAuthentication's default owner-authentication requirement for Touch ID or the Mac account password. The system authorization UI is anchored to the selected cover window through `LARight.authorize(localizedReason:in:completion:)`. NahtVeil does not receive or store the password. App-level Quit, Settings and public URL dismissal routes use the same gate. Cancelling authentication retains the veil. OS lock/sleep/logout teardown is not blocked.

**This is not a macOS security lock.** It is an application-level cover and accidental-input guard. A process with the ability to force-quit apps, an administrator, OS-level switching, or trusted automation can bypass an ordinary app. Use macOS Lock Screen for a real security boundary. Compatibility with Codex Computer Use is scoped to the tested native macOS per-app control route; it is not a promise for arbitrary global pointer-injection tools.

When authentication is enabled, **Touch ID activation** offers three modes:

- **Click / any key first:** showing the veil does not start an authentication session. Interacting with its cover starts an embedded system Touch ID view. The configured shortcut or Escape still opens the Touch ID/Mac-password sheet.
- **Always ready:** the embedded biometric session starts with the veil, allowing a sensor touch without a keyboard shortcut when macOS accepts it. Activation/focus can affect whether a first click is needed. This mode has not had the same final automation smoke test as interaction mode.
- **Shortcut only:** authentication starts only through the existing dismissal commands.

The unlock card uses the **Pixel Gate** design: a pixel N above a stepped frame, with the native macOS fingerprint centered inside. Dots beside the frame animate while Touch ID waits. This indicates a waiting session, not sensor progress. Reduce Motion stops the decorative motion. In standby, a static fingerprint symbol is only a hint; showing it does not start authentication.

The app uses `LAAuthenticationView` for embedded biometrics and `LARight` with the selected cover as its presentation context for the password-capable fallback. It never reads the fingerprint sensor directly. Biometric lockout/unavailability retains the cover and directs the user to the password-capable path.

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
