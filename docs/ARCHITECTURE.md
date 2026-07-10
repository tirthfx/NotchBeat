# NotchBeat — Architecture

## 1. Stack
- **Language/UI:** Swift, SwiftUI (views) + AppKit (window management — SwiftUI alone can't do borderless/notch-positioned/fullscreen-overlay windows cleanly)
- **Reactive glue:** Combine
- **Persistence:** None required for v1 (live state; UserDefaults for OAuth tokens/settings)
- **Min target:** macOS 14 (Sonoma); macOS 26 SDK for real `.glassEffect()` Liquid Glass (fallback to `.ultraThinMaterial` on earlier SDKs)
- **App type:** `LSUIElement` background agent (no Dock icon), menu-bar item for settings/quit/lock-screen toggle

## 2. Why this can't be an App Store app
`GestureEngine` (and optionally `MediaRemoteBridge`) rely on private, undocumented Apple frameworks, which App Review reliably flags. Accepted tradeoff (BetterTouchTool / Bartender / notch utilities ship the same way) — plan for Developer ID signing + notarization, distributed directly, not the App Store.

## 3. Module map

Two **presentation surfaces** (the notch and the fullscreen lock screen) sit on
top of **one shared engine**. Adding the lock screen is mostly new views, not
new plumbing — it consumes the same metadata, lyrics, controls, and gestures.

```mermaid
flowchart TD
    subgraph Surfaces
      A[NotchWindowController]
      P[PseudoLockScreenController]
    end
    subgraph Engine [Shared engine]
      B[MediaMetadataService]
      G[LyricsService]
      C[GestureEngine]
      F[VolumeController]
      D[LiquidGlassUI + shared player/lyrics views]
    end
    A --> B
    A --> G
    A --> D
    P --> B
    P --> G
    P --> D
    C --> F
    C --> A
    C --> P
    B --> E[Spotify Web API client]
    G --> H[LRCLIB API]
```

### Surface: NotchWindowController  *(implemented, phases 1–4)*
Borderless, transparent, always-on-top `NSWindow` sized/positioned over the physical notch cutout (`NSScreen.safeAreaInsets` / `auxiliaryTop*Area`, built-in display only). Manages compact / player / lyrics states; the window is fixed at the largest bounds with per-state hit-testing so the empty remainder passes clicks through.

### Surface: PseudoLockScreenController  *(core, phases 5–8)*
A borderless **fullscreen** `NSWindow` covering the built-in display, above normal windows, joining all Spaces. It draws a lock-screen-styled backdrop — the desktop wallpaper (`NSWorkspace.shared.desktopImageURL(for:)`) plus a large clock/date — and hosts the same compact → expand → lyrics flow as the notch (PRD §3.2, reference images 1–3):

- **L1 idle:** wallpaper + clock + a compact now-playing widget.
- **L2 expanded:** backdrop dims toward black, album art scales to center, controls in a pill below.
- **L3 lyrics:** two-finger swipe reveals synced lyrics on the right, art/controls shift left.

**Not the real macOS lock screen** — it can't host third-party UI (security boundary). This is a custom window shown while logged in; it does not overlay the password screen or gate unlock (PRD §4).

**Trigger:** menu-bar toggle + a global hotkey; Esc dismisses. Auto-show before sleep/lock or on idle is an open refinement, deliberately not pinned down here.

**Reuse:** the expanded player card and the lyrics view should be shared SwiftUI views parameterized by surface, not duplicated. The compact→player→lyrics interaction state can reuse the same model the notch uses (`NotchPresentation`-style enum), so both surfaces animate identically.

### MediaMetadataService  *(implemented)*
Abstraction boundary for the metadata source. v1: Spotify Web API, OAuth via `ASWebAuthenticationSession` (PKCE, no client secret), polling `GET /me/player/currently-playing` (~2.5s) plus playback control endpoints. v2 option (not v1): private `MediaRemote.framework` for "any app" now-playing. Both surfaces observe the same instance.

### LyricsService  *(implemented)*
LRCLIB (free, no auth, community synced `.lrc`, matched by artist/title/album/duration) with an in-memory per-track cache and a graceful "no lyrics" state. Shared by both surfaces.

### GestureEngine  *(phase 9)*
Two custom gestures:
1. Two-finger right-to-left swipe (reveal lyrics) — in-window, per surface; standard scroll/pan handling, no private API. (Implemented for the notch; the lock screen reuses the same recognizer.)
2. Two-finger vertical slide starting at the trackpad's **physical left edge** (volume) — system-wide, needs raw trackpad data via the private `MultitouchSupport.framework` (`dlopen`/`dlsym`, community headers). Requires Input Monitoring permission. This one is not scoped to any window and drives volume regardless of which surface is visible.

### VolumeController  *(phase 9)*
Translates the left-edge gesture's vertical delta into system volume via Core Audio (`AudioObjectSetPropertyData` on `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`), smoothed to feel like a fader.

### LiquidGlassUI + shared views  *(implemented, extended per surface)*
Thin wrapper over the glass material: real `.glassEffect()` (macOS 26 SDK) or `.ultraThinMaterial` + specular gradient fallback. Used for the lyrics panels on both surfaces. The player card and lyrics list are shared SwiftUI views so the notch and lock screen stay visually identical where they overlap.

## 4. v2 / stretch ideas (not in scope for MVP phases)
- Real audio-reactive equalizer bars via `AudioHardwareCreateProcessTap` (macOS 14.4+)
- `MediaRemote`-based "any app" support instead of Spotify-only
- Auto-triggering the lock-screen surface before sleep/lock or on idle
- Multi-monitor handling (notch logic only ever targets the built-in display)

## 5. Permissions required at runtime
- **Input Monitoring** — for MultitouchSupport trackpad taps (phase 9)
- **Accessibility** — possibly needed alongside Input Monitoring; confirm empirically in phase 9
- **Spotify OAuth consent** — standard web auth sheet, one-time

## 6. Risk register
| Risk | Likelihood | Mitigation |
|---|---|---|
| Private framework breaks on macOS update | Medium, long-term | Isolate behind `GestureEngine` so breakage is contained |
| App Store rejection if ever attempted | Certain, if attempted | Direct distribution from day one (Developer ID + notarization) |
| Lyrics coverage gaps | Medium | Graceful empty state on both surfaces |
| False-positive volume gesture | Medium | Deliberate edge-start detection + dead zone; tune in phase 9 |
| Fullscreen lock-screen window fights Spaces / full-screen apps | Low–Medium | `.canJoinAllSpaces` + high window level; test with fullscreen apps and dismiss reliably on Esc |
