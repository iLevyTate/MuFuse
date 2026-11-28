# 005d Quiet horizon: the desk strip redesigned — design note

**Goal.** The 005b strip works but reads as clinical: default system font, bare orange words for
buttons, and a fixed 840 x 290 window that is mostly empty space at rest. Redesign it so it is calm
and pleasant to keep on screen all day, and show what the engine already knows (the per-measure
picture against the baseline, the shape of the session) without grading the person.

**Gate.** The owner's look at the running app on the simulator (screenshots of the strip at rest,
a check-in, the chat with the now-card, poor signal, engine missing). CI: every widget test below,
no layout overflow at the strip's real sizes, the `words` field checked against `describe.word`.

Direction chosen from three mockups (refined instrument, lab notebook, quiet horizon): **C, quiet
horizon**, with a window that fits its content and a horizon line that is the session timeline.

## What it delivers

- `app/lib/src/theme.dart`: colour tokens and type (IBM Plex Sans and Mono, bundled).
- `app/lib/src/strip_bar.dart`: the 64 px bar (logo, signal pill, clock, now-line, pill buttons).
- `app/lib/src/horizon.dart`: the session timeline along the bar's bottom edge.
- `app/lib/src/now_card.dart`: "Now, against your baseline", one row per measure.
- `app/lib/src/checkin_panel.dart`, `app/lib/src/chat_sheet.dart`: the two panels, restyled.
- `app/lib/src/window_fit.dart` and a `mufuse/window` channel in each platform runner: the window
  takes the height of its content.
- Engine: the `features` message gains `words` (from `describe.word`); message version stays 1.

## Decisions (defaults taken; change them here first)

1. **Restyle in place, no UI kit.** Fluent, macos_ui and similar bring their own look and a
   dependency; the brand is small enough to build directly. `strip_view.dart` is split into the
   widgets above; `strip_state.dart` and `controller.dart` stay the plain-Dart core.
2. **Palette.** Warm dark canvas `#181613`; surfaces Bench Paper at 5% and 9%; text `#F6F2E9`,
   `#A39C90`, `#6E685E`. Phosphor Amber is the shift cue and the one filled button. Scope green,
   fair amber and clip red grade signal quality only (`docs/BRAND.md`). Solid fills, no gradients.
3. **Type.** IBM Plex Sans (400, 500, 600) for words, IBM Plex Mono (400, 500) for the clock, labels
   and numbers; bundled under `app/assets/fonts/` with the SIL OFL text, listed in `docs/NOTICES.md`.
4. **The bar** shows, by state: the now-line with its first change in bold; with poor signal the
   sensor to fix and no reading; when snoozed a filled moon and a "snoozed" chip; without an engine
   "Engine not running", the start command as a chip that copies it, and a slow "looking" pulse.
   Pressing mark turns the button into "marked ✓" for 1.5 s and puts a tick on the horizon.
5. **Horizon = session timeline.** Left edge is the session start, right edge is now. Flat by
   default; a soft amber rise spans each 006 observation (start to end); ticks for marks, dots for
   check-ins. It carries events only, never a score (constitution II: nothing to maximise).
6. **Window fits its content.** The app measures its content and asks the runner for that height
   (64 px at rest, 535 px with the chat) through a `mufuse/window` method channel with one call,
   `setHeight`. No plugin (005b found `window_manager` does not build here). Only the Windows runner
   has it for now (`SetWindowPos`): CI compiles no runner, and Linux and macOS cannot be built or
   run here, so they keep their opening size and the content fits inside it (as #34 did). The
   Windows title bar takes the strip's canvas colour (Windows 11) and the app icon is the MuFuse
   mark (`windows/runner/resources/app_icon.ico`, from `assets/mufuse-icon.svg`).
7. **Now-card rows:** blink rate, alpha, theta, heart rate, HRV (RMSSD), 1/f slope. A dot on a ±3
   scale around the baseline (a band marks ±1) and the engine's word. Only a row that is part of an
   open observation is amber. Before the baseline exists a row reads "learning" with no dot.
   Ear sensors play no part (issue #12).
8. **Words come from the engine.** `features` carries `words: {series: word | null}` made by
   `describe.word`, so the thresholds live in one place (Python stays the reference).
9. **Chat sheet.** Engine text exactly as sent; the wearer's lines as bubbles; insights carry
   "speculative · unproven for you" as a tag; cloud replies keep their "cloud" badge. The ask field
   carries a "local · this PC" tag that switches to the cloud model and is outlined amber while on.

Not in 005d: a light theme, sounds, a second window.

## Tests

- Widget tests per component; the strip at its three heights (bar only, check-in, chat) with no
  overflow; mark feedback; every bar state; the horizon's events placed by time.
- Reducer tests: `features` (z, words), `observation` start and end, local marks and check-ins on
  the timeline.
- Python: the `features` example and a test that `words` equals `describe.word` of each z.
- By hand: the run on the simulator with screenshots (gate).

## Constitution Check

I: nothing new leaves the machine; the cloud switch and badge behave as before. II: words describe
the signal against the wearer's own baseline; status colours grade signal only; the horizon shows
events, not a score. V: insights keep their "speculative · unproven for you" tag. VI: no model in
the strip. VIII: the message format stays version 1 with one added field.

## Open questions

- Linux and macOS runners: add `mufuse/window` (and the macOS app icon) once someone can build there.
- When the chat answers "heart rate steady" while the line has moved on to "a little lower", the
  answer was right when asked: should old answers fade, or carry their time?

## Done

- [x] design note (this file)
- [x] engine: `words` in `features` (`describe.said`, the same word the line uses)
- [x] theme, fonts, logo, app icon, title bar colours
- [x] bar (states, "marked ✓", copyable start command), horizon, now-card, check-in panel, chat
  sheet (insights tagged with title and tier)
- [x] window fits its content on Windows (checked by hand); elsewhere the content fits the window
- [x] screenshots from the simulator run: rest, check-in, chat with the now-card, marked, no engine
- [ ] the owner's look (gate)
