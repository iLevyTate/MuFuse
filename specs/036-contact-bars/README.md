# 036 — Contact as signal bars, a warmer map, one monitor window

**Goal.** Three changes the owner asked for after trying the monitor window on the real headband
(2026-12-02): sensor contact that reads at a glance, a brain map without pink, and one monitor
window however often the strip's "monitor" pill is clicked.

**Gate.** On Live (Contact) and Fit, each sensor is a small solid pad on the head with 0-4 signal
bars beside its name and its word under them; no glow, no dashed rings. The map runs cobalt →
near-white → orange, the same in its legend. A second click on "monitor" brings the open window
forward (restored if minimized) instead of opening another.

## Decisions
1. **Bars from the existing state, no new grade.** `signalBars(sensor, contact, counted)` in
   `monitor_head.dart`: 4 reading clean (a forehead sensor `good`, an ear while counted), 3 settling,
   2 touching but noisy (forehead) or not clean yet (an ear `good` but not counted), 1 an ear
   `noisy` (Fit already calls an ear that settles or is noisy "touching on and off"), 0 not touching
   or nothing yet (empty outlines; red when not touching, faint while waiting). Words (`sensorWord`,
   `fitWord`) and colours (`sensorColour`) are unchanged; the bars use the status colours, which
   grade the signal only.
2. **The same bars in the lists.** Live's and Fit's sensor rows show the bars in place of the dot
   with a dashed ring, so the head and the list agree. `GlyphMark.dashed` is gone.
3. **The glow and the "what each sensor hears" circles are dropped** (025's `liveLevel`, 020's
   `hearing`). The live traces in the rows still move.
4. **Not a horseshoe.** Four rising bars per sensor, beside its name, are a phone's signal icon, not
   Muse's signal-quality indicator (`docs/BRAND.md`, Contact view).
5. **Map colours.** `mapLower = signalCobalt` (#5B8DEF), `mapUsual` #EEF2F6 (the ink's near-white),
   `mapHigher` #FF8A3D. A sensor without a clean reading now pulls its area to a dim grey
   (`mapNoReading` #4A515B), since "your usual" is now near-white and grey no longer means it. The
   map's sensor points get a dark ring so they stay visible on the light middle.
6. **One monitor window, in the runner.** Started with `--monitor`, the runner takes the named mutex
   `Local\MuFuseMonitorWindow`; when it already exists it finds `MuFuse monitor`
   (`FindWindow`, up to 5 s while the first is still starting), restores it if minimized, brings it
   to the front and exits. The strip also ignores clicks for 3 s after a start (`MonitorOpener`), so
   fast double clicks do not even start a second process.

## Done
- [x] `contact_bars_test.dart`: bar count per state for forehead and ear, marks keep words and
      colours, Live and Fit head and rows agree, the widget paints at its size (failed first)
- [x] `ears_test`, `monitor_view_test`, `ux_pass_test` move from `dashed` to `bars`; the head notes
      describe bars
- [x] `brain_map_test`: cobalt low end, near-white middle, orange high end, no pink hue anywhere on
      the scale, no-reading grey ≠ usual, the legend uses the same three colours
- [x] `monitor_opener_test.dart`: clicks within 3 s start one window; a failed start does not hold
      the next click
- [x] Release build; on it, two quick starts and a later one leave one process, and a minimized
      monitor is restored by a second start
- [x] Screens looked at: `live-overview`, `live-overview-map`, `fit`, `fit-waiting`, `render-*`

## Constitution Check
Describes the signal only: bars and their colours grade contact, never the person; the map keeps
its own scale, never a status colour. No personal data. Ears stay their own measures; nothing about
P0/H8 or counting changes, only how the existing state is drawn.
