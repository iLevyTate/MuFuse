"""016 stage b: the learned clench detector of rules v2."""

from __future__ import annotations

import importlib.util
from pathlib import Path
from typing import Any

import numpy as np
import pytest

from mufuse.acquisition.types import Chunk, StreamKind
from mufuse.quality.clench import (
    FEATURES,
    ClenchDetector,
    Model,
    model_of,
    model_source,
    shipped_model,
)
from mufuse.quality.engine import QualityEngine
from mufuse.quality.rules import RULES, RULES_V1

FS = 256


def _forehead(seconds: int, clench_at: tuple[int, ...] = (), seed: int = 0) -> np.ndarray:
    """Quiet forehead signal with short bursts of 40-90 Hz muscle activity at the given seconds."""
    rng = np.random.default_rng(seed)
    n = seconds * FS
    t = np.arange(n) / FS
    x = rng.normal(0.0, 3.0, size=(n, 2)) + 5 * np.sin(2 * np.pi * 10 * t)[:, None]
    for s in clench_at:
        burst = slice(s * FS + 32, s * FS + 224)
        x[burst] += rng.normal(0.0, 12.0, size=(192, 2))
    return x


def test_the_shipped_model_reads_back_and_says_what_it_was_trained_on(tmp_path: Path) -> None:
    m = shipped_model()
    assert m.version == "clench-1"
    assert 0.5 <= m.threshold < 1.0
    assert any("lee-ahn" in t for t in m.trained_on)
    assert any("heroic" in t for t in m.trained_on)
    # the module the training script writes, imported as a module, gives the same numbers
    written = tmp_path / "weights_again.py"
    written.write_text(model_source(m, "again"), encoding="utf-8")
    spec = importlib.util.spec_from_file_location("weights_again", written)
    assert spec is not None
    assert spec.loader is not None
    w: Any = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(w)
    again = model_of(w.VERSION, w.FEATURES, w.MEAN, w.SCALE, w.WEIGHTS, w.THRESHOLD, w.TRAINED_ON)
    np.testing.assert_array_equal(again.weights, m.weights)
    assert again.threshold == m.threshold


def test_a_model_for_other_features_is_refused() -> None:
    m = shipped_model()
    other = ("something_else", *FEATURES[1:])
    with pytest.raises(ValueError, match="other features"):
        model_of(m.version, other, m.mean.tolist(), m.scale.tolist(), m.weights.tolist(), 0.5)
    with pytest.raises(ValueError, match="do not match"):
        model_of(m.version, FEATURES, [0.0], m.scale.tolist(), m.weights.tolist(), 0.5)


def test_every_stretch_gives_one_number_per_feature() -> None:
    d = ClenchDetector()
    x = _forehead(3)
    for s in range(3):
        f = d.features(x[s * FS : (s + 1) * FS], x[(s + 1) * FS : (s + 1) * FS + 64])
        assert f.shape == (len(FEATURES),)
        assert np.all(np.isfinite(f))


def test_a_burst_against_a_quiet_minute_is_marked_and_quiet_is_not() -> None:
    # a model that weighs only the high-band level against its own last minute
    w = np.zeros(len(FEATURES) + 1)
    w[0] = -3.0
    w[1 + FEATURES.index("high_rel_min")] = 6.0
    m = Model("test", np.zeros(len(FEATURES)), np.ones(len(FEATURES)), w, 0.5, ())
    d = ClenchDetector(model=m)
    x = _forehead(70, clench_at=(65,))
    marks = [
        d.judge(x[s * FS : (s + 1) * FS], x[(s + 1) * FS : (s + 1) * FS + 64], (True, True))
        for s in range(69)
    ]
    assert marks[65]
    assert not any(marks[5:64])


def test_without_both_forehead_sensors_it_marks_nothing() -> None:
    w = np.zeros(len(FEATURES) + 1)
    w[0] = 10.0  # would mark everything
    m = Model("test", np.zeros(len(FEATURES)), np.ones(len(FEATURES)), w, 0.5, ())
    x = _forehead(2)
    assert not ClenchDetector(model=m).judge(x[:FS], x[FS : FS + 64], (True, False))


def test_rules_v1_never_asks_the_detector() -> None:
    x = _forehead(30, clench_at=(25,))
    eeg = np.zeros((x.shape[0], 8))
    eeg[:, 1:3] = x
    t = np.arange(x.shape[0]) / FS
    v1 = QualityEngine(RULES_V1)
    answers = v1.feed([Chunk(StreamKind.EEG, t, eeg)]).answers + v1.finish().answers
    assert {a.rules for a in answers} == {"1"}
    assert RULES.learned_clench
    assert not RULES_V1.learned_clench
