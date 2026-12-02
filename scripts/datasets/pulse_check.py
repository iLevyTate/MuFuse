"""039 item 2: MuFuse's heart rate and RMSSD from the forehead light against an ECG.

Ravi's Athena files (Zenodo 23744414) hold two optics recordings made seated with a Galaxy Watch7
lead-I ECG of 30 s at 500 Hz taken during them (`ecg/ecg_ref_t*` with
`heart_sensor/optics_ecg_paired`, `ecg/ecg_dense_t*` with `heart_sensor/optics_ecg_dense`). Each
ECG file names its window in seconds into the optics file; optics times are the sample counter
over 64 Hz, as the audit did (docs/research/2026-12-02-analysis-audit.md, section 2).

For each window: MuFuse's `combined` pulse wave and `heart` over the 30 s, against heart rate and
RMSSD from the ECG's R peaks (the same plausibility filter on both). Gates (specs/039-analysis-v3):
heart rate within ±3 bpm in every window; RMSSD may return to comparisons only when its mean bias
is within 5 ms and the MuFuse/ECG ratio within 1.25, over windows whose ECG RMSSD is ≤ 60 ms.

    uv run mufuse datasets fetch ravi-athena
    uv run python scripts/datasets/pulse_check.py
"""

from __future__ import annotations

import gzip
import json
import re
from pathlib import Path
from typing import Any

import numpy as np
from scipy import signal as _scipy_signal  # pyright: ignore[reportMissingTypeStubs]

from mufuse.datasets.fetch import folder_of
from mufuse.datasets.registry import DATASETS
from mufuse.features.params import PARAMS
from mufuse.features.pulse import combined, heart, plausible, rmssd_ms

_signal: Any = _scipy_signal
OPTICS_HZ = 64.0
ECG_HZ = 500.0
PAIRS = {"ecg_ref_": "optics_ecg_paired", "ecg_dense_": "optics_ecg_dense"}
HR_LIMIT_BPM = 3.0
PLAUSIBLE_ECG_RMSSD_MS = 60.0
BIAS_LIMIT_MS, RATIO_LIMIT = 5.0, 1.25


def load_optics(path: Path) -> tuple[np.ndarray, np.ndarray]:
    """Times (sample counter / 64 Hz, from 0) and the four optical channels."""
    seq: list[int] = []
    rows: list[list[float]] = []
    with gzip.open(path, "rt", encoding="utf-8") as f:
        for line in f:
            record = json.loads(line)
            if "ch" not in record:
                continue
            seq.append(int(record["seq"]))
            rows.append([float(v) for v in record["ch"]])
    s = np.asarray(seq, dtype=np.float64)
    return (s - s[0]) / OPTICS_HZ, np.asarray(rows, dtype=np.float64)


def load_ecg(path: Path) -> tuple[float, float, np.ndarray]:
    """The window's start and end in the optics file, and the ECG in mV."""
    start = end = np.nan
    values: list[float] = []
    with gzip.open(path, "rt", encoding="utf-8") as f:
        for line in f:
            if line.startswith("#"):
                found = re.search(r"t=(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)s", line)
                if found:
                    start, end = float(found.group(1)), float(found.group(2))
                continue
            if line.strip():
                values.append(float(line))
    return start, end, np.asarray(values, dtype=np.float64)


def r_peaks(ecg: np.ndarray) -> np.ndarray:
    """R-peak times in seconds: 5-20 Hz band, the stronger polarity, then the raw extreme."""
    sos = _signal.butter(2, [5.0, 20.0], btype="bandpass", fs=ECG_HZ, output="sos")
    y = np.asarray(_signal.sosfiltfilt(sos, ecg - np.median(ecg)), dtype=np.float64)
    if np.percentile(-y, 99.5) > np.percentile(y, 99.5):
        y, ecg = -y, -ecg
    found = _signal.find_peaks(
        y, distance=int(PARAMS.beat_min_s * ECG_HZ), height=0.4 * np.percentile(y, 99.5)
    )
    peaks = np.asarray(found[0], dtype=np.intp)
    half = int(0.025 * ECG_HZ)  # the raw peak within 25 ms
    refined = [
        p - half + int(np.argmax(ecg[max(p - half, 0) : p + half + 1])) if p - half >= 0 else p
        for p in peaks
    ]
    return np.asarray(refined, dtype=np.float64) / ECG_HZ


def ecg_numbers(ecg: np.ndarray) -> tuple[float | None, float | None]:
    beats = r_peaks(ecg)
    intervals = np.diff(beats)
    kept = plausible(intervals)
    bpm = 60.0 / float(np.median(intervals[kept])) if kept.sum() >= 2 else None
    return bpm, rmssd_ms(intervals)


def main() -> None:
    root = folder_of(DATASETS["ravi-athena"]) / "failure-recordings"
    optics = {
        name: load_optics(root / "heart_sensor" / f"{name}.jsonl.gz") for name in PAIRS.values()
    }
    rows: list[tuple[str, float, float | None, float | None, float | None, float | None]] = []
    for ecg_file in sorted((root / "ecg").glob("ecg_*.csv.gz")):
        name = next((v for k, v in PAIRS.items() if ecg_file.name.startswith(k)), None)
        if name is None:
            continue  # taken outside any optics recording
        start, end, ecg = load_ecg(ecg_file)
        t, x = optics[name]
        window = x[(t >= start) & (t < end)]
        wave = combined(window, OPTICS_HZ) if window.shape[0] else None
        found = None if wave is None else heart(wave, OPTICS_HZ)
        ours = (None, None) if found is None else (found.bpm, found.rmssd_ms)
        rows.append((ecg_file.name.removesuffix(".csv.gz"), start, *ours, *ecg_numbers(ecg)))
    print("| window | HR MuFuse | HR ECG | RMSSD MuFuse (ms) | RMSSD ECG (ms) |")
    print("|---|---|---|---|---|")

    def f(v: float | None, digits: int = 1) -> str:
        return "n/a" if v is None else f"{v:.{digits}f}"

    for name, _, hr, rm, ecg_hr, ecg_rm in rows:
        print(f"| {name} | {f(hr)} | {f(ecg_hr)} | {f(rm, 0)} | {f(ecg_rm, 0)} |")
    hr_err = [hr - e for _, _, hr, _, e, _ in rows if hr is not None and e is not None]
    within = sum(abs(e) <= HR_LIMIT_BPM for e in hr_err)
    print()
    print(
        f"Heart rate: {within} of {len(rows)} windows within ±{HR_LIMIT_BPM:.0f} bpm; error mean"
        f" {np.mean(hr_err):+.1f} bpm, worst {np.max(np.abs(hr_err)):.1f} bpm"
        f" -> {'pass' if within == len(rows) else 'fail'}"
    )
    pairs = [
        (rm, e)
        for *_, rm, _, e in rows
        if rm is not None and e is not None and e <= PLAUSIBLE_ECG_RMSSD_MS
    ]
    left = len(rows) - len(pairs)
    bias = float(np.mean([a - b for a, b in pairs]))
    ratio = float(np.mean([a / b for a, b in pairs]))
    back = abs(bias) <= BIAS_LIMIT_MS and ratio <= RATIO_LIMIT
    print(
        f"RMSSD: {len(pairs)} windows ({left} left out: no reading, or ECG RMSSD above"
        f" {PLAUSIBLE_ECG_RMSSD_MS:.0f} ms); bias {bias:+.1f} ms, ratio {ratio:.2f}"
        f" -> {'may return to comparisons' if back else 'stays out of comparisons'}"
    )


if __name__ == "__main__":
    main()
