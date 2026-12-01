# 025 — Live motion

## Goal

The monitor window looked paused. Raw samples come in four batches a second and judged seconds
once a second; every chart was drawn as the data came, so it stood still and then jumped. The
small sensor traces on Live used a fixed 130 µV scale and showed a normal signal as a flat line,
and nothing on the head moved at all. The owner (2026-12-01): "it is quite dull and unlively,
looks like nothing is happening; focus on UI and intuitiveness."

## Gate

Measured on the demo film (`app/test/demo_film_test.dart`, a frame every 1/8 s): on Live and
Signals, every trace and line changes in every frame while data streams, and the window settles
(no frames scheduled) once the data stops.

## Decisions

1. **One clock, drawn a moment behind.** `live_clock.dart`: a `Glide` per stream (raw, period
   0.25 s; seconds, period 1 s) whose shown end moves at the speed of time and never passes the
   newest data; at most one period behind in steady use, a jump to one period behind after a
   stall. `LiveClockHost` (around every page of the window) runs a ticker only while it has data
   to catch up to, so a still window costs nothing and widget tests settle.
2. **Painters repaint from the clock**, not from rebuilds (`CustomPainter(repaint: clock)`): the
   forehead trace, the sensor traces, the pulse, the two minutes, the rhythm lines and blood
   oxygen. A second's line grows towards its new value (`upTo`) instead of appearing whole.
3. **Bars and their numbers move to each new value** over 0.7 s (`Glides`). They still show the
   last 10 s; that steadiness is kept on purpose.
4. **Each sensor's circle on the head glows with what it picks up right now** (`liveLevel`: the
   spread of its last 0.4 s against 20 µV; a blink fills it). Only sensors that count now glow,
   so a sensor that is not reading stays dark. The colour is the sensor's own status colour,
   which grades the signal, never the person.
5. **Traces scale to their own signal** within limits (sensor rows 12-65 µV at the edge; the
   forehead trace never larger than its old fixed scale), so a quiet, normal signal is visible.

## Done

- [x] `Glide`, `LiveClock`, `LiveClockHost`, `Glides`, `liveLevel`, `upTo` with tests
      (`test/live_clock_test.dart`)
- [x] painters on Live, Signals, Fit and Try it use the clock
- [x] the head's live glow; caption "each circle glows with what its sensor picks up"
- [x] demo film and video (`scripts/demo/make_video.py`); the test stream now has blinks past
      its first two minutes and alpha that comes and goes

## Constitution Check

Display only: no measure, threshold or word about the person changes. Gaps stay hatched and
nothing is drawn over a second without a reading (the clock moves the window, not the data).
Status colours still grade the signal only.
