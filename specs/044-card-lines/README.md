# 044 — The chat card draws lines, not slider bars

**Goal.** The owner, watching the 043 reel: the card under a chat answer showed each measure as a
track with a band and a dot, which reads as a slider to drag back and forth. It should look like
the line view: what each measure did, not a control.

**Gate.** No `UsualBar` on any card. Each measure on the card is a line of its last 5 minutes
ending on the value the answer was written from, over the usual range; the card's head says
"last 5 min".

## Decisions
1. MuFuse's catalog component `Trend` replaces `UsualBar` (034): `points` oldest first, one every
   10 s from serve's 038 trail, `null` for a gap, the last point the 10 s median the answer used
   (043); `low` and `high` only with a usual range; `tone` (alpha, theta, beta, heart) for Live's
   rhythm colours. A measure with neither minutes nor a usual range has no line.
2. Drawn like Live's charts: a smooth line with a soft glow, older faint and the newest bright, the
   usual range a faint lane between two hairlines, a dot on the end. No track, no handle.
3. Taken when asked, with the values (043): the card's line, numbers and words are all from the
   moment the question was asked.

## Done
- [x] `a2ui.reading_card(..., trails)` and `Trend` (tests), serve sends the trail (test)
- [x] Strip draws `Trend` (`TrendPainter`, test), example `a2ui.json` regenerated, screen checked

## Constitution Check
Only the signal is drawn, against the person's own range; colours are the rhythms', never a grade
of the person. Every fixed word on the card still passes the filter (tested).
