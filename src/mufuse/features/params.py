"""Features v6: every constant the 003 features depend on, in one place.

The reasons are in `specs/003-eeg-ppg-features/README.md` (decisions 1-10). A change here that
changes a frame for the reference recording is a new features version.
"""

from __future__ import annotations

from dataclasses import dataclass

# 2: delta and gamma shares, per-sensor shares (015); 3: the ears and blood oxygen (018);
# 4: judged seconds a few ms apart still follow each other (035, a real headband's timing);
# 5: the ears from single clean seconds over the last 30 s, and how much of it they read (037);
# 6: rules v3 cleaning, the slope over 2-33 Hz from a minute of clean pairs with a gate, an alpha
# peak that is a true maximum, RMSSD in no comparison (039); 7: alpha above the background slope
# is the compared alpha measure, and every share is again of 2-40 Hz (039, the owner's decision)
FEATURES_VERSION = "7"


@dataclass(frozen=True)
class Params:
    version: str = FEATURES_VERSION

    # Spectrum (decisions 2-5)
    pair_n: int = 512  # two 1 s stretches at 256 Hz: 0.5 Hz bins
    spectrum_window_s: float = 8.0  # a frame's shares: the pairs that end in the last 8 s
    spectrum_min_pairs: int = 2
    # The ears (037): their contact is fragile, so clean seconds come one at a time. Every clean
    # second counts alone (1 s, 1 Hz bins, for the ears always), averaged over the last 30 s.
    ears_n: int = 256
    ears_window_s: float = 30.0
    ears_min_clean_s: int = 6  # clean seconds a number needs: an ear's own, or either ear's
    # 039: the slope and the alpha peak from a sensor's newest `fit_pairs` clean pairs (about a
    # minute of clean signal) that ended in the last `fit_max_s`, so blinks only delay them; the
    # most reliable choice on HEROIC rest (specs/039-analysis-v3)
    fit_pairs: int = 60
    fit_max_s: float = 300.0
    fit_hz: tuple[float, float] = (2.0, 33.0)  # 039: was 2-40; above 33 Hz is mostly muscle
    fit_min_r2: float = 0.8  # 039: a fit counts only when the line fits ...
    fit_min_exponent: float = 0.3  # ... and falls; flatter is muscle or noise, not EEG
    alpha_hz: tuple[float, float] = (7.0, 14.0)  # left out of the fit; where the peak is looked for
    peak_min_log10: float = 0.1
    share_hz: tuple[float, float] = (2.0, 40.0)  # every share is of this (015; 039 kept it)
    delta_hz: tuple[float, float] = (2.0, 4.0)  # 015: mostly eye movement at the forehead
    theta_hz: tuple[float, float] = (4.0, 8.0)
    alpha_band_hz: tuple[float, float] = (8.0, 13.0)
    beta_hz: tuple[float, float] = (13.0, 30.0)
    gamma_hz: tuple[float, float] = (30.0, 40.0)  # 015: closed at 40 Hz; mostly muscle here

    # Blink rate (decision 6)
    blink_window_s: float = 60.0

    # Pulse (decision 7)
    pulse_window_s: float = 10.0
    pulse_band_hz: tuple[float, float] = (0.6, 3.5)
    beat_min_s: float = 0.33  # 180 bpm
    beat_max_s: float = 1.5  # 40 bpm
    beat_off_median: float = 0.3
    rmssd_min_intervals: int = 5

    # Baseline (decision 8)
    baseline_window_s: float = 30 * 60.0
    baseline_min_n: int = 60
    mad_scale: float = 1.4826


PARAMS = Params()
