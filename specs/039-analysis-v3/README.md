# 039 Analysis v3: muscle per sensor, no RMSSD in comparisons, a steadier slope, honest shares — design note

**Goal.** The owner asked that the readings use the most accurate current analysis, so that they
make sense. `docs/research/2026-12-02-analysis-audit.md` found four things to change (its sections
1-5): one-sided muscle passes the tension mark and bends every spectral number; RMSSD from the
forehead light reads more than twice the ECG value; the 1/f slope is fitted over a range that
holds muscle, from too little data; shares divide by a total that holds eye activity and muscle,
and the alpha peak can sit on the edge of its band. This feature makes those four changes, each
checked as the audit says, with the pass/fail rule written here **before** the comparison was run
(the rules below are as first written; what happened is under Results).

## Gate (decided before running)

### 1. Muscle per sensor and the shape test (quality rules v3)

- **Calibration of the shape test** on HEROIC sessions 21-65 only (never the first 20, which make
  the validation table, never the owner's recordings). A sensor-session (one forehead sensor in
  one session, ≥ 10 pairs of seconds clean by rules v2) is *healthy* when the 15-30 Hz local
  exponent of its mean clean-pair spectrum is ≥ 1.0, *flat* when it is ≤ 0. Candidates: limit
  0.3, history `shape_n` ∈ {8, 16, 30} stretches. *False marks*: the share of v2-clean seconds of
  healthy sensor-sessions that the shape test marks. *Catch*: the share of v2-clean seconds of
  flat sensor-sessions it marks. **Pass: false ≤ 5% and catch ≥ 90%; the smallest passing
  `shape_n` is taken.** If none passes at 0.3, the limit stays 0.3 and the `shape_n` with the
  highest catch among those with false ≤ 5% is taken, and this is reported as a miss.
- **Validation**, the audit's table: per sensor-session with ≥ 10 clean pairs, the 15-30 Hz local
  exponent of the mean clean-pair spectrum; "flat or rising" is ≤ 0 (this reproduces the audit's
  12 of HEROIC's first 20 sessions and 2 of 6 on Ravi). **Pass: flat or rising in ≤ 5% of the
  counted sensor-sessions of each set** (owner, Ravi, HEROIC sessions 1-20), with the number of
  sensor-sessions that keep fewer than 10 clean pairs reported beside it.
- `uv run python scripts/hw_acceptance.py --rehearse` passes, and `uv run mufuse quality label
  --source sim` passes every item it passed before.

### 2. RMSSD out of comparisons

- Removed from the z-score baseline, the usual range and observations whatever the check says (the
  audit's decision). `scripts/datasets/pulse_check.py` compares MuFuse's heart rate and RMSSD with
  the 9 ECG windows of Ravi's `optics_ecg_paired` / `optics_ecg_dense`.
- **Heart rate passes when every window is within ±3 bpm of the ECG.** **RMSSD may come back into
  comparisons only when its mean bias is within 5 ms and the MuFuse/ECG ratio within 1.25** on
  the windows whose ECG RMSSD is plausible (≤ 60 ms at rest; the audit left out one of 107 ms).

### 3. Aperiodic exponent

- Candidates: fit range 2-40, 3-30 and 2-33 Hz (7-14 Hz always left out) × 8, 30 and 60 s of clean
  data. Units: each forehead sensor of each session with ≥ 120 s of clean data (60 non-overlapping
  clean pairs), on HEROIC (all 65 sessions, rest) and on the owner's recordings, cleaned by rules
  v3. The clean pairs of a unit that do not overlap are split odd/even; a W-second estimate is the
  fit of the mean spectrum of the first W/2 pairs of a half. **Reliability: the Pearson r across
  units between the odd and even estimates** (an estimate the gate refuses counts as missing).
- **Rule: take the combination with the highest reliability on HEROIC; a combination within 0.02
  of the best counts as tied, and of tied ones the shorter window wins, then 3-30 Hz.** The owner's
  numbers are reported beside it but do not choose (one person, little spread between sessions).
  The share of estimates the gate refuses (r² < 0.8 or exponent ≤ 0.3) is reported as the
  regression number.

### 4. Band shares and the alpha peak

- The θ/α/β denominator becomes 4-30 Hz as the audit recommends. **Check: on HEROIC, alpha's
  eyes-closed over eyes-open effect size (d_z of the per-session log ratio, sessions as units,
  forehead pair as the engine makes it) and the odd/even reliability of the session alpha share;
  the 4-30 share passes when its d_z is at least that of the 2-40 share and its reliability no more
  than 0.05 below.** Alpha above the line (mean log10 residual over 8-13 Hz) is measured for the
  record; adopting it as the compared alpha measure is left for later whatever it shows.
- **Alpha peak: on HEROIC eyes-closed blocks the share of found peaks at an edge bin of 7-14 Hz
  must be 0** (it is 0 by construction under the new rule; the old rule's share is reported), and
  the within-person spread of the session peak (median over people of the SD across their
  sessions) is reported for both rules.

## Results

Scripts (aggregates only, nothing personal is printed or stored): `scripts/datasets/muscle_check.py`
(`calibrate`, `table`), `pulse_check.py`, `exponent_check.py`, `alpha_check.py`, sharing
`spectra_common.py`. Owner data: the 33 recordings of 2026-11-26/27 (`--owner <folder>`).
Items 1-3 and the alpha peak stand as first published in this note; item 4's share decision was
changed on the owner's review (features v7), and its section says so.

### 1. Muscle per sensor and the shape test: validation **pass**, calibration rule **missed**

Calibration, HEROIC sessions 21-65 (15 healthy, 20 flat, 55 in between):

| `shape_n` | false marks (healthy) | catch (flat) |
|---|---|---|
| 8 | 15.1% | 73.9% |
| 16 | 10.3% | 76.5% |
| 30 | 7.3% | 79.5% |
| 60 (added) | 5.2% | 80.2% |
| 120 (added) | 4.2% | 79.9% |

No candidate passed, and the fallback had nothing to pick (none had false ≤ 5%). The rule assumed
that a session whose mean spectrum is EEG-shaped is so in every second, and that a flat one is
flat in every second; neither holds (catch stops at about 80% however long the history, which is
the clean stretches of "flat" sessions). The estimator's own noise is known: on white noise the
median-of-N slope has an SD of 0.64, 0.36 and 0.26 for N = 10, 30 and 60. Decision, before any
owner data was read: **`shape_n` = 60** (one minute, the clench detector's own history; 120 halves
nothing and doubles the lag), limit 0.3, and **`shape_min` = 10** stretches before the shape is
judged (`unavailable` until then, so a sensor is not counted on a noisier estimate).

Validation, the audit's table (sensor-sessions with ≥ 10 clean pairs; flat or rising = 15-30 Hz
local exponent ≤ 0):

| Data | rules v2 | rules v3 | sensor-sessions with < 10 clean pairs (v2 → v3) |
|---|---|---|---|
| Owner, Athena | 17 of 44 (39%) | **0 of 26 (0%)** | 22 → 40 |
| Ravi, Athena | 2 of 6 (33%) | **0 of 6 (0%)** | 0 → 0 |
| HEROIC, Muse 2 (sessions 1-20) | 12 of 38 (32%) | **1 of 38 (3%)** | 2 → 2 |

Pass (≤ 5% in each set). The cost is plain in the last column: 18 of the owner's sensor-sessions
(mostly AF7, as the audit found) no longer have 10 clean pairs. The labelled session on the
simulator passes every item as before (blinks, clenches and turns 20 of 20, quiet, lifts 10 of 10,
0 false marks, replay identical); `hw_acceptance.py --rehearse`: see Done.

### 2. RMSSD: heart rate **pass**; RMSSD **stays out**

| | MuFuse | ECG |
|---|---|---|
| Heart rate, 9 windows of 30 s | error mean −0.2 bpm, worst 0.6 bpm (9 of 9 within ±3) | 69.5-75.2 bpm |
| RMSSD | 34-50 ms | 16-20 ms |

All 9 ECG RMSSDs were plausible with this R-peak detector (5-20 Hz band, raw peak within 25 ms;
the audit's 107 ms window was a detection fault). RMSSD bias +23.5 ms, ratio **2.27** (the audit
measured 2.4 on 8 windows): it stays out of every comparison. The notes say "about 2.3 to 2.4
times".

### 3. Aperiodic exponent: **2-33 Hz from 60 s**, after correcting the rule

HEROIC, 92 sensor-sessions with ≥ 120 s clean (rules v3). r is odd/even with refused estimates
missing; "ungated" counts every unit; "refused" is the gate's share:

| fit range | 8 s | 30 s | 60 s |
|---|---|---|---|
| 2-40 Hz | 0.79 (n 27; ungated 0.69; refused 58%) | 0.77 (n 85; 0.79; 6%) | **0.82** (n 89; 0.82; 2%) |
| 3-30 Hz | 0.57 (n 15; 0.60; 69%) | 0.71 (n 78; 0.75; 11%) | 0.78 (n 85; 0.80; 5%) |
| 2-33 Hz | 0.81 (n 29; 0.66; 53%) | 0.75 (n 85; 0.77; 7%) | **0.81** (n 89; 0.81; 2%) |

Owner: only 3 sensor-sessions have 120 s of clean data under rules v3, too few for an r.

Read literally, the rule picks 2-33 Hz at 8 s (0.81, tied with the best, shortest window). That r
comes from the 29 of 92 units where the gate let both halves through: counting refused estimates
as missing selects the easy units, a flaw in the rule as written. Corrected before choosing: a
combination is eligible only when the gate refuses ≤ 10% of its estimates; the ungated r ranks
the same way. Then 2-40 Hz / 60 s (0.82) is best and 2-33 Hz / 60 s (0.81) is tied; neither
tie-break applies, and **2-33 Hz / 60 s** is taken: it is Kałamała et al.'s range and leaves out
33-40 Hz, mostly muscle at the forehead. 3-30 Hz, the audit's suggestion, was less reliable at
every length (its fit holds fewer points over a shorter span). The regression number: the gate
refuses 2% of 60 s estimates on HEROIC.

### 4. Shares and the alpha peak: 4-30 share **failed, not adopted**; alpha above the line adopted; peak **pass**

HEROIC, 51 sessions with eyes-closed and eyes-open clean pairs:

| alpha measure | eyes closed vs open, d_z | reliability (closed, open, mean) |
|---|---|---|
| share of 2-40 Hz (before) | −0.05 | 0.61, 0.57, 0.59 |
| share of 4-30 Hz (039) | 0.22 | 0.40, 0.55, 0.48 |
| above the line | 0.37 | 0.50, 0.63, 0.56 |

The 4-30 share moves with the eyes where the 2-40 share does not, but it is 0.11 less reliable,
past the 0.05 allowed: **the check fails**. Features v6 first adopted it anyway; on review the
owner decided that a measure that failed its own pre-written rule is not adopted. **Features v7:
every share is again of 2-40 Hz** (all five add up to one denominator, as before 039), and
**alpha above the line is the compared alpha** (z-score, usual range, observations, the
interpreter): it won on effect (0.37 against −0.05) and is nearly as reliable as the share (0.56
against 0.59). This reverses the note's earlier "left for later", on the owner's decision.

The engine makes it from the same 8 s of clean pairs as the shares (so it follows the eyes): the
group spectrum's mean log10 power over 8-13 Hz above a line fitted to that same spectrum (2-33 Hz,
7-14 left out). It has no r² gate: at 10 Hz, near the middle of the fitted points, the residual
hardly moves with the line's slope, and the shape mark already leaves out sensors that are not
EEG-shaped. Checked on the engine's own seconds (`alpha_check.py --frames`, HEROIC, 53 sessions;
reliability here is odd/even 10 s chunks within a block, so higher than above):

| engine frame series | eyes closed vs open, d_z | reliability (closed, open, mean) |
|---|---|---|
| `alpha_share` (shown, not compared) | 0.15 | 0.83, 0.85, 0.84 |
| `alpha_above` (compared) | **0.48** | 0.71, 0.83, 0.77 |

It shows the eyes closing three times as clearly, at a slightly lower within-block reliability.

| alpha peak rule | eyes-closed frames with a peak | peaks on an edge bin | within-person SD |
|---|---|---|---|
| before: largest residual, 8 s, fit 2-40 | 1860 of 2413 (77%) | 252 (14%) | 1.41 Hz |
| 039: true maximum, parabola, 60 pairs | 8 of 12 (67%) | **0 (0%)** | 1.11 Hz |

Pass. HEROIC's eyes-closed blocks seldom hold 60 clean pairs, hence 12 frames; the within-person
SD is of the session peak (all eyes-closed pairs), median of 5 people with two sessions or more.

## Decisions

1. **Rules v3: each forehead sensor its own tension mark** (its own 30-98 Hz level > 10 µV, or the
   clench detector, which reads both sensors and marks both). The stretch's `tension`, which the
   strip, the spans, the labelled scorer and the ears read, is either sensor's; its `tension_uv`
   the louder sensor's level. v1 and v2 stay reachable (`RULES_V1`, `RULES_V2`) for comparison.
2. **The shape mark is per sensor and only per sensor.** It never marks the stretch's tension (a
   flat spectrum may be electrode noise, not muscle, and the strip says "muscle activity"), never
   touches the other sensor and never the ears. A forehead sensor is clean only when its own
   tension and shape marks are `no`; reasons gain `shape` and `shape_unavailable`.
3. **The relative muscle limit** the audit suggests as an option (a sensor's 20-45 Hz level
   against its own quiet minute) is **not added**: the learned clench detector already reads
   levels against the wearer's own minute, and a second relative limit would need its own
   labelled check.
4. **Ears: nothing loosened.** They read the stretch's tension, now either forehead sensor's (v2
   read the quieter one), so they are counted in fewer seconds, never more. Their slope gets the
   same gate as the forehead's.
5. **Features v6.** Shares from the pairs of the last 8 s, as before (the rhythms card and the
   two-minute lines must follow the eyes); the slope and the alpha peak from a sensor's newest 60
   clean pairs that ended in the last 5 minutes (`fit_pairs`, `fit_max_s`), fitted over 2-33 Hz;
   a sensor's slope counts only when its line fits (r² ≥ 0.8) and falls (> 0.3), and only those
   sensors make `exponent`, the alpha peak and `alpha_height`. `fit_r2` is the mean r² of the
   sensors fitted, also when the gate refused them. Shares no longer wait for a fit.
6. **Every share is of 2-40 Hz** (features v7; v6's 4-30 Hz for theta, alpha and beta failed its
   rule and was withdrawn). The rhythms card says "share of 2-40 Hz" in its head, the two-minute
   caption says "share of the 2-40 Hz forehead signal", All data notes "of the 2-40 Hz signal",
   and the chat summary names them "share of the 2-40 Hz forehead signal".
6a. **`alpha_above` is the compared alpha** (features v7): in `WITH_BASELINE`, `USUAL_SERIES`, the
   observation names ("alpha above the background slope"), the strip's line (`describe.py`), the
   A2UI card, Look back's "time compared with usual" and the `attention_drift` interpreter
   (manifest version 2: its input changed, so its ledger starts again). `alpha_share` is still a
   series, stored per minute and shown, but compared with nothing. In the app it is written as
   times the background's power (0.3 = "2.0×"): the strip's card ("Alpha"), All data ("Alpha above
   the slope"), Look back's alpha row and the timeline's ALPHA lane; the rhythms card's alpha bar
   is still the share, and its word ("over background: within usual") is alpha above the slope
   against its usual. The forehead's alpha on the brain map is a share and so has no usual word.
   The ears keep their shares and their usual ranges as before.
7. **RMSSD** is still computed, stored in minutes and shown on the Heart card as "reads high from
   the forehead light; not compared" with its Experimental tier; it left `WITH_BASELINE`,
   `USUAL_SERIES`, the observation names and the strip's "against the last half hour" card.
8. **The simulator's plain EEG has a 1/f background** (the resting background plus 2 µV of noise,
   instead of 8 µV of white noise): rules v3 rightly read white noise as not EEG-shaped, which
   would have left every plain simulated forehead uncounted. `Wearer.muscle` adds quiet muscle
   rising from 15 to 45 Hz under one sensor; the quality reference uses it on AF8.
9. **Wording** (audit section 12): alpha's tier is "Personal pattern" (well established at the
   back of the head), without "drowsiness"; the slope note says sleep steepens it and that it needs
   a minute of clean signal; the blink note says some blinks are missed and some sideways eye
   movements counted; the beat-to-beat note gives the measured ratio; Try it's "Feeling drowsy
   also raises alpha" became "Alpha can also rise when the eyes grow heavy; at the forehead the
   change is often small." All notes pass `chat/filter.py`.
10. **Versions.** `RULES_VERSION` 3 and `FEATURES_VERSION` 7 (6 was the 4-30 Hz shares). The quality reference changed
    everywhere (new simulator EEG, the AF8 muscle, and a `muscle` block per answer); the features
    reference is now 180 s (the slope first appears at 119 s, behind the blinks of its first 90 s;
    median 1.395 against the simulator's 1.4) and every forehead value changed.

## Open questions
- **Alpha above the line** has a usual range only from minutes made by features v7; until 7
  sessions qualify with it, the strip and Live say "learning" for alpha while theta and beta
  compare.
- **Alpha on the brain map** is the share at each sensor and so has no usual word; a per-sensor
  alpha above the line would give it one.
- **Alpha above the line from 8 s** includes 2-7 Hz in its line, so eye activity left in clean
  seconds can tilt it; a longer window would be steadier but slower to follow the eyes.
- **The owner's AF7.** Under rules v3 most of the owner's AF7 seconds are not EEG-shaped; the
  numbers rest on AF8 in those sessions. Whether the cause is the electrode, the fit or a muscle
  is for the owner's next sittings (Fit › Check the signal).
- **The slope needs a minute of clean pairs**: in short or blinky sittings it shows "no reading".
- The audit's other items (blink polarity, observation limits, alpha spending, fNIRS GLM) are not
  part of 039.

## Done
- [x] Design note with the gate written before any comparison
- [x] Tests first: `test_quality_muscle.py`, per-sensor tension tests, reasons with own marks,
  spectrum (2-40 shares, alpha above the line, 2-33 fit, gate, true-maximum peak), engine v7 (a
  minute of pairs, refused fit, one-sided muscle, RMSSD never compared, alpha above the line with
  the shares), usual range, observations, notes wording, app
- [x] Rules v3 (`tension.py`, `engine.py`, `answer.py`), contracts and data model; quality
  reference regenerated (`make_quality_reference.py` also checks slopes against the 0.3 limit)
- [x] Features v6 (`spectrum.py`, `engine.py`, `params.py`), features reference regenerated
- [x] Features v7 (the owner's decision): shares of 2-40 Hz again; `alpha_above` the compared alpha
  in every consumer (baseline, usual range, observations, `attention_drift` v2, strip line, A2UI,
  Look back, chat summary, the app's strip card, rhythms card word, All data, timeline, Learn)
- [x] RMSSD out of `WITH_BASELINE`, `USUAL_SERIES`, observations and the strip's card
- [x] Validation scripts under `scripts/datasets/`, results above
- [x] App: rhythms card and caption, Heart card, All data labels, Try it wording, strip card
- [x] Learn notes, chat summary names, serve message examples, CLAUDE.md, the audit's "Done in 039"
- [x] `uv run mufuse quality label --source sim`: pass, every item as before
- [x] `uv run python scripts/hw_acceptance.py --rehearse`
- [x] Python suite, ruff, pyright; `flutter analyze`, `flutter test`

## Constitution Check
I: nothing leaves the machine; the checks read the owner's recordings locally and print
aggregates only. II: every new word describes the signal (EEG-shaped or not, reads high, alpha
over the background), never the person; "drowsy" left the alpha note and Try it. III: no change to the
crisis path or the filter; every note still passes it. IV: rules v3 and features v7 with
regenerated references and every pass/fail rule written before its run, misses reported as
misses. VII: tests written first and seen failing. IX: AF7/AF8 still work alone (each now more
so), the ears are not loosened, and RMSSD is shown only as what it is.
