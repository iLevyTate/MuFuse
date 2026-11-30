# 015 stage 2a: the engine behind the monitor window — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `mufuse serve` gives the monitor window everything it draws: five rhythm shares (pair and per forehead sensor), "your usual range" across sessions, a live raw stream of all four EEG sensors and the pulse, and the data for Look back.

**Architecture:** Features v2 adds delta (2–4 Hz) and gamma (30–40 Hz, closed) shares, so the five bands split 2–40 Hz exactly, plus per-sensor theta/alpha/beta shares. A new `features/usual.py` folds frames into per-minute medians and builds the usual range (10th–90th percentile of minute medians from the last 14 sessions with ≥ 10 clean minutes; ready after 7). The store keeps the minutes, sealed. The engine publishes `monitor_raw` (4 a second) and `monitor_second` (once a second) only while the app holds a monitor lease (`{"type": "monitor", "on": true}`, renewed within 30 s), and answers `sessions` and `lookback` commands with numbers made in code.

**Tech Stack:** Python, numpy, scipy.signal (causal FIR decimation), SQLite (sealed), pytest.

Spec: `specs/015-brain-monitor/README.md`, decisions 9–11 and 17–18. Blood oxygen live (decision 12) moves to stage 3 with the Learn note that explains it.

---

## File structure

- Modify `src/mufuse/features/params.py` (`FEATURES_VERSION = "2"`, `delta_hz`, `gamma_hz`), `spectrum.py` (five shares), `engine.py` (new series).
- Regenerate `tests/data/features_reference/frames.json` with `scripts/make_features_reference.py`.
- Create `src/mufuse/features/usual.py` (minutes, usual range, words).
- Modify `src/mufuse/companion/store.py` (`minutes` table, sealed values).
- Create `src/mufuse/companion/monitor.py` (decimating raw batcher, the per-second message, look-back assembly).
- Modify `src/mufuse/companion/serve.py` (lease, publishing, `sessions` and `lookback` commands, minutes into the store).
- Add examples `tests/data/serve_messages/monitor_raw.json`, `monitor_second.json`, `lookback.json`.
- Tests: `tests/unit/test_spectrum_shares.py`, `test_usual.py`, `test_monitor.py`, `test_store_minutes.py`, `tests/integration/test_serve_monitor.py`.

### Task 1: five shares, features v2

- [ ] Failing test `tests/unit/test_spectrum_shares.py`:

```python
import numpy as np

from mufuse.features.params import PARAMS
from mufuse.features.spectrum import band_shares


def test_the_five_shares_split_2_to_40_hz_exactly() -> None:
    freqs = np.arange(0, 128.5, 0.5)
    psd = 1.0 / np.maximum(freqs, 0.5)
    s = band_shares(freqs, psd, PARAMS)
    assert abs(s.delta + s.theta + s.alpha + s.beta + s.gamma - 1.0) < 1e-12


def test_a_10_hz_rhythm_lands_in_alpha() -> None:
    freqs = np.arange(0, 128.5, 0.5)
    psd = np.where(np.abs(freqs - 10) < 0.6, 100.0, 1.0)
    s = band_shares(freqs, psd, PARAMS)
    assert s.alpha > max(s.delta, s.theta, s.beta, s.gamma)
```

- [ ] Implement: `Params.delta_hz = (2.0, 4.0)`, `gamma_hz = (30.0, 40.0)`, `FEATURES_VERSION = "2"`; `BandShares` gains `delta`, `gamma`; in `band_shares` the four lower bands stay half-open and gamma is closed at 40 Hz (`freqs >= 30) & (freqs <= 40)`), so the five add to the 2–40 Hz total. `engine.SERIES` gains `delta_share`, `gamma_share` (no baseline: not in `WITH_BASELINE`) and `af7_theta_share`, `af7_alpha_share`, `af7_beta_share`, `af8_…` (per-sensor psd already exists in `_spectral`).
- [ ] `uv run python scripts/make_features_reference.py`; the reference test passes with the new file; commit `feat(015): features v2: delta and gamma shares, per-sensor shares`.

### Task 2: minutes and the usual range

- [ ] Failing tests `tests/unit/test_usual.py`: a `MinuteFolder` fed 60 frames with `alpha_share` 0.2 and `t` across one minute yields one `Minute` with median 0.2 and `n_good` 60 when the next minute begins; frames without spectral values count as not good; `usual_range` with 6 qualifying sessions is `None` and `progress` 6; with 7 sessions of minutes spread 0.10..0.30 gives alpha (≈0.12, ≈0.28); a session with 9 clean minutes does not qualify; only the last 14 qualifying sessions count; `word(0.35, (0.1, 0.3)) == "above"`, `word(0.2, ...) == "within"`, `word(None, ...) is None`.
- [ ] Implement `src/mufuse/features/usual.py`:

```python
USUAL_SERIES = ("theta_share", "alpha_share", "beta_share", "hr_bpm", "blinks_per_min", "rmssd_ms")
GOOD_MINUTE_S = 30      # a minute counts towards the usual with at least this many clean seconds
QUALIFY_S = 600         # a session counts once it has 10 minutes of clean forehead signal
NEEDED = 7
KEEP = 14

@dataclass(frozen=True)
class Minute:
    t: float                         # the minute's start (a multiple of 60 s)
    n_good: int                      # seconds with forehead spectra
    values: Mapping[str, float]      # median of each series over the minute's seconds

class MinuteFolder: ...              # add(frame) -> list[Minute]; flush() -> list[Minute]
def qualifies(minutes) -> bool
def usual_range(sessions: Sequence[Sequence[Minute]]) -> dict[str, tuple[float, float]] | None
def progress(sessions) -> int        # qualifying sessions, capped at NEEDED
def word(value, rng) -> Literal["below", "within", "above"] | None
```

- [ ] Commit `feat(015): minutes and the usual range across sessions`.

### Task 3: the store keeps minutes

- [ ] Failing test `tests/unit/test_store_minutes.py`: `add_minute(session, Minute)` then `minutes(session)` returns it; the `values` column is sealed on disk; `minutes_by_session(exclude=s)` returns earlier sessions' minutes in session order.
- [ ] Implement: table `minutes (id, session, t, n_good, "values")`, `"values"` sealed JSON; add to `SEALED`; methods `add_minute`, `minutes`, `minutes_by_session`. Commit.

### Task 4: the monitor pieces

- [ ] Failing tests `tests/unit/test_monitor.py`:
  - `RawBatcher` fed 1 s of 256 Hz EEG (4 columns) in uneven chunks emits batches of 32 samples per channel at 128 Hz, 4 per second; a 10 Hz sine keeps ≥ 0.9 of its amplitude; a 100 Hz sine is cut below 0.1; values continue smoothly across batches (no jump at the seam beyond one sample step of the sine).
  - optics fed at 64 Hz become a 32 Hz `ppg` list of the LED rows' mean.
  - `second_message(frame, answer, usual, progress)` has `shares` with all five bands, `sensors` with AF7/AF8 shares, `contact` for all four sensors, `usual` and `words` only for usual series and only when usual is ready, `progress` {"sessions": n, "needed": 7}.
  - `lookback(store, session, usual)` returns check-ins (t, answer, source), marks, observations, minutes (t, n_good, values), `left_out_s`, and `compared` with per-series minutes below/within/above.
- [ ] Implement `src/mufuse/companion/monitor.py` (scipy `firwin(31, 0.45)` with `lfilter` state per channel; keep every 2nd sample with a running parity).
- [ ] Commit.

### Task 5: serve publishes and answers

- [ ] Failing test `tests/integration/test_serve_monitor.py` (simulator, `FakeClock`): no `monitor_*` messages before the lease; after `{"type": "monitor", "on": true}` about 4 `monitor_raw` a second and one `monitor_second` per frame; the lease lapses after 30 s without renewal; `{"type": "sessions"}` lists the current session; `{"type": "lookback", "session": id}` replies with the look-back body; minutes reach the store; messages match `tests/data/serve_messages/monitor_*.json` in shape.
- [ ] Implement in `serve.py`; write the three example files from a short simulator run (same shape check as the existing examples). Commit.

### Task 6: finish

- [ ] Full suite with coverage, ruff, pyright; update the spec's Done list and CLAUDE.md; push; PR; merge on green.
