# 030 — UX pass

## Goal

The owner (2026-12-01): find the remaining UI/UX issues. A review of every screen found 25; this
fixes those that change someone's experience and records the few left as they are.

## Fixed

- Fit before any reading says "touching – · reading –" (it said the forehead sensors touched).
- Fit's start: "Go to Live", "Go to Live anyway · available in 2:00"; the caption no longer
  claims blood oxygen is left off.
- One word per sensor state on every screen: reading, settling, noisy, not touching, waiting, and
  "not clean yet" for an ear touching but not counted; the dashed ring's legend says what it is.
- Learn: delta and gamma are "Mostly not brain" (were "Not shown", though they are shown); the
  ear and blood-oxygen notes name the right places; the beat-to-beat note no longer points at the
  removed breathing exercise; notes keep their paragraphs (the engine had run them together).
- All data: "vs last 30 min"; no heading over the column the per-sensor cards leave empty; blood
  oxygen says Experimental once, on its card, in relative units ("rel.", not µM), "deeper" and
  "scalp" for far and near everywhere.
- Waiting and no-engine states: the headline says what to do; cards say "Not connected."; blood
  oxygen waits like the rest before any reading; marking and "Doesn't match how I feel" are off
  until there is a reading.
- Disabled buttons are plainly dimmer; at under 1100 px the recording pill is its dot; the Day's
  answers use the room on the right; the map says "not clean"; no smudge mid-window.
- Signals: "What you're seeing" explains the ears while the ears are chosen; the ear caption no
  longer says both ears when one is out.
- Settings: "No chat model chosen yet" when models are there; "Recommended", licence in a tooltip;
  "Check-in prompts"; "Delete everything now".
- The crisis reply comes first, as a list, 988 and 911 in bold, its words unchanged; "Your note is
  saved" follows quietly. Ticks for marked, noted, done and installed are ink, not green.
- First run: "Setup · 1 of 4"; no "Not now" (Next goes on); no "Skip setup" on the last page; the
  welcome names the steps.
- The strip says "forehead reading", like the window.

## Kept as they are

- Evidence tiers on cards ("Well established", "Personal pattern"): how far to trust each part is
  part of the product (015); they stay.
- "your last half hour" in the strip and change prompts: it names its own baseline already.
- The strip's icons, "observation" in legends, and Learn's heartbeat title: small, left for now.

## Constitution Check

Wording and display only; status colours now grade the signal alone (the green ticks went). The
crisis path's words are unchanged; only how they are laid out.
