"""A learned jaw-clench detector for the tension mark (rules v2, feature 016 stage b).

Rules v1 marks tension when the 30-98 Hz level of the quieter forehead sensor passes 10 µV. A real
clench at the forehead often stays far below that (4.4 µV against a rest of 2.3 on the public Muse 2
set), so v1 found 22.7% of the cued clenches there. This detector reads each stretch against the
wearer's own last minute: a few numbers per sensor, made relative to their own running median,
weighed by a logistic regression trained on public data (`scripts/datasets/train_clench.py`).
The weights ship as plain numbers in `clench_weights.py`, written by that script; no learning
library runs here, and the engine still reads no file.

It only ever adds tension marks: rules v2 marks a stretch when v1's limit or this detector says
so. It describes the signal (muscle activity in it), never a state of the person.
"""

from __future__ import annotations

from collections import deque
from collections.abc import Sequence
from dataclasses import dataclass
from functools import cache
from typing import Any

import numpy as np
from scipy import signal as _scipy_signal  # pyright: ignore[reportMissingTypeStubs]

from mufuse.acquisition.types import FloatArray
from mufuse.quality.rules import RULES, Rules
from mufuse.quality.tension import tension_level

_signal: Any = _scipy_signal
FS = 256
HISTORY = 60  # stretches: the wearer's own last minute
RAW = (
    "af7_low_p2p",
    "af8_low_p2p",
    "af7_low_length",
    "af8_low_length",
    "af7_high",
    "af8_high",
    "low_corr",
)
FEATURES = (
    *RAW,
    *(f"{name}_rel" for name in RAW[:6]),
    "low_p2p_rel_min",
    "high_rel_min",
)
_LOW = _signal.butter(4, [1.0, 10.0], "bandpass", fs=FS, output="sos")


@dataclass(frozen=True)
class Model:
    version: str
    mean: FloatArray
    scale: FloatArray
    weights: FloatArray  # intercept first
    threshold: float
    trained_on: tuple[str, ...]

    def probability(self, x: FloatArray) -> float:
        z = (x - self.mean) / self.scale
        return float(1.0 / (1.0 + np.exp(-(self.weights[0] + z @ self.weights[1:]))))


def model_of(
    version: str,
    features: Sequence[str],
    mean: Sequence[float],
    scale: Sequence[float],
    weights: Sequence[float],
    threshold: float,
    trained_on: Sequence[str] = (),
) -> Model:
    """A model from its numbers, refused when they were made for other features."""
    if tuple(features) != FEATURES:
        raise ValueError("the model was trained on other features")
    if (
        len(mean) != len(FEATURES)
        or len(scale) != len(FEATURES)
        or len(weights) != len(FEATURES) + 1
    ):
        raise ValueError("the model's numbers do not match its features")
    return Model(
        version,
        np.asarray(mean, dtype=np.float64),
        np.asarray(scale, dtype=np.float64),
        np.asarray(weights, dtype=np.float64),
        float(threshold),
        tuple(trained_on),
    )


def model_source(model: Model, notes: str = "") -> str:
    """The module `clench_weights.py` that `shipped_model` reads (floats written with repr)."""

    def floats(a: FloatArray) -> str:
        return "(" + ", ".join(repr(float(v)) for v in a) + ",)"

    lines = ['"""' + (notes.strip() or "Clench detector weights.") + '"""', ""]
    lines += [
        f'VERSION = "{model.version}"',
        "FEATURES = (" + ", ".join(f'"{f}"' for f in FEATURES) + ",)",
        f"MEAN = {floats(model.mean)}",
        f"SCALE = {floats(model.scale)}",
        f"WEIGHTS = {floats(model.weights)}",
        f"THRESHOLD = {model.threshold!r}",
        "TRAINED_ON = (" + ", ".join(f'"{t}"' for t in model.trained_on) + ",)",
    ]
    return "\n".join(lines) + "\n"


@cache
def shipped_model() -> Model:
    from mufuse.quality import clench_weights as w

    return model_of(w.VERSION, w.FEATURES, w.MEAN, w.SCALE, w.WEIGHTS, w.THRESHOLD, w.TRAINED_ON)


def raw_features(
    before: FloatArray, stretch: FloatArray, ahead: FloatArray, rules: Rules
) -> FloatArray:
    """The numbers of one stretch: `stretch` is (256, 2) AF7, AF8; `before` and `ahead` give the
    low-band filter its edges (either may be empty)."""
    piece = np.vstack([before, stretch, ahead])
    piece = np.where(np.isfinite(piece), piece, np.nanmean(piece, axis=0))
    filtered: FloatArray = _signal.sosfiltfilt(_LOW, piece - piece.mean(axis=0), axis=0)
    low = filtered[before.shape[0] : before.shape[0] + stretch.shape[0]]
    p2p = low.max(axis=0) - low.min(axis=0)
    length = np.abs(np.diff(low, axis=0)).sum(axis=0)
    high = [tension_level(stretch[:, i], rules) for i in range(2)]
    spread = low.std(axis=0)
    corr = float(np.corrcoef(low[:, 0], low[:, 1])[0, 1]) if np.all(spread > 1e-9) else 0.0
    return np.array(
        [*np.log(p2p + 1.0), *np.log(length + 1.0), *np.log(np.asarray(high) + 0.1), corr]
    )


class ClenchDetector:
    """Keeps the wearer's last minute and gives each stretch its clench probability."""

    def __init__(self, rules: Rules = RULES, model: Model | None = None) -> None:
        self._rules = rules
        self._model = model
        self._history: deque[FloatArray] = deque(maxlen=HISTORY)
        self._before: FloatArray = np.zeros((0, 2))

    @property
    def model(self) -> Model:
        if self._model is None:
            self._model = shipped_model()
        return self._model

    def reset(self) -> None:
        """After a gap: the filter's edge goes, the last minute stays (it is the same wearer)."""
        self._before = np.zeros((0, 2))

    def features(self, stretch: FloatArray, ahead: FloatArray) -> FloatArray:
        raw = raw_features(self._before, stretch, ahead, self._rules)
        self._before = stretch[-FS // 2 :]
        self._history.append(raw)
        rel = raw[:6] - np.median(np.asarray(self._history)[:, :6], axis=0)
        return np.concatenate([raw, rel, [rel[0:2].min(), rel[4:6].min()]])

    def judge(self, stretch: FloatArray, ahead: FloatArray, in_use: tuple[bool, ...]) -> bool:
        """Whether this stretch holds a clench; both forehead sensors must be in use."""
        x = self.features(stretch, ahead)
        if not all(in_use):
            return False
        return self.model.probability(x) >= self.model.threshold
