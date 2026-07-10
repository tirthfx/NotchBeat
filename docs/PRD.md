# NotchBeat — Product Requirements Document

## 1. Vision
A macOS notch-native media control hub for Spotify. Instead of tabbing to Spotify or the menu bar, the notch itself becomes a live now-playing surface: glanceable by default, expandable on demand, and controllable through custom trackpad gestures — with synced lyrics available as a swipe away.

Inspiration: apps like Boring Notch / NotchNook / Dynamic Island for Mac, extended with two things they don't do — a left-edge trackpad volume slider and a gesture-triggered lyrics panel.

## 2. Target device / constraint
Notched MacBooks only (14"/16" MacBook Pro 2021+, MacBook Air 2022+). Non-notched Macs are out of scope for v1 — no menu-bar-only fallback planned initially (revisit post-MVP if desired).

## 3. Core features

### F1 — Persistent notch now-playing (P0)
The notch always shows a compact strip when Spotify is playing: album art on the left, an animated bar/equalizer visual on the right that reflects playback. Silent/idle when nothing is playing (notch reverts to normal empty notch).

### F2 — Hover/click to expand (P0)
Touching or hovering the notch smoothly animates it open into a larger player: bigger album art, track/artist name, scrubber, transport controls (prev/pause/next). Collapses back on click-away or after idle timeout.

### F3 — Two-finger swipe → lyrics panel (P0)
From the expanded (or compact) notch state, a two-finger swipe right-to-left reveals a synced lyrics panel, styled with Liquid Glass, replacing or sitting alongside the player view. Current line highlighted, auto-scrolling with playback position.

### F4 — Trackpad edge gesture → volume (P0)
A two-finger vertical slide starting from the left edge of the trackpad acts as a volume fader — independent of where the cursor is on screen, independent of the notch UI being open. This is a system-wide gesture, not scoped to the app's window.

### F5 — Lock-screen-adjacent now-playing → expand → lyrics (P1, phased later — see Architecture doc)
Default: compact now-playing widget shown pre-unlock. Click/touch expands to full art view. Two-finger swipe reveals lyrics — same interaction language as F2/F3, but experienced before login.
**Known constraint:** the actual macOS system lock screen cannot host third-party UI (security boundary, no exceptions). This feature will be built as a custom pseudo-lock-screen experience, not an overlay on the real one. Scoped to a later phase — see Architecture doc §6 and Phase Prompts Phase 6.

## 4. Non-goals for v1
- Mac App Store distribution (blocked by private API usage — see Architecture §2)
- Support for media players other than Spotify (Apple Music, YouTube Music, etc.) — architecture should not preclude this later, but v1 is Spotify-only
- Non-notched Mac support
- Windows/other OS

## 5. Success criteria for MVP
- Notch reliably reflects current Spotify track within ~1s of a track change
- Expand/collapse animation feels native (60fps, no jank)
- Lyrics appear correctly synced for at least a large majority of mainstream tracks
- Volume gesture is reliable and doesn't false-trigger during normal trackpad use (clicking, scrolling, normal 2-finger scroll)
- App runs as a lightweight background/menu-bar agent — no Dock icon, low idle CPU

## 6. User stories
- *As a user*, I glance at my notch and instantly know what's playing without touching anything.
- *As a user*, I touch the notch once and get full playback control without opening Spotify.
- *As a user*, I swipe to see lyrics without breaking flow or reaching for the trackpad's normal gesture set.
- *As a user*, I slide my fingers from the trackpad's left edge to nudge volume, from anywhere, without needing to hit a specific on-screen target.

## 7. Open decisions made for planning purposes (revisit anytime)
| Decision | Choice made | Why |
|---|---|---|
| Metadata source | Spotify Web API (OAuth) for v1 | Public, documented, legal — no reverse engineering required to hit MVP. Private `MediaRemote` framework noted as a v2 option if "any app" support is wanted later. |
| Audio-reactive visual (F1) | Stylized idle animation (not literally audio-reactive) for v1 | Real audio-reactivity needs a Core Audio process tap (macOS 14.4+ API) — doable, but adds real complexity for a cosmetic feature. Flagged as a v2 enhancement in Architecture §4. |
| Lock screen feature (F5) | Deferred to Phase 6, built as pseudo-lock-screen | Real lock screen is inaccessible to third-party apps; this needs its own design pass and shouldn't block the core notch experience shipping first. |

## 8. Distribution note
Because F4 (trackpad gesture) requires a private framework, this app cannot go on the Mac App Store. Plan is direct distribution: Developer ID signed + notarized, downloaded and run locally. This should be assumed throughout the build (no App Sandbox entitlement constraints to design around, but Accessibility/Input Monitoring permission prompts are still required at runtime).
