# 035 — Fixes from the owner's first real sitting

**Goal.** What the first sitting on the real headband (2026-12-02) showed, fixed.

**Gate.** Alpha, theta, beta and the 1/f slope are measured on a real headband's timing; the
forehead chart stops calling steady seconds "no reading"; Live can be opened from Fit at once; the
strip's "Now, against your baseline" panel reads at a glance.

## What the sitting showed
- The rhythms were never measured, and the strip and Live said "learning" or "no reading" while the
  signal was clean. A headband's samples come about every 3.9 ms with jitter (≈ 257 Hz here), not
  exactly 1/256 s, so one judged second's end (its start + 1 s) and the next one's start were a few
  ms apart; the engine required them to touch within half a sample, so no two seconds ever paired.
  The simulator's perfect timing hid it.
- Fit held "Go to Live anyway" back for 2 minutes. The owner wants to record whatever there is.
- The strip panel: a dot past +3 was cut in half at the scale's edge; the scale's ends were unnamed;
  a measure still learning showed neither value nor track; on a wide strip the value sat far from
  its name.

## Decisions
1. Two judged seconds follow each other when one ends within 50 ms of the next one's start
   (`TOUCH_S`); a pair takes the last 512 samples of the two (511-513 with jitter). A real gap is
   0.25 s or more and still arrives as no data. `FEATURES_VERSION` 4; the simulator's golden frames
   are unchanged.
2. "Go to Live anyway" works at any time. What is missing stays marked (status pill, hatched seconds).
3. The panel: name, value, a scale of at most 360 px named "below · usual · above", the word. The
   track is inset by half a dot. A learning measure shows its value and "learning baseline".

## Done
- [x] `test_a_headbands_uneven_sample_timing_still_gives_the_rhythms` (failed first)
- [x] Replay of the real sitting: shares in 50-60 of each 60 s once the band settled (none before)
- [x] Fit tests: "Go to Live anyway" enabled at once
- [x] Panel tests: a dot at the end drawn whole, ends named, value while learning, width capped

## Constitution Check
Describes the signal only; no claim about the person. No personal recording is committed (the
replay ran on the owner's machine). Ear sensors untouched.
