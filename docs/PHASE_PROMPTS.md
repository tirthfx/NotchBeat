# NotchBeat — Phase Prompts for Claude Code

How to use: work through phases in order. Paste one phase's prompt into Claude
Code, let it build + verify, review/commit, then move to the next. Don't paste
multiple phases at once — each depends on the last actually working.

Reference `PRD.md` and `ARCHITECTURE.md` (same folder) before starting a phase.

## Status

- **Phases 0–4 (the notch surface) are DONE** and live on `main` as the "Notch
  surface" baseline: scaffolding, notch window shell, Spotify metadata,
  expand/collapse player, and the LRCLIB lyrics pipeline with two-finger swipe.
- **Phases 5–8 build Surface B, the fullscreen lock screen** (PRD §3.2). They
  reuse the existing engine — `MediaMetadataService`, `LyricsService`,
  playback controls, and the interaction-state model — so this is mostly a new
  *presentation* layer, not new plumbing.
- **Phase 9 is the trackpad volume gesture** (shared F4), unchanged in scope
  from the original plan; it just comes after the lock screen now.

Aim to share views between surfaces where sensible (the player card and the
lyrics view are very close between notch and lock screen) rather than
duplicating them.

---

## Phase 5 — Lock-screen shell + trigger
```
Read PRD.md §3.2 / §4 and ARCHITECTURE.md §3 (PseudoLockScreenController)
before starting. This is a CUSTOM fullscreen recreation, NOT the real macOS
lock screen (which can't host third-party UI).

- Implement PseudoLockScreenController: a borderless, fullscreen NSWindow
  covering the built-in display, above normal windows, joining all Spaces.
- Backdrop: the current desktop wallpaper (NSWorkspace.desktopImageURL) as a
  fullscreen image, with a large clock + date top-center (SF Pro, updating
  every second), styled like the iOS/macOS lock screen (reference image 1).
- Trigger: a menu-bar "Show Lock Screen" toggle AND a global hotkey
  (propose one, e.g. ⌃⌘L). Esc or the hotkey dismisses it. No now-playing yet.
- Commit: "Phase 5: lock-screen shell + trigger"

Acceptance: the hotkey/menu shows a fullscreen lock-screen-styled backdrop
with a live clock over the wallpaper; Esc/hotkey dismisses it instantly. No
Dock icon appears; the menu bar still works after dismiss.
```

---

## Phase 6 — Lock-screen now-playing widget (state L1)
```
Add the compact now-playing widget to the lock screen (PRD §3.2 L1,
reference image 1), reusing MediaMetadataService.

- Over the wallpaper backdrop, show a compact now-playing widget: small album
  art, track/artist, a progress bar, and prev/pause-play/next wired to the
  existing playback controls.
- Reflect the same live Spotify state the notch uses; hide the widget (just
  wallpaper + clock) when nothing is playing.
- Commit: "Phase 6: lock-screen now-playing widget"

Acceptance: with Spotify playing, the lock screen shows the real track, artist,
and art with working transport controls; pausing/stopping hides the widget.
```

---

## Phase 7 — Lock-screen expand (state L2)
```
Implement the click-to-expand transition on the lock screen (PRD §3.2 L2,
reference image 2).

- Clicking the widget animates: the wallpaper dims toward black, the album art
  scales up to the center of the screen, and the transport controls settle
  into a pill below it. Soft spring with slight overshoot; closing (click-away
  or Esc) is the same motion reversed.
- Reuse the notch's interaction-state model / player views where it makes
  sense rather than duplicating.
- Commit: "Phase 7: lock-screen expand"

Acceptance: clicking the widget expands to large centered art + controls on a
dimmed backdrop; click-away or Esc collapses it back symmetrically.
```

---

## Phase 8 — Lock-screen lyrics (state L3)
```
Implement swipe-to-lyrics on the lock screen (PRD §3.2 L3, reference image 3),
reusing LyricsService.

- From the expanded state, a two-finger right-to-left swipe reveals synced
  lyrics on the RIGHT half while the album art + controls shift to the LEFT.
  Current line bold/bright, neighbors smaller/dimmed, auto-scrolling with
  playback. Swipe back (left-to-right) or click-away returns to the expanded
  view.
- Handle "no lyrics found" gracefully, same as the notch.
- Commit: "Phase 8: lock-screen lyrics"

Acceptance: swiping reveals synced lyrics beside the art, roughly in time with
playback; swiping back / clicking away returns to the expanded player.
```

---

## Phase 9 — Trackpad volume gesture (shared F4)
```
Implement GestureEngine and VolumeController per ARCHITECTURE.md §3 (PRD §3.3 /
F4) — the hardest phase, budget real time for tuning. Works system-wide across
BOTH surfaces (and when neither is visible).

- Integrate MultitouchSupport.framework via dlopen/dlsym (private framework —
  cite the community header source you use in a code comment).
- Detect a two-finger vertical slide that STARTS at the trackpad's physical
  left edge, system-wide (not scoped to any window).
- Translate vertical delta into system volume via Core Audio
  (AudioObjectSetPropertyData on the default output device).
- Dead-zone / deliberate-start detection so normal trackpad use doesn't
  false-trigger. Prompt for Input Monitoring (and Accessibility if needed)
  on first use with a clear explanation.
- Commit: "Phase 9: trackpad volume gesture"

Acceptance: sliding two fingers up/down from the left trackpad edge smoothly
changes system volume from anywhere; normal trackpad use doesn't trigger it.
```

---

## Creative polish (layer in once the core surfaces are solid — flag before starting)

- **Dynamic album-art accent color.** Extract the dominant/accent color from
  the current album art and tint the Liquid Glass edge glow and the
  current-lyric-line highlight on both surfaces. Fully client-side.
- **Native-feeling volume HUD.** While the left-edge volume gesture is active,
  show a small transient pill (speaker icon + level bars) near the gesture,
  mirroring macOS's own volume OSD.

- **Auto-trigger for the lock screen (follow-on).** Show Surface B
  automatically shortly before the Mac sleeps/locks, or after an idle interval,
  instead of only via hotkey/menu. Needs its own small design pass.
