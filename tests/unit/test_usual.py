import numpy as np
import pytest

from mufuse.features.engine import FeatureFrame
from mufuse.features.usual import (
    KEEP,
    MINUTE_SERIES,
    NEEDED,
    USUAL_SERIES,
    Minute,
    MinuteFolder,
    progress,
    qualifies,
    usual_range,
    word,
)

T0 = 1_700_000_040.0  # a minute boundary


def _frame(t: float, **values: float | None) -> FeatureFrame:
    return FeatureFrame(t=t, values=values, z={})


def test_rmssd_has_no_usual_range_but_its_minutes_are_kept() -> None:
    # 039: from the forehead light it reads about 2.3 times the ECG value, so no comparison
    assert "rmssd_ms" not in USUAL_SERIES
    assert "rmssd_ms" in MINUTE_SERIES


def test_alpha_above_the_slope_has_the_usual_range_and_the_share_does_not() -> None:
    # 039: the compared alpha is alpha above the background slope; the share is kept per minute
    assert "alpha_above" in USUAL_SERIES
    assert "alpha_share" not in USUAL_SERIES
    assert "alpha_share" in MINUTE_SERIES


def test_a_minute_comes_out_when_the_next_one_begins() -> None:
    folder = MinuteFolder()
    out: list[Minute] = []
    for i in range(1, 60):  # seconds ending at T0+1 .. T0+59 belong to the minute starting at T0
        out += folder.add(_frame(T0 + i, alpha_share=0.2, hr_bpm=60.0 + (i >= 30)))
    assert out == []
    out += folder.add(_frame(T0 + 61.0, alpha_share=0.3))
    (m,) = out
    assert m.t == T0
    assert m.n_good == 59
    assert m.values["alpha_share"] == pytest.approx(0.2)
    assert m.values["hr_bpm"] == pytest.approx(61.0)


def test_seconds_without_a_forehead_spectrum_are_not_good() -> None:
    folder = MinuteFolder()
    for i in range(30):
        folder.add(_frame(T0 + i + 0.5, alpha_share=None, hr_bpm=60.0))
    (m,) = folder.flush()
    assert m.n_good == 0
    assert "alpha_share" not in m.values
    assert m.values["hr_bpm"] == 60.0


def _session(minutes: int, lo: float = 0.10, hi: float = 0.30) -> list[Minute]:
    values = np.linspace(lo, hi, minutes)
    return [
        Minute(t=T0 + 60 * i, n_good=60, values={"alpha_above": float(v)})
        for i, v in enumerate(values)
    ]


def test_a_session_qualifies_with_ten_clean_minutes() -> None:
    assert qualifies(_session(10))
    assert not qualifies(_session(9))
    assert not qualifies([Minute(t=T0, n_good=20, values={})] * 29)  # 580 clean seconds


def test_the_usual_is_ready_after_seven_sessions() -> None:
    sessions = [_session(20) for _ in range(NEEDED - 1)]
    assert usual_range(sessions) is None
    assert progress(sessions) == NEEDED - 1
    sessions.append(_session(20))
    rng = usual_range(sessions)
    assert rng is not None
    lo, hi = rng["alpha_above"]
    assert lo == pytest.approx(0.12, abs=0.005)
    assert hi == pytest.approx(0.28, abs=0.005)
    assert progress(sessions + sessions) == NEEDED


def test_only_the_last_fourteen_qualifying_sessions_count() -> None:
    old = [_session(20, 0.5, 0.6) for _ in range(5)]
    short = [_session(5, 0.9, 0.9)]
    recent = [_session(20) for _ in range(KEEP)]
    rng = usual_range(old + short + recent)
    assert rng is not None
    assert rng["alpha_above"][1] < 0.3


def test_minutes_with_few_clean_seconds_are_left_out_of_the_range() -> None:
    sessions = [_session(20) for _ in range(NEEDED)]
    for s in sessions:
        s.append(Minute(t=T0 + 9999, n_good=5, values={"alpha_above": 0.9}))
    rng = usual_range(sessions)
    assert rng is not None
    assert rng["alpha_above"][1] < 0.3


def test_words() -> None:
    assert word(0.35, (0.1, 0.3)) == "above"
    assert word(0.05, (0.1, 0.3)) == "below"
    assert word(0.2, (0.1, 0.3)) == "within"
    assert word(None, (0.1, 0.3)) is None
    assert word(0.2, None) is None
