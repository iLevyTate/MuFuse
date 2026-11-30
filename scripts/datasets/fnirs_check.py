"""016 stage d: MuFuse's fNIRS steps on a public prefrontal dataset with known task blocks.

OpenNeuro ds007554 (CC0): 30 people, 3 sessions, Artinis Octamon at 760 and 850 nm, 10 Hz. Each
run is ~25 s of rest, then 3 minutes of mental arithmetic, auditory 2-back, or both together.
Prefrontal oxygenated haemoglobin is expected to rise at the start of such a task.

Exactly the steps of feature 004, applied per prefrontal channel:
- I0 = the mean intensity of the 20 s before the task (004 uses the first 30 s of used samples);
- base-10 optical density; the pipeline's 0.01-0.2 Hz zero-phase band-pass (`band_pass`);
- the Beer-Lambert solve with Prahl's coefficients and the Scholkmann-Wolf DPF (`concentrations`,
  wavelengths 760 and 850 nm, the channel's own distance, age 30);
- the 004 scorer's rule: the block's change is the mean ΔHbO over the arithmetic window after
  onset minus the mean of the 5 s before onset, averaged over the run's prefrontal channels;
  the expected direction is up; the gate is 70% of blocks (`PASS_SHARE`).
Fixed before the data were scored; nothing here was tuned on them.

    uv run mufuse datasets fetch ds007554
    uv run --no-project --python 3.13 --with h5py --with numpy python -I \
        scripts/datasets/snirf_to_npz.py <cache>/ds007554
    uv run python scripts/datasets/fnirs_check.py --out <file>.md
"""

from __future__ import annotations

import argparse
from collections import defaultdict
from pathlib import Path

import numpy as np

from mufuse.acquisition.types import FloatArray
from mufuse.datasets.fetch import folder_of
from mufuse.datasets.openneuro_nirs import WAVELENGTHS, Run, load_run, runs
from mufuse.datasets.registry import DATASETS
from mufuse.fnirs.mbll import FNIRS_VERSION, concentrations, optical_density
from mufuse.fnirs.pipeline import band_pass
from mufuse.fnirs.protocol import BEFORE_S, PASS_SHARE, WINDOWS

REST_S = 20.0
TASKS = {"mentalarithmetic": "mental arithmetic", "nback": "2-back", "nbackarithmetic": "both"}


def hemo(run: Run) -> tuple[FloatArray, FloatArray] | None:
    """Mean ΔHbO and ΔHbR over the run's usable prefrontal channels (µM, relative)."""
    rest = (run.t >= run.onset - REST_S) & (run.t < run.onset)
    if not rest.any():
        return None
    hbo, hbr = [], []
    for c in run.channels:
        if not (np.all(np.isfinite(c.short)) and np.all(np.isfinite(c.long))):
            continue
        if c.short.min() <= 0 or c.long.min() <= 0:
            continue
        od_s = band_pass(optical_density(c.short, float(c.short[rest].mean())), run.rate)
        od_l = band_pass(optical_density(c.long, float(c.long[rest].mean())), run.rate)
        o, r = concentrations(od_s, od_l, c.distance_cm, wavelengths=WAVELENGTHS)
        hbo.append(o)
        hbr.append(r)
    if not hbo:
        return None
    return np.mean(hbo, axis=0), np.mean(hbr, axis=0)


def change(x: FloatArray, t: FloatArray, onset: float) -> float:
    a, b = WINDOWS["arith"]
    during = x[(t >= onset + a) & (t < onset + b)]
    before = x[(t >= onset - BEFORE_S) & (t < onset)]
    return float(during.mean() - before.mean())


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out", type=Path, required=True)
    args = p.parse_args()
    root = folder_of(DATASETS["ds007554"])
    rows: dict[str, list[tuple[str, float, float]]] = defaultdict(list)
    skipped = 0
    for path in runs(root):
        run = load_run(path)
        if run.task not in TASKS:
            continue
        h = hemo(run)
        if h is None:
            skipped += 1
            continue
        rows[run.task].append(
            (run.subject, change(h[0], run.t, run.onset), change(h[1], run.t, run.onset))
        )
    a, b = WINDOWS["arith"]
    lines = [
        "| Task | blocks | ΔHbO up | ΔHbR down | both | people with most blocks up |",
        "|---|---|---|---|---|---|",
    ]
    every: list[tuple[str, float, float]] = []
    for task, name in TASKS.items():
        r = rows[task]
        every += r
        up = sum(o > 0 for _, o, _ in r)
        down = sum(h < 0 for _, _, h in r)
        both = sum(o > 0 and h < 0 for _, o, h in r)
        people: dict[str, list[bool]] = defaultdict(list)
        for s, o, _ in r:
            people[s].append(o > 0)
        most = sum(np.mean(v) > 0.5 for v in people.values())
        lines.append(
            f"| {name} | {len(r)} | {up} ({100 * up / len(r):.0f}%)"
            f" | {down} ({100 * down / len(r):.0f}%)"
            f" | {both} ({100 * both / len(r):.0f}%) | {most} of {len(people)} |"
        )
    up = sum(o > 0 for _, o, _ in every)
    share = up / len(every)
    verdict = "pass" if share >= PASS_SHARE else "fail"
    lines += [
        "",
        f"All cognitive blocks: ΔHbO up in {up} of {len(every)} ({100 * share:.0f}%): **{verdict}**"
        f" against the 70% gate (fnirs {FNIRS_VERSION}; window {a:.0f}-{b:.0f} s after onset"
        f" against the {BEFORE_S:.0f} s before). Runs left out (no usable channel): {skipped}.",
        f"Median ΔHbO change: {np.median([o for _, o, _ in every]):+.3f} µM (relative);"
        f" median ΔHbR change: {np.median([h for _, _, h in every]):+.3f} µM (relative).",
    ]
    text = "\n".join(lines) + "\n"
    args.out.write_text(text, encoding="utf-8")
    print(text)


if __name__ == "__main__":
    main()
