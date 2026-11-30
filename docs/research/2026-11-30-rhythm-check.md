# Rhythm check on real heads wearing Muse headbands (016 stage c)

Tables made by `scripts/datasets/rhythm_check.py`. Shares are of the 2-40 Hz power per
sensor, from Welch spectra of each task block with 5 s trimmed at both ends; 'pair' is
MuFuse's own AF7/AF8 alpha share (frame mean). A ratio is eyes closed over eyes open.

## Muse S Athena: Ravi (Zenodo 23744414, CC BY 4.0)

Wearer 1 made `2026-09-14`; wearer 2 made `2026-09-19` (mains hum ruined the ear sensors,
per the dataset) and `2026-09-20` (residual hum).

| File | TP9 | AF7 | AF8 | TP10 | pair |
|---|---|---|---|---|---|
| `2026-09-14` | x9.1 | x1.1 | x2.5 | x11.2 | x1.1 |
| `2026-09-19` | x1.0 | x0.8 | x0.9 | x0.9 | x0.9 |
| `2026-09-20` | x0.5 | x0.9 | x1.1 | x0.8 | x1.0 |

Theta and beta, arithmetic (silent) against eyes-open rest, wearer 1:

| Sensor | theta rest to task | beta rest to task |
|---|---|---|
| AF7 | 0.272 to 0.228 | 0.025 to 0.121 |
| AF8 | 0.207 to 0.247 | 0.081 to 0.090 |

## Muse 2: HEROIC (Zenodo 11493897, CC BY 4.0)

One row per person: the median over their sessions of the eyes-closed over eyes-open
alpha ratio. 'rose' counts the sessions where the ratio is above 1.2.

| Person | sessions | TP9 | AF7 | AF8 | TP10 | pair | rose (pair) |
|---|---|---|---|---|---|---|---|
| sub001 | 5 | x2.3 | x1.4 | x1.1 | x2.8 | x1.1 | 1 of 5 |
| sub002 | 5 | x1.7 | x1.1 | x1.0 | x1.6 | x1.2 | 3 of 5 |
| sub003 | 5 | x1.0 | x0.8 | x0.8 | x0.9 | x0.9 | 0 of 4 |
| sub004 | 5 | x0.9 | x0.9 | x0.9 | x1.0 | x0.9 | 0 of 5 |
| sub005 | 4 | x2.6 | x0.7 | x1.0 | x2.4 | x0.9 | 0 of 4 |
| sub006 | 5 | x5.4 | x1.3 | x2.4 | x8.5 | x1.5 | 5 of 5 |
| sub007 | 4 | x4.3 | x1.3 | x1.1 | x4.4 | x1.0 | 1 of 4 |
| sub008 | 5 | x2.4 | x1.1 | x1.1 | x2.4 | x1.2 | 1 of 5 |
| sub009 | 4 | x2.7 | x1.1 | x1.2 | x2.3 | x1.0 | 0 of 4 |
| sub010 | 4 | x1.7 | x1.1 | x1.0 | x1.7 | x0.7 | 0 of 4 |
| sub011 | 4 | x1.0 | x0.9 | x1.3 | x1.0 | x0.9 | 1 of 4 |
| sub012 | 5 | x2.5 | x0.8 | x0.9 | x2.3 | x0.9 | 0 of 5 |
| sub013 | 5 | x3.6 | x1.4 | x0.8 | x4.6 | x1.1 | 2 of 5 |
| sub014 | 5 | x1.6 | x1.2 | x1.7 | x1.7 | x1.5 | 4 of 5 |
| **median of people** | | **x2.4** | **x1.1** | **x1.1** | **x2.3** | **x1.0** | |

## Reading (by hand, 2026-11-29)

1. **At the forehead, closing the eyes barely moves alpha.** Across the 14 HEROIC people the
   median eyes-closed over eyes-open ratio is x1.1 at AF7 and AF8, and MuFuse's own pair rose
   above x1.2 in 18 of 63 sessions; 3 people (sub006, sub014, sub002) showed it most of the time.
   On the Athena, wearer 1 showed x1.1 and x2.5. The textbook eyes-closed rise is a back-of-the-head
   rhythm (Barry et al. 2007); a forehead sensor sees only its edge.
2. **Behind the ears it is clear.** TP9 and TP10 rose x2.3 to x2.4 for the median person, and x9
   to x11 for Athena wearer 1. This is on other people's headbands: MuFuse still draws nothing from
   the ear sensors of this unit until issue #12 is fixed (`docs/KNOWN-ISSUES.md`).
3. **Wearer 2's Athena files show no rise anywhere**, as expected from the mains hum the dataset
   documents: a reminder that a flat result often means a poor signal, not an unusual head.
4. **Silent arithmetic raised beta at AF7 five-fold** (0.025 to 0.121) and barely at AF8 for
   Athena wearer 1. One person and one sitting; a frown or held jaw during effort raises beta at the
   forehead (stage b's clench detector is the check), so this is not read as "thinking".

**What changes.** The alpha note stops calling the eyes-closed rise the one change the headband
shows reliably; it says the rise is small or absent at the forehead for many people and why. The
Try it "Eyes closed vs open" round keeps its question but sets that expectation before the guess,
and its result treats "no clear change" as a common answer, not a failure. Nothing is compared
with other people in the app: these numbers only set what to expect.
