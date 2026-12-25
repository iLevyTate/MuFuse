"""Read the HEROIC Muse 2 sessions (Zenodo 11493897) as sessions (016 decision 3).

Each session folder holds `EEG.csv` (timestamps in s, TP9, AF7, AF8, TP10 in µV, marker) and
`session_info.json`. The eyes-closed/eyes-open task marks every second: 3 while the eyes are
closed, 4 while open. Runs of the same mark become `eyes_closed_rest` and `eyes_open_rest` blocks,
named as the Ravi files name theirs. Muse 2 has the same four sensors at 256 Hz as the Athena.
"""

from __future__ import annotations

import csv
from dataclasses import asdict
from pathlib import Path
from typing import Any

import numpy as np

from mufuse.acquisition.athena import ATHENA_STREAMS
from mufuse.acquisition.timing import ARRIVAL_TIMING_VERSION
from mufuse.acquisition.types import FloatArray, StreamKind
from mufuse.datasets.ravi import ARRIVAL_CLOCK, device_clock
from mufuse.recording.format import Marker
from mufuse.recording.reader import LoadedSession

BLOCKS = {3: "eyes_closed_rest", 4: "eyes_open_rest"}
RUN_GAP_S = 2.5  # marks come about once a second; a longer pause ends the block
_SENSORS = ("TP9", "AF7", "AF8", "TP10")


def sessions(root: Path) -> list[Path]:
    """Every session folder with an EEG file, in name order."""
    return sorted(p.parent for p in root.glob("sub*/*/*/EEG.csv"))


def subject_of(folder: Path) -> str:
    return folder.parent.parent.name


def blocks(marks: list[tuple[float, int]]) -> list[Marker]:
    """Block markers from per-second marks: a run of one mark is one block."""
    out: list[Marker] = []
    run: list[tuple[float, int]] = []
    for t, m in [*marks, (np.inf, -1)]:
        if run and (m != run[-1][1] or t - run[-1][0] > RUN_GAP_S):
            label = BLOCKS[run[0][1]]
            out.append(Marker(run[0][0], "block_start", label, "system"))
            out.append(Marker(run[-1][0] + 1.0, "block_end", label, "system"))
            run = []
        if m in BLOCKS:
            run.append((t, m))
    return out


def load_heroic(folder: Path) -> LoadedSession:
    stamps: list[float] = []
    rows: list[list[float]] = []
    marked_rows: list[tuple[int, int]] = []
    with (folder / "EEG.csv").open(encoding="utf-8", newline="") as f:
        for index, record in enumerate(csv.DictReader(f)):
            t = float(record["timestamps"])
            stamps.append(t)
            rows.append([float(record[s]) for s in _SENSORS])
            mark = int(float(record["marker"]))
            if mark:
                marked_rows.append((index, mark))
    spec = ATHENA_STREAMS[StreamKind.EEG]
    raw = np.asarray(rows, dtype=np.float64)
    raw -= np.median(raw, axis=0)
    data: FloatArray = np.zeros((raw.shape[0], len(spec.channel_names)))
    data[:, : raw.shape[1]] = raw
    arrivals = np.asarray(stamps, dtype=np.float64)
    ts = device_clock(arrivals, spec.sampling_rate)
    # Each packet shares an arrival timestamp. Keep the mark on the exact row that held it.
    marks = [(float(ts[i]), m) for i, m in marked_rows]
    manifest: dict[str, Any] = {
        "format_version": 1,
        "timing_version": ARRIVAL_TIMING_VERSION,
        "clock": asdict(ARRIVAL_CLOCK),
        "session_id": f"{subject_of(folder)}-{folder.name}",
        "started_at": float(ts[0]) if ts.size else 0.0,
        "ended_at": float(ts[-1]) if ts.size else 0.0,
        "source": "HEROIC, Zenodo 11493897 (CC BY 4.0)",
        "streams": {
            "eeg": {
                "file": "",
                "columns": ["t", *spec.channel_names],
                "sampling_rate": spec.sampling_rate,
                "units": ["s", *spec.units],
            }
        },
    }
    return LoadedSession(
        path=folder,
        manifest=manifest,
        streams={StreamKind.EEG: (ts, data)},
        markers=blocks(marks),
        gaps=[],
    )
