# 040 — Snooze that can be undone, and a pill that shows what you choose

**Goal.** The owner asked whether snooze works, and for the small pill (033) to show the activity
line, the time, or both.

**Gate.** Snooze quiets everything that interrupts (check-ins, change prompts, the "shifted" chat
line, insights) for an hour; the strip says until when; the moon button resumes at once. The
pill's view is chosen by right-click, kept for next time, and the window takes its width.

## What the check found
Snooze held random and change check-ins and the observation line, but an insight could still pop
up during a snooze (`_maybe_insight` never asked the scheduler); once snoozed the moon button was
disabled, so there was no way back for an hour; nothing said when it would end.

## Decisions
1. `Scheduler.unsnooze()` and `snoozed_until(t)`; the `unsnooze` command; `status.snoozed_until`
   (engine clock, or null); `_maybe_insight` returns while snoozed.
2. The moon toggles (`StripController.toggleSnooze`): "snoozed till 15:40" chip, tooltip "click to
   resume". "Not now" on a change prompt still only snoozes.
3. `MiniView {time, line, both}` (`mini_view.dart`): the line is the strip's horizon (events only,
   never a score), 110 px; widths 168 / 214 / 318. Right-click the pill for a checked menu. Kept in
   `mini_view` beside serve.json, like `first_run_done`. The runner keeps the full width from the
   first narrowing, so a new width while small is safe.

## Done
- [x] Engine: unsnooze, end time, no insight while snoozed (tests)
- [x] Strip: chip with the end time, moon resumes (tests)
- [x] Pill: three views, right-click menu, window width, kept choice (tests)

## Constitution Check
Snooze only ever makes the app quieter; nothing new is said about the person. The pill's line shows
events, never a score.
