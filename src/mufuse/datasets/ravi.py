"""Read the Ravi Muse S Athena recordings (Zenodo 23744414) as sessions (016 decision 3).

The raw EEG files are gzipped JSON lines: a header, then `eeg` lines (TP9, AF7, AF8, TP10 in µV
with an offset of about 800 µV, the packet arrival time in ms, and the task segment) and `status`
lines. Arrival times come in bursts and their clock drifts from the headband's, so each sample is
put on even 256 Hz steps, counted from the arrival that started its run; a pause in arrivals
longer than 0.25 s starts a new run, so real gaps stay gaps. Each channel's median is taken off.
Task segments become block markers, so the code that reads labelled sessions can read these.
"""

from __future__ import annotations

import gzip
import json
from dataclasses import asdict, replace
from pathlib import Path
from typing import Any

import numpy as np

from mufuse.acquisition.athena import ATHENA_STREAMS
from mufuse.acquisition.timing import ARRIVAL_TIMING_VERSION, GAP_S, RETIMED_UNIX, after_gap
from mufuse.acquisition.types import FloatArray, StreamKind
from mufuse.recording.format import Marker
from mufuse.recording.reader import LoadedSession

EEG_FILES = ("2026-09-14_raw.jsonl.gz", "2026-09-19_raw_b.jsonl.gz", "2026-09-20_raw_c.jsonl.gz")
_SENSORS = ("tp9", "af7", "af8", "tp10")
BETWEEN = "between"
ARRIVAL_CLOCK = replace(RETIMED_UNIX, epoch=None)  # the file does not say what its times count from
NO_MOTION = frozenset({"movement_unknown"})  # these files carry no motion data: pass to extract()


def device_clock(arrivals: FloatArray, rate: float) -> FloatArray:
    """Sample times on the device clock: even steps within a run, a new run after a long pause."""
    ts = np.empty_like(arrivals)
    start = 0
    latest = np.maximum.accumulate(arrivals)
    for i in range(1, arrivals.size + 1):
        if i == arrivals.size or arrivals[i] - latest[i - 1] > GAP_S:
            first = float(arrivals[start])
            if start:
                first = after_gap(float(ts[start - 1]), first)
            ts[start:i] = first + np.arange(i - start) / rate
            start = i
    return ts


def load_ravi(path: Path) -> LoadedSession:
    stamps: list[float] = []
    rows: list[list[float]] = []
    segments: list[str] = []
    header: dict[str, Any] = {}
    with gzip.open(path, "rt", encoding="utf-8") as f:
        for line in f:
            record: dict[str, Any] = json.loads(line)
            if record.get("header"):
                header = record
                continue
            if record.get("kind") != "eeg":
                continue
            stamps.append(float(record["mono_ts_ms"]) / 1000.0)
            rows.append([float(record[s]) for s in _SENSORS])
            segments.append(str(record.get("segment", BETWEEN)))
    spec = ATHENA_STREAMS[StreamKind.EEG]
    raw = np.asarray(rows, dtype=np.float64)
    raw -= np.median(raw, axis=0)
    data: FloatArray = np.zeros((raw.shape[0], len(spec.channel_names)))
    data[:, : raw.shape[1]] = raw
    ts = device_clock(np.asarray(stamps, dtype=np.float64), spec.sampling_rate)
    markers: list[Marker] = []
    start = 0
    for i in range(1, len(segments) + 1):
        if i == len(segments) or segments[i] != segments[start]:
            if segments[start] != BETWEEN:
                markers.append(Marker(float(ts[start]), "block_start", segments[start], "system"))
                markers.append(Marker(float(ts[i - 1]), "block_end", segments[start], "system"))
            start = i
    manifest: dict[str, Any] = {
        "format_version": 1,
        "timing_version": ARRIVAL_TIMING_VERSION,
        "clock": asdict(ARRIVAL_CLOCK),
        "session_id": path.name.removesuffix(".jsonl.gz"),
        "started_at": float(ts[0]) if ts.size else 0.0,
        "ended_at": float(ts[-1]) if ts.size else 0.0,
        "notes": str(header.get("notes", "")),
        "source": "Ravi, Zenodo 23744414 (CC BY 4.0)",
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
        path=path, manifest=manifest, streams={StreamKind.EEG: (ts, data)}, markers=markers, gaps=[]
    )
