from __future__ import annotations

import numpy as np
import pytest

from mufuse.acquisition.timing import Retimer

RATE = 256.0
PERIOD = 1 / RATE
RNG = np.random.default_rng(1)


def _bursty_host_ts(n: int, t0: float = 1000.0, per_packet: int = 2) -> np.ndarray:
    """Arrival-time stamps like BrainFlow's: samples in one packet share a time, plus jitter."""
    true = t0 + np.arange(n) * PERIOD
    packet_time = true[per_packet - 1 :: per_packet].repeat(per_packet)[:n]
    return packet_time + RNG.uniform(0, 0.03, size=n).repeat(1)


def test_keeps_every_sample_and_is_strictly_increasing() -> None:
    host = _bursty_host_ts(2048)
    out = Retimer(RATE).retime(host)
    assert out.size == host.size
    assert np.all(np.diff(out) > 0)


def test_spacing_is_close_to_nominal_despite_jitter() -> None:
    out = Retimer(RATE).retime(_bursty_host_ts(5120))
    spacing = np.diff(out)
    assert np.median(spacing) == pytest.approx(PERIOD, rel=0.01)
    assert spacing.min() >= 0.5 * PERIOD


def test_tracks_host_clock_without_drifting_away() -> None:
    host = _bursty_host_ts(256 * 60)  # one minute
    out = Retimer(RATE).retime(host)
    assert abs(out[-1] - host[-1]) < 0.05


def test_tracks_a_device_running_slightly_fast() -> None:
    fast = 1000.0 + np.arange(256 * 60) / 256.5  # device clock 0.2% fast vs nominal
    out = Retimer(RATE).retime(fast)
    assert abs(out[-1] - fast[-1]) < 0.01


def test_reanchors_if_many_small_delays_add_up() -> None:
    host = 1000.0 + np.arange(600, dtype=np.float64) * 0.125
    out = Retimer(RATE).retime(host)
    assert np.max(host - out) <= 0.25 + PERIOD
    assert np.any(np.diff(out) > 0.25)


def test_recovery_from_an_older_stamp_is_not_a_gap() -> None:
    host = np.array([1000.0, 999.69, 1000.01, 1000.27])
    timer = Retimer(RATE)
    out = np.concatenate([timer.retime(host[:2]), timer.retime(host[2:])])
    assert np.all(np.diff(out) > 0)
    assert np.flatnonzero(np.diff(out) > 0.25).tolist() == [2]


def test_real_gap_is_preserved() -> None:
    segments = [1000 + np.arange(256) * PERIOD, 1003 + np.arange(256) * PERIOD]
    host = np.concatenate(segments).astype(np.float64)
    out = Retimer(RATE).retime(host)
    assert np.max(np.diff(out)) > 1.9


@pytest.mark.parametrize("rate", [52.0, 64.0, RATE])
def test_arrival_gap_survives_a_packet_boundary(rate: float) -> None:
    t0 = 1_700_000_000.0
    host = t0 + np.array([0.0, 0.0, 0.251, 0.251, 0.501])
    retimer = Retimer(rate)
    out = np.concatenate([retimer.retime(host[:2]), retimer.retime(host[2:])])
    np.testing.assert_array_equal(out, Retimer(rate).retime(host))
    assert out.size == host.size
    assert np.all(np.diff(out) > 0)
    # Only the 251 ms pause is a gap. Exactly 250 ms is within the limit.
    assert np.flatnonzero(np.diff(out) > 0.25).tolist() == [1]


def test_gap_is_measured_between_arrivals_not_from_the_next_expected_sample() -> None:
    host = np.array([0.0, 0.251])
    np.testing.assert_array_equal(Retimer(RATE).retime(host), host)


def test_a_gap_on_a_relative_clock_stays_above_the_limit_after_subtraction() -> None:
    ts = Retimer(RATE).retime(np.array([0.18, 0.18, 0.431]))
    assert ts[2] - ts[1] > 0.25


def test_state_carries_across_calls() -> None:
    host = _bursty_host_ts(1024)
    whole = Retimer(RATE).retime(host)
    retimer = Retimer(RATE)
    parts = np.concatenate([retimer.retime(host[:300]), retimer.retime(host[300:])])
    np.testing.assert_allclose(parts, whole)


def test_empty_input() -> None:
    assert Retimer(RATE).retime(np.empty(0)).size == 0
