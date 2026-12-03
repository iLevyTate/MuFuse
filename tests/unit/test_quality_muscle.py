"""Rules v3 (039): each forehead sensor its own muscle mark, and the spectral-shape test."""

from __future__ import annotations

import numpy as np
import pytest

from mufuse.acquisition.types import Chunk, FloatArray
from mufuse.quality.answer import QualityAnswer
from mufuse.quality.engine import QualityEngine
from mufuse.quality.rules import RULES, RULES_V2, RULES_VERSION, Rules
from mufuse.quality.tension import ShapeTracker, local_exponent
from tests.conftest import eeg_chunk, motion_chunk

FS = 256


def pink(n: int, exponent: float, seed: int, scale: float = 10.0) -> FloatArray:
    """`n` samples whose power falls as f^-exponent: shaped white noise, as EEG falls."""
    rng = np.random.default_rng(seed)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    hz = np.fft.rfftfreq(n, 1 / FS)
    spectrum[1:] *= hz[1:] ** (-exponent / 2)
    spectrum[0] = 0
    x = np.fft.irfft(spectrum, n)
    return scale * x / x.std()


def white(n: int, seed: int, scale: float = 4.0) -> FloatArray:
    return scale * np.random.default_rng(seed).standard_normal(n)


def hump(n: int, seed: int, rms: float = 3.0) -> FloatArray:
    """Muscle as a dry forehead sensor can show it: quiet, power rising from 15 to 45 Hz."""
    rng = np.random.default_rng(seed)
    spectrum = np.fft.rfft(rng.standard_normal(n))
    hz = np.fft.rfftfreq(n, 1 / FS)
    spectrum *= np.where((hz >= 12) & (hz <= 45), hz / 15, 0.0)
    x = np.fft.irfft(spectrum, n)
    return rms * x / x.std()


def _judge(af7: FloatArray, af8: FloatArray, rules: Rules = RULES) -> tuple[QualityAnswer, ...]:
    n = af7.size
    ears = pink(n, 1.5, 7)
    eeg = np.column_stack([ears, af7, af8, pink(n, 1.5, 8)])
    motion = np.zeros((n * 52 // FS, 6))
    engine = QualityEngine(rules)
    chunks: list[Chunk] = [eeg_chunk(eeg, 100.0), motion_chunk(motion, 100.0)]
    return engine.feed(chunks).answers + engine.finish().answers


def test_the_rules_are_version_3() -> None:
    assert RULES_VERSION == "3"
    assert (RULES.per_sensor, RULES.shape) == (True, True)
    assert RULES.shape_band_hz == (15.0, 30.0)
    assert RULES.shape_limit == 0.3
    assert (RULES.shape_n, RULES.shape_min) == (60, 10)
    assert (RULES_V2.version, RULES_V2.per_sensor, RULES_V2.shape) == ("2", False, False)


def test_the_local_exponent_reads_the_slope() -> None:
    hz = np.arange(15.0, 31.0)
    assert local_exponent(hz, hz**-1.5) == pytest.approx(1.5)
    assert local_exponent(hz, np.ones_like(hz)) == pytest.approx(0.0)
    assert local_exponent(hz, hz**0.5) == pytest.approx(-0.5)


def test_shape_is_unavailable_until_enough_stretches_then_judged() -> None:
    tracker = ShapeTracker()
    x = pink(30 * FS, 1.5, 1)
    marks = [tracker.judge(x[i * FS : (i + 1) * FS], True) for i in range(30)]
    assert {m for m, _ in marks[: RULES.shape_min - 1]} == {"unavailable"}
    assert {m for m, _ in marks[RULES.shape_min - 1 :]} == {"no"}
    slope = marks[-1][1]
    assert slope is not None
    assert slope == pytest.approx(1.5, abs=0.3)


def test_a_rising_spectrum_is_not_eeg_shaped() -> None:
    tracker = ShapeTracker()
    x = pink(30 * FS, 1.5, 2, scale=3.0) + hump(30 * FS, 2)
    marks = [tracker.judge(x[i * FS : (i + 1) * FS], True) for i in range(30)]
    assert {m for m, _ in marks[RULES.shape_min - 1 :]} == {"yes"}


def test_white_noise_reads_flat_on_average() -> None:
    slopes: list[float] = []
    for seed in range(20):
        tracker = ShapeTracker()
        x = white(RULES.shape_n * FS, seed)
        judged = [tracker.judge(x[i * FS : (i + 1) * FS], True) for i in range(RULES.shape_n)]
        slope = judged[-1][1]
        assert slope is not None
        slopes.append(slope)
    assert abs(float(np.mean(slopes))) < 0.15


def test_a_sensor_out_of_use_starts_its_shape_again() -> None:
    tracker = ShapeTracker()
    x = pink(30 * FS, 1.5, 3)
    for i in range(15):
        tracker.judge(x[i * FS : (i + 1) * FS], True)
    assert tracker.judge(x[:FS], False) == ("unavailable", None)
    assert tracker.judge(x[FS : 2 * FS], True) == ("unavailable", None)


def test_a_short_burst_does_not_decide_the_shape() -> None:
    tracker = ShapeTracker()
    x = pink(40 * FS, 1.5, 4)
    x[30 * FS : 32 * FS] += white(2 * FS, 5, scale=40.0)  # two loud seconds
    marks = [tracker.judge(x[i * FS : (i + 1) * FS], True) for i in range(40)]
    assert {m for m, _ in marks[RULES.shape_min - 1 :]} == {"no"}  # the median holds


def test_one_loud_sensor_marks_only_itself() -> None:
    n = 20 * FS
    af7 = pink(n, 1.5, 11)
    af7[12 * FS : 14 * FS] += white(2 * FS, 12, scale=30.0)  # muscle on the left only
    answers = _judge(af7, pink(n, 1.5, 13))
    loud = [a for a in answers if a.tension == "yes"]
    assert loud
    for a in loud:
        af7_marks, af8_marks = a.marks("AF7"), a.marks("AF8")
        assert af7_marks is not None
        assert af8_marks is not None
        assert (af7_marks.tension, af8_marks.tension) == ("yes", "no")
        assert a.tension_uv == af7_marks.tension_uv  # the louder one
        assert "tension" in a.reasons("AF7")
        assert "tension" not in a.reasons("AF8")
        assert "tension" in a.reasons("TP9")  # an ear answers to the stretch's mark
    v2 = _judge(af7, pink(n, 1.5, 13), RULES_V2)
    assert all(a.tension == "no" for a in v2)  # v2 let it pass
    assert all(a.muscle == () for a in v2)


def test_a_quiet_flat_sensor_is_not_clean_and_the_other_still_is() -> None:
    n = 40 * FS
    answers = _judge(pink(n, 1.5, 21, scale=3.0) + hump(n, 21), pink(n, 1.5, 22))
    late = [a for a in answers if a.start >= 100.0 + 15]
    assert late
    for a in late:
        af7 = a.marks("AF7")
        assert af7 is not None
        assert af7.tension == "no"  # quiet: under the tension limit
        assert af7.shape == "yes"
        assert "shape" in a.reasons("AF7")
        assert a.tension == "no"  # the shape is not muscle for the strip
        assert "shape" not in a.reasons("AF8")
        assert "shape" not in a.reasons("TP9")


def test_a_gap_starts_the_shape_again() -> None:
    n = 20 * FS
    eeg = np.column_stack([pink(n, 1.5, k) for k in range(4)])
    engine = QualityEngine()
    first = engine.feed([eeg_chunk(eeg[: 15 * FS], 100.0)]).answers
    after = engine.feed([eeg_chunk(eeg[15 * FS :], 100.0 + 15 + 3.0)]).answers
    after += engine.finish().answers
    gap = next(i for i, a in enumerate(after) if a.no_data)
    marks = after[gap + 1].marks("AF7")
    assert marks is not None
    assert marks.shape == "unavailable"
    assert any((m := a.marks("AF7")) is not None and m.shape == "no" for a in first)
