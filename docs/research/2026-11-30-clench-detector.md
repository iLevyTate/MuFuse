# A learned jaw-clench detector: rules v2 (016 stage b)

**Question.** Can a small detector trained on public data find jaw clenches and blinks at the
forehead better than rules v1, on people it never saw, without losing what rules v1 passes on the
Athena?

**Answer.** For clenches, yes; it ships as rules v2. For blinks, not yet; rules v1 stays.

## Data

- Lee and Ahn Muse 2 set (figshare 30162868, CC BY 4.0): 26 people. Each file holds 20 cued acts,
  3 s apart. Clench task BT, blink task EB, two movement tasks MVC and MVO. There is no rest task,
  so a detector that fires every second would find every cue. False marks are measured on the next
  set instead.
- HEROIC (Zenodo 11493897, CC BY 4.0): 14 people, 65 sessions, 58 minutes of eyes-closed rest
  (5 s trimmed after the eyes close, 1 s before they open). Nobody blinks or clenches on cue there.
- The owner's two labelled Athena sittings of 2026-11-27, which the detector never saw in
  training (local, not in the repository).
- Zenodo 8429740 was looked at and set aside: it holds the headband's own band powers and its
  built-in blink and clench flags, not raw signal with known events.

## Method

`src/mufuse/quality/clench.py` reads each 1 s stretch exactly as the quality engine does. Per
forehead sensor it takes:

- the peak-to-peak and the line length of the 1-10 Hz signal;
- the 30-98 Hz level of rules v1 (mains and the Athena's own lines left out);
- the correlation of the two sensors' 1-10 Hz signals.

Each number is also taken relative to its own median over the wearer's last minute, so differences
between heads and fits fall out. A logistic regression weighs the numbers.
`scripts/datasets/train_clench.py` trains it with the people held out five groups at a time. It
picks the threshold by a rule fixed before the final fit: the lowest threshold whose false marks on
held-out eyes-closed rest stay at or below 1 per minute. Then it fits once on everyone and writes
the weights as plain numbers into `src/mufuse/quality/clench_weights.py`.

## Clenches, held-out people

| threshold | clenches found | false marks on eyes-closed rest |
|---|---|---|
| 0.5 | 461 of 520 (88.7%) | 2.13 per min |
| 0.6 | 442 of 520 (85.0%) | 1.54 per min |
| 0.7 | 420 of 520 (80.8%) | 1.22 per min |
| 0.8 | 390 of 520 (75.0%) | 1.10 per min |
| **0.85 (chosen)** | **360 of 520 (69.2%)** | **0.87 per min** |
| 0.9 | 325 of 520 (62.5%) | 0.76 per min |
| 0.99 | 202 of 520 (38.8%) | 0.36 per min |
| 0.998 | 138 of 520 (26.5%) | 0.16 per min |
| rules v1 | 118 of 520 (22.7%) | 0.19 per min |

Read the table honestly. At rules v1's own false rate the detector gains little (26.5% against
22.7%); most of the gain comes from accepting more false marks. Those cluster in a few noisy
sessions: 80% of the rest sessions have none. A false tension mark leaves one second out of the
measures. A missed clench puts jaw muscle into beta and gamma, which the window shows. So the
trade is taken.

Rules v2 marks tension when v1's limit or the detector says so. Through the engine on the whole
public set (training people included, so this is not a held-out figure) it finds 379 of 520
clenches (72.9%) and marks 0.89 tension spans per minute of eyes-closed rest. Blinks are
unchanged at 367 of 520.

## The owner's Athena sittings

| | rules v1 | rules v2 |
|---|---|---|
| Blinks, full sitting | 19 of 20 | 19 of 20 |
| Jaw clenches, full sitting | 20 of 20 | 20 of 20 |
| Head turns, sensor lifts | 18 of 20, 9 of 10 | 18 of 20, 9 of 10 |
| Muscle activity in its quiet minutes | 0.0% | 0.9% (one span; limit 5%) |
| Eyes-closed repeat: muscle, blinks | 0.0%, 0 per min | 0.0%, 0 per min |

Every pass is kept. The full sitting's quiet score fails under both versions, for the eye
openings documented in `docs/KNOWN-ISSUES.md`.

## Blinks: not adopted

The prototype blink detector found 80.0% of cued blinks against rules v1's 70.6%, at the same
false rate on eyes-closed rest (2.75 against 2.76 per minute). On the owner's eyes-closed minute,
though, it marked 18 events where the owner confirmed 5 eye openings. It counts eye movements
under closed lids as blinks, which would inflate the blink rate the window shows. Rules v1 keeps
the blinks until a detector tells movements from blinks (open question in the 016 note).

## What this changes elsewhere

Features already leave out any second marked for tension or eyes, from every band share. Better
clench marks therefore clean beta and gamma without a features change. `FEATURES_VERSION` stays
at 2, and the features reference did not move.
