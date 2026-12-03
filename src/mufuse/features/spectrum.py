"""The forehead spectrum of clean seconds: its aperiodic line, alpha peak and band shares.

The exponent is our own censored regression (003 decision 3): a straight line through log10 power
against log10 frequency, the alpha range left out, so a peak cannot bend it. Since features v6
(039) it is fitted over 2-33 Hz, leaving out 33-40 Hz where the forehead holds mostly muscle, and a
fit counts only when the line fits (r² ≥ 0.8) and falls (exponent > 0.3; Kałamała et al. 2025).
"""

from __future__ import annotations

from dataclasses import dataclass

import numpy as np

from mufuse.acquisition.types import FloatArray
from mufuse.features.params import PARAMS, Params


@dataclass(frozen=True)
class AperiodicFit:
    exponent: float  # minus the slope: larger means steeper
    offset: float  # log10 power at 1 Hz on the line
    r2: float  # how well the line fits the points it was fitted to

    def at(self, freqs: FloatArray) -> FloatArray:
        """The line's log10 power at `freqs` (above 0 Hz)."""
        return self.offset - self.exponent * np.log10(freqs)


@dataclass(frozen=True)
class AlphaPeak:
    hz: float
    height: float  # log10 units above the aperiodic line


@dataclass(frozen=True)
class BandShares:
    theta: float
    alpha: float
    beta: float
    delta: float = 0.0
    gamma: float = 0.0


def pair_spectrum(x: FloatArray, fs: float) -> tuple[FloatArray, FloatArray]:
    """One-sided power spectral density of one 2 s piece (Hann window, mean removed)."""
    y = np.asarray(x, dtype=np.float64)
    y = y - y.mean()
    w = np.hanning(y.size)
    spectrum = np.abs(np.fft.rfft(y * w)) ** 2 / (fs * float((w**2).sum()))
    spectrum[1:-1] *= 2  # the negative frequencies' share
    return np.fft.rfftfreq(y.size, d=1 / fs), spectrum


def _within(freqs: FloatArray, band: tuple[float, float]) -> np.ndarray:
    return (freqs >= band[0]) & (freqs <= band[1])


def fit_aperiodic(freqs: FloatArray, psd: FloatArray, p: Params = PARAMS) -> AperiodicFit | None:
    """The line through 2-33 Hz without 7-14 Hz; None when there is nothing to fit."""
    use = _within(freqs, p.fit_hz) & ~_within(freqs, p.alpha_hz) & (psd > 0)
    if use.sum() < 3:
        return None
    x, y = np.log10(freqs[use]), np.log10(psd[use])
    slope, offset = np.polyfit(x, y, 1)
    residual = y - (offset + slope * x)
    total = float(((y - y.mean()) ** 2).sum())
    r2 = 1.0 - float((residual**2).sum()) / total if total > 0 else 0.0
    return AperiodicFit(exponent=float(-slope), offset=float(offset), r2=r2)


def usable(fit: AperiodicFit, p: Params = PARAMS) -> bool:
    """Whether a fit may be shown: the line fits its points and falls as EEG's does (039)."""
    return fit.r2 >= p.fit_min_r2 and fit.exponent > p.fit_min_exponent


def alpha_peak(
    freqs: FloatArray, psd: FloatArray, fit: AperiodicFit, p: Params = PARAMS
) -> AlphaPeak | None:
    """The highest local maximum above the line within 7-14 Hz, if it stands high enough.

    039: a maximum needs both neighbours lower, so a band edge, where a misfitting line leaves
    its largest residual, is never one; it is refined by a parabola through it and its neighbours
    (Corcoran et al. 2018), since 0.5 Hz bins are about the size of real changes.
    """
    look = np.flatnonzero(_within(freqs, p.alpha_hz) & (psd > 0))
    if look.size < 3:
        return None
    above = np.log10(psd[look]) - fit.at(freqs[look])
    inner = [k for k in range(1, look.size - 1) if above[k - 1] < above[k] > above[k + 1]]
    if not inner:
        return None
    i = max(inner, key=lambda k: float(above[k]))
    if above[i] < p.peak_min_log10:
        return None
    a, b, c = float(above[i - 1]), float(above[i]), float(above[i + 1])
    bend = a - 2 * b + c  # negative at a maximum
    shift = 0.5 * (a - c) / bend if bend != 0 else 0.0
    step = float(freqs[look[i + 1]] - freqs[look[i]])
    return AlphaPeak(hz=float(freqs[look[i]]) + shift * step, height=b - 0.25 * (a - c) * shift)


def alpha_above(
    freqs: FloatArray, psd: FloatArray, fit: AperiodicFit, p: Params = PARAMS
) -> float | None:
    """How far alpha stands above the background slope: the mean log10 power over 8-13 Hz above
    the aperiodic line, peak or no peak (039; Donoghue et al. 2020). Unlike a share, it does not
    move when only the background or the eyes and muscle in other bands change. 0 is level with
    the line, 0.3 is twice its power."""
    look = (freqs >= p.alpha_band_hz[0]) & (freqs < p.alpha_band_hz[1]) & (psd > 0)
    if not look.any():
        return None
    return float(np.mean(np.log10(psd[look]) - fit.at(freqs[look])))


def band_shares(freqs: FloatArray, psd: FloatArray, p: Params = PARAMS) -> BandShares:
    """Each band's power as a share of the 2-40 Hz power. Delta, theta, alpha and beta are
    half-open and gamma is closed at 40 Hz, so the five add up to the whole (015). 039 tried 4-30
    Hz for theta, alpha and beta; it was less reliable on HEROIC and was not adopted."""
    total = float(psd[_within(freqs, p.share_hz)].sum())

    def share(band: tuple[float, float]) -> float:
        # Half-open bands, so neighbours do not count their shared edge twice.
        inside = (freqs >= band[0]) & (freqs < band[1])
        return float(psd[inside].sum()) / total if total > 0 else 0.0

    gamma = (freqs >= p.gamma_hz[0]) & (freqs <= p.gamma_hz[1])
    return BandShares(
        theta=share(p.theta_hz),
        alpha=share(p.alpha_band_hz),
        beta=share(p.beta_hz),
        delta=share(p.delta_hz),
        gamma=float(psd[gamma].sum()) / total if total > 0 else 0.0,
    )
