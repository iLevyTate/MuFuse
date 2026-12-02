"""032: a lively simulated wearer, whose sensors' alpha waxes and wanes each on its own, so the
brain map shows changes moving across the head. The resting wearer is unchanged."""

from __future__ import annotations

import numpy as np

from mufuse.acquisition.simulated import resting_eeg


def _alpha_power(x: np.ndarray, hz: int = 256) -> np.ndarray:
    """Each column's 8-13 Hz power in 2 s windows."""
    n = 2 * hz
    rows = []
    for start in range(0, x.shape[0] - n + 1, n):
        seg = x[start : start + n]
        spec = np.abs(np.fft.rfft(seg - seg.mean(axis=0), axis=0)) ** 2
        f = np.fft.rfftfreq(n, 1 / hz)
        rows.append(spec[(f >= 8) & (f <= 13)].sum(axis=0))
    return np.asarray(rows)


def test_the_resting_wearer_is_unchanged() -> None:
    t = np.arange(0, 4, 1 / 256)
    assert np.array_equal(resting_eeg(t, 1.5, 0), resting_eeg(t, 1.5, 0, lively=False))


def test_a_lively_wearers_sensors_wax_and_wane_apart() -> None:
    t = np.arange(0, 120, 1 / 256)
    steady = _alpha_power(resting_eeg(t, 1.5, 0))
    lively = _alpha_power(resting_eeg(t, 1.5, 0, lively=True))
    # resting: the four sensors rise and fall together (one shared burst); lively: apart
    pairs = np.triu_indices(4, 1)
    assert np.corrcoef(steady.T)[pairs].mean() > 0.6
    assert np.corrcoef(lively.T)[pairs].mean() < 0.3
