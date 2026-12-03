import numpy as np

from mufuse.features.engine import SERIES, WITH_BASELINE
from mufuse.features.params import FEATURES_VERSION, PARAMS
from mufuse.features.spectrum import band_shares, pair_spectrum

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
    assert FEATURES_VERSION == "7"
    for name in ("delta_share", "gamma_share"):
        assert name in SERIES
        assert name not in WITH_BASELINE
    for sensor in ("af7", "af8"):
        for band in ("theta", "alpha", "beta"):
            assert f"{sensor}_{band}_share" in SERIES


def test_one_clean_second_at_1_hz_bins_splits_the_ears_bands_cleanly() -> None:
    # 037: the ears use 1 s spectra (256 samples): every band edge (4, 8, 13, 30 Hz) is a bin
    t = np.arange(PARAMS.ears_n) / 256.0
    freqs, psd = pair_spectrum(np.sin(2 * np.pi * 10.0 * t), 256.0)
    assert freqs[1] == 1.0
    s = band_shares(freqs, psd, PARAMS)
    assert s.alpha > 0.99
    assert abs(s.delta + s.theta + s.alpha + s.beta + s.gamma - 1.0) < 1e-12


def test_the_ears_coverage_is_a_series_without_a_baseline() -> None:
    assert "ears_coverage" in SERIES
    assert "ears_coverage" not in WITH_BASELINE


def test_alpha_above_the_slope_is_the_compared_alpha_and_the_share_is_not() -> None:
    # 039 (the owner's decision): it won on the eyes-closed effect and on reliability
    assert "alpha_above" in WITH_BASELINE
    assert "alpha_share" not in WITH_BASELINE
    assert "alpha_share" in SERIES
