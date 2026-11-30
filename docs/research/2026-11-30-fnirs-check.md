# MuFuse's fNIRS steps on public prefrontal data (016 stage d)

**Question.** Feature 004 turns forehead light into relative ΔHbO and ΔHbR and scores a task block
by whether ΔHbO rises. Does that method show the expected rise on a research-grade device, with
known task blocks, before anyone trusts it on the Athena?

**Data.** OpenNeuro ds007554 (CMx7-MM, Ajra et al., CC0): 30 people, up to 3 sessions each.
Artinis Octamon on the forehead, 760 and 850 nm, 10 Hz, eight prefrontal channels 3-4.5 cm long.
The tasks are auditory mental arithmetic, 2-back, and both together. Each run is about 25 s of
rest, then 3 minutes of task. 234 runs were read; none was left out. The probe states mm, but
its distances only make sense in cm; they are read as cm (`datasets/openneuro_nirs.py`).

**Method, fixed before scoring** (`scripts/datasets/fnirs_check.py`). Every step is 004's own:
- I0 is the mean of the 20 s before the task;
- base-10 optical density;
- the pipeline's 0.01-0.2 Hz zero-phase band-pass;
- Prahl's coefficients (760 nm added) and the Scholkmann-Wolf DPF;
- the 004 scorer: mean ΔHbO 5-30 s after onset minus the 5 s before, averaged over a run's
  prefrontal channels. Expected: up. Gate: 70% of blocks.

## Result

| Task | blocks | ΔHbO up | ΔHbR down | both | people with most blocks up |
|---|---|---|---|---|---|
| mental arithmetic | 76 | 41 (54%) | 40 (53%) | 26 (34%) | 14 of 28 |
| 2-back | 85 | 47 (55%) | 31 (36%) | 22 (26%) | 18 of 30 |
| both | 73 | 34 (47%) | 36 (49%) | 23 (32%) | 12 of 28 |

All cognitive blocks: ΔHbO up in 122 of 234 (52%): **fail** against the 70% gate (fnirs 1; window 5-30 s after onset against the 5 s before). Runs left out (no usable channel): 0.
Median ΔHbO change: +0.004 µM (relative); median ΔHbR change: +0.006 µM (relative).

Average over all 234 blocks (µM, relative; standard error about 0.008-0.013):

| s from onset | -10 | 0 | +5 | +10 | +15 | +20 | +30 | +45 | +60 |
|---|---|---|---|---|---|---|---|---|---|
| ΔHbO | -0.022 | -0.018 | -0.023 | -0.021 | -0.001 | -0.003 | +0.008 | +0.008 | +0.003 |
| ΔHbR | -0.006 | -0.002 | -0.001 | +0.002 | +0.004 | +0.003 | -0.002 | -0.002 | +0.001 |

Block changes do not differ from zero (one-sample t = 0.49, p = 0.63).

## Reading

- **The method fails its own gate on this data.** ΔHbO rose in about half the blocks, which is
  chance. The average shows at most a small rise 15-30 s in (about 0.03 µM, two to three standard
  errors). No other analysis was run, to avoid choosing one that passes.
- This does not show the arithmetic of 004 is wrong: its round trips are tested. It shows that a
  single block, read this way on the forehead without short channels or motion correction, does
  not reliably move in the expected direction. Task responses of this size sit under the scalp's
  own blood flow and slow drifts (Tachtsidis and Scholkmann 2016).
- **For MuFuse:**
  - blood oxygen stays Experimental, and its Learn note now says how far to trust it;
  - the live trace planned in 015 decision 12 and 016 decision 9 is on hold until the owner
    decides, because a number that does not track the task should not look as if it does;
  - 004's own five-sitting validation on the Athena keeps its 70% gate. This result says to
    expect it to be hard.
