"""What `mufuse features` prints and writes: numbers only, never a word about the person."""

from __future__ import annotations

import csv
from collections.abc import Sequence
from pathlib import Path

import numpy as np

from mufuse.features.engine import PER_SENSOR_SHARES, SERIES, WITH_BASELINE, FeatureFrame
from mufuse.features.params import FEATURES_VERSION
from mufuse.quality.rules import RULES_VERSION

_UNITS = {
    "exponent": "",
    "theta_share": "",
    "alpha_above": "log10",
    "alpha_share": "",
    "beta_share": "",
    "blinks_per_min": "/min",
    "hr_bpm": "bpm",
    "rmssd_ms": "ms",
    "alpha_hz": "Hz",
    "alpha_height": "log10",
    "fit_r2": "",
    "af7_exponent": "",
    "af8_exponent": "",
    "delta_share": "",
    "gamma_share": "",
    **{name: "" for name in PER_SENSOR_SHARES},
    "ears_theta_share": "",
    "ears_alpha_share": "",
    "ears_beta_share": "",
    "tp9_exponent": "",
    "tp10_exponent": "",
    "ears_exponent": "",
    "ears_coverage": "",
    "hbo_far": "µM rel",
    "hbo_near": "µM rel",
    "hbr_far": "µM rel",
    "hbr_near": "µM rel",
    "acc_g": "g",
    "gyro_dps": "deg/s",
    "moving": "0/1",
    "eye_mark": "0/1",
    "tension_mark": "0/1",
    "battery_pct": "%",
}
_NOTES = {
    "hbo_far": "experimental: blood oxygen, far detectors, changes not levels",
    "hbo_near": "experimental: blood oxygen, near detectors (mostly scalp)",
    "rmssd_ms": "experimental: reads about 2.3x an ECG; compared with nothing",
    "alpha_above": "log10 above the background slope; the compared alpha",  # 039
    "alpha_share": "shown, not compared (alpha_above is)",
    "delta_share": "mostly eye movement at the forehead",
    "gamma_share": "mostly muscle at the forehead",
    "ears_coverage": "share of the last 30 s with a clean ear sensor",
}


def summary_lines(frames: Sequence[FeatureFrame]) -> list[str]:
    """One line per series: how many seconds had it, and its median and middle half."""
    n = len(frames)
    lines = [
        f"Features (features {FEATURES_VERSION}, rules {RULES_VERSION}) over {n} s",
        f"  {'series':<15}{'seconds':>9}{'median':>11}{'middle half':>22}",
    ]
    for name in SERIES:
        values = np.array([f.values[name] for f in frames if f.values[name] is not None])
        share = f"{100 * values.size / n:.0f}%" if n else "-"
        if values.size == 0:
            lines.append(f"  {name:<15}{share:>9}{'not available':>33}")
            continue
        low, mid, high = np.percentile(values, [25, 50, 75])
        unit = _UNITS[name]
        note = f"  ({_NOTES[name]})" if name in _NOTES else ""
        lines.append(
            f"  {name:<15}{share:>9}{mid:>11.3g}{f'{low:.3g} to {high:.3g}':>22} {unit}{note}"
        )
    lines.append(
        "z-scores compare each second with your own earlier values (after a minute of them);"
        " they describe the signal, not how you are."
    )
    return lines


def write_csv(frames: Sequence[FeatureFrame], path: Path) -> None:
    """One row per second: its end time, the versions, every series and every z-score."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        out = csv.writer(f)
        out.writerow(["t", "features", "rules", *SERIES, *(f"z_{s}" for s in WITH_BASELINE)])
        for frame in frames:
            out.writerow(
                [
                    f"{frame.t:.6f}",
                    frame.features,
                    frame.rules,
                    *(_cell(frame.values[s]) for s in SERIES),
                    *(_cell(frame.z[s]) for s in WITH_BASELINE),
                ]
            )


def _cell(value: float | None) -> str:
    return "" if value is None else repr(float(value))
