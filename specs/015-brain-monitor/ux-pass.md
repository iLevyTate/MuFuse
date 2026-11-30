# 015 UI/UX pass, page by page (2026-11-30)

A review of every screen as rendered by `app/test/monitor_screens_test.dart`, element by element.
Each item says what is wrong and what to do. Items are numbered so commits and tests can name them.

## Everywhere

- [x] **G1 Top bar differs per tab.** Live shows "Forehead reading" and "Recording · private", Fit only
  "Headband connected", Look back replaces the pills with "‹ previous / next ›". Keep the same status
  pills (signal, recording, settings) on every tab; page-specific controls belong in the page header.
- [x] **G2 Mark and "Doesn't match how I feel" move around.** Overview has them at the header's right,
  Signals in the bottom session card. Put them in the header's right on both Live views (same place,
  same size) and keep the session card for the timeline only.
- [x] **G3 Tiny captions.** Axis labels, "2 min ago", "now", "nose at the top …", legends are 9.5 px.
  Raise every caption to at least 10.5 px (mono) / 11 px (sans).
- [x] **G4 Raw file names and series ids reach the person.** `Qwen3.5-4B-Q4_K_M.gguf`,
  `alpha_share · af7_alpha_share`. Show a friendly name ("Qwen3.5 4B", "both forehead sensors, left
  forehead, right forehead"); keep the file name small and secondary where it is useful.
- [x] **G5 Empty and waiting states.** Every card needs a designed state for no engine, waiting for
  signal and not enough data yet (one line, faint, never a blank card). Add widget tests for each.

## First run

- [x] **F1 Card far taller than its content.** Welcome, Privacy and Headband leave half the card empty.
  Size the card to its content (min 420 px), centre it, and give each page a small drawing: the head
  from above (Welcome), a lock (Privacy), the band on a head (Headband).
- [x] **F2 Welcome says nothing about what comes next.** Add one line: "Takes about three minutes: the
  chat model, the headband, then a good fit."
- [x] **F3 Privacy bullets are grey dots.** Use small line icons (box, key, trash, wifi-off) in ink-soft.
- [x] **F4 Model page.** Before a download: "Download (2.7 GB)" as the primary button and "Not now" as
  secondary; the friendly name first, the file name and licence on one faint line. During: the bar,
  "1.0 of 2.7 GB · keeps going while you continue", and Next enabled.
- [x] **F5 Headband page.** Show three states: looking (a slow pulse and "Looking for the headband…"),
  found ("Headband connected"), not found after 30 s (three tips: on and charged, Muse phone app
  closed, Bluetooth on). "Go to Fit" is primary only once connected; before that "Skip to Fit".

## Fit

- [x] **Fi1 "4 s ✓" is unclear.** Say "clean 4 s" (counting up to 10 s), then the tick at 10 s.
- [x] **Fi2 Blink twice has no feedback.** The engine sends the times of blinks it finds
  (`monitor_second.blinks`, the seconds' blink times from the quality engine); the card ticks one
  dot per blink seen on both forehead sensors in the last 10 s and says "2 of 2 seen" (drawn ticks).
- [x] **Fi3 "Start" looks disabled even when ready.** Primary (amber) once both forehead sensors are
  clean for 10 s, with "Ready" in the headline; before that a ghost "Start anyway" only after 2
  minutes, with "in 1:23" counting down beside it.
- [x] **Fi4 The sensor card ends in empty space.** Let the card hug its content; move "If it won't
  settle" under the list without the extra gap.
- [x] **Fi5 Usual-range progress.** The half-filled third segment is unexplained: add "This session
  counts once it has 10 clean minutes (6 so far)."

## Live › Overview

- [x] **O1 Usual-range box sits on top of the bar.** The outlined box hides where the fill ends. Draw the
  usual range as a soft shaded band behind the track and a thin bracket under it; the fill stays on
  top. Then "shaded = your usual range" is true (it is an outline today).
- [x] **O2 End labels collide.** "beta" and "theta" overlap at the chart's right edge when close. Nudge
  labels apart (min 12 px), keep the dots where they are.
- [x] **O3 The Light row.** It shows the pulse but says "4 detectors · Experimental". Make it "Light ·
  pulse" with the reading word ("reading" / "no pulse"); Experimental belongs to blood oxygen only.
- [x] **O4 Head caption.** "nose at the top · dashed circles: roughly what each sensor hears" at 9.5 px:
  raise (G3) and shorten to "Seen from above · dashed: roughly what each sensor hears".

## Live › Signals

- [x] **S1 "What you're seeing" is cut off mid-sentence.** Show the first two sentences, then
  "Read more in Learn ›" (opens that note). Never clip text.
- [x] **S2 Session line labels collide** ("writing, ab…" over "check-in"). Place labels in two lanes when
  closer than their width, else truncate with the full text on hover.
- [x] **S3 Heart card mixes terms.** "Beat-to-beat swing 41 ms · higher than usual": use the decision-17
  words ("above your usual range") only when the usual range exists, and tag beat-to-beat swing
  "Experimental" (its note's tier).
- [x] **S4 Header buttons** (G2).

## Strip

- [x] **St1 "tone" in mono next to the prompt.** Use a small speaker icon toggle with the tooltip "Sound
  with change prompts"; keep the setting the same.
- [x] **St2 No way to say "not now" from the prompt.** Add a quiet "Not now" text button that snoozes
  (the existing `snooze` command) and closes the panel.

## Try it

- [x] **T1 Result chart leaves the top half empty.** Scale bars to the chart's height (max share + 20%
  headroom) or shrink the card; values stay above the bars.
- [x] **T2 "Shown in step 4" while visible in step 3.** Hide the "What else could explain it" card until
  step 4, or drop that line.
- [x] **T3 List.** Give each experiment its duration and, when done today, a drawn tick with "done
  today", as the mockup had.

## Look back

- [x] **B1 Session navigation in the top bar** (G1). Move "‹ previous · next ›" into the header next to
  the date; disable "next" on the newest session; keep the status pills.
- [x] **B2 Heart and alpha rows have no scale.** Add the row's range at its right ("58–72 bpm",
  "15–31%") and the usual band label once ("shaded = your usual").
- [x] **B3 Time-compared bars need a legend.** One line: "below · within · above" with the three swatches.
- [x] **B4 "Hypothesis" twice in the Patterns card.** Keep the chip on each pattern, drop the footer chip
  (keep its sentence).

## Learn

- [x] **Le1 Series ids in the list and the note header** (G4). Use "Both forehead sensors · left
  forehead · right forehead", "Heart (from the light)", and so on; no ids.
- [x] **Le2 Long titles truncate** ("What the headband cannot …"). Allow two lines.
- [x] **Le3 Dead ends.** Add "See it live ›" (Live › Signals) for measures, and "Try it ›" for alpha
  (Eyes closed vs open), heartbeat counting and artefacts (Eyes, jaw and movement).

## Settings

- [x] **Se1 Friendly model names** (G4); "Open the models folder" button beside the list.
- [x] **Se2 After Export** show the folder and an "Open folder" button.
- [x] **Se3 The destructive button is the brand's primary amber.** In the confirm, make "Cancel" the
  default (focused) and "Delete everything" a plain ink-outline button; amber stays for the one
  primary action of a page (constitution I wants the action easy to find, not easy to hit by
  accident).

## Done (branch `015m-ux-pass`)

Every item above is done; `app/test/ux_pass_test.dart` names each by its id. How, where it was a
choice:

- **G1** Fit and Look back show the same signal / recording / quiet pills and the gear as Live.
- **G3** The floor is enforced: `chartMono` / `chartSans` assert 10.5 / 11 px, and a widget test
  walks every text on every tab. The head's FRONT / TOP / BACK went to 10.5 px with them.
- **G4** `modelName()` drops the quantisation tag, the extension and a repeated organisation
  prefix; file names stay as one small mono line under the name. `seriesName()` / `seriesLine()`
  (notes.dart) replace the series ids in Learn.
- **G5** One faint `WaitLine` per card: "Needs the engine running.", "Waiting for a reading from the
  headband.", "Lines appear after a few seconds of reading.", "Waiting for a pulse in the light on
  the forehead." Screenshots: `live-*-waiting`, `live-signals-no-engine`, `fit-waiting`.
- **F4** Next steps back to an outline while the model page offers Download, so the page has one
  amber button. **F5** "Not found" after 30 s on the page's own timer (the engine's clock may not
  run yet); "Starting the engine…" stays as a fourth state.
- **Fi2** The engine now sends `monitor_second.blinks` (start times, engine clock, last 10 s;
  `FeatureEngine.blinks()`); the app keeps only those inside the second's 10 s.
- **Fi3** Before 10 clean seconds: an outline "Start anyway", disabled with "in 1:23" for the first
  2 minutes on Fit (engine clock).
- **Fi5** Clean minutes come from this session's minutes (`Lookback.minutes`, `n_good`), so they
  move once a minute.
- **S1** The first two sentences of the note's first paragraph, measured against the room there is;
  one sentence when two would not fit. The tier moved next to the link so the caption is whole.
- **S2** `laneLabels()`: beside the dot, else under it, else cut with the whole answer in a
  tooltip; Look back's timeline uses the same.
- **S3** The swing's word sits on its own line ("above your usual range"), only with a usual range.
- **St2** "Not now" is on change prompts only (random check-ins keep the bar's snooze, so their
  answers stay comparable); it sends `snooze` and closes the panel; the engine lets the check-in
  run out as before.
- **T2** The side card is gone; its words are the step-4 card.
- **T3** "Done today" is kept by the window across tabs, on this machine's calendar, not on disk.
- **B2** Each row's scale is what its band spans: the usual range when known, else the session's
  own range. The legend says "shaded = your usual" once.
- **Se1** The `model` reply gains `folder` (the models folder), which "Open the models folder" opens.

Added during the pass (coordinator, from 016's rhythm check on public Muse data: at AF7/AF8 closing
the eyes raises alpha share only about 1.1 times, rising in 18 of 63 sessions): "Eyes closed vs
open" is "the best-known rhythm"; before the guess it says "At the forehead this change is often
small, or none; both are common answers."; when closed was not higher in most rounds the result
adds "At the forehead that is common: the rise is strongest at the back of the head."
(`eyesCommon()`). The "Why this one" card no longer calls it the clearest thing a forehead
headband shows.

Not done here: the alpha note in the knowledge base (`src/mufuse/learn/notes/alpha.md`) still says
alpha is "the one change it shows reliably" at the forehead; it should follow 016's numbers in its
own change, since notes are versioned text the window shows as written.
