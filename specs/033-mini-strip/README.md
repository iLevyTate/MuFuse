# 033 — The strip made small

## Goal

The owner (2026-12-01): the MuFuse line across the top should be able to shrink to a small
floating widget.

## Decisions

1. **"Make small"** (⤡, beside the moon) turns the strip into a pill: the mark, the signal dot
   (its colour grades the signal only) and the session clock. Making it small closes the chat and
   the note box.
2. **The pill is the handle**: dragged, it moves the window (the same `startDrag` as 029);
   clicked, it opens the full strip again at the width it had before.
3. **A new check-in opens the strip by itself**, so a question is never missed while it is small.
4. **The runner does the resizing**: `mini` (to the pill's width, remembering the full width) and
   `unmini` on `mufuse/window`; without a runner nothing changes.

## Done

- [x] `MiniStrip`, `StripController.mini` / `toggleMini`, the button, `WindowFit(mini:)`, the runner
- [x] tests: make small and open again, a check-in opens it, dragging moves the window
- [x] checked on screen: 1542 px wide → the pill (256 x 68 px) → back to 1542

## Constitution Check

Display only. The dot is the same quality colour as the full strip.
