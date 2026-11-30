"""Read the prefrontal fNIRS runs of OpenNeuro ds007554 (016 stage d).

`scripts/datasets/snirf_to_npz.py` turns each SNIRF file into an `.npz` of numbers; this reads
that file and the run's `_events.tsv`. Each run is one block: about 25 s of rest, then 3 minutes
of task from the `start` event. The prefrontal channels are the ones of detectors 1 and 2 (the
Octamon on the forehead); detectors 3 and 4 sit over the motor areas and are not read. The probe
says its unit is mm, but its distances (3 to 4.5) are only plausible in cm, which is how a
distance under 20 is read here.
"""

from __future__ import annotations

import csv
import re
from dataclasses import dataclass
from pathlib import Path

import numpy as np

from mufuse.acquisition.types import FloatArray

PREFRONTAL = (1, 2)
WAVELENGTHS = (760.0, 850.0)
_NAME = re.compile(r"(sub-\d+)_(ses-\d+)_task-([a-z]+)_nirs\.npz")


@dataclass(frozen=True)
class Channel:
    source: int
    detector: int
    distance_cm: float
    short: FloatArray  # intensity at 760 nm
    long: FloatArray  # intensity at 850 nm


@dataclass(frozen=True)
class Run:
    subject: str
    session: str
    task: str
    t: FloatArray
    onset: float  # the task's start, s on `t`
    channels: tuple[Channel, ...]

    @property
    def rate(self) -> float:
        return float(1.0 / np.median(np.diff(self.t)))


def onset_of(events: Path) -> float:
    with events.open(encoding="utf-8", newline="") as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    starts = [float(r["onset"]) for r in rows if r.get("trial_type") == "start"]
    if starts:
        return starts[0]
    if rows:
        return float(rows[0]["onset"])
    raise ValueError(f"{events.name} has no events")


def load_run(npz: Path) -> Run:
    m = _NAME.fullmatch(npz.name)
    if m is None:
        raise ValueError(f"not a ds007554 fNIRS run: {npz.name}")
    with np.load(npz) as z:  # numbers only: numpy refuses stored objects by default
        t = np.asarray(z["t"], dtype=np.float64)
        t = t - t[0]  # BIDS event onsets count from the first sample; some files start late
        intensity = np.asarray(z["intensity"], dtype=np.float64)
        source, detector = z["source"].astype(int), z["detector"].astype(int)
        wavelength = z["wavelength"].astype(np.float64)
        source_pos = np.asarray(z["source_pos"], dtype=np.float64)
        detector_pos = np.asarray(z["detector_pos"], dtype=np.float64)
    channels: list[Channel] = []
    for s, d in sorted({(int(a), int(b)) for a, b in zip(source, detector, strict=True)}):
        if d not in PREFRONTAL:
            continue
        cols = {
            float(wavelength[i]): i
            for i in range(source.size)
            if source[i] == s and detector[i] == d
        }
        if set(cols) != set(WAVELENGTHS):
            continue
        apart: FloatArray = source_pos[s - 1] - detector_pos[d - 1]
        distance = float(np.sqrt(np.sum(apart**2)))
        if distance >= 20.0:  # really mm
            distance /= 10.0
        short = intensity[:, cols[WAVELENGTHS[0]]]
        long = intensity[:, cols[WAVELENGTHS[1]]]
        channels.append(Channel(s, d, distance, short, long))
    events = npz.with_name(npz.name.replace("_nirs.npz", "_events.tsv"))
    return Run(m.group(1), m.group(2), m.group(3), t, onset_of(events), tuple(channels))


def runs(root: Path) -> list[Path]:
    return sorted(root.glob("sub-*/ses-*/nirs/*_nirs.npz"))
