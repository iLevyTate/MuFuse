# 026 — No Try it tab

## Goal

The owner (2026-12-01) could not see what Try it was for and chose to remove it. Its three
checks that show the signal is real (eyes closed vs open, jaw and movement, counting heartbeats)
belong with getting a good reading, so they move into Fit; slow breathing leaves the window.

## Gate

The window has four tabs, Live, Fit, Look back and Learn. Fit opens on where the sensors sit and
has a second view, Check the signal, with the three checks working as before. Learn's notes that
had "Try it ›" open their check with "Check it ›". Nothing on screen says "Try it".

## Decisions

1. **Fit has two views**, switched like Live's: Fit | Check the signal (`FitView`). The checks are
   the old page (`ChecksPage` in `monitor_try.dart`) without breathing, set 30 px down under the
   switch.
2. **Slow breathing goes from the app**: its run, pacing guide, swing bars, the `breathe` action
   and its tests. The engine's `breathe_measure` command and `mufuse breathe` stay for other
   clients; nothing in the window asks for it now.
3. **No meditation feature in its place.** Live sound that follows the brain, scores of calm, and
   rewards for it are the core of Muse's own app; MuFuse does not build them.

## Open questions

- Remove `breathe_measure` from `serve` too, if no other client wants it.

## Done

- [x] tab removed; Fit | Check the signal; Learn's "Check it ›"
- [x] breathing removed from the app and its tests; tests moved to the new place
- [x] README, CLAUDE.md, the not-your-brain note

## Constitution Check

Removes a screen; no measure, threshold or wording about the person changes.
