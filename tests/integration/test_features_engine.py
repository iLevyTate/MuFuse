"""Feature frames from the simulated headband (003): what the gate checks in CI."""

from __future__ import annotations

from dataclasses import replace
from pathlib import Path

import numpy as np
import pytest

from mufuse.acquisition.simulated import Wearer
from mufuse.acquisition.types import Chunk, StreamKind
from mufuse.features.engine import SERIES, WITH_BASELINE, FeatureEngine, FeatureFrame, extract
from mufuse.features.params import FEATURES_VERSION
from mufuse.quality.rules import RULES_VERSION
from mufuse.recording.reader import LoadedSession
from tests.conftest import QUICK, FakeClock, rehearse

RESTING = replace(QUICK, resting=True)


def _live(
    wearer: Wearer, seconds: float, seed: int = 0
) -> tuple[list[FeatureFrame], list[list[Chunk]]]:
    reads = rehearse(wearer, FakeClock(), seconds, seed=seed)
    engine = FeatureEngine()
    frames = [f for read in reads for f in engine.feed(read)]
    return frames + engine.finish(), reads


def _values(frames: list[FeatureFrame], name: str) -> np.ndarray:
    return np.array([f.values[name] for f in frames if f.values[name] is not None])


@pytest.mark.parametrize(("exponent", "bpm"), [(1.0, 55.0), (1.5, 72.0), (2.0, 100.0)])
def test_the_exponent_and_the_heart_rate_of_the_wearer_are_found(
    exponent: float, bpm: float
) -> None:
    frames, _ = _live(replace(RESTING, exponent=exponent, heart_bpm=bpm), 150.0)
    found = _values(frames, "exponent")
    assert found.size > 70
    assert np.median(found) == pytest.approx(exponent, abs=0.1)
    hr = _values(frames, "hr_bpm")
    assert hr.size > 70
    assert np.abs(hr - bpm).max() <= 3.0  # the ROADMAP gate, against the simulator's truth


def test_the_slope_and_the_alpha_peak_wait_for_a_minute_of_clean_pairs() -> None:
    # 039: from the newest 60 clean pairs, so a minute of clean signal; shares come at once
    frames, _ = _live(RESTING, 100.0)
    t0 = frames[0].t - 1.0
    first = next(f for f in frames if f.values["exponent"] is not None)
    assert first.t - t0 >= 60.0
    assert all(f.values["alpha_hz"] is None for f in frames if f.t < first.t)
    shares = next(f for f in frames if f.values["alpha_share"] is not None)
    assert shares.t - t0 < 15.0


def test_the_alpha_bursts_show_as_a_10_hz_peak() -> None:
    frames, _ = _live(RESTING, 150.0)
    hz = _values(frames, "alpha_hz")
    assert hz.size > 30
    assert np.median(hz) == pytest.approx(10.0, abs=0.5)
    assert not np.isin(hz, (7.0, 14.0)).any()  # never on the band's edge


def test_a_refused_fit_leaves_the_slope_out_and_the_shares_in(
    monkeypatch: pytest.MonkeyPatch,
) -> None:
    monkeypatch.setattr("mufuse.features.engine.usable", lambda fit, p: False)
    frames, _ = _live(RESTING, 100.0)
    late = [f for f in frames if f.t - frames[0].t > 80]
    assert late
    for f in late:
        assert (f.values["exponent"], f.values["af7_exponent"], f.values["alpha_hz"]) == (
            None,
            None,
            None,
        )
        assert f.values["fit_r2"] is not None  # how well the refused line fitted still shows
        assert f.values["alpha_share"] is not None


def test_quiet_muscle_under_one_sensor_leaves_only_that_sensor_out() -> None:
    # 039: rules v3 mark the sensor's shape; the other one still counts alone
    frames, _ = _live(replace(RESTING, muscle=((0.0, 200.0, "AF7"),)), 100.0)
    late = [f for f in frames if f.t - frames[0].t > 15]
    assert all(f.values["af7_alpha_share"] is None for f in late)
    assert all(f.values["af8_alpha_share"] is not None for f in late)
    assert [f.values["alpha_share"] for f in late] == [f.values["af8_alpha_share"] for f in late]
    assert _values(frames, "af7_exponent").size == 0
    assert np.allclose(_values(frames, "exponent"), _values(frames, "af8_exponent"))


def test_rmssd_is_measured_but_never_compared() -> None:
    # 039: from the forehead light it reads about 2.3 times the ECG value (Ravi's data)
    assert "rmssd_ms" in SERIES
    assert "rmssd_ms" not in WITH_BASELINE
    frames, _ = _live(RESTING, 30.0)
    assert _values(frames, "rmssd_ms").size > 0
    assert all("rmssd_ms" not in f.z for f in frames)


def test_every_frame_carries_the_versions_that_made_it() -> None:
    frames, _ = _live(RESTING, 10.0)
    assert frames
    assert {(f.features, f.rules) for f in frames} == {(FEATURES_VERSION, RULES_VERSION)}


def test_a_lifted_forehead_sensor_is_left_out_and_the_other_still_counts() -> None:
    frames, _ = _live(replace(RESTING, lifted=((0.0, 200.0, "AF7"),)), 100.0)
    assert _values(frames, "af7_exponent").size == 0
    assert _values(frames, "af8_exponent").size > 20
    assert _values(frames, "exponent").size > 20


def test_the_ears_never_change_the_forehead_measures() -> None:
    plain, _ = _live(RESTING, 40.0)
    ears_off, _ = _live(replace(RESTING, lifted=((0.0, 60.0, "TP9"), (0.0, 60.0, "TP10"))), 40.0)
    for name in ("exponent", "alpha_share", "theta_share", "beta_share"):
        assert [f.values[name] for f in plain] == [f.values[name] for f in ears_off]


def test_clean_ear_seconds_are_counted_as_their_own_measures() -> None:
    # 018: the ears count in the seconds they read clean, as measures of their own
    frames, _ = _live(RESTING, 40.0)
    assert _values(frames, "ears_alpha_share").size > 20
    assert _values(frames, "tp9_alpha_share").size > 20
    assert _values(frames, "tp10_alpha_share").size > 20
    assert _values(frames, "ears_exponent").size > 20


def test_ears_without_contact_give_no_ear_numbers() -> None:
    off, _ = _live(replace(RESTING, lifted=((0.0, 60.0, "TP9"), (0.0, 60.0, "TP10"))), 40.0)
    assert _values(off, "ears_alpha_share").size == 0
    one, _ = _live(replace(RESTING, lifted=((0.0, 60.0, "TP9"),)), 40.0)
    assert _values(one, "tp9_alpha_share").size == 0
    assert _values(one, "tp10_alpha_share").size > 20
    assert _values(one, "ears_alpha_share").size > 20  # the other ear still counts


def _scattered_ears(seconds: float) -> Wearer:
    """TP9 off the skin for three seconds, then TP10 for three, and so on. An ear grades good for
    three seconds in a row and counts only in the third (002 holds contact for three), so one ear
    or the other reads clean in one second of every three, never two seconds in a row."""
    spans: list[tuple[float, float, str]] = []
    for k in range(int(seconds // 6) + 1):
        spans += [(6.0 * k, 6.0 * k + 3, "TP9"), (6.0 * k + 3, 6.0 * k + 6, "TP10")]
    return replace(RESTING, lifted=tuple(spans))


FOREHEAD_SERIES = (
    "exponent",
    "theta_share",
    "alpha_share",
    "beta_share",
    "delta_share",
    "gamma_share",
    "alpha_hz",
    "alpha_height",
    "fit_r2",
    "af7_exponent",
    "af8_exponent",
    *(f"{s}_{b}_share" for s in ("af7", "af8") for b in ("theta", "alpha", "beta")),
)


def test_scattered_clean_ear_seconds_add_up_over_half_a_minute() -> None:
    # 037: single clean seconds count for the ears (1 s spectra), averaged over the last 30 s
    frames, _ = _live(_scattered_ears(90.0), 90.0)
    t0 = frames[0].t - 1.0
    later = [f for f in frames if f.t - t0 >= 35.0]
    assert later
    assert all(f.values["ears_alpha_share"] is not None for f in later)
    assert all(f.values["ears_theta_share"] is not None for f in later)
    coverage = np.array([f.values["ears_coverage"] for f in later], dtype=float)
    assert np.all(np.abs(coverage - 1 / 3) < 0.04)
    assert np.median(_values(later, "ears_exponent")) == pytest.approx(1.5, abs=0.15)
    # each ear alone reads clean in 5 of the last 30 s, under the 6 a number of its own needs
    assert _values(frames, "tp9_alpha_share").size == 0


def test_the_ears_coverage_is_the_share_of_the_last_30_s_with_a_clean_ear() -> None:
    frames, _ = _live(RESTING, 50.0)
    assert all(0.0 <= (f.values["ears_coverage"] or 0.0) <= 1.0 for f in frames)
    assert frames[-1].values["ears_coverage"] == pytest.approx(1.0, abs=0.04)
    off, _ = _live(replace(RESTING, lifted=((0.0, 60.0, "TP9"), (0.0, 60.0, "TP10"))), 40.0)
    assert {f.values["ears_coverage"] for f in off} == {0.0}


def test_too_little_clean_ear_signal_gives_no_ear_numbers() -> None:
    # 037: under 6 clean seconds in the last 30 s, nothing is made up
    lifted = ((0.0, 23.0, "TP9"), (0.0, 60.0, "TP10"))  # TP9 clean from second 25 (the hold)
    frames, _ = _live(replace(RESTING, lifted=lifted), 40.0)
    t0 = frames[0].t - 1.0
    early = [f for f in frames if f.t - t0 <= 29.0]
    assert all(f.values["ears_alpha_share"] is None for f in early)
    assert _values([f for f in frames if f.t - t0 >= 33.0], "ears_alpha_share").size > 3


def test_scattered_ears_never_change_the_forehead_measures() -> None:
    plain, _ = _live(RESTING, 60.0)
    scattered, _ = _live(_scattered_ears(60.0), 60.0)
    assert len(plain) == len(scattered)
    for name in FOREHEAD_SERIES:
        assert [f.values[name] for f in plain] == [f.values[name] for f in scattered], name


def test_each_frame_carries_the_ears_of_its_own_second_alone() -> None:
    # 037: for timed comparisons (Try it's eyes closed vs open), the ears of this second only
    frames, _ = _live(_scattered_ears(40.0), 40.0)
    t0 = frames[0].t - 1.0
    later = [f for f in frames if f.t - t0 >= 10.0]
    alone = [f for f in later if f.ears_now]
    assert 0.25 < len(alone) / len(later) < 0.42  # one second in three
    assert all(set(f.ears_now) == {"theta", "alpha", "beta"} for f in alone)
    assert all(0.0 < f.ears_now["alpha"] < 1.0 for f in alone)


def test_blood_oxygen_reaches_the_frames_after_its_baseline() -> None:
    # 018: the live estimate (fnirs/live.py) is a series of the frames, Experimental
    frames, _ = _live(replace(RESTING, hemo=((60.0, 80.0, 0.5),)), 90.0)
    t0 = frames[0].t - 1.0
    early = [f for f in frames if f.t - t0 < 25.0]
    assert all(f.values["hbo_far"] is None for f in early)
    before = [
        v for f in frames if 50.0 <= f.t - t0 < 60.0 and (v := f.values["hbo_far"]) is not None
    ]
    during = [
        v for f in frames if 62.0 <= f.t - t0 < 68.0 and (v := f.values["hbo_far"]) is not None
    ]
    assert before
    assert during
    assert np.mean(during) - np.mean(before) > 0.1
    assert _values(frames, "hbo_near").size > 30


def test_no_heart_rate_while_the_head_moves() -> None:
    frames, _ = _live(replace(RESTING, turns=((20.0, 40.0),)), 50.0)
    moving = [f for f in frames if 20.0 < f.t - frames[0].t + 1.0 < 40.0]
    assert moving
    assert all(f.values["hr_bpm"] is None for f in moving)


def test_blinks_are_counted_per_minute_once_a_minute_is_judged() -> None:
    every_4_s = tuple((float(t), t + 0.5) for t in range(5, 100, 4))  # one blink each
    frames, _ = _live(replace(RESTING, blinks=every_4_s), 100.0)
    rate = _values(frames, "blinks_per_min")
    assert rate.size > 0
    assert np.median(rate) == pytest.approx(15.0, abs=2.0)
    assert all(f.values["blinks_per_min"] is None for f in frames[:55])


def test_z_scores_start_once_the_baseline_holds_a_minute_of_values() -> None:
    frames, _ = _live(RESTING, 100.0)
    with_z = [f for f in frames if f.z["alpha_above"] is not None]
    assert with_z
    assert with_z[0].t - frames[0].t >= 59.0
    assert (
        abs(float(np.median([z for f in with_z if (z := f.z["alpha_above"]) is not None]))) < 2.0
    )  # a steady wearer
    assert all("alpha_share" not in f.z for f in frames)  # 039: shown, never compared


def _session(reads: list[list[Chunk]], tmp_path: Path) -> LoadedSession:
    streams: dict[StreamKind, tuple[np.ndarray, np.ndarray]] = {}
    for kind in StreamKind:
        parts = [c for read in reads for c in read if c.kind is kind]
        streams[kind] = (
            np.concatenate([c.timestamps for c in parts]),
            np.vstack([c.data for c in parts]),
        )
    return LoadedSession(path=tmp_path, manifest={}, streams=streams, markers=[], gaps=[])


def test_live_frames_equal_the_recording_replayed(tmp_path: Path) -> None:
    live, reads = _live(replace(RESTING, blinks=((30.0, 40.0),), turns=((50.0, 55.0),)), 80.0)
    replayed = extract(_session(reads, tmp_path))
    assert replayed == live


def test_every_frame_also_carries_movement_marks_battery_and_deoxygenated_blood() -> None:
    # 023: all the data, every second
    frames, _ = _live(replace(RESTING, turns=((30.0, 40.0),), hemo=((60.0, 80.0, 0.5),)), 90.0)
    t0 = frames[0].t - 1.0
    still = [f for f in frames if 10 <= f.t - t0 < 25]
    turning = [f for f in frames if 32 <= f.t - t0 < 38]
    assert all(f.values["moving"] == 0.0 for f in still)
    assert all(f.values["moving"] == 1.0 for f in turning)
    assert np.median(_values(turning, "gyro_dps")) > np.median(_values(still, "gyro_dps"))
    assert all(f.values["acc_g"] is not None for f in still)
    assert all(f.values["eye_mark"] in (0.0, 1.0, None) for f in frames)
    assert all(f.values["tension_mark"] in (0.0, 1.0, None) for f in frames)
    assert _values(frames, "battery_pct").size > 80
    assert _values(frames, "hbr_far").size > 30
    assert _values(frames, "hbr_near").size > 30


def test_a_headbands_uneven_sample_timing_still_gives_the_rhythms(tmp_path: Path) -> None:
    """Real samples come about every 3.9 ms with jitter (257.7 Hz here), not exactly 1/256 s: one
    judged second's end and the next one's start then differ by a few ms. They still follow each
    other, so the rhythms are measured (the owner's first sitting, 2026-12-02)."""
    _, reads = _live(RESTING, 90.0)
    session = _session(reads, tmp_path)
    t, x = session.streams[StreamKind.EEG]
    rng = np.random.default_rng(3)
    steps = np.clip(1 / 257.7 + rng.normal(0, 0.0003, t.size - 1), 0.002, 0.006)
    session.streams[StreamKind.EEG] = (t[0] + np.concatenate([[0.0], np.cumsum(steps)]), x)
    frames = extract(session)
    later = [f for f in frames if f.t - frames[0].t > 20]
    shared = [f for f in later if f.values["alpha_share"] is not None]
    assert len(shared) > 0.8 * len(later)


def test_alpha_above_the_slope_comes_with_the_shares_and_rises_with_alpha() -> None:
    # 039: from the same 8 s as the shares, so it follows the eyes; the simulator's alpha
    # bursts wax and wane over 20 s
    frames, _ = _live(RESTING, 80.0)
    both = [f for f in frames if f.values["alpha_share"] is not None]
    assert both
    assert all(f.values["alpha_above"] is not None for f in both)
    above = np.array([f.values["alpha_above"] for f in both], dtype=float)
    share = np.array([f.values["alpha_share"] for f in both], dtype=float)
    assert above.max() > 0.2  # alpha bursts stand well above the background
    assert np.corrcoef(above, share)[0, 1] > 0.8
