import numpy as np

from mufuse.features.engine import SERIES, WITH_BASELINE
from mufuse.features.params import FEATURES_VERSION, PARAMS
from mufuse.features.spectrum import band_shares

FREQS = np.arange(0, 128.5, 0.5)


def test_the_five_shares_split_2_to_40_hz_exactly() -> None:
    psd = 1.0 / np.maximum(FREQS, 0.5)
    s = band_shares(FREQS, psd, PARAMS)
    assert abs(s.delta + s.theta + s.alpha + s.beta + s.gamma - 1.0) < 1e-12


def test_a_10_hz_rhythm_lands_in_alpha() -> None:
    psd = np.where(np.abs(FREQS - 10) < 0.6, 100.0, 1.0)
    s = band_shares(FREQS, psd, PARAMS)
    assert s.alpha > max(s.delta, s.theta, s.beta, s.gamma)


def test_power_at_exactly_40_hz_is_gamma() -> None:
    psd = np.where(FREQS == 40.0, 1.0, 0.0)
    assert band_shares(FREQS, psd, PARAMS).gamma == 1.0


def test_delta_and_gamma_are_frame_series_without_a_baseline() -> None:
    assert FEATURES_VERSION == "3"
    for name in ("delta_share", "gamma_share"):
        assert name in SERIES
        assert name not in WITH_BASELINE
    for sensor in ("af7", "af8"):
        for band in ("theta", "alpha", "beta"):
            assert f"{sensor}_{band}_share" in SERIES
