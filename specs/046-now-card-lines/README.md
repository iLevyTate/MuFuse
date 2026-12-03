# 046 — The Now card draws lines too

**Goal.** The owner's word on the chat (044): its bars with a dot read as sliders to drag. The Now
card at the top of the chat ("Now, against the last half hour") drew each measure the same way,
a dot on a ±3 track, so it goes to lines as well.

**Gate.** No dot on a track on the Now card: each measure is a line of its last two minutes on one
±3 scale around the half-hour baseline, the band |z| < 1, a dot at the end for now.

## Decisions
1. The strip keeps each z of the last 120 `features` frames (`StripState.zTrail`, two minutes).
2. `TrendPainter` (044) moves to `trend_line.dart`, shared by the A2UI card and the Now card, and
   takes a fixed scale (`floor`, `ceiling`) so every row of the Now card reads on the same ±3.
3. Alpha and theta in Live's colours, the rest plain ink; a measure in an open shift in the
   accent colour, as its word already is. A measure still learning draws nothing.
4. The "below / usual / above" axis goes: a line reads up and down, and the word says where.

## Done
- [x] `zTrail` (test), `TrendPainter` shared with a fixed scale, Now card lines (tests), screen checked

## Constitution Check
The same measures against the same baseline, drawn differently; colours are the rhythms' and the
accent, never a grade of the person.
