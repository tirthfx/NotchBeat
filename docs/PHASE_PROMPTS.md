# NotchBeat — Phase Prompts for Claude Code

How to use: work through phases in order. Paste one phase's prompt into Claude Code, let it build + verify, review/commit, then move to the next. Don't paste multiple phases at once — each depends on the last actually working.

Reference `PRD.md` and `ARCHITECTURE.md` (in this same folder) — tell Claude Code to read both before starting Phase 0.

---

## Phase 0 — Project scaffolding
```
Read PRD.md and ARCHITECTURE.md in this folder before starting.

Set up a new macOS SwiftUI app project called NotchBeat targeting macOS 14+.
- App type: LSUIElement background agent (no Dock icon)
- Add a minimal menu-bar item (using MenuBarExtra or NSStatusItem) with just a
  "Quit NotchBeat" option for now
- Set up the folder structure to match the modules in ARCHITECTURE.md section 3:
  NotchWindowController, MediaMetadataService, LyricsService, GestureEngine,
  VolumeController, LiquidGlassUI (empty stub files/classes with TODO comments
  are fine for now — just get the skeleton in place)
- Initialize git, first commit: "Phase 0: project scaffolding"

Acceptance criteria: app builds and runs, shows only a menu-bar icon, no
Dock icon, Quit works.
```

---

## Phase 1 — Notch window shell
```
Implement NotchWindowController per ARCHITECTURE.md section 3.

- Create a borderless, transparent, always-on-top NSWindow positioned exactly
  over the physical notch cutout (use NSScreen safe area / auxiliary top
  area APIs — only target the built-in display, ignore external monitors)
- For now, hardcode placeholder content: a small rounded-rect shape matching
  the notch's compact size, with a static placeholder album art image and
  placeholder track title text
- No real media data yet — that's Phase 2
- Commit: "Phase 2: notch window shell"

Acceptance criteria: on a notched MacBook, a small pill/strip appears
attached to the notch showing placeholder content. Doesn't interfere with
normal notch behavior (menu bar items, etc. still work).
```

---

## Phase 2 — Spotify metadata integration
```
Implement MediaMetadataService per ARCHITECTURE.md section 3 (v1 = Spotify
Web API path, not MediaRemote).

- Implement Spotify OAuth via ASWebAuthenticationSession using PKCE
  (no client secret embedded in the app)
- Poll GET /me/player/currently-playing every ~2-3 seconds
- Wire real track name, artist, and album art into the Phase 1 notch shell,
  replacing placeholders
- Handle "nothing playing" state by hiding/collapsing the notch content
- Commit: "Phase 2: Spotify metadata integration"

Acceptance criteria: play a song in Spotify, notch reflects the real
track/artist/album art within ~3 seconds. Pausing hides the compact strip.
Changing tracks updates it without restarting the app.
```

---

## Phase 3 — Expand/collapse interaction
```
Implement the hover/click-to-expand behavior (PRD F2).

- Touching/clicking the compact notch strip smoothly animates it into an
  expanded player view: larger album art, track/artist name, scrubber,
  prev/pause-play/next controls wired to Spotify's playback control
  endpoints (PUT /me/player/pause, /play, /next, /previous)
- Collapses back on click-away or after a short idle timeout
- Use LiquidGlassUI wrapper (ARCHITECTURE.md section 3) for the expanded
  view's background material
- Commit: "Phase 3: expand/collapse interaction"

Acceptance criteria: clicking the notch opens a full player with working
transport controls; clicking elsewhere or waiting collapses it back to the
compact strip. Animation should feel smooth, not jarring.
```

---

## Phase 4 — Lyrics pipeline
```
Implement LyricsService and the two-finger swipe-to-reveal-lyrics
interaction (PRD F3).

- LyricsService fetches synced lyrics from LRCLIB (no auth required),
  matched by artist/title/duration, cached in memory per track
- Add an NSPanGestureRecognizer (or SwiftUI equivalent) on the notch
  window's view detecting a two-finger right-to-left swipe
- On swipe, reveal a lyrics panel (LiquidGlassUI styled) showing synced
  lyrics, current line highlighted, auto-scrolling with playback position
  from the polled Spotify state
- Handle "no lyrics found" gracefully — show a simple empty state, don't
  block the rest of the player
- Commit: "Phase 4: lyrics pipeline"

Acceptance criteria: swiping on the expanded (or compact) notch reveals
lyrics for tracks LRCLIB has coverage for, correctly synced to roughly the
right line as the song plays. Swiping back or clicking away returns to the
player view.
```

---

## Phase 5 — Trackpad volume gesture
```
Implement GestureEngine and VolumeController per ARCHITECTURE.md section 3
(PRD F4) — this is the hardest phase, budget real time for tuning.

- Integrate MultitouchSupport.framework via dlopen/dlsym (private framework
  — use community header reconstructions, cite the source you use in a
  code comment for future maintenance)
- Detect a two-finger vertical slide that STARTS at the trackpad's physical
  left edge — this must work system-wide, not scoped to the app's window
- Translate vertical delta into system volume changes via Core Audio
  (AudioObjectSetPropertyData on the default output device)
- Add a dead zone / deliberate-start detection so normal trackpad use
  (clicking, standard two-finger scroll, etc.) doesn't false-trigger
- Prompt for Input Monitoring (and Accessibility if needed empirically)
  permission on first launch with a clear explanation
- Commit: "Phase 5: trackpad volume gesture"

Acceptance criteria: sliding two fingers up/down starting from the left
trackpad edge smoothly changes system volume from anywhere (not just when
the notch UI is open). Normal trackpad use elsewhere doesn't trigger it.
```

---

## Phase 6 — Pseudo lock-screen experience (stretch, do last)
```
Read PRD.md section 3 (F5) and ARCHITECTURE.md section 3
(PseudoLockScreenController) before starting — this is explicitly NOT the
real macOS lock screen, it's a custom recreation.

- Build a fullscreen borderless NSWindow that visually mimics a lock
  screen (wallpaper background + clock), reusing the same compact →
  expand → lyrics interaction flow already built in Phases 1-4
- Decide and implement a trigger for when this appears (e.g., a hotkey, or
  shown automatically shortly before the Mac actually sleeps/locks) —
  propose an approach and confirm before building it out fully, since this
  wasn't pinned down in planning
- Commit: "Phase 6: pseudo lock-screen experience"

Acceptance criteria: triggering the pseudo lock-screen shows the compact
widget by default, expands on click, reveals lyrics on swipe — same feel
as the core notch experience, just fullscreen and lock-screen-styled.
```
