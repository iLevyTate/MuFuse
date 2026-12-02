# 043 — Highlights reel, and what recording it found

**Goal.** A one-minute highlights reel recorded live through the real app on the simulator, cut
and titled like the 032 trailer, showing what came since: the signal bars and the blue-white-orange
map, the chat answering from the session's numbers with its card, snooze, the pill.

**Gate.** `record_reel.ps1` (+ `record_pill.ps1`) records on the stage without touching real data;
`make_reel.py` cuts it from the logged scene times; no stretch is still for more than 1.2 s.

## Music
`make_music.py` scores the reel in code, so the music is original and carries no licence: a pad,
a plucked arpeggio, a lub-dub heartbeat pulse, bass and shaker at 75 beats a minute (a sixteenth is
0.2 s, the grid the edit is cut on). The chords change on the cuts, a bell lands on each title,
risers lead into the brain, the desk and the outro. The level follows the story: quiet intro
(about -25 LUFS), building through the brain (-20), full at the desk (-15), a breath for "Local.
Private. Yours." (-23), the outro on top (-13); -16 LUFS overall with one gain and a limiter
(loudnorm alone flattened the range to 2 LU). `make_reel.py` writes the cut times it scores to.

## Found while recording, fixed
- The pill's right-click menu (040) opened inside the pill's own small window and was clipped to a
  sliver: right-click now steps through the views (time, activity line, both), no menu.
- The demo stand-in model (032) read only the old one-line summary: it now answers from 038's
  measure lines ("Alpha … is 62% now, up from 49% in your first minutes, above your usual range").
- OCR on the stage read a locked, stale capture file: a new file per call, deleted after.
- The seeded usual sat far below the lively wearer, so the map was orange everywhere: `seed.py
  --lively` centres it on the lively wearer's swings.

## Open
- The pill's activity line is the horizon: events only (shifts, check-ins, marks), so it is flat
  in a quiet session. A live signal trace would be a separate decision.

## Constitution Check
Simulated data in a separate MUFUSE_HOME; only the stage and the app windows are recorded. The demo
model's words pass the filter.
