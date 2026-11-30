# 017 Finish: one look of its own, nothing half-built on screen, one sitting for the owner — design note

**Goal.** The best version of what exists, made simpler, so the owner no longer has to go back and
forth. Nothing new is invented here. Changes:
- a colour scheme of MuFuse's own;
- no placeholders on screen;
- the crisis path's known gaps closed;
- the docs telling the truth;
- a real download;
- the owner's remaining headband work in one guided sitting.

**Purpose (one line).** At a desk, MuFuse says in plain words how your own headband signals change
against your own usual, and how far to trust that, privately, without ever labelling you. The same
repository is the rig others use to check fit, calibrate and develop.

**The loop it serves (all built).** Install → put on → Fit until "Ready" → work with the quiet strip
(a soft tone and one question when something shifts; random check-ins) → open the window when
curious (Live, Try it, Learn, chat) → Look back afterwards.

**Gate.**
- CI green on every PR.
- The screens render without overflow at 1280 x 830 and 1024 x 768.
- The installer passes the silent install, run and uninstall check.
- The owner opens the release on a clean account (their step).

## Decisions (made by the owner on 2026-11-30, in one round)

1. **Palette A: graphite and cobalt.** The warm canvas (#181613), cream ink and amber accent read
   as Claude's dark interface. The app returns to the brand's cool base:
   - canvas lab slate #111315, with cool neutral inks: ink #F1F3F6, body #C9CED6, soft #9AA3AE,
     captions #8E97A3 (4.5:1 or more on cards);
   - one accent, cobalt #5B8DEF, for the shift cue, a mark, "Experimental", the one filled button
     and the logo's impulse.

   Data colours (one per rhythm) and status colours (green, fair amber, red: signal quality only)
   do not change. Every colour lives in `app/lib/src/theme.dart`. Also updated: the logo and app
   icon, the README banners, the terminal banner (whose impulse was orange) and the Windows title
   bar.
2. **Crisis path.** "I want to end it", "I just want it to end" and "I want to disappear forever"
   reach the fixed crisis reply, with tests. The filter stops blocking the ordinary word "add" (it
   blocks the condition ADHD/ADD only when written as the acronym).
3. **Try it.** Slow breathing is wired in from 009: paced at 6 a minute, with the beat-to-beat swing
   per phase as its result. Blood-oxygen blocks and before/after are hidden until built: nothing on
   screen says "coming later".
4. **Release.** v0.1.0 is published as a public GitHub Release with the Windows installer. It is
   unsigned, so Windows shows "More info → Run anyway"; the release notes say so.
5. **One sitting for the owner.** `scripts/finish_sitting.py` (`mufuse/finish.py`) runs these back to back:
   - the ear-sensor retest (#12, P0 and H8);
   - the 10-minute labelled gate sitting (002);
   - the first fNIRS protocol sitting (004).

   The other four fNIRS sittings are one command each on later days (`mufuse fnirs protocol`).
6. **Docs tell the truth.**
   - README: two front doors, the app (download) and the rig (CLI).
   - Roadmap, 015 Done list, CLAUDE.md (the chat uses the local llama.cpp model through the
     engine, not Ollama), BRAND.md.

## Out of scope (decided)

016 stage e (UNIVERSE workload model) · Linux and macOS · the phone (Phases 1 and 2) · voice in the
app · code signing.

## Constitution Check

I: nothing leaves the machine; the release is the code, never data. II: no new words about the
person; the breathing result describes the pulse. III: the crisis path widens, tested; the filter
change narrows one false block and keeps the acronym blocked. VII: test-first for each change.
IX: blood oxygen stays Experimental.

## Done

- [x] a palette, logo, icon, banners, title bar, BRAND.md (every colour a token in `theme.dart`;
  UI highlights moved off alpha's cream so data colours only mark data)
- [x] b crisis phrases and the "add" filter fix (#55)
- [x] c Try it: slow breathing in, placeholders hidden (a minute as usual, three paced at six a
  minute with a growing and shrinking circle on the engine clock, a minute as usual; then
  `breathe_measure` and the swing per part as three bars with one sentence about the pulse,
  Experimental; blood-oxygen blocks and before/after no longer listed)
- [x] d one sitting for the owner (`scripts/finish_sitting.py`; rehearsed on the simulator)
- [x] e docs: README (two front doors), roadmap (Phase 2 renumbered 018-021), 015, CLAUDE.md
- [x] f v0.1.0 released (https://github.com/iLevyTate/MuFuse/releases/tag/v0.1.0); the published installer passed the silent install, run and uninstall check
- [ ] owner: install on a clean account, weeks of check-ins; optionally five fNIRS sittings
- 2026-11-30: the finish sitting was dropped. The owner pointed out that existing data answers it:
  the ear contact shows in every recording (and 018 counts the ears only in clean seconds), and the
  labelled sitting of 2026-11-27 scores rules v2 held out (`docs/KNOWN-ISSUES.md`).
  `scripts/finish_sitting.py` and `mufuse/finish.py` are removed.
