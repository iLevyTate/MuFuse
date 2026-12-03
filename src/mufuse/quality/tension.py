"""Muscle activity in the forehead signal, per sensor and stretch (rules sections 5 and 5a).

Tension: a broadband rise between 30 and 98 Hz, with the mains (50, 60 Hz) and the Athena's own
lines (42.7, 85.3 Hz) left out. Since rules v3 each forehead sensor has its own level and mark, so
one loud side no longer hides behind the quiet one (039; v1 and v2 read the quieter sensor).

Shape (v3): EEG power falls between 15 and 30 Hz (a local exponent of about 1 to 2.5). Muscle and
electrode noise flatten it, often well below the tension limit (Fitzgibbon et al. 2016). So a
sensor whose median spectrum over its last stretches is flat or rising there is marked: it does
not read as EEG. Both describe the signal, never a state of the person.
"""

from __future__ import annotations

from collections import deque
from collections.abc import Sequence
from functools import cache

import numpy as np
from numpy.typing import NDArray

from mufuse.acquisition.types import FloatArray
from mufuse.quality.answer import Mark
from mufuse.quality.rules import RULES, Rules


@cache
def _bins(n: int, bands: tuple[tuple[int, int], ...], skip: tuple[int, ...]) -> NDArray[np.bool_]:
    hz = np.fft.rfftfreq(n, 1.0 / n)  # a stretch is one second: bin k is k Hz
    keep = np.zeros(hz.size, dtype=bool)
    for low, high in bands:
        keep |= (hz >= low) & (hz <= high)
    keep &= ~np.isin(hz, skip)
    return keep


def _power(x: FloatArray) -> FloatArray:
    """The µV² per bin of one sensor's stretch: Hann window, mean off, a missing sample as 0."""
    finite = np.isfinite(x)
    fill = float(np.mean(x[finite])) if finite.any() else 0.0
    x = np.where(finite, x, fill)  # a missing sample adds nothing
    x = x - np.mean(x)
    w = np.hanning(x.size)
    return 2.0 * np.abs(np.fft.rfft(x * w)) ** 2 / (x.size * np.sum(w**2))


def tension_level(x: FloatArray, rules: Rules = RULES) -> float:
    """The µV rms of one sensor's stretch in the tension bands."""
    keep = _bins(x.size, rules.tension_bands_hz, rules.tension_skip_hz)
    return float(np.sqrt(np.sum(_power(x)[keep])))


def tension(
    forehead: FloatArray, in_use: Sequence[bool], rules: Rules = RULES
) -> tuple[tuple[Mark, float | None], ...]:
    """Each forehead sensor's own mark and level: `forehead` is (256, 2), AF7 then AF8."""
    out: list[tuple[Mark, float | None]] = []
    for i, used in enumerate(in_use):
        if not used:
            out.append(("unavailable", None))
            continue
        level = tension_level(forehead[:, i], rules)
        out.append(("yes" if level > rules.tension_uv else "no", level))
    return tuple(out)


def quieter(
    forehead: FloatArray, in_use: Sequence[bool], rules: Rules = RULES
) -> tuple[Mark, float | None]:
    """Rules v1 and v2: one mark for the stretch, from the quieter sensor in use."""
    levels = [level for _, level in tension(forehead, in_use, rules) if level is not None]
    if not levels:
        return "unavailable", None
    level = min(levels)
    return ("yes" if level > rules.tension_uv else "no"), level


def local_exponent(freqs: FloatArray, power: FloatArray) -> float:
    """Minus the slope of log10 power against log10 frequency: larger means steeper."""
    y = np.log10(np.maximum(power, 1e-12))  # a bin without power counts as very low
    return float(-np.polyfit(np.log10(freqs), y, 1)[0])


class ShapeTracker:
    """One forehead sensor's last stretches in use, and whether their spectrum is EEG-shaped.

    The median over the stretches of each 1 Hz bin in 15-30 Hz, so a burst of a second or two
    does not decide it (the tension mark is there for those); then the line through log10 power
    against log10 frequency. A gap or a stretch out of use starts it again.
    """

    def __init__(self, rules: Rules = RULES) -> None:
        self._rules = rules
        self._rows: deque[FloatArray] = deque(maxlen=rules.shape_n)

    def reset(self) -> None:
        self._rows.clear()

    def judge(self, x: FloatArray, used: bool) -> tuple[Mark, float | None]:
        """The shape mark of this stretch and the local exponent it read."""
        if not used:
            self._rows.clear()
            return "unavailable", None
        lo, hi = self._rules.shape_band_hz
        hz = np.fft.rfftfreq(x.size, 1.0 / x.size)
        band = (hz >= lo) & (hz <= hi)
        self._rows.append(_power(x)[band])
        if len(self._rows) < self._rules.shape_min:
            return "unavailable", None
        slope = local_exponent(hz[band], np.median(np.asarray(self._rows), axis=0))
        return ("no" if slope > self._rules.shape_limit else "yes"), slope
