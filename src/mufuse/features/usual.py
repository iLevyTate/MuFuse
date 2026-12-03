"""Your usual range, across sessions (015 decision 17).

Frames fold into minutes (the median of each series over the minute's seconds). A session
counts once it has 10 minutes of clean forehead signal; the usual range of a series is the 10th
to 90th percentile of the minute medians from the last 14 such sessions, and it is ready after 7.
This is apart from the rolling half-hour baseline behind the z-scores, which stays as it is.
"""

from __future__ import annotations

import math
from collections.abc import Mapping, Sequence
from dataclasses import dataclass, field
from typing import Literal

import numpy as np

from mufuse.features.engine import SERIES, FeatureFrame

USUAL_SERIES = (
    "theta_share",
    "alpha_above",  # 039: the compared alpha measure
    "beta_share",
    "hr_bpm",
    "blinks_per_min",
    "ears_theta_share",  # 018: from the seconds the ears read clean
    "ears_alpha_share",
    "ears_beta_share",
)
# A minute keeps these (019: the Day view also draws the slope and blood oxygen, Experimental)
MINUTE_SERIES = tuple(dict.fromkeys((*USUAL_SERIES, *SERIES)))  # 023: every measure
GOOD_MINUTE_S = 30  # a minute adds to the usual range with at least this many clean seconds
QUALIFY_S = 600  # a session counts once it has 10 minutes of clean forehead signal
NEEDED = 7
KEEP = 14
PERCENTILES = (10.0, 90.0)

Word = Literal["below", "within", "above"]


@dataclass(frozen=True)
class Minute:
    t: float  # the minute's start, a multiple of 60 s
    n_good: int  # seconds with a forehead spectrum
    values: Mapping[str, float]  # median of each series over the minute's seconds


@dataclass
class _Open:
    t: float
    n_good: int = 0
    values: dict[str, list[float]] = field(default_factory=dict[str, list[float]])


class MinuteFolder:
    """Frames in, finished minutes out (a minute finishes when a frame of a later one arrives)."""

    def __init__(self) -> None:
        self._open: _Open | None = None

    def add(self, frame: FeatureFrame) -> list[Minute]:
        start = math.floor(frame.t / 60.0) * 60.0
        out: list[Minute] = []
        if self._open is not None and self._open.t != start:
            out = self.flush()
        if self._open is None:
            self._open = _Open(start)
        if frame.values.get("alpha_share") is not None:
            self._open.n_good += 1
        for name in MINUTE_SERIES:
            value = frame.values.get(name)
            if value is not None:
                self._open.values.setdefault(name, []).append(float(value))
        return out

    def flush(self) -> list[Minute]:
        if self._open is None:
            return []
        done, self._open = self._open, None
        medians = {k: float(np.median(v)) for k, v in done.values.items() if v}
        return [Minute(t=done.t, n_good=done.n_good, values=medians)]


def qualifies(minutes: Sequence[Minute]) -> bool:
    return sum(m.n_good for m in minutes) >= QUALIFY_S


def _counted(sessions: Sequence[Sequence[Minute]]) -> list[Sequence[Minute]]:
    return [s for s in sessions if qualifies(s)][-KEEP:]


def progress(sessions: Sequence[Sequence[Minute]]) -> int:
    """How many qualifying sessions there are, up to the number needed."""
    return min(len(_counted(sessions)), NEEDED)


def usual_range(sessions: Sequence[Sequence[Minute]]) -> dict[str, tuple[float, float]] | None:
    """Each series' usual range, or None until 7 sessions qualify. Oldest session first."""
    counted = _counted(sessions)
    if len(counted) < NEEDED:
        return None
    out: dict[str, tuple[float, float]] = {}
    for name in USUAL_SERIES:
        values = [
            m.values[name]
            for s in counted
            for m in s
            if m.n_good >= GOOD_MINUTE_S and name in m.values
        ]
        if values:
            lo, hi = np.percentile(values, PERCENTILES)
            out[name] = (float(lo), float(hi))
    return out


def word(value: float | None, rng: tuple[float, float] | None) -> Word | None:
    if value is None or rng is None:
        return None
    if value < rng[0]:
        return "below"
    if value > rng[1]:
        return "above"
    return "within"
