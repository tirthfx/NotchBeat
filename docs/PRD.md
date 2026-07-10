# NotchBeat — Product Requirements Document

## 1. Vision
NotchBeat is a Spotify now-playing surface for notched MacBooks with **two
presentation surfaces driven by one shared engine**:

1. **The notch** — a live now-playing surface that grows out of the physical
   notch while you're actively using the Mac: glanceable by default,
   expandable on demand, lyrics a swipe away.
2. **The lock screen** — a fullscreen, lock-screen-styled now-playing
   experience for when the Mac is idle/at rest: wallpaper + clock, a compact
   now-playing widget that expands to a full-art view on click, and synced
   lyrics on a two-finger swipe — the same interaction language as the notch,
   experienced fullscreen.

Both surfaces share the same Spotify metadata pipeline, lyrics pipeline,
playback controls, and trackpad gestures. The difference is purely *where* and
*how large* the now-playing experience is drawn.

Inspiration: Boring Notch / NotchNook / Dynamic Island for the notch side, and
the iOS/iPadOS lock-screen now-playing → tap-to-expand → lyrics flow for the
lock-screen side — extended with a left-edge trackpad volume slider.

> **History note:** earlier drafts of this doc treated the lock-screen surface
> as a deferred "F5 / Phase 6" afterthought and made the notch the sole hero.
> That was wrong — the lock-screen flow (see §3.2, matching the reference
> video/screenshots) is a co-equal core surface. This revision promotes it.

## 2. Target device / constraint
Notched MacBooks only (14"/16" MacBook Pro 2021+, MacBook Air 2022+). Both
surfaces target the **built-in display only** (external monitors are ignored
for notch logic; the lock-screen surface is shown on the built-in screen).
Non-notched Macs are out of scope for v1.

## 3. Core features

### 3.1 Surface A — The notch  *(implemented: build phases 1–4)*

**F1 — Persistent notch now-playing (P0).** The notch shows a compact strip
when Spotify is playing: album art left, an animated bar visual right. Idle
when nothing plays.

**F2 — Touch/click to expand (P0).** Touching the strip springs it open into a
larger player: bigger art, track/artist, scrubber, prev/pause/next. Collapses
on click-away or idle timeout. The expanded sheet is solid black (reads as the
notch unfurling).

**F3 — Two-finger swipe → lyrics (P0).** A two-finger right-to-left swipe on
the notch reveals synced lyrics on Liquid Glass, current line highlighted,
auto-scrolling with playback.

### 3.2 Surface B — The lock screen  *(to build)*

A fullscreen, borderless, lock-screen-styled window on the built-in display.
**This is not the real macOS lock screen** (see §4) — it is a custom
recreation. Three states, matching the reference screenshots:

**L1 — Idle lock screen (reference image 1).** Fullscreen wallpaper backdrop
with a large clock + date (top-center, SF Pro, iOS-lock-screen styling). A
**compact now-playing widget** floats over the wallpaper: small album art,
track/artist, a progress bar, and prev/pause/next. It reflects the same live
Spotify state the notch uses. When nothing is playing, the widget is hidden and
it's just wallpaper + clock.

**L2 — Expanded now-playing (reference image 2).** Clicking the widget animates
the backdrop **dimming toward black** while the **album art scales up to the
center** of the screen, with the transport controls settling into a pill below
it. Soft spring with slight overshoot; closing is the same motion reversed
(click-away or Esc).

**L3 — Lyrics (reference image 3).** From the expanded state, a two-finger
right-to-left swipe reveals **synced lyrics on the right half** while the album
art and controls **shift to the left**. Current line bold and bright, the
surrounding lines smaller and dimmed, auto-scrolling with playback. Swipe back
(left-to-right) or click-away returns to L2.

**Trigger.** The lock-screen surface is shown/hidden by a menu-bar toggle and a
global hotkey; dismissed with Esc. Auto-showing it when the Mac is about to
sleep/lock (or after an idle interval) is a follow-on refinement, not required
for the first cut. (Open design point — see ARCHITECTURE §3
PseudoLockScreenController.)

### 3.3 Shared — Trackpad edge gesture → volume (P0, F4)

A two-finger vertical slide starting from the **left edge of the trackpad**
acts as a system-wide volume fader — independent of cursor position and
independent of which surface (if any) is on screen. Not scoped to any window.

## 4. The real-lock-screen constraint (unchanged, important)
The actual macOS system lock screen **cannot host third-party UI** (security
boundary, no exceptions). Surface B is therefore a **custom fullscreen
pseudo-lock-screen** the app draws itself — it looks and feels like a lock
screen but is a normal (borderless, top-level) window shown while you're logged
in. It does not appear over the real password screen and does not gate unlock.

## 5. Non-goals for v1
- Mac App Store distribution (blocked by private API usage — see Architecture §2)
- Media players other than Spotify (architecture shouldn't preclude it later)
- Non-notched Mac support
- Replacing / overlaying the real macOS lock screen (see §4)
- Windows/other OS

## 6. Success criteria for MVP
- Either surface reflects the current Spotify track within ~1–3s of a change
- Expand/collapse animations feel native (60fps, no jank), and open/close are
  symmetric on both surfaces
- Lyrics appear correctly synced for a large majority of mainstream tracks, on
  both surfaces
- Volume gesture is reliable and doesn't false-trigger during normal trackpad
  use
- Lock-screen surface covers the built-in display cleanly and dismisses
  instantly on Esc/hotkey
- App runs as a lightweight background/menu-bar agent — no Dock icon, low idle CPU

## 7. User stories
- *As a user*, I glance at my notch and know what's playing without touching anything.
- *As a user*, I touch the notch once and get full playback control without opening Spotify.
- *As a user*, I leave my Mac on the nightstand and it shows a lock-screen-style
  now-playing view; I click the art to see it big, and swipe to read the lyrics.
- *As a user*, I swipe to see lyrics on either surface without breaking flow.
- *As a user*, I slide from the trackpad's left edge to nudge volume, from anywhere.

## 8. Open decisions made for planning purposes (revisit anytime)
| Decision | Choice made | Why |
|---|---|---|
| Metadata source | Spotify Web API (OAuth PKCE) for v1 | Public, documented, legal. Private `MediaRemote` noted as a v2 option. |
| Audio-reactive visual (F1) | Stylized idle animation for v1 | Real audio-reactivity needs a Core Audio process tap — deferred to v2. |
| Lock-screen surface | **Core surface, custom pseudo-lock-screen** | The real lock screen is inaccessible to third-party apps; a fullscreen recreation delivers the reference experience. Promoted from deferred to core in this revision. |
| Lock-screen trigger | Menu-bar toggle + global hotkey for v1 | Simple and demoable; auto-on-idle/pre-sleep is a later refinement. |

## 9. Distribution note
Because F4 (trackpad gesture) requires a private framework, this app cannot go
on the Mac App Store. Plan: Developer ID signed + notarized, distributed
directly. Accessibility/Input Monitoring permission prompts still apply at runtime.
