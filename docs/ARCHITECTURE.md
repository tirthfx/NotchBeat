# NotchBeat — Architecture

## 1. Stack
- **Language/UI:** Swift, SwiftUI (views) + AppKit (window management — SwiftUI alone can't do borderless/notch-positioned windows cleanly)
- **Reactive glue:** Combine
- **Persistence:** None required for v1 (no local DB needed — everything is live state; maybe UserDefaults for OAuth tokens/settings)
- **Min target:** macOS 14 (Sonoma) for Core Audio process tap availability if F1's audio-reactive v2 is pursued; macOS 26 SDK for real `.glassEffect()` Liquid Glass (fallback to `.ultraThinMaterial` if building against an earlier SDK)
- **App type:** `LSUIElement` background agent (no Dock icon), menu-bar item optional for settings/quit

## 2. Why this can't be an App Store app
Two modules below (`GestureEngine`, optionally `MediaRemoteBridge`) rely on private, undocumented Apple frameworks. Apple's static analysis during App Review reliably flags private API symbol usage. This is a known, accepted tradeoff (BetterTouchTool, Bartender-style apps, and most notch-utility apps ship the same way) — plan for Developer ID signing + notarization, distributed from your own site/GitHub releases, not the App Store.

## 3. Module map

```mermaid
flowchart TD
    A[NotchWindowController] --> B[MediaMetadataService]
    A --> C[GestureEngine]
    A --> D[LiquidGlassUI views]
    B --> E[Spotify Web API client]
    C --> F[VolumeController]
    C --> D
    B --> G[LyricsService]
    G --> H[LRCLIB API]
    I[PseudoLockScreenController - Phase 6] --> A
```

### NotchWindowController
Owns a borderless, transparent, always-on-top `NSWindow` sized and positioned to the physical notch cutout (via `NSScreen.safeAreaInsets` / `auxiliaryTopLeftArea` on notched displays). Manages three visual states: idle (empty notch), compact (F1 strip), expanded (F2 player). Animation between states uses SwiftUI's implicit animations or a matchedGeometryEffect-style transition for the "smooth reveal" feel from your reference video.

### MediaMetadataService
Abstraction boundary so the metadata source can be swapped later without touching UI code.
- **v1:** Spotify Web API. Auth via `ASWebAuthenticationSession` (PKCE flow, no client secret embedded). Poll `GET /me/player/currently-playing` on a short interval (~2–3s) plus react immediately to play/pause/skip if you also wire Spotify's local playback SDK events (optional refinement).
- **v2 option, not v1:** `MediaRemote.framework` (private) — passively receives Now Playing notifications from *any* app (Spotify, Music, Chrome tab, etc.) via `MRMediaRemoteRegisterForNowPlayingNotifications`. No auth needed, but private API, same distribution caveat as GestureEngine. Worth doing later if you want "whatever's playing" instead of "Spotify specifically."

### LyricsService
Spotify's public API no longer exposes lyrics. Use **LRCLIB** (free, no auth, community-sourced synced `.lrc` lyrics, matched by artist/title/duration). Cache fetched lyrics in memory keyed by track ID to avoid refetching on repeat plays. Graceful "no lyrics found" state required — coverage isn't 100%.

### GestureEngine
The one genuinely hard module. Two custom gestures needed:
1. Two-finger right-to-left swipe (reveal lyrics) — scoped to the notch window's hit area.
2. Two-finger vertical slide starting from the trackpad's *physical left edge* (volume) — this is **not** scoped to any window; it needs raw trackpad touch data system-wide, which `NSGestureRecognizer` cannot give you (it only sees gestures over your own windows).

This requires `MultitouchSupport.framework` — a private, undocumented framework Apple ships but doesn't document. It's the same framework BetterTouchTool, MiddleClick, and similar utilities use, accessed via `dlopen`/`dlsym` against community-maintained header reconstructions (the API surface is small and has been stable for years, but *can* break on major OS updates — budget for occasional maintenance). Requires the user to grant **Input Monitoring** permission (System Settings → Privacy & Security).

Gesture #1 (in-window swipe) is comparatively easy — standard `NSPanGestureRecognizer` on the notch window's view, no private API needed.

### VolumeController
Once GestureEngine reports a vertical delta from the left-edge gesture, translate it into system volume changes via Core Audio (`AudioObjectSetPropertyData` on `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` for the default output device). Debounce/smooth the delta so it feels like a fader, not a stepper.

### LiquidGlassUI
SwiftUI view layer for the expanded player and lyrics panel. Use `.glassEffect()` (macOS 26 SDK) for the actual Liquid Glass material; if building against an older SDK, fall back to `.background(.ultraThinMaterial)` + a subtle specular gradient overlay to approximate it. Keep this behind a thin wrapper view so swapping the implementation later doesn't ripple through the UI.

### PseudoLockScreenController (Phase 6 / later)
Only relevant once F5 is picked up. A fullscreen borderless `NSWindow` replicating a lock-screen-like backdrop (wallpaper + clock), hosting the same compact→expand→lyrics flow. Not the real system lock screen — see PRD §3 F5 and §7 for why. Needs its own trigger design (e.g., a hotkey, or shown automatically right before the Mac actually sleeps/locks) — intentionally left as an open design question, not decided here.

## 4. v2 / stretch ideas (explicitly not in scope for MVP phases)
- Real audio-reactive equalizer bars via `AudioHardwareCreateProcessTap` (macOS 14.4+) reading system output and running a lightweight FFT for levels, replacing the stylized idle animation
- `MediaRemote`-based "any app" support instead of Spotify-only
- Multi-monitor handling (notch logic should only ever target the built-in display)

## 5. Permissions required at runtime
- **Input Monitoring** — for MultitouchSupport trackpad taps
- **Accessibility** — likely needed alongside Input Monitoring depending on how deep the gesture hooking goes; confirm empirically in Phase 5
- **Spotify OAuth consent** — standard web auth sheet, one-time

## 6. Risk register
| Risk | Likelihood | Mitigation |
|---|---|---|
| Private framework breaks on macOS update | Medium, long-term | Isolate behind `GestureEngine`/`MediaRemoteBridge` interfaces so breakage is a contained fix, not a rewrite |
| App Store rejection if ever attempted | Certain, if attempted | Plan for direct distribution from day one (Developer ID + notarization) |
| Lyrics coverage gaps | Medium | Graceful empty state, don't block core player UX on lyrics being available |
| False-positive volume gesture during normal trackpad use | Medium | Requires deliberate edge-start detection with a dead zone; tune in Phase 5, budget real testing time here |
