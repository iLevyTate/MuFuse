"""What the monitor window is sent (015 decisions 9-11, 17-18), made in code.

`Decimator` halves a stream's rate with a causal low-pass filter that keeps its state between
pieces, so the live trace has no seams and is never more than a few samples late. The messages
carry numbers only; the window draws them and says the fixed words.
"""

from __future__ import annotations

from collections.abc import Mapping, Sequence
from typing import Any

import numpy as np
from scipy import signal as _scipy_signal  # pyright: ignore[reportMissingTypeStubs]

from mufuse.companion.store import Store
from mufuse.features.engine import FeatureFrame
from mufuse.features.usual import GOOD_MINUTE_S, NEEDED, USUAL_SERIES, word
from mufuse.quality.answer import QualityAnswer

EEG_COLUMNS = ("TP9", "AF7", "AF8", "TP10")  # the first four EEG columns, in this order
COUNTED = ["AF7", "AF8"]  # always counted; the ears too in the seconds they read clean (018)
EARS = ["TP9", "TP10"]
BANDS = ("delta", "theta", "alpha", "beta", "gamma")
COMPARED = ("hr_bpm", "alpha_share", "blinks_per_min")  # Look back's "time compared with usual"
_signal: Any = _scipy_signal  # scipy ships no type stubs; its results are typed where used
_TAPS: np.ndarray = np.asarray(
    _signal.firwin(31, 0.45), dtype=np.float64
)  # pass up to 0.45 of the input's Nyquist; ~15 samples late


class Decimator:
    """Half the rate out: filtered first (causal, state kept), then every other sample."""

    def __init__(self, channels: int) -> None:
        self._zi = np.zeros((len(_TAPS) - 1, channels))
        self._seen = 0  # samples fed so far: even positions are kept

    def feed(self, x: np.ndarray) -> np.ndarray:
        if x.shape[0] == 0:
            return np.empty((0, self._zi.shape[1]))
        y, self._zi = _signal.lfilter(_TAPS, 1.0, x, axis=0, zi=self._zi)
        kept = np.asarray(y, dtype=np.float64)[self._seen % 2 :: 2]
        self._seen += x.shape[0]
        return kept


def _round(x: float | None, places: int = 4) -> float | None:
    return None if x is None else round(float(x), places)


def second_message(
    frame: FeatureFrame,
    answer: QualityAnswer | None,
    usual: Mapping[str, tuple[float, float]] | None,
    sessions: int,
    blinks: Sequence[float] = (),
    oxygen: Mapping[str, Any] | None = None,
) -> dict[str, Any]:
    """The body of `monitor_second`: shares, contact, heart, and the usual range when ready.

    `blinks` are when the blinks on the forehead of the last 10 s began, for Fit's "blink twice".
    `oxygen` is the live blood-oxygen second (`fnirs/live.py`, Experimental); "off" without it.
    """
    v = frame.values
    counted = [*COUNTED, *(s for s in EARS if v.get(f"{s.lower()}_alpha_share") is not None)]
    contact = (
        {} if answer is None or answer.no_data else {c.sensor: c.state for c in answer.contact}
    )
    words: dict[str, str] = {}
    if usual is not None:
        for name in USUAL_SERIES:
            said = word(v.get(name), usual.get(name))
            if said is not None:
                words[name] = said
    return {
        "t": frame.t,
        "shares": {b: _round(v.get(f"{b}_share")) for b in BANDS},
        "sensors": {
            s: {b: _round(v.get(f"{s.lower()}_{b}_share")) for b in ("theta", "alpha", "beta")}
            for s in counted
        },
        "ears": {b: _round(v.get(f"ears_{b}_share")) for b in ("theta", "alpha", "beta")},
        "contact": contact,
        "counted": counted,
        "heart": {"bpm": _round(v.get("hr_bpm"), 1), "rmssd_ms": _round(v.get("rmssd_ms"), 1)},
        "blinks_per_min": _round(v.get("blinks_per_min"), 1),
        "blinks": [round(float(b), 2) for b in blinks],
        "exponent": _round(v.get("exponent"), 3),
        "usual": None
        if usual is None
        else {k: [round(lo, 4), round(hi, 4)] for k, (lo, hi) in usual.items()},
        "words": words,
        "progress": {"sessions": sessions, "needed": NEEDED},
        "oxygen": dict(oxygen) if oxygen is not None else {"state": "off"},
    }


def lookback(
    store: Store, session: int, usual: Mapping[str, tuple[float, float]] | None, sessions: int
) -> dict[str, Any]:
    """One session for Look back: check-ins first, then the minutes, marks and observations."""
    row = next((r for r in store.sessions_full() if r[0] == session), None)
    if row is None:
        raise KeyError(session)
    _, started, ended, _ = row
    minutes = store.minutes(session)
    end = ended if ended is not None else (minutes[-1].t + 60.0 if minutes else started)
    compared: dict[str, dict[str, int]] = {}
    if usual is not None:
        for name in COMPARED:
            counts = {"below": 0, "within": 0, "above": 0}
            for m in minutes:
                said = word(m.values.get(name), usual.get(name))
                if m.n_good >= GOOD_MINUTE_S and said is not None:
                    counts[said] += 1
            compared[name] = counts
    return {
        "session": {"id": session, "started": started, "ended": ended},
        "checkins": [
            {"t": c.asked_t, "source": c.source, "answer": c.answer, "text": c.text}
            for c in store.checkins(session)
            if c.answer is not None
        ],
        "marks": [{"t": m.t, "label": m.label} for m in store.marks(session)],
        "observations": [
            {"series": o.series, "direction": o.direction, "start": o.start, "end": o.end}
            for o in store.observations(session=session)
        ],
        "minutes": [{"t": m.t, "n_good": m.n_good, "values": dict(m.values)} for m in minutes],
        "left_out_s": max(0.0, (end - started) - sum(m.n_good for m in minutes)),
        "usual": None
        if usual is None
        else {k: [round(lo, 4), round(hi, 4)] for k, (lo, hi) in usual.items()},
        "compared": compared,
        "progress": {"sessions": sessions, "needed": NEEDED},
    }
