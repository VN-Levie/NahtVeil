# Validation — 26 October 2026

Test host: Apple Silicon, macOS 27.0.1, three displays arranged as two upper displays and one lower-right display. The app bundle is locally signed. Version 1.0.1 (2) passed the native cover/authentication checks below. Version 1.0.3 (6) uses window-context authorization and adds configurable embedded Touch ID activation; its final human sensor/presentation checks are pending.

## Automated checks

`swift test` passes 13 tests:

- Idle-delay boundaries, disabled mode, post-dismissal cooldown, invalid values, and already-visible/OS-locked states.
- Shared geometry across horizontal and vertical seams in the three-display arrangement; invalid/removed display frames.
- Login-item launch versus a normal launch.
- Shutdown, restart, logout and quit-all event reasons bypassing the application dismissal gate.
- Real IOKit display/system assertion acquisition and idempotent release.
- Repeated cover drawing across all five scenes and all three display regions while preserving the caller's graphics context.
- Distinct activation triggers for interaction, continuous and shortcut-only Touch ID modes; interaction mode does not arm authentication merely by showing the veil.

Release build, bundle plist validation and strict code-signature verification pass.

## Native runtime checks

- The original global Control + Command + S registration was manually confirmed by the user to show and hide the app. The app retains that Carbon hotkey implementation; the temporary Shortcuts keyboard assignment has been removed to avoid duplicate ownership.
- The scene chooser, live Preview tab and three-display layout were inspected in the running native app.
- English/Vietnamese switching was exercised and returned to English. Hide from Dock was toggled on and off. Portal N was selected in the live app.
- With the cover visible, one click and one typed key sent directly to its window incremented the blocked-input counter without dismissing it.
- During that same active cover, native macOS Codex Computer Use clicked Calculator to calculate `137 × 29 = 3973`.
- On the crash-fixed 1.0.1 build, the test was repeated with `89 × 53 = 4717`. Three cover windows remained visible, the blocked-input count remained intact, and both named power assertions stayed active.
- Escape with authentication disabled removed all cover windows and released both power assertions, independently checked using `pmset -g assertions`.

## Reported crash and regression

A user-supplied 1.0.0 report identified a CoreText exception while `CoverView.draw` called `NSString.sizeWithAttributes` for the transient keyboard hint. Version 1.0.1 removes text measurement/drawing from the cover render loop, keeps instructions in the app UI, and explicitly restores the previous AppKit graphics context after bitmap rendering. The new repeated-render regression test passes, and the fixed native cover was exercised again without that crash during the bounded check.

## Scene motion checks

Independent fresh 1280×720 renders at 0, 30 and 90 seconds were compared on a 20×12 spatial grid. All 240 regions changed for every scene. Pixel coverage changing across those samples was 99.52–99.98%; this is evidence of motion across the whole scene, not a mathematical promise that every pixel changes on every frame. All sampled alpha values remained fully opaque, including the camera-overscan edges. The controller now renders one cached frame per tick and crops it for all displays.

## Limits and checks not claimed

- The machine continued reporting new input during the attempted one-minute idle observation. No uninterrupted real-world idle activation cycle is claimed; the idle state machine is unit-tested. The temporary one-minute app setting was restored to five minutes.
- The original macOS screen-saver idle setting was not changed. The app's browser-style power assertions were verified, but a full original screen-saver timeout, overnight session, lid-close cycle and managed-device policy were not tested.
- Actual logout/restart was deliberately not triggered because other work was running. Only the system-termination event classification and cleanup logic were checked.
- A menu-bar-only launch was checked in-session. An actual logout/login cycle for the login item was not performed.
- Ordinary application overlays are not an OS security boundary. Compatibility evidence applies to the tested native macOS per-app Computer Use route.

## Native authentication and presentation

The user confirmed that macOS Touch ID/Mac-password authentication successfully dismissed the protected veil in 1.0.1. They then reported that Dock and menu bar became visible while the authentication prompt was presented.

The initial 1.0.2 trial hid Dock/menu bar with AppKit presentation options for the entire cover session, but a Calculator-control attempt timed out. The user subsequently reported that Dock was still visible during authentication. This approach is not considered a verified fix.

Version 1.0.3 removes both window lowering and presentation-option changes. Its password-capable fallback uses public `LARight.authorize(localizedReason:in:completion:)` with the key cover window. The user-visible Dock/password-sheet result remains pending.

The continuous embedded Touch ID trial reached `touchIDActive = true`, `touchIDState = waiting`, with three cover windows and two power assertions. Calculator access timed out during that trial, but later also timed out with the veil hidden, after the biometric session ended, after a fresh CUA kernel, and with NahtVeil completely terminated. These observations do not establish that Touch ID caused the timeout. A separate scratch native counter app accepted CUA clicks while NahtVeil was stopped.

The user reported that Touch ID worked after one click when opened through the agent, and without that click on their direct keyboard-triggered path. They selected **Click / any key first** as the default.

The final build was then tested in interaction mode with authentication enabled. Before the cover, the scratch native counter app reached Count 1. With all three cover windows visible, CUA clicked its Increment button and sent Space, reaching Count 3. NahtVeil stayed visible with two power assertions, `touchIDState = standby`, `touchIDActive = false`, and no cover-input events triggered by those actions against the other app. The scratch probe was then quit; the user's apps were not closed for cleanup.

Sensor recognition and full Dock concealment in the password-capable, window-context fallback have not both been independently observed on the final build because the user left before this final check. The private release is marked prerelease and retains that limitation. No password or biometric data is collected by the app or agent.


## Version 1.0.4 (10): Pixel Gate and configurable shortcut

- The user selected **Pixel Gate** from three rendered alternatives. The final 248×280 vertical card uses a pixel N above a stepped frame and a custom NSButton bezel. A static SF Symbols fingerprint appears in standby; the real native control replaces it only when an authentication session starts.
- Side dots animate on the existing overlay clock while Touch ID waits. Reduce Motion stops their motion. They do not indicate finger-contact progress.
- Measured public `LAAuthenticationView.fittingSize`: regular = 64×64, large = 128×128. The prior large view was forced into 80×64. The regular view is now centered at natural size in an 80×80 host.
- English and Vietnamese render checks covered standby, waiting and paused states. A regression test checks that every direct child stays inside the card and that the real native control's fitting size fits its host, without evaluating an authentication policy.
- Settings records a custom shortcut, supports Escape to cancel and Reset to restore Control + Command + S, and refreshes labels after input-source changes. Only a successfully registered replacement is persisted. Recording cannot alter authentication or run while the cover/authentication is active.
- All 17 automated tests passed, including real Carbon F19/F20 registration conflicts: an unavailable replacement preserves the previous lease; successful replacement releases it. These temporary test shortcuts were unregistered afterward.
- Native UI checks recorded Control + Command + C, rejected an unmodified letter, cancelled capture with Escape, and confirmed the saved shortcut after quitting/reopening the app. The user directly confirmed that Control + Command + C activates the veil on their physical keyboard.
- A successful global registration cannot detect every shortcut implemented locally inside another app. The Settings UI states this limitation.
- The final installed build was captured with real embedded Touch ID active inside Pixel Gate. The complete native fingerprint, pixel N, frame and fallback button were visible. Diagnostics showed three cover windows, two power assertions, and the configured shortcut registered successfully.
- The release build and strict local code-signature verification passed. No notarization was performed.
- The older Dock/password-sheet limitation remains open; this visual update does not establish that those OS-owned surfaces always remain concealed.

## Version 1.0.5 (11): defer idle cover during video playback

- Auto-start polls the public `IOPMCopyAssertionsStatus` aggregate while the veil is hidden. An active `PreventUserIdleDisplaySleep` request postpones auto-start. System-sleep-only requests do not.
- The complete configured delay starts again when the display-awake request clears. Unknown/query-failure states also postpone auto-start and restart the delay on recovery. Manual show and dismissal still use the existing paths.
- Polling is skipped while the veil is visible, so its own `AwakeLease` cannot prolong the idle cooldown.
- All 23 automated tests pass, including a simulated 15-minute idle interval during playback, full cooldown after playback ends or resumes, query failure/recovery, display versus system-only assertions, and a real native IOKit display assertion detected on this Mac.
- The release app builds successfully; bundle plist and strict local code-signature validation pass. Version 1.0.5 was installed and reopened on 30 October 2026. The complete saved preferences were identical before and after installation, including the 15-minute delay, Control + Command + C shortcut, theme, brightness and authentication settings.
- The installed app detected a bounded native `caffeinate -d` request as active and returned to inactive after it expired. The veil stayed hidden, and the configured global shortcut registered successfully. This validates live assertion detection; the 15-minute cooldown boundaries are covered by automated tests.
- A full 15-minute playback session in the user's video player has not been observed. Apps that do not publish a display-awake request are outside this detection mechanism.

## Version 1.0.6 (12): respect the macOS lock state

- New covers are blocked while the console is locked, inactive, asleep or its state is unknown. Lock/unlock notifications are latched separately from session activation, so an absent or stale dictionary key cannot clear a received lock event.
- Startup and periodic checks combine console/login status with the session lock marker and the root `IOConsoleLocked` property. The lock-property names are undocumented; missing values remain unknown unless another explicit unlocked signal is available. The current host's unlocked snapshot was read successfully.
- An existing cover survives lock, user switching and sleep/wake. Authentication requests are cancelled and power assertions released while the session is unavailable, then restored after unlock. Unlocking macOS alone does not dismiss NahtVeil. A hidden veil starts a fresh idle cooldown when the session becomes available.
- Display-layout changes while blocked are deferred, retaining the same cover windows until the session is available again.
- All 31 tests passed. The targeted session checks also passed after the display-layout adjustment, including real cover-window retention under injected lock/sleep events, blocked new-cover requests, deferred layout rebuilding and assertion release/reacquisition. Test diagnostics use a separate temporary directory.
- The release build, bundle plist and strict local code signature passed. Version 1.0.6 was installed and reopened on 31 October 2026; saved preferences matched exactly before and after installation, and the live app reported an available unlocked session with its shortcut registered successfully.
- OS lock/unlock and biometric interaction were not triggered on the user's active desktop. The automated lifecycle checks inject session events; they do not establish a complete physical lock/unlock cycle on this macOS version.
