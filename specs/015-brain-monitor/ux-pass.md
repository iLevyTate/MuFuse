# 015 UI/UX pass, page by page (2026-11-30)

A review of every screen as rendered by `app/test/monitor_screens_test.dart`, element by element.
Each item says what is wrong and what to do. Items are numbered so commits and tests can name them.

## Everywhere

- **G1 Top bar differs per tab.** Live shows "Forehead reading" and "Recording · private", Fit only
  "Headband connected", Look back replaces the pills with "‹ previous / next ›". Keep the same status
  pills (signal, recording, settings) on every tab; page-specific controls belong in the page header.
- **G2 Mark and "Doesn't match how I feel" move around.** Overview has them at the header's right,
  Signals in the bottom session card. Put them in the header's right on both Live views (same place,
  same size) and keep the session card for the timeline only.
- **G3 Tiny captions.** Axis labels, "2 min ago", "now", "nose at the top …", legends are 9.5 px.
  Raise every caption to at least 10.5 px (mono) / 11 px (sans).
- **G4 Raw file names and series ids reach the person.** `Qwen3.5-4B-Q4_K_M.gguf`,
  `alpha_share · af7_alpha_share`. Show a friendly name ("Qwen3.5 4B", "both forehead sensors, left
  forehead, right forehead"); keep the file name small and secondary where it is useful.
- **G5 Empty and waiting states.** Every card needs a designed state for no engine, waiting for
  signal and not enough data yet (one line, faint, never a blank card). Add widget tests for each.

## First run

- **F1 Card far taller than its content.** Welcome, Privacy and Headband leave half the card empty.
  Size the card to its content (min 420 px), centre it, and give each page a small drawing: the head
  from above (Welcome), a lock (Privacy), the band on a head (Headband).
- **F2 Welcome says nothing about what comes next.** Add one line: "Takes about three minutes: the
  chat model, the headband, then a good fit."
- **F3 Privacy bullets are grey dots.** Use small line icons (box, key, trash, wifi-off) in ink-soft.
- **F4 Model page.** Before a download: "Download (2.7 GB)" as the primary button and "Not now" as
  secondary; the friendly name first, the file name and licence on one faint line. During: the bar,
  "1.0 of 2.7 GB · keeps going while you continue", and Next enabled.
- **F5 Headband page.** Show three states: looking (a slow pulse and "Looking for the headband…"),
  found ("Headband connected"), not found after 30 s (three tips: on and charged, Muse phone app
  closed, Bluetooth on). "Go to Fit" is primary only once connected; before that "Skip to Fit".

## Fit

- **Fi1 "4 s ✓" is unclear.** Say "clean 4 s" (counting up to 10 s), then the tick at 10 s.
- **Fi2 Blink twice has no feedback.** The engine sends the times of blinks it finds
  (`monitor_second.blinks`, the seconds' blink times from the quality engine); the card ticks one
  dot per blink seen on both forehead sensors in the last 10 s and says "2 of 2 seen" (drawn ticks).
- **Fi3 "Start" looks disabled even when ready.** Primary (amber) once both forehead sensors are
  clean for 10 s, with "Ready" in the headline; before that a ghost "Start anyway" only after 2
  minutes, with "in 1:23" counting down beside it.
- **Fi4 The sensor card ends in empty space.** Let the card hug its content; move "If it won't
  settle" under the list without the extra gap.
- **Fi5 Usual-range progress.** The half-filled third segment is unexplained: add "This session
  counts once it has 10 clean minutes (6 so far)."

## Live › Overview

- **O1 Usual-range box sits on top of the bar.** The outlined box hides where the fill ends. Draw the
  usual range as a soft shaded band behind the track and a thin bracket under it; the fill stays on
  top. Then "shaded = your usual range" is true (it is an outline today).
- **O2 End labels collide.** "beta" and "theta" overlap at the chart's right edge when close. Nudge
  labels apart (min 12 px), keep the dots where they are.
- **O3 The Light row.** It shows the pulse but says "4 detectors · Experimental". Make it "Light ·
  pulse" with the reading word ("reading" / "no pulse"); Experimental belongs to blood oxygen only.
- **O4 Head caption.** "nose at the top · dashed circles: roughly what each sensor hears" at 9.5 px:
  raise (G3) and shorten to "Seen from above · dashed: roughly what each sensor hears".

## Live › Signals

- **S1 "What you're seeing" is cut off mid-sentence.** Show the first two sentences, then
  "Read more in Learn ›" (opens that note). Never clip text.
- **S2 Session line labels collide** ("writing, ab…" over "check-in"). Place labels in two lanes when
  closer than their width, else truncate with the full text on hover.
- **S3 Heart card mixes terms.** "Beat-to-beat swing 41 ms · higher than usual": use the decision-17
  words ("above your usual range") only when the usual range exists, and tag beat-to-beat swing
  "Experimental" (its note's tier).
- **S4 Header buttons** (G2).

## Strip

- **St1 "tone" in mono next to the prompt.** Use a small speaker icon toggle with the tooltip "Sound
  with change prompts"; keep the setting the same.
- **St2 No way to say "not now" from the prompt.** Add a quiet "Not now" text button that snoozes
  (the existing `snooze` command) and closes the panel.

## Try it

- **T1 Result chart leaves the top half empty.** Scale bars to the chart's height (max share + 20%
  headroom) or shrink the card; values stay above the bars.
- **T2 "Shown in step 4" while visible in step 3.** Hide the "What else could explain it" card until
  step 4, or drop that line.
- **T3 List.** Give each experiment its duration and, when done today, a drawn tick with "done
  today", as the mockup had.

## Look back

- **B1 Session navigation in the top bar** (G1). Move "‹ previous · next ›" into the header next to
  the date; disable "next" on the newest session; keep the status pills.
- **B2 Heart and alpha rows have no scale.** Add the row's range at its right ("58–72 bpm",
  "15–31%") and the usual band label once ("shaded = your usual").
- **B3 Time-compared bars need a legend.** One line: "below · within · above" with the three swatches.
- **B4 "Hypothesis" twice in the Patterns card.** Keep the chip on each pattern, drop the footer chip
  (keep its sentence).

## Learn

- **Le1 Series ids in the list and the note header** (G4). Use "Both forehead sensors · left
  forehead · right forehead", "Heart (from the light)", and so on; no ids.
- **Le2 Long titles truncate** ("What the headband cannot …"). Allow two lines.
- **Le3 Dead ends.** Add "See it live ›" (Live › Signals) for measures, and "Try it ›" for alpha
  (Eyes closed vs open), heartbeat counting and artefacts (Eyes, jaw and movement).

## Settings

- **Se1 Friendly model names** (G4); "Open the models folder" button beside the list.
- **Se2 After Export** show the folder and an "Open folder" button.
- **Se3 The destructive button is the brand's primary amber.** In the confirm, make "Cancel" the
  default (focused) and "Delete everything" a plain ink-outline button; amber stays for the one
  primary action of a page (constitution I wants the action easy to find, not easy to hit by
  accident).
