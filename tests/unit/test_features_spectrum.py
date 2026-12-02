"""The forehead spectrum: aperiodic exponent, alpha peak and band shares (003 decisions 2-5)."""

from __future__ import annotations

import numpy as np
import pytest

from mufuse.features.params import PARAMS
from mufuse.features.spectrum import (
    AperiodicFit,
    alpha_above,
    alpha_peak,
    band_shares,
    fit_aperiodic,
    pair_spectrum,
    usable,
)

FS = 256.0


def _power_law(exponent: float, alpha_gain: float = 1.0) -> tuple[np.ndarray, np.ndarray]:
    freqs = np.arange(0.0, 128.5, 0.5)
    psd = np.zeros_like(freqs)
    psd[1:] = 100.0 * freqs[1:] ** -exponent
    psd *= 1 + (alpha_gain - 1) * np.exp(-0.5 * ((freqs - 10.0) / 0.7) ** 2)
    return freqs, psd


@pytest.mark.parametrize("exponent", [0.8, 1.5, 2.2])
def test_the_exponent_of_a_clean_power_law_is_recovered(exponent: float) -> None:
    fit = fit_aperiodic(*_power_law(exponent))
    assert fit is not None
    assert fit.exponent == pytest.approx(exponent, abs=1e-6)
    assert fit.r2 == pytest.approx(1.0)


def test_an_alpha_peak_does_not_bend_the_line() -> None:
    fit = fit_aperiodic(*_power_law(1.5, alpha_gain=6.0))
    assert fit is not None
    assert fit.exponent == pytest.approx(1.5, abs=1e-3)


def test_the_alpha_peak_is_found_where_it_stands_above_the_line() -> None:
    freqs, psd = _power_law(1.5, alpha_gain=4.0)
    fit = fit_aperiodic(freqs, psd)
    assert fit is not None
    peak = alpha_peak(freqs, psd, fit)
    assert peak is not None
    assert peak.hz == pytest.approx(10.0)
    assert peak.height == pytest.approx(np.log10(4.0), abs=1e-3)


def test_the_peak_is_refined_between_bins() -> None:
    freqs = np.arange(0.0, 128.5, 0.5)
    psd = np.zeros_like(freqs)
    psd[1:] = 100.0 * freqs[1:] ** -1.5
    psd *= 1 + 3.0 * np.exp(-0.5 * ((freqs - 10.2) / 0.8) ** 2)
    fit = fit_aperiodic(freqs, psd)
    assert fit is not None
    peak = alpha_peak(freqs, psd, fit)
    assert peak is not None
    assert peak.hz == pytest.approx(10.2, abs=0.05)  # not 10.0, the nearest bin


def test_a_rise_to_the_band_edge_is_not_a_peak() -> None:
    # 039: a misfitting line leaves its largest residual on the edge; that is not alpha
    freqs, psd = _power_law(1.5)
    rising = psd * np.where(freqs >= 7, 10 ** (0.05 * (freqs - 7)), 1.0)
    fit = fit_aperiodic(freqs, psd)
    assert fit is not None
    assert alpha_peak(freqs, rising, fit) is None
    falling = psd * np.where(freqs <= 14, 10 ** (0.05 * (14 - freqs)), 1.0)
    assert alpha_peak(freqs, falling, fit) is None


def test_no_peak_is_a_normal_answer() -> None:
    freqs, psd = _power_law(1.5, alpha_gain=1.1)  # under the 0.1 log10 limit
    fit = fit_aperiodic(freqs, psd)
    assert fit is not None
    assert alpha_peak(freqs, psd, fit) is None


def test_a_flat_or_empty_spectrum_has_no_fit() -> None:
    freqs = np.arange(0.0, 128.5, 0.5)
    assert fit_aperiodic(freqs, np.zeros_like(freqs)) is None


def test_every_share_is_of_2_to_40_hz() -> None:
    # 039 tried 4-30 Hz for theta, alpha and beta; it was less reliable and was not adopted
    assert PARAMS.share_hz == (2.0, 40.0)
    freqs = np.arange(0.0, 128.5, 0.5)
    psd = np.where((freqs >= 2) & (freqs <= 40), 1.0, 0.0)
    shares = band_shares(freqs, psd)
    assert shares.theta == pytest.approx(8 / 77, abs=1e-9)  # 4-8 Hz: 8 bins of 77 in 2-40 Hz
    assert shares.alpha == pytest.approx(10 / 77, abs=1e-9)  # 8-13 Hz
    assert shares.beta == pytest.approx(34 / 77, abs=1e-9)  # 13-30 Hz
    assert shares.delta == pytest.approx(4 / 77, abs=1e-9)
    assert shares.gamma == pytest.approx(21 / 77, abs=1e-9)


def test_alpha_above_the_line_is_the_mean_rise_over_8_to_13_hz() -> None:
    # 039: how far alpha stands above the background slope, peak or no peak
    freqs, flat = _power_law(1.5)
    fit = fit_aperiodic(freqs, flat)
    assert fit is not None
    assert alpha_above(freqs, flat, fit) == pytest.approx(0.0, abs=1e-9)
    lifted = flat * np.where((freqs >= 8) & (freqs < 13), 2.0, 1.0)
    assert alpha_above(freqs, lifted, fit) == pytest.approx(np.log10(2.0), abs=1e-9)


def test_alpha_above_the_line_ignores_muscle_above_33_hz_that_a_share_feels() -> None:
    freqs, psd = _power_law(1.5, alpha_gain=3.0)
    fit = fit_aperiodic(freqs, psd)
    assert fit is not None
    louder = psd * np.where(freqs > 33, 20.0, 1.0)  # muscle: outside the fit and the band
    fit_louder = fit_aperiodic(freqs, louder)
    assert fit_louder is not None
    assert alpha_above(freqs, louder, fit_louder) == pytest.approx(
        alpha_above(freqs, psd, fit), abs=1e-9
    )
    assert band_shares(freqs, louder).alpha < band_shares(freqs, psd).alpha  # a share falls


def test_the_fit_range_is_2_to_33_hz() -> None:
    assert PARAMS.fit_hz == (2.0, 33.0)
    assert (PARAMS.fit_pairs, PARAMS.fit_max_s) == (60, 300.0)
    freqs, psd = _power_law(1.5)
    louder = psd * np.where((freqs > 33) | (freqs < 2), 50.0, 1.0)  # muscle above, drift below
    fit = fit_aperiodic(freqs, louder)
    assert fit is not None
    assert fit.exponent == pytest.approx(1.5, abs=1e-6)


def test_a_fit_counts_only_when_it_is_good_and_steep_enough() -> None:
    assert (PARAMS.fit_min_r2, PARAMS.fit_min_exponent) == (0.8, 0.3)
    assert usable(AperiodicFit(exponent=1.2, offset=1.0, r2=0.95))
    assert not usable(AperiodicFit(exponent=1.2, offset=1.0, r2=0.7))  # a poor line
    assert not usable(AperiodicFit(exponent=0.3, offset=1.0, r2=0.95))  # implausibly flat
    assert not usable(AperiodicFit(exponent=-0.4, offset=1.0, r2=0.95))


def test_the_pair_spectrum_of_a_10_hz_sine_peaks_at_10_hz() -> None:
    t = np.arange(512) / FS
    freqs, psd = pair_spectrum(20.0 * np.sin(2 * np.pi * 10.0 * t), FS)
    assert freqs[1] - freqs[0] == pytest.approx(0.5)
    assert freqs[int(np.argmax(psd))] == pytest.approx(10.0)


def test_white_noise_has_an_exponent_near_zero() -> None:
    rng = np.random.default_rng(0)
    spectra = [pair_spectrum(rng.standard_normal(512), FS)[1] for _ in range(40)]
    freqs = pair_spectrum(np.zeros(512), FS)[0]
    fit = fit_aperiodic(freqs, np.mean(spectra, axis=0))
    assert isinstance(fit, AperiodicFit)
    assert abs(fit.exponent) < 0.15
