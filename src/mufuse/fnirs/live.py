"""Blood oxygen as it happens, for the monitor window (015 dec. 12, 016 dec. 9). EXPERIMENTAL.

The same steps as `pipeline.analyze`, made causal so they can run while recording:
- each detector's I0 is the mean of its first 30 s of usable light;
- base-10 optical density;
- the 0.01-0.2 Hz band-pass, run forwards only with its state kept between chunks (so it lags a
  little and differs slightly from the zero-phase one drawn after a session);
- the Beer-Lambert solve with the same coefficients and distances.

Like the offline filter, the band-pass shows changes, not levels: a lasting change shows within
a few seconds and fades over about 20 s. Frames with too much light give no number and hold the
filter on the last good value; a time gap restarts the filters but keeps I0. Each second gives
the far detectors' mean (brain and scalp) and the near detectors' mean (mostly scalp) side by side,
in relative µM. On public research-grade data the offline method rose at the start of a task in
only about half of the blocks (`docs/research/2026-11-30-fnirs-check.md`); the window says so.
"""

from __future__ import annotations

from dataclasses import dataclass
from typing import Any, Literal

import numpy as np
from scipy import signal as _scipy_signal  # pyright: ignore[reportMissingTypeStubs]

from mufuse.acquisition.optics import OPTICS_HZ, too_much_light
from mufuse.acquisition.types import FloatArray
from mufuse.fnirs.mbll import DETECTORS, DISTANCE_CM, OUTER, concentrations, rows_of
from mufuse.fnirs.pipeline import BAND_HZ, BASELINE_S, GAP_S

_signal: Any = _scipy_signal
INNER = tuple(d for d in DETECTORS if d not in OUTER)
_SOS = _signal.butter(2, BAND_HZ, btype="bandpass", fs=OPTICS_HZ, output="sos")

State = Literal["off", "settling", "reading"]


@dataclass(frozen=True)
class OxygenSecond:
    state: State
    settle_left_s: float | None = None
    outer_hbo: float | None = None
    outer_hbr: float | None = None
    inner_hbo: float | None = None
    inner_hbr: float | None = None

    def message(self) -> dict[str, Any]:
        def r(x: float | None) -> float | None:
            return None if x is None else round(x, 4)

        return {
            "state": self.state,
            "settle_left_s": None if self.settle_left_s is None else round(self.settle_left_s, 1),
            "outer": {"hbo": r(self.outer_hbo), "hbr": r(self.outer_hbr)},
            "inner": {"hbo": r(self.inner_hbo), "hbr": r(self.inner_hbr)},
            "unit": "relative",
        }


class _Detector:
    """One detector's two wavelengths: I0, the running filters and the last second's values."""

    def __init__(self, name: str) -> None:
        self.rows = rows_of(name)
        self.distance = DISTANCE_CM[name]
        self.first: float | None = None
        self.sums = np.zeros(2)
        self.count = 0
        self.i0: FloatArray | None = None
        self.zi: FloatArray | None = None
        self.last_od = np.zeros(2)

    def restart(self) -> None:
        self.zi = None

    def feed(
        self, t: FloatArray, frames: FloatArray, good: np.ndarray
    ) -> tuple[FloatArray, FloatArray]:
        """ΔHbO and ΔHbR per frame (NaN where there is no value yet or the frame is left out)."""
        light = frames[:, list(self.rows)]
        usable = good & (light > 0).all(axis=1)
        nan = np.full(t.size, np.nan)
        if self.i0 is None:
            for k in np.flatnonzero(usable):
                if self.first is None:
                    self.first = float(t[k])
                if t[k] < self.first + BASELINE_S:
                    self.sums += light[k]
                    self.count += 1
                elif self.count:
                    self.i0 = self.sums / self.count
                    break
            if self.i0 is None:
                return nan, nan
        od = np.empty((t.size, 2))
        for k in range(t.size):
            if usable[k]:
                self.last_od = -np.log10(light[k] / self.i0)
            od[k] = self.last_od  # a left-out frame holds the filter on the last good value
        if self.zi is None:
            zi = _signal.sosfilt_zi(_SOS)
            self.zi = np.stack([zi * od[0, 0], zi * od[0, 1]])
        out = np.empty_like(od)
        for w in range(2):
            y, self.zi[w] = _signal.sosfilt(_SOS, od[:, w], zi=self.zi[w])
            out[:, w] = y
        hbo, hbr = concentrations(out[:, 0], out[:, 1], self.distance)
        return np.where(usable, hbo, np.nan), np.where(usable, hbr, np.nan)

    def settle_left(self, now: float) -> float:
        if self.i0 is not None:
            return 0.0
        if self.first is None:
            return BASELINE_S
        return max(BASELINE_S - (now - self.first), 0.0)


class LiveOxygen:
    """Feed optics chunks as they come; ask for each second's values."""

    def __init__(self) -> None:
        self._detectors = {d: _Detector(d) for d in DETECTORS}
        self._t: list[FloatArray] = []
        self._hbo: dict[str, list[FloatArray]] = {d: [] for d in DETECTORS}
        self._hbr: dict[str, list[FloatArray]] = {d: [] for d in DETECTORS}
        self._last_t: float | None = None
        self._sixteen = False
        self._now = 0.0

    def feed(self, t: FloatArray, data: FloatArray) -> None:
        if t.size == 0:
            return
        if data.shape[1] - 1 != 16:  # needs a 16-channel optics preset (p1041 or p1042)
            self._sixteen = False
            return
        self._sixteen = True
        frames = data[:, :16]
        good = ~too_much_light(frames, sixteen_channels=True)
        if self._last_t is not None and t[0] - self._last_t > GAP_S:
            for d in self._detectors.values():
                d.restart()
        self._last_t = float(t[-1])
        self._now = float(t[-1])
        self._t.append(t)
        for name, det in self._detectors.items():
            hbo, hbr = det.feed(t, frames, good)
            self._hbo[name].append(hbo)
            self._hbr[name].append(hbr)

    def second(self, end: float, *, moving: bool = False) -> OxygenSecond:
        """The mean of the second before `end`, and drops what is older."""
        if not self._sixteen:
            return OxygenSecond("off")
        left = min(self._detectors[d].settle_left(self._now) for d in OUTER)
        if not self._t:
            return OxygenSecond("settling", left)
        t = np.concatenate(self._t)
        keep = t > end - 1.0
        inside = keep & (t <= end)
        values: dict[str, tuple[float | None, float | None]] = {}
        for group, names in (("outer", OUTER), ("inner", INNER)):
            o = np.concatenate([np.concatenate(self._hbo[n])[inside] for n in names])
            r = np.concatenate([np.concatenate(self._hbr[n])[inside] for n in names])
            values[group] = (_mean(o), _mean(r)) if not moving else (None, None)
        self._t = [t[keep]]
        for n in DETECTORS:
            self._hbo[n] = [np.concatenate(self._hbo[n])[keep]]
            self._hbr[n] = [np.concatenate(self._hbr[n])[keep]]
        if left > 0:
            return OxygenSecond("settling", left)
        return OxygenSecond("reading", 0.0, *values["outer"], *values["inner"])


def _mean(x: FloatArray) -> float | None:
    x = x[np.isfinite(x)]
    return float(x.mean()) if x.size else None
