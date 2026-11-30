"""016 stage b: train the jaw-clench detector of rules v2 and write `clench_model.toml`.

Data (fetched beforehand, never in the repository):
- Lee and Ahn Muse 2 set (`scripts/fetch_muse2_set.py`): 20 cued acts per file. Clench task (BT):
  the stretch holding each cue is a clench. Stretches well away from every cue, in the blink (EB)
  and movement (MVC, MVO) tasks and between clenches, are not.
- HEROIC (`mufuse datasets fetch heroic`): eyes-closed rest, every stretch not a clench.

Every stretch is read exactly as the quality engine reads it (`ClenchDetector.features`, 1 s
stretches from the first sample). People are held out five at a time; the threshold is chosen
before looking at the final model, by a rule fixed here: the lowest threshold (most clenches
found) whose false marks on held-out eyes-closed rest stay at or below FALSE_PER_MIN. Then one
model is fitted on everyone and written with that threshold.

    uv run python scripts/datasets/train_clench.py [--report FILE]
"""

from __future__ import annotations

import argparse
import hashlib
import os
from collections.abc import Iterator
from dataclasses import dataclass
from pathlib import Path

import numpy as np

import mufuse.quality
from mufuse.acquisition.types import FloatArray, StreamKind
from mufuse.datasets.fetch import folder_of
from mufuse.datasets.heroic import load_heroic, sessions, subject_of
from mufuse.datasets.registry import DATASETS
from mufuse.quality.clench import FEATURES, ClenchDetector, Model, model_source
from mufuse.quality.public_set import _beeps, _files, read_edf

FS = 256
LEE = Path(os.environ.get("LOCALAPPDATA", Path.home())) / "mufuse" / "Cache" / "muse2-artifacts"
LEE_MD5 = "md5:cdc629a35f58b1faf7a9981a86783786"  # sourcedata.zip, research R12
WEIGHTS_FILE = Path(mufuse.quality.__file__).with_name("clench_weights.py")
FALSE_PER_MIN = 1.0
THRESHOLDS = (0.5, 0.6, 0.7, 0.8, 0.85, 0.9, 0.95, 0.97, 0.98, 0.99, 0.995, 0.998)
FOLDS = 5
L2 = 1.0


@dataclass
class Recording:
    person: str
    kind: str  # EB, BT, MVC, MVO or rest
    starts: FloatArray  # stretch starts, s from the file start
    x: FloatArray  # (stretches, features)
    cues: list[float]


def stretches(af: FloatArray) -> Iterator[tuple[float, FloatArray, FloatArray]]:
    for first in range(0, af.shape[0] - FS + 1, FS):
        yield first / FS, af[first : first + FS], af[first + FS : first + FS + 64]


def read(af: FloatArray, person: str, kind: str, cues: list[float]) -> Recording:
    detector = ClenchDetector()
    starts, rows = [], []
    for start, stretch, ahead in stretches(af):
        starts.append(start)
        rows.append(detector.features(stretch, ahead))
    return Recording(person, kind, np.asarray(starts), np.asarray(rows), cues)


def lee_recordings() -> list[Recording]:
    out = []
    for task in ("EB", "BT", "MVC", "MVO"):
        for path in _files(LEE, task):
            edf = read_edf(path)
            a, b = edf.signal("AF7"), edf.signal("AF8")
            n = min(a.size, b.size)
            out.append(
                read(np.column_stack([a[:n], b[:n]]), path.name.split("_")[0], task, _beeps(edf))
            )
    return out


def heroic_recordings() -> list[Recording]:
    out = []
    root = folder_of(DATASETS["heroic"]) / "public_software_paper_data"
    for folder in sessions(root):
        session = load_heroic(folder)
        ts, data = session.streams[StreamKind.EEG]
        spans = [
            (a.t - ts[0] + 5.0, b.t - ts[0] - 1.0)
            for a, b in zip(session.markers[::2], session.markers[1::2], strict=True)
            if a.label == "eyes_closed_rest"
        ]
        if not spans:
            continue
        r = read(data[:, 1:3], "heroic-" + subject_of(folder), "rest", [])
        keep = np.zeros(r.starts.size, dtype=bool)
        for a, b in spans:
            keep |= (r.starts >= a) & (r.starts + 1.0 <= b)
        out.append(Recording(r.person, "rest", r.starts[keep], r.x[keep], []))
    return out


def near(starts: FloatArray, cues: list[float], before: float, after: float) -> np.ndarray:
    """Stretches that overlap [cue - before, cue + after] for any cue."""
    hit = np.zeros(starts.size, dtype=bool)
    for c in cues:
        hit |= (starts + 1.0 > c - before) & (starts < c + after)
    return hit


def labelled(recs: list[Recording]) -> tuple[FloatArray, np.ndarray]:
    xs, ys = [], []
    for r in recs:
        if r.kind == "rest":
            xs.append(r.x)
            ys.append(np.zeros(r.starts.size, dtype=bool))
            continue
        act = (r.starts <= np.asarray(r.cues)[:, None] + 0.75).any(0) & near(
            r.starts, r.cues, 0.0, 0.75
        )
        away = ~near(r.starts, r.cues, 0.5, 2.25)
        use = (act | away) if r.kind in ("BT", "EB") else away
        xs.append(r.x[use])
        ys.append((act & (r.kind == "BT"))[use])
    return np.vstack(xs), np.concatenate(ys)


def fit(x: FloatArray, y: np.ndarray) -> tuple[FloatArray, FloatArray, FloatArray]:
    """Balanced logistic regression with an L2 penalty, by Newton steps."""
    mean, scale = x.mean(axis=0), x.std(axis=0) + 1e-9
    z = np.column_stack([np.ones(len(x)), (x - mean) / scale])
    w = np.zeros(z.shape[1])
    share = float(y.mean())
    weight = np.where(y, 0.5 / share, 0.5 / (1.0 - share))
    penalty = L2 * np.diag(np.r_[0.0, np.ones(z.shape[1] - 1)])
    for _ in range(60):
        p = 1.0 / (1.0 + np.exp(-(z @ w)))
        grad = z.T @ (weight * (p - y)) + penalty @ w
        hess = (z * (weight * p * (1 - p))[:, None]).T @ z + penalty
        step = np.linalg.solve(hess, grad)
        w -= step
        if np.abs(step).max() < 1e-8:
            break
    return mean, scale, w


def as_model(parts: tuple[FloatArray, FloatArray, FloatArray], threshold: float) -> Model:
    return Model("clench-1", *parts, threshold, ())


def found(model: Model, r: Recording) -> tuple[int, int]:
    """Cues with a marked stretch from the one holding the cue to 2 s after (as span_found)."""
    marked = np.array([model.probability(x) >= model.threshold for x in r.x])
    hits = sum(bool(marked[near(r.starts, [c], 0.0, 2.0)].any()) for c in r.cues)
    return hits, len(r.cues)


def false_marks(model: Model, r: Recording) -> int:
    """Clench spans that start in rest: runs of marked stretches."""
    marked = [model.probability(x) >= model.threshold for x in r.x]
    return sum(m and (i == 0 or not marked[i - 1]) for i, m in enumerate(marked))


def held_out(recs: list[Recording]) -> dict[float, tuple[int, int, int, float]]:
    people = sorted({r.person for r in recs})
    rng = np.random.default_rng(0)
    fold = {p: i % FOLDS for i, p in enumerate(rng.permutation(people))}
    out = {t: [0, 0, 0, 0.0] for t in THRESHOLDS}
    for f in range(FOLDS):
        parts = fit(*labelled([r for r in recs if fold[r.person] != f]))
        test = [r for r in recs if fold[r.person] == f]
        for t in THRESHOLDS:
            m = as_model(parts, t)
            for r in test:
                if r.kind == "BT":
                    h, n = found(m, r)
                    out[t][0] += h
                    out[t][1] += n
                elif r.kind == "rest":
                    out[t][2] += false_marks(m, r)
                    out[t][3] += r.starts.size / 60.0
    return {t: (int(a), int(b), int(c), float(d)) for t, (a, b, c, d) in out.items()}


def md5_of(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--report", type=Path)
    args = p.parse_args()
    recs = lee_recordings() + heroic_recordings()
    scores = held_out(recs)
    lines = ["| threshold | clenches found | false marks on eyes-closed rest |", "|---|---|---|"]
    for t, (h, n, fm, minutes) in scores.items():
        lines.append(f"| {t} | {h} of {n} ({100 * h / n:.1f}%) | {fm / minutes:.2f} per min |")
    allowed = [t for t, (_, _, fm, minutes) in scores.items() if fm / minutes <= FALSE_PER_MIN]
    if not allowed:
        raise SystemExit("no threshold keeps false marks under the cap; nothing written")
    chosen = min(allowed)
    model = as_model(fit(*labelled(recs)), chosen)
    model = Model(
        model.version,
        model.mean,
        model.scale,
        model.weights,
        chosen,
        (
            f"lee-ahn-muse2 {LEE_MD5}",
            f"heroic {DATASETS['heroic'].checksum}",
        ),
    )
    notes = (
        "Weights of the rules v2 jaw-clench detector (016 stage b), written by\n"
        "scripts/datasets/train_clench.py; do not edit by hand. Threshold: the lowest of\n"
        f"{THRESHOLDS}\nwith held-out false marks on eyes-closed rest <= {FALSE_PER_MIN}/min.\n"
        f"Features: {len(FEATURES)}; people: {len({r.person for r in recs})}."
    )
    WEIGHTS_FILE.write_text(model_source(model, notes), encoding="utf-8")
    print("\n".join(lines))
    print(f"chosen threshold {chosen}; wrote {WEIGHTS_FILE}")
    if args.report:
        args.report.write_text(
            "\n".join(lines) + f"\n\nChosen threshold: {chosen}\n", encoding="utf-8"
        )


if __name__ == "__main__":
    main()
