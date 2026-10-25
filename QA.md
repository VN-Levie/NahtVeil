# Validation — 26 October 2026

Test host: Apple Silicon, macOS 27.0.1, three displays arranged as two upper displays and one lower-right display. The app bundle is locally signed. Version 1.0.1 (2) passed the native cover/authentication checks below. Version 1.0.2 (4) contains the subsequent authentication-presentation refinement; its final native visual check is pending.

## Automated checks

`swift test` passes 11 tests:

- Idle-delay boundaries, disabled mode, post-dismissal cooldown, invalid values, and already-visible/OS-locked states.
- Shared geometry across horizontal and vertical seams in the three-display arrangement; invalid/removed display frames.
- Login-item launch versus a normal launch.
- Shutdown, restart, logout and quit-all event reasons bypassing the application dismissal gate.
- Real IOKit display/system assertion acquisition and idempotent release.
- Repeated cover drawing across all five scenes and all three display regions while preserving the caller's graphics context.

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

The initial 1.0.2 trial hid Dock/menu bar with AppKit presentation options for the entire cover session, but a Calculator-control attempt timed out. The final 1.0.2 (4) implementation scopes presentation options to the authentication challenge only, restoring them on completion, cancellation, OS lock/sleep, display changes and termination. Ordinary cover operation retains the previously tested window behavior. A user-visible prompt check remains pending; no credential is collected by the agent or app.
