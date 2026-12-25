from __future__ import annotations

import numpy as np
import pytest

from mufuse.acquisition.timing import GAP_S, Retimer
from tests.brainflow_stamps import EEG, MOTION, OPTICS, deliver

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


# With the headset's counters -----------------------------------------------------------------

STREAMS = pytest.mark.parametrize("stream", [EEG, MOTION, OPTICS], ids=["eeg", "motion", "optics"])


@STREAMS
@pytest.mark.parametrize("jitter", [0.0, 0.03, 0.08])
@pytest.mark.parametrize("seconds", [0.2, 0.24, 0.25, 0.26, 0.28, 0.3, 0.5, 1.0, 1.9, 2.1, 2.5])
def test_a_gap_starts_at_the_first_lost_sample_and_is_as_long_as_the_loss(
    stream: tuple[float, int, tuple[int, ...]], jitter: float, seconds: float
) -> None:
    for seed in range(5):
        got = deliver(stream, 12.0, lost=(6.0, seconds), jitter=jitter, seed=seed)
        retimer = Retimer(stream[0])
        out = retimer.retime(got.stamps, got.packages)
        steps, true = np.diff(out), np.diff(got.taken)
        edge = int(np.argmax(true))
        assert steps[edge] == pytest.approx(true[edge], abs=1e-6)  # nothing left to chance
        gaps = [edge] if true[edge] > GAP_S + 1e-6 else []
        assert np.flatnonzero(steps > GAP_S).tolist() == gaps
        assert np.all(steps > 0)
        # The clock before and after the gap is equally far from the headset's own.
        lag = out - got.taken
        assert np.ptp(lag[got.taken > got.taken[0] + 3]) < 0.02 + jitter
        assert retimer.lost_subpackets * stream[1] == round((true[edge] * stream[0]) - 1)


@STREAMS
@pytest.mark.parametrize("seconds", [0.5, 1.0, 2.0, 2.8])
def test_a_late_burst_with_nothing_lost_is_not_a_gap(
    stream: tuple[float, int, tuple[int, ...]], seconds: float
) -> None:
    got = deliver(stream, 14.0, late=(6.0, seconds))
    out = Retimer(stream[0]).retime(got.stamps, got.packages)
    assert np.diff(got.taken).max() < GAP_S
    assert np.diff(out).max() < 2 / stream[0]
    assert np.ptp((out - got.taken)[got.taken > got.taken[0] + 3]) < 0.1
    # Without the counters the same burst reads as a gap.
    assert np.diff(Retimer(stream[0]).retime(got.stamps)).max() > GAP_S


@STREAMS
def test_the_counters_change_nothing_while_nothing_is_lost(
    stream: tuple[float, int, tuple[int, ...]],
) -> None:
    got = deliver(stream, 30.0, jitter=0.08)
    np.testing.assert_array_equal(
        Retimer(stream[0]).retime(got.stamps, got.packages), Retimer(stream[0]).retime(got.stamps)
    )


@STREAMS
def test_the_clock_does_not_depend_on_how_it_was_read(
    stream: tuple[float, int, tuple[int, ...]],
) -> None:
    got = deliver(stream, 12.0, lost=(4.0, 1.3), late=(8.0, 0.8))
    whole = Retimer(stream[0]).retime(got.stamps, got.packages)
    retimer = Retimer(stream[0])
    parts = [
        retimer.retime(got.stamps[i : i + 1], got.packages[i : i + 1])
        for i in range(got.stamps.size)
    ]
    np.testing.assert_array_equal(np.concatenate(parts), whole)


def test_numbers_that_are_not_counters_are_soon_ignored() -> None:
    """If BrainFlow or the firmware changes what they mean, the arrivals take over again."""
    got = deliver(EEG, 20.0)
    noise = np.random.default_rng(3).integers(0, 2**24, got.stamps.size // 2).repeat(2)
    out = Retimer(RATE).retime(got.stamps, noise.astype(np.float64))
    assert np.all(np.diff(out) > 0)
    assert np.diff(out)[256 * 6 :].max() <= GAP_S
    assert np.abs(out - got.stamps)[256 * 10 :].max() < 0.1


def test_a_pause_the_counters_do_not_show_still_becomes_a_gap() -> None:
    got = deliver(EEG, 12.0)
    stamps = got.stamps + np.where(np.arange(got.stamps.size) >= 1536, 1.0, 0.0)
    out = Retimer(RATE).retime(stamps, got.packages)
    assert np.count_nonzero(np.diff(out) > GAP_S) == 1
    assert abs(out[-1] - stamps[-1]) < 0.1


def test_unreadable_numbers_leave_the_arrivals() -> None:
    got = deliver(EEG, 12.0, lost=(6.0, 1.0))
    packages = np.full(got.packages.shape, np.nan)
    np.testing.assert_array_equal(
        Retimer(RATE).retime(got.stamps, packages), Retimer(RATE).retime(got.stamps)
    )
