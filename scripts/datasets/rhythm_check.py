"""016 stage c: how the rhythms behave on real heads wearing Muse headbands.

Two public sets: Ravi's Muse S Athena recordings (3 raw files, 2 wearers) and HEROIC's Muse 2
sessions (14 people, eyes closed and open). For each task block (5 s trimmed at both ends):
every sensor's share of each band in 2-40 Hz from a Welch spectrum, and MuFuse's own AF7/AF8
frames from the feature engine. Each person is compared only with themselves (eyes closed against
eyes open, task against rest); people are never compared with a norm. Writes the tables of a
Markdown report; the reading of them is written by hand below the tables.

    uv run mufuse datasets fetch ravi-athena
    uv run mufuse datasets fetch heroic
    uv run python scripts/datasets/rhythm_check.py --out <file>.md
"""

from __future__ import annotations

import argparse
from collections import defaultdict
from pathlib import Path
from typing import Any

import numpy as np
from scipy import signal as _scipy_signal  # pyright: ignore[reportMissingTypeStubs]

from mufuse.acquisition.types import StreamKind
from mufuse.datasets.fetch import folder_of
from mufuse.datasets.heroic import load_heroic, sessions, subject_of
from mufuse.datasets.ravi import EEG_FILES, NO_MOTION, load_ravi
from mufuse.datasets.registry import DATASETS
from mufuse.features.engine import extract
from mufuse.recording.reader import LoadedSession

_signal: Any = _scipy_signal
SENSORS = ("TP9", "AF7", "AF8", "TP10")
BANDS = {"theta": (4, 8), "alpha": (8, 13), "beta": (13, 30)}
CLOSED, OPEN, TASK = "eyes_closed_rest", "eyes_open_rest", "arithmetic"
TRIM_S = 5.0

Shares = dict[str, dict[str, float]]  # sensor -> band -> share


def _power(x: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    return _signal.welch(x - x.mean(), fs=256, nperseg=512)


def check(session: LoadedSession) -> dict[str, Any]:
    """Per block label: each sensor's band shares (power summed over its blocks) and the pair."""
    ts, data = session.streams[StreamKind.EEG]
    spans: dict[str, list[tuple[float, float]]] = defaultdict(list)
    for start, end in zip(session.markers[::2], session.markers[1::2], strict=True):
        spans[start.label].append((start.t, end.t))
    frames = extract(session, ignore=NO_MOTION)
    out: dict[str, Any] = {}
    for label, blocks in spans.items():
        sums: dict[str, np.ndarray] = {}
        f = np.zeros(0)
        for a, b in blocks:
            keep = (ts >= a + TRIM_S) & (ts <= b - TRIM_S)
            if keep.sum() < 512:
                continue
            for i, s in enumerate(SENSORS):
                f, p = _power(data[keep, i])
                sums[s] = sums.get(s, 0) + p
        if not sums:
            continue
        shares: Shares = {}
        for s, p in sums.items():
            total = float(p[(f >= 2) & (f <= 40)].sum())
            shares[s] = {
                b: float(p[(f >= lo) & (f < hi)].sum()) / total for b, (lo, hi) in BANDS.items()
            }
        pair = [
            v
            for fr in frames
            if any(a <= fr.t <= b for a, b in blocks)
            and (v := fr.values.get("alpha_share")) is not None
        ]
        out[label] = {"sensors": shares, "pair": float(np.mean(pair)) if pair else None}
    return out


def ratio(r: dict[str, Any], sensor: str) -> float | None:
    if CLOSED not in r or OPEN not in r:
        return None
    if sensor == "pair":
        c, o = r[CLOSED]["pair"], r[OPEN]["pair"]
        return c / o if c is not None and o else None
    return r[CLOSED]["sensors"][sensor]["alpha"] / r[OPEN]["sensors"][sensor]["alpha"]


def report(ravi: dict[str, dict[str, Any]], heroic: dict[str, list[dict[str, Any]]]) -> str:
    cols = [*SENSORS, "pair"]
    lines = [
        "# Rhythm check on real heads wearing Muse headbands (016 stage c)",
        "",
        "Tables made by `scripts/datasets/rhythm_check.py`. Shares are of the 2-40 Hz power per",
        "sensor, from Welch spectra of each task block with 5 s trimmed at both ends; 'pair' is",
        "MuFuse's own AF7/AF8 alpha share (frame mean). A ratio is eyes closed over eyes open.",
        "",
        "## Muse S Athena: Ravi (Zenodo 23744414, CC BY 4.0)",
        "",
        "Wearer 1 made `2026-09-14`; wearer 2 made `2026-09-19` (mains hum ruined the ear sensors,",
        "per the dataset) and `2026-09-20` (residual hum).",
        "",
        "| File | " + " | ".join(cols) + " |",
        "|---|" + "---|" * len(cols),
    ]
    for name, r in ravi.items():
        cells = []
        for s in cols:
            q = ratio(r, s)
            cells.append("n/a" if q is None else f"x{q:.1f}")
        lines.append(f"| `{name[:10]}` | " + " | ".join(cells) + " |")
    lines += [
        "",
        "Theta and beta, arithmetic (silent) against eyes-open rest, wearer 1:",
        "",
        "| Sensor | theta rest to task | beta rest to task |",
        "|---|---|---|",
    ]
    first = ravi[EEG_FILES[0]]
    for s in ("AF7", "AF8"):
        rest, task = first[OPEN]["sensors"][s], first[TASK]["sensors"][s]
        lines.append(
            f"| {s} | {rest['theta']:.3f} to {task['theta']:.3f} |"
            f" {rest['beta']:.3f} to {task['beta']:.3f} |"
        )
    lines += [
        "",
        "## Muse 2: HEROIC (Zenodo 11493897, CC BY 4.0)",
        "",
        "One row per person: the median over their sessions of the eyes-closed over eyes-open",
        "alpha ratio. 'rose' counts the sessions where the ratio is above 1.2.",
        "",
        "| Person | sessions | " + " | ".join(cols) + " | rose (pair) |",
        "|---|---|" + "---|" * len(cols) + "---|",
    ]
    medians: dict[str, list[float]] = defaultdict(list)
    for person, results in heroic.items():
        cells = []
        for s in cols:
            qs = [q for r in results if (q := ratio(r, s)) is not None]
            if qs:
                medians[s].append(float(np.median(qs)))
            cells.append(f"x{np.median(qs):.1f}" if qs else "n/a")
        pair = [q for r in results if (q := ratio(r, "pair")) is not None]
        rose = sum(q > 1.2 for q in pair)
        lines.append(
            f"| {person} | {len(results)} | " + " | ".join(cells) + f" | {rose} of {len(pair)} |"
        )
    lines.append(
        "| **median of people** | | "
        + " | ".join(f"**x{np.median(medians[s]):.1f}**" if medians[s] else "n/a" for s in cols)
        + " | |"
    )
    return "\n".join(lines) + "\n"


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    args = p.parse_args()
    ravi_root = folder_of(DATASETS["ravi-athena"]) / "failure-recordings" / "eeg"
    ravi = {name: check(load_ravi(ravi_root / name)) for name in EEG_FILES}
    heroic: dict[str, list[dict[str, Any]]] = defaultdict(list)
    for folder in sessions(folder_of(DATASETS["heroic"]) / "public_software_paper_data"):
        heroic[subject_of(folder)].append(check(load_heroic(folder)))
    args.out.write_text(report(ravi, dict(heroic)), encoding="utf-8")
    print(f"Wrote {args.out}")


if __name__ == "__main__":
    main()
