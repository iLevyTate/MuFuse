# 023 All the data, there to look at — design note

**Goal.** The owner, 2026-11-30: "make sure all the data is available if you want to view it".
Every number the headband gives should be:
- live in the window;
- browsable afterwards in the Day view;
- exportable as plain files.

**Gate.** CI green. Every frame series appears in the window's All data view and can be chosen in
the Day view. The export holds every measure per minute (`minutes.csv`) and per second
(`recordings/<session>/features.csv`), with a README.

## Decisions

1. **Frames carry everything** (features v4). On top of v3 they add:
   - deoxygenated blood far and near (`hbr_far`, `hbr_near`, Experimental, relative);
   - head movement each second (`acc_g`, the spread of acceleration; `gyro_dps`, mean rotation);
   - the second's marks as 0/1 (`moving`, `eye_mark`, `tension_mark`);
   - the battery (`battery_pct`).

   That makes 46 series.
2. **Minutes keep every series** (`MINUTE_SERIES` = all of them), so the Day view can draw any
   measure afterwards. A usual range is still made only for the measures it was made for.
3. **Export:**
   - `minutes.csv`: every session's per-minute medians;
   - `recordings/<session>/features.csv`: every measure per second, with z-scores, computed from
     the recording exactly as live;
   - `README.txt`: what each file is;
   - raw samples as before.
4. **Window** (part b):
   - a third Live view, **All data**: every measure grouped (brain at the forehead, brain behind
     the ears, each sensor, heart, eyes and muscle, blood oxygen, movement, headband), each with
     its value, unit, usual, half-hour word and a two-minute line;
   - the Day view's rhythms lane gets a **Show** picker to draw any measure;
   - Settings says what the export holds.

## Constitution Check

I: export stays local and plain by the person's own action. II: every number describes the
signal; the marks name the signal ("eye movement in the signal"), never the person. IV: features
v4 with new golden frames. IX: blood oxygen stays labelled Experimental wherever it appears.

## Done

- [x] a engine: frames v4, minutes keep every series, export per minute and per second
- [x] b window: Live › All data (every series grouped, value, usual, half-hour word, 2-minute line), the Day view's Show picker, export wording
