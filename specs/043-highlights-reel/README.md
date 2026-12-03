# 043 — Highlights reel, and what recording it found

**Goal.** A one-minute highlights reel recorded live through the real app on the simulator, cut
and titled like the 032 trailer, showing what came since: the signal bars and the blue-white-orange
map, the chat answering from the session's numbers with its card, snooze, the pill.

**Gate.** `record_reel.ps1` (+ `record_pill.ps1`) records on the stage without touching real data;
`make_reel.py` cuts it from the logged scene times; no stretch is still for more than 1.2 s.

**Shots (043b).** The brain part ends on the Signals card's brain blood oxygen (fNIRS, titled
"Experimental"); the desk part asks the real local model (llama.cpp, Qwen3.5-4B, no
`MUFUSE_DEMO_CHAT`) and ends on Fit turning the head through each view. The chat is its own take,
`record_chat.ps1`, so an answer that reads wrong is asked again without recording everything;
check every answer against its card before cutting it in.

## Music
`make_music.py` scores the reel in code, so the music is original and carries no licence. v2
(043b) fits the bars to the edit (about 82 beats a minute; `make_reel.py` labels each cut intro,
brain, desk, statement or outro in `OUT.cuts.txt`), so the brain, the desk and the statement each
start on a downbeat. Under the brain a pad opens slowly (a lowpass sweep) over plucked strings
(Karplus-Strong) and a heartbeat; at the desk a falling bass (D, C#, B, G), a clap and a short tune
on an FM electric piano; the statement is a breath; the outro plays the tune's first bar again. The
right reverb is the left one through four all-passes, so the sides stay level (two separate noise
tails left one side louder). -16 LUFS overall with one gain and a limiter.

v3 (043c), the owner: "more catchy, with a beat". A dance track at about 125 beats a minute, each
part a whole number of bars (the brain 11 at 125.5, the desk 16 at 128) so the drop lands on the
desk's cut. The brain builds: filtered pad and strings, the kick from its fourth bar, claps and an
offbeat bass from its eighth, the hook teased on the strings, a clap roll and a riser. The desk is
the drop: four on the floor pumping the pad, claps on two and four, open hats and a bass on the
offbeats, and the hook on a bright synth pluck, one rhythm in every bar over D A Bm G (doubled an
octave up the second time round, with the electric piano the third).

## Found while recording, fixed
- The pill's right-click menu (040) opened inside the pill's own small window and was clipped to a
  sliver: right-click now steps through the views (time, activity line, both), no menu.
- The demo stand-in model (032) read only the old one-line summary: it now answers from 038's
  measure lines ("Alpha … is 62% now, up from 49% in your first minutes, above your usual range").
- OCR on the stage read a locked, stale capture file: a new file per call, deleted after.
- The seeded usual sat far below the lively wearer, so the map was orange everywhere: `seed.py
  --lively` centres it on the lively wearer's swings.
- 043b, the real model's answer and its card disagreed. The system prompt told the model to say
  "there is no usual range yet" every time, so it did even while quoting the usual range: it now
  says so only for a measure the summary gives no range for. The card was read after the model
  finished, from that one second; the answer was written from the summary's "now", the median of
  the last 10 s when asked (038). The card now shows those medians, taken when asked.
- 043b, the answer ended "so these numbers are reliable": the filter now blocks numbers, readings
  or data called reliable, accurate or the like as an accuracy claim; a hedge ("less reliable")
  passes.

## Open
- The pill's activity line is the horizon: events only (shifts, check-ins, marks), so it is flat
  in a quiet session. A live signal trace would be a separate decision.
- The chat take in reel v4 was recorded before the filter change and ends on the sentence it now
  blocks: take it again before the reel is posted.
- The lively wearer never blinks, so the chat reads its blink rate as zero. `Wearer.blinks` only
  blinks once a second; a sparse, irregular blink would be its own small change to the simulator.

## Constitution Check
Simulated data in a separate MUFUSE_HOME; only the stage and the app windows are recorded. The demo
model's words pass the filter.
