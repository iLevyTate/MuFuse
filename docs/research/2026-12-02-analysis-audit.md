# Audit of MuFuse's signal analysis against current practice (2026-12-02)

**Question (owner).** Are the readings computed with the most accurate methods and datasets
available, so that what the app shows is an accurate account of what is going on?

**How this was done.** Every method in `quality/`, `features/`, `fnirs/` and `observe/` was read
line by line and compared with published practice from 2020 to 2026. Where a claim could be checked
on data the repository already uses, it was: the owner's 33 recordings in `recordings/`, Ravi's
Athena files (Zenodo 23744414, including the 9 optics windows paired with ECG), and the first 20
HEROIC Muse 2 sessions. Those checks used throwaway scripts that call MuFuse's own functions
(`judge`, `pair_spectrum`, `extract`, `combined`, `heart`), plus fooof 1.1.1 as an outside
reference. No code in the repository was changed. Numbers below marked **measured** come from
those runs; the rest come from the cited sources.

## Summary

| Measure | Current | Verdict | Priority | Recommendation |
|---|---|---|---|---|
| Muscle (tension) mark | 30-98 Hz level of the *quieter* forehead sensor > 10 µV, plus the learned clench detector; one mark per second for both sensors | **wrong for one-sided muscle** | **P1** | Mark each sensor on its own. Add a spectral-shape test (power flat or rising across 15-30 Hz, Fitzgibbon 2016), so a sensor whose spectrum is not EEG-shaped is not counted as clean |
| RMSSD (pulse variability) | Peak times from forehead PPG at 64 Hz, with parabola refinement | **wrong as a number** | **P1** | Measured at about 2.4 times the ECG value. Take it out of z-scores, observations and the usual range. Show it only as a relative, Experimental trace until a fiducial is validated against ECG |
| Aperiodic exponent | Censored regression over 2-40 Hz without 7-14 Hz, refitted every second from 2-8 s of data | **update** | **P1** | Fit over 3-30 Hz (Kałamała 2025 used 2-33). Use 30-60 s of data per estimate. Treat a slope that is ≤ 0.3 or has a poor fit as "not available". The estimator itself is sound: it agrees with fooof (r = 0.96) |
| Band shares (θ, α, β) | Band power ÷ 2-40 Hz power | **update** | P2 | The denominator includes eye activity (2-4 Hz) and muscle (30-40 Hz), and a share mixes periodic with aperiodic power (Donoghue 2020). Use 4-30 Hz as the denominator, and prefer alpha *above the aperiodic line* (`alpha_height`) as the alpha measure |
| Delta and gamma shares | Shown faded, never compared | sound | n/a | Keep as they are |
| Alpha peak frequency | Largest residual in 7-14 Hz at 0.5 Hz bins, ≥ 0.1 log10 above the line | **update** | P2 | Require a true local maximum that is not at the band edge. Refine by parabola or centre of gravity (Corcoran 2018). Only report a peak from ≥ 30 s of data |
| Blinks and blink rate | 1-10 Hz rectified envelope above median + 4 MAD on both forehead sensors, 16-307 samples long | sound, with one gap | P2 | Rectifying throws away polarity, so a sideways eye movement (opposite sign at AF7 and AF8) counts as a blink. Require the same sign on both sensors |
| Movement | Gyro RMS > 20 °/s or acc SD > 0.05 g per second | sound | n/a | Keep as it is |
| Contact grading | Robust spread ≤ 75 µV, rail, flat and hum rules | sound | n/a | Keep. It is stricter than muse.js and Grosselin 2019 |
| Device lines (21.3, 42.7, 64 Hz) | Left out of hum and tension | sound | n/a | **Measured:** no line rises above the background in clean worn data (peak 0.6-2.1 times the floor). No change needed |
| Heart rate | Rows with a pulse, combined, peaks, median interval over 10 s | **sound (verified)** | n/a | **Measured:** within ±1.4 bpm of ECG in 9 of 9 windows (one person, seated). This passes the 003 gate on public data; H-003 is still worth doing |
| ASR / ICA cleaning | Not used; marked seconds are left out | sound | n/a | Leaving seconds out is the right choice with 2 forehead channels. ASR and ICA need many channels |
| fNIRS MBLL | Base-10 OD, Prahl ε, Scholkmann-Wolf DPF, 2×2 solve, 0.01-0.2 Hz | sound arithmetic, weak inference | P3 | The scorer fails on research-grade data. Move to a GLM with nuisance regressors (inner detectors, heart rate) and TDDR motion correction. Validate on a held-out split of ds007554 |
| fNIRS short-channel regression | One least-squares β over the session, off by default | outdated | P3 | Use the inner detectors as GLM regressors instead (Santosa 2020; Neurophotonics 2026) |
| Rolling z-score | Median and 1.4826·MAD of the last 30 min of per-second values | sound | P2 | The robust method is fine. Each series' false-observation rate is unknown, because the values are smoothed over 8-60 s and so correlated; measure it on rest data |
| Observations | 15 s median z ≥ 2 starts, < 1 ends, 10 series | **update** | P2 | Calibrate the limits per series to a target false rate (for example ≤ 1 per hour per series on null data). Leave out RMSSD and any series whose fit gate fails |
| Interpreter evaluation | AUC with permutation within days; looks at 50/100/150, each at α = 0.05 | **wrong (statistics)** | P2 | Three uncorrected looks raise the real false-promotion rate to about 0.11. Use an alpha-spending rule (O'Brien-Fleming or Pocock) |
| Usual range | 10th-90th percentile of minute medians over the last 14 sessions | sound, wording | P3 | By construction about 20% of minutes fall outside the range. Say so, and only fold in minutes that pass the spectral gate |

**Wording to fix** (details in section 12): the app's "Feeling drowsy also raises alpha"
(`app/lib/src/monitor_try.dart:583`); alpha's "Well established" tier for a forehead measure; the
blink note's "one of the plainest signals"; and the RMSSD note's "reads high", which needs a
measured figure.

## 1. Muscle and spectral plausibility (P1)

**What the code does.** `quality/tension.py:252-272` computes the 30-48 Hz and 66-98 Hz rms of
each forehead sensor and takes the **minimum** of AF7 and AF8. It marks the second when that
minimum is above 10 µV (`rules.py:51-53`). The clench detector (`clench.py`) adds a mark only when
both sensors are in use. There is one mark per second, and `features/engine.py:321` treats a
sensor as clean when that stretch-level mark is "no".

**What is wrong.** Muscle on one side of the head (temporalis or brow on one side, which is common
near AF7 and AF8) never lifts the minimum, so it is never marked. The 10 µV absolute limit is also
far above where muscle starts to dominate a dry forehead spectrum. And much of the muscle power at
the forehead lies in 15-30 Hz, below the tension band.

**Measured.** Clean seconds were collected per sensor exactly as the engine does. A healthy EEG
spectrum falls between 15 and 30 Hz (a local exponent of about 1 to 2.5). Spectra that are flat or
rising there are muscle or electrode noise, not brain activity:

| Data | Sensor-sessions | Flat or rising 15-30 Hz |
|---|---|---|
| Owner, Athena | 40 | 15 (13 of 21 AF7, 2 of 19 AF8) |
| Ravi, Athena | 6 | 2 |
| HEROIC, Muse 2 (first 20 sessions) | 40 | 12 |

Example: owner session `20261126T204611Z-f688` has 548 clean AF7 seconds with a tension level
median of 2.0 µV, far under the 10 µV limit. Yet AF7 shows a broad 15-45 Hz hump, 6.5 times AF8's
power at 25 Hz. The results:

- the AF7 exponent has a median of −0.04;
- the engine's `exponent` (the mean of AF7 and AF8) reads 0.52 instead of AF8's 1.08;
- `fit_r2` has a median of 0.25;
- the AF7 beta share is 0.46 against 0.22 on AF8.

Session `20261127T232316Z-3477` shows the same pattern.

**Literature.** EMG flattens the log-log spectrum from about 7 Hz up to 75 Hz. Its slope is a
validated detector, calibrated on EEG recorded during neuromuscular paralysis (Fitzgibbon et al.
2016; Janani et al. 2018; Muthukumaraswamy 2013). Kałamała et al. (2025) recommend screening out
positive slopes before any statistics, because they are physiologically implausible.

**Recommendation.**

1. Give each sensor its own tension level and mark (rules v3). Then AF8 can still count when only
   AF7 is loud.
2. Add a per-sensor shape test for each second-pair: the local exponent over 15-30 Hz (0.5 Hz
   bins, or the pooled 8 s) must be above a limit, with 0.3 as a starting point. Fix the value on
   HEROIC rest before looking at the owner's data.
3. Use a relative muscle limit beside the absolute one: the sensor's 20-45 Hz level against its
   own quiet median over the last minute. This is how `clench.py` already normalizes.

**Expected effect.** Beta share, the exponent, and every z-score built on them stop reporting
muscle as brain activity. On this unit, AF7 is affected in most sessions.

**Validation.** Rerun the table above: the share of flat sensor-sessions should drop to near zero.
The owner's labelled sittings must keep their passes (`scripts/hw_acceptance.py --rehearse`, plus
the 2026-11-27 sittings). On HEROIC, check that fewer eyes-closed seconds are lost than are gained
in exponent reliability (section 3).

**Done in 039** (quality rules v3, `specs/039-analysis-v3/README.md`). Each forehead sensor has its
own tension mark, and a shape mark: the 15-30 Hz local exponent of the median spectrum of its last
60 stretches must be above 0.3. The history was fixed on HEROIC sessions 21-65 (the pre-written
rule missed; 60 was taken, false marks 5.2%, catch 80%). The table above under v2 → v3, sensor-
sessions with ≥ 10 clean pairs: owner 17 of 44 → **0 of 26**; Ravi 2 of 6 → **0 of 6**; HEROIC
1-20 12 of 38 → **1 of 38**. The relative muscle limit was not added (the clench detector already
reads the wearer's own minute).

## 2. Heart rate and RMSSD from forehead PPG (RMSSD P1)

**What the code does.** `features/pulse.py`:

- band-pass 0.6-3.5 Hz;
- combine every row that shows a pulse (`combined`, lines 210-226);
- find peaks ≥ 0.33 s apart, refined by a parabola (193-207);
- drop intervals outside 0.33-1.5 s or more than 30% from the median;
- heart rate = 60 / median interval over 10 s; RMSSD over the same 10 s (`engine.py:335-349`).

**Measured against ECG.** Ravi's `optics_ecg_paired` and `optics_ecg_dense` files have 9 windows of
30 s with a Galaxy Watch lead-I ECG. Times came from the sample counter divided by 64.

| | MuFuse | ECG |
|---|---|---|
| Heart rate | error mean −0.4 bpm, worst 1.4 bpm (9 of 9 within ±3) | 69-75 bpm |
| RMSSD, 30 s | 34-50 ms | 15-20 ms (8 windows) |

The ninth ECG window read 107 ms. That is most likely a mis-detected R peak; it was left out. On
the other 8, MuFuse's RMSSD reads 16-32 ms high, a mean ratio of **2.4 times**. A quick test of
other fiducials (largest slope or foot, on a 1 kHz spline) was worse, at 51-248 ms. There is no
quick fix.

**Literature.** Pulse-rate variability is not HRV. Its bias depends on the fiducial point, the
sampling rate and the site. About 40-50 Hz gives up to about 20% bias in good conditions (Burma et
al. 2024). On forehead and finger PPG, a middle-amplitude fiducial with interpolation keeps
indices stable down to 100 Hz (Peláez-Coca et al.). On a Muse 2 forehead against a Polar H10,
heart rate agreed but ultra-short RMSSD was overestimated (Griadhi 2026). The direction of bias
differs between populations (2025 systematic review).

**Verdict.** Heart rate is sound. RMSSD at this noise level mostly measures beat-timing jitter of
about 25 ms per beat, not the heart.

**Recommendation.**

1. Remove `rmssd_ms` from `WITH_BASELINE`, `USUAL_SERIES` and the observation series now.
2. Keep the 009 breathing measure, the peak-to-trough swing. The swing at 6 breaths a minute is
   about 100 ms, so it is robust to this jitter.
3. Before RMSSD comes back, test a middle-amplitude fiducial on the 9 Ravi windows. Pass when the
   bias is within 5 ms and the ratio within 1.25.

**Validation.** Turn the scratch comparison into `scripts/datasets/pulse_check.py` (Ravi ECG
pairs). WildPPG (forehead PPG and ECG, non-commercial, local only) adds people. Do H-003 with a
chest strap.

**Done in 039.** RMSSD left the z-scores, the usual range, observations and the strip's card; it
stays a number on the Heart card saying it reads high. `scripts/datasets/pulse_check.py` (a
5-20 Hz R-peak detector on the ECG): heart rate 9 of 9 within ±3 bpm (mean −0.2, worst 0.6);
RMSSD 34-50 ms against 16-20 ms on all 9 windows (the 107 ms window was a detection fault), bias
+23.5 ms, ratio **2.27**. The middle-amplitude fiducial was not tried.

## 3. Aperiodic exponent (P1)

**What the code does.** `features/spectrum.py:107-117` fits a straight line to log10 power against
log10 frequency over 2-40 Hz, leaving out 7-14 Hz. The engine runs it on the mean of the 2 s
pair spectra from the last 8 s (2-8 pairs), every second (`engine.py:255-268`). `exponent` is the
mean of the per-sensor exponents.

**Literature.**

- **Kałamała et al. 2025** (bioRxiv 10.1101/2025.11.10.687541; PMC12642415) compared FFT and Welch,
  fooof with 0, 1 or 3 peaks, full regression, and censored regression. Their findings:
  - censored and full regression are the most reliable;
  - adding peaks lowers reliability;
  - an odd-even reliability above 0.9 needs about 30-40 one-second epochs;
  - they fit 2-33 Hz, because above about 30 Hz scalp EEG is mostly muscle and amplifier noise;
  - positive slopes should be screened out.
- **Gerster et al. 2022** (Neuroinformatics): choose the fit range to avoid noise floors, line
  noise and filter edges, and to avoid any knee.
- **specparam 2.0** is still a release candidate; its defaults match fooof 1.x.

**Measured.**

- MuFuse's estimator matches fooof (fixed mode, 2-40 Hz) on 55 session-mean spectra:
  r = 0.96, mean difference 0.006. Against fooof over 3-30 Hz: r = 0.95, MuFuse 0.07 lower.
  **The estimator is not the problem.**
- In the owner's good session `20261127T022935Z-af5d`, the per-second `exponent` spans 0.39-1.83
  (10th-90th percentile).
- In two sessions affected by muscle, the median per-second `fit_r2` is 0.25.

**Verdict.** The method is current. The range (up to 40 Hz) and the window (≤ 8 s) are not.

**Recommendation.**

1. Use 3-30 Hz with 7-14 Hz left out. The 3 Hz lower bound keeps out eye residue, which the 015
   delta note already calls mostly eyes.
2. Use a 30-60 s window of clean pairs per estimate. Update every second if wanted, but the
   number moves slowly.
3. Report "not available" when the fit's r² < 0.8 or the exponent is ≤ 0.3. Gate each sensor
   before averaging.
4. Keep censored regression; do not adopt specparam peaks.

**Expected effect.** The per-second spread of the exponent is several times smaller, and there
are no impossible values.

**Validation.** On HEROIC rest and the owner's data, compute odd-even split-half reliability of
the exponent for 2-40 vs 3-30 vs 2-33 Hz and for 8 / 30 / 60 s windows. Pick the most reliable
combination. Add the share of exponents ≤ 0.3 as a regression check.

**Done in 039.** Odd/even reliability on HEROIC (92 sensor-sessions, ≥ 120 s clean): 60 s beat
30 and 8 s for every range; 2-40 Hz 0.82, 2-33 Hz 0.81, 3-30 Hz 0.78 at 60 s. 3-30 Hz was the
least reliable at every length, so features v6 fit **2-33 Hz** (Kałamała's range) over a sensor's
newest **60 clean pairs**, and a slope counts only with r² ≥ 0.8 and > 0.3, per sensor before
averaging. The gate refuses 2% of 60 s estimates on HEROIC. The owner's recordings gave only 3
units with 120 s of clean data under rules v3.

## 4. Band shares (P2)

**What the code does.** `spectrum.py:134-151`: δ 2-4, θ 4-8, α 8-13, β 13-30, γ 30-40 Hz, each
divided by 2-40 Hz power. The θ, α and β shares are z-scored and enter the usual range.

**Literature.** Shares and ratios of raw band power mix the oscillation with the aperiodic
background. A steeper background alone raises θ and α shares and lowers β, with no change in
rhythm (Donoghue et al. 2020 Nat Neurosci; Donoghue, Dominguez and Voytek 2020 eNeuro). Their
advice is to measure periodic power as the height above the aperiodic fit. Validation work on the
Muse found weaker signal quality than gel and some dry systems, with excess low-frequency power
(Kleeva et al. 2024; Mikhaylov et al. 2024). That excess enters the 2-40 Hz denominator. The
repository's own rhythm check found forehead alpha barely moves when the eyes close (median ×1.1).

**Recommendation.**

1. Use 4-30 Hz (or 3-30) as the denominator, so eye activity and muscle stop moving every share.
2. For alpha, make the compared measure the mean log10 residual over 8-13 Hz above the section 3
   fit. This generalizes `alpha_height` to "no peak" seconds. Keep the share as a secondary,
   plainly labelled number.
3. The same could be done for theta and beta, but at the forehead the evidence that either is
   brain activity is weak. Keep them as "Personal pattern".

**Validation.** On HEROIC, compare the within-person eyes-closed over eyes-open effect size and the
split-half reliability for three alpha measures: share of 2-40, share of 4-30, and alpha above the
line. Adopt the measure that wins on both. Decide the rule before running.

**Done in 039.** On 51 HEROIC sessions: eyes-closed effect d_z −0.05 (share of 2-40), 0.22
(share of 4-30), 0.37 (above the line); reliability 0.59, 0.48, 0.56. The 4-30 share failed the
pre-written reliability rule (0.11 below, 0.05 allowed) and is **not adopted**: every share stays
of 2-40 Hz. **Alpha above the line (`alpha_above`) is the compared alpha** (features v7: z-score,
usual range, observations, `attention_drift`); the share is shown beside it. On the engine's own
seconds its eyes-closed d_z is 0.48 against the share's 0.15.

## 5. Alpha peak frequency (P2)

**What the code does.** `spectrum.py:120-131` takes the argmax of the residual in 7-14 Hz at
0.5 Hz bins, and needs it ≥ 0.1 log10 above the line, from an 8 s window.

**Measured.** In the session affected by muscle, `alpha_hz` had a median of **13.25 Hz** (18
frames): the argmax sat on the band edge, where the misfitting line leaves its largest residual.
fooof (3-30 Hz) found an alpha peak in only 13 of 55 session-mean forehead spectra. "No peak" is the common
answer, as 003 expected.

**Literature.** Corcoran et al. 2018 (Psychophysiology 55:e13064): smoothing by Savitzky-Golay,
then the peak alpha frequency and the centre of gravity, beat simple argmax detection on noisy
spectra.

**Recommendation.**

1. Accept only a local maximum whose two neighbours are lower and which is not one of the edge
   bins.
2. Refine it by parabola, or report the centre of gravity over 7-14 Hz.
3. Estimate from ≥ 30 s of clean pairs. With 2 s windows the resolution is 0.5 Hz, which is about
   the size of real within-person changes, so a per-second alpha_hz is mostly quantization.

**Validation.** On HEROIC eyes-closed blocks, compare the share of peaks found at the edge (should
be about 0) and the session-to-session stability within each person.

**Done in 039.** The peak must be a local maximum off the edge bins, refined by a parabola, from
the same 60 clean pairs as the slope. Peaks on an edge bin in HEROIC eyes-closed frames: 252 of
1860 (14%) before, 0 after; within-person SD of the session peak 1.41 → 1.11 Hz.

## 6. Blinks and blink rate (P2)

**What the code does.** `quality/blink.py`:

- 1-10 Hz Butterworth, forward only;
- rectify, then a 32-sample mean;
- the limit is median + 4·1.4826·MAD of the last 30 s, at least 15 µV;
- "above" needs both sensors in use;
- a blink is a run of 16-307 samples, ≥ 0.8 s after the last one.

**Literature and measured.** The approach is close to published single-channel recipes (Agarwal
and Sivakumar 2019; the eeg-artifact-scope recipe in the 2026-11-26 survey). The 016 study found
70.6% of cued blinks on the public Muse 2 set and 19 of 20 on the owner's sitting. A blink is a
vertical eye signal: it has the **same sign** at AF7 and AF8. A sideways eye movement has
**opposite** signs at the two sensors (Croft and Barry 2000; Plöchl et al. 2012). Rectifying
throws that difference away, so saccades can be counted as blinks. This is the open question in
the 016 note.

**Recommendation.** Keep the envelope detector. Add a check: the band-passed signals of AF7 and
AF8 over the event must correlate positively (or have the same sign at their extremes). Leave
events with opposite signs out of the blink count; they still count for the eye mark.

**Validation.**

- Lee and Ahn's blink task: recall must not fall.
- HEROIC eyes-closed rest: false blinks per minute should fall.
- A one-minute cued left-right look added to Fit › Check the signal on the owner's head: should
  count near 0 blinks.

## 7. fNIRS (P3)

**What the code does.** `fnirs/mbll.py` and `pipeline.py`:

- base-10 optical density;
- Prahl ε at 730 and 850 nm;
- Scholkmann-Wolf DPF at age 30;
- distances of 3 and 1 cm (estimated);
- band-pass 0.01-0.2 Hz, zero phase;
- glare and moving seconds left out;
- SQI = minus the correlation of HbO and HbR;
- optional short-channel regression with one β per session (lines 205-215).

The scorer takes, per block, the 5-30 s mean minus the 5 s before onset. On ds007554 this scorer
was at chance (52%; `2026-11-30-fnirs-check.md`).

**Verdict.** The arithmetic matches current practice and is guarded by tests. The inference step
is the weak link:

- Mayer waves (about 0.1 Hz) and respiration fall inside the 0.01-0.2 Hz pass band.
- Difference scores from single blocks with one global β are well below current practice. That is
  a GLM with serially-correlated-noise handling (AR-IRLS), short-channel and physiological
  regressors, and motion correction such as TDDR (Huppert 2016; Santosa et al. 2020; Fishburn
  2019; Yücel et al. 2021 checklist). A 2026 Neurophotonics study recommends putting all
  short-separation channels into the GLM with orthogonalization.
- No independent peer-reviewed validation of the Athena's fNIRS was found. The press coverage
  quotes researchers calling it a "macroscopic signal".

**Recommendation.**

1. Keep Experimental, and keep the live trace on hold.
2. If fNIRS is pursued, replace the scorer with a block GLM. Regressors: a canonical HRF boxcar,
   the inner-detector HbO/HbR (short-ish channels), the heart rate from the same optics, and
   drift.
3. Use TDDR on the optical density, plus the IMU mask.
4. Score on HbDiff (HbO − HbR), which is robust to scale errors (004's open question).

**Validation.** Split ds007554 by session **before** analysis: session 1 to choose settings,
sessions 2-3 to test once. Report the share of blocks and the group t on the held-out half. That
protects against the trap the 2026-11-30 note rightly avoided, choosing whichever analysis passes.

## 8. Rolling z-scores and observations (P2)

**What the code does.** `features/baseline.py`: z = (x − median) / (1.4826·MAD) over the last
30 min of per-second values, once there are 60 of them. `observe/observations.py:18-19`: an
observation starts when the 15 s median z reaches 2 and ends below 1, for 10 series.

**Verdict.** The median/MAD baseline is a sound robust choice (Buchheit 2014). Three problems
remain:

1. **Correlated values.** Each second's value is smoothed over 8 s (spectra), 10 s (pulse) or 60 s
   (blinks). The MAD of correlated values does not give the false-alarm rate a reader of "z ≥ 2"
   would expect.
2. **Many series.** With 10 series at once, the chance that some series crosses is much higher
   than for one.
3. **Noise-driven series.** The exponent and RMSSD as computed today are largely noise (sections 2
   and 3).

**Recommendation.**

1. Remove RMSSD.
2. Gate the spectral series (sections 1 and 3).
3. Calibrate START_Z per series so that null data gives at most a chosen rate (for example
   1 observation per hour per series). Null data here means HEROIC rest blocks, the owner's quiet
   sittings, and simulator runs with `resting` and no events.
4. State that rate in the window.

**Validation.** Add a script that replays those sets through `ObservationDetector` and prints
observations per hour per series. Add it as a regression number.

## 9. Interpreter evaluation (P2)

**What the code does.** `observe/evaluate.py`: AUC, a p-value from 2000 permutations shuffled
within days, judged at looks 50, 100 and 150 (`attention_drift.toml`), each at α = 0.05.

**Verdict.** The permutation within days and the use of random check-ins only are good practice.
But three looks each at 0.05 give a total false-promotion probability of about 0.11 (Pocock's
repeated-significance tables; Armitage, McPherson and Rowe 1969).

**Recommendation.** Use a spending rule, for example Pocock with 0.022 at each of 3 looks, or
O'Brien-Fleming with about 0.0005 / 0.014 / 0.045. Keep "hit rate > base rate" as a second
condition.

**Validation.** A unit test with random labels: over 10,000 simulated ledgers, the promotion rate
must be ≤ 0.05.

## 10. Usual range (P3)

**What the code does.** `features/usual.py`: the 10th-90th percentile of minute medians from the
last 14 qualifying sessions, ready after 7.

**Verdict.** The method is sound. Two caveats:

- Dry-electrode contact differs from session to session, so a session with AF7 muscle (section 1)
  shifts the range.
- About 20% of normal minutes are "below" or "above" by construction.

**Recommendation.** Only fold in minutes that pass the section 1 and 3 gates. Let the Learn note
say that one minute in five falls outside on an ordinary day.

## 11. Artifact handling with four dry channels

Artifact Subspace Reconstruction and ICA estimate a clean subspace from many channels. With two
forehead channels they cannot separate eye, muscle and brain sources (Chang et al. 2020 IEEE TBME
on ASR; the 2026-11-26 survey rejected asrpy, autoreject and pyprep for the same reason). Leaving
judged seconds out, as MuFuse does, is the defensible choice for spectral features. Its cost is
selection bias: seconds with many blinks are left out, so alpha and theta describe the quieter
seconds. That is acceptable, and should be noted in the theta and alpha notes. **Measured:** the
Athena's 21.3 Hz device line is not visible in clean worn spectra, so no notch is needed in the
fit range.

## 12. Wording that overstates a measure

| Where | Text | Why | Suggested |
|---|---|---|---|
| `app/lib/src/monitor_try.dart:583` | "Feeling drowsy also raises alpha." | Names a state of the person. At the forehead the link is weak (rhythm check: median ×1.1) | "Alpha can also rise when the eyes grow heavy; at the forehead the change is often small." |
| `learn/notes/alpha.md` | tier "Well established"; "drowsiness raise it; ... taking in something new lower it" | Well established at the back of the head, not for a forehead share | Tier "Personal pattern" for the forehead share, or say "well established at the back of the head" |
| `learn/notes/blinks.md` | "one of the plainest signals the headband gives" | The detector finds about 71% of cued blinks on Muse 2 data and can count sideways eye movements | Add "MuFuse misses some blinks and may count some sideways eye movements" |
| `learn/notes/beat-to-beat.md` | "this number reads high" | No size given | "On public Athena data with an ECG reference it read about twice the true value" (section 2) |
| `learn/notes/slope.md` | "drowsiness tends to steepen it" | The evidence is mainly sleep and anaesthesia | "sleep steepens it" |
| `observe/manifests/attention_drift.toml` | title "Attention drift" | A state name. It is internal and in shadow mode, and its phrasing is fine | Keep it out of anything the wearer sees until promoted |

**Done in 039:** the first five rows as suggested (alpha's tier is "Personal pattern"; the RMSSD note
gives the measured ratio). `attention_drift` is unchanged: it stays internal and in shadow mode.

## Datasets the repository can already use

| Set | Use in this audit's recommendations |
|---|---|
| Ravi Athena (Zenodo 23744414): 9 ECG-paired PPG windows, 3 raw EEG files | Pulse gate (section 2); Athena spectra (sections 1 and 3) |
| HEROIC Muse 2 (Zenodo 11493897): 14 people, eyes closed and open | Choosing the alpha metric, exponent reliability, null rate for observations (sections 3, 4, 5, 8) |
| Lee and Ahn Muse 2 (figshare 30162868): cued blinks and clenches | Blink polarity check, per-sensor muscle rules (sections 1 and 6) |
| OpenNeuro ds007554: prefrontal fNIRS, arithmetic and n-back | GLM scorer with a held-out split (section 7) |
| WildPPG (non-commercial, local only) | More people for PPG against ECG (section 2) |
| Owner's recordings and labelled sittings | Regression checks that every rules or features change must keep |

## Sources

- Donoghue T et al. (2020). Parameterizing neural power spectra into periodic and aperiodic components. *Nat Neurosci* 23:1655-1665.
- Donoghue T, Dominguez J, Voytek B (2020). Electrophysiological frequency band ratio measures conflate periodic and aperiodic neural activity. *eNeuro* 7(6). [PMC7768281](https://pmc.ncbi.nlm.nih.gov/articles/PMC7768281)
- Kałamała P et al. (2025). How to improve the reliability of aperiodic parameter estimates in M/EEG. bioRxiv 10.1101/2025.11.10.687541. [PMC12642415](https://pmc.ncbi.nlm.nih.gov/articles/PMC12642415/)
- Gerster M et al. (2022). Separating neural oscillations from aperiodic 1/f activity: challenges and recommendations. *Neuroinformatics*. [PMC9588478](https://pmc.ncbi.nlm.nih.gov/articles/PMC9588478)
- specparam 2.0 changelog (release candidate). [specparam-tools.github.io/changelog](https://specparam-tools.github.io/changelog.html); [PyPI](https://pypi.org/project/specparam)
- Corcoran AW et al. (2018). Toward a reliable, automated method of individual alpha frequency (IAF) quantification. *Psychophysiology* 55:e13064. [bioRxiv 176792](https://www.biorxiv.org/content/10.1101/176792v3.full.pdf)
- Fitzgibbon SP et al. (2016). Automatic determination of EMG-contaminated components and validation of ICA using EEG during paralysis. *Clin Neurophysiol* 127(3). [Flinders](https://researchnow.flinders.edu.au/en/publications/automatic-determination-of-emg-contaminated-components-and-valida/)
- Muthukumaraswamy SD (2013). High-frequency brain activity and muscle artifacts in MEG/EEG. *Front Hum Neurosci* 7:138.
- Kleeva D, Ninenko I, Lebedev M (2024). Resting-state EEG recorded with gel-based vs. consumer dry electrodes. *Front Neurosci*. [10.3389/fnins.2024.1326139](https://www.frontiersin.org/articles/10.3389/fnins.2024.1326139); [PMC10873917](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC10873917/)
- Mikhaylov D et al. (2024). Comparison of EEG signal spectral characteristics obtained with consumer- and research-grade devices. *Sensors* 24:8108. [PMC11679099](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11679099/)
- Krigolson OE et al. (2017). Choosing MUSE: validation of a low-cost, portable EEG system for ERP research. *Front Neurosci* 11:109.
- Burma JS et al. (2024). Sampling rate and pulse-rate variability. *Front Digit Health*. [10.3389/fdgth.2024.1326511](https://doi.org/10.3389/fdgth.2024.1326511)
- Peláez-Coca MD et al. Forehead and finger PPG sampling rate and fiducial point. [Unizar](https://zaguan.unizar.es/record/106655/files/texto_completo.pdf)
- Griadhi (2026). Muse 2 forehead PPG against Polar H10. [Zenodo 23091944](https://zenodo.org/records/23091944)
- Yücel MA et al. (2021). Best practices for fNIRS publications. *Neurophotonics* 8(1):012101. [PMC7793571](https://pmc.ncbi.nlm.nih.gov/articles/PMC7793571)
- Optimizing short-channel regression in fNIRS (2026). *Neurophotonics* 13(1):015012. [PMC12912286](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC12912286/)
- Santosa H et al. (2020). Quantitative comparison of correction techniques for removing systemic physiological signal in fNIRS. *Algorithms* 13:9.
- Huppert TJ (2016). Commentary on the statistical properties of noise and its implication on general linear models in fNIRS. *Neurophotonics* 3(1):010401.
- Fishburn FA et al. (2019). Temporal Derivative Distribution Repair (TDDR). *NeuroImage* 184:171-179.
- Brigadoi S, Cooper RJ (2015). How short is short? *Neurophotonics* 2(2):025005.
- IEEE Spectrum on the Muse S Athena. [spectrum.ieee.org/muse-headband](https://spectrum.ieee.org/muse-headband)
- Croft RJ, Barry RJ (2000). Removal of ocular artifact from the EEG: a review. *Neurophysiol Clin* 30:5-19.
- Plöchl M, Ossandón JP, König P (2012). Combining EEG and eye tracking. *Front Hum Neurosci* 6:278.
- Chang C-Y et al. (2020). Evaluation of artifact subspace reconstruction for automatic artifact components removal in multi-channel EEG recordings. *IEEE TBME* 67(4):1114-1121.
- Armitage P, McPherson CK, Rowe BC (1969). Repeated significance tests on accumulating data. *JRSS A* 132:235-244; Pocock SJ (1977) *Biometrika* 64:191-199; O'Brien PC, Fleming TR (1979) *Biometrics* 35:549-556.

**Evidence strength.** These recommendations rest on few people:

- The per-sensor muscle finding (section 1) uses 3 datasets.
- The RMSSD bias (section 2) is one person, seated, with a watch ECG.
- The fNIRS direction (section 7) is reasoned from practice, not measured here.

Every recommendation names a check to run before a rules or features version is raised.
