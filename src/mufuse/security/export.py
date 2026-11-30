"""Export in plain form (015 decision 6): the store's tables as CSV and every recording as raw
samples, to a folder the person chose. Nothing written here is encrypted; the caller says so.
Features per second are remade from the exported recordings with `mufuse features`.
"""

from __future__ import annotations

import csv
import json
from collections.abc import Iterable, Sequence
from dataclasses import asdict
from pathlib import Path

import numpy as np

from mufuse.companion.store import Store
from mufuse.recording.format import stream_filename
from mufuse.recording.reader import load_session


def _csv(path: Path, header: Sequence[str], rows: Iterable[Sequence[object]]) -> Path:
    with path.open("w", encoding="utf-8", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(header)
        w.writerows(["" if v is None else v for v in row] for row in rows)
    return path


def export_tables(dest: Path, store: Store) -> list[Path]:
    dest.mkdir(parents=True, exist_ok=True)
    sessions = store.sessions_full()
    return [
        _csv(dest / "sessions.csv", ["id", "started_t", "ended_t", "recording"], sessions),
        _csv(
            dest / "checkins.csv",
            ["id", "session", "asked_t", "source", "answer", "text", "answered_t", "closed_t"],
            (
                (c.id, c.session, c.asked_t, c.source, c.answer, c.text, c.answered_t, c.closed_t)
                for c in store.checkins()
            ),
        ),
        _csv(
            dest / "marks.csv",
            ["session", "t", "label", "source"],
            ((sid, m.t, m.label, m.source) for sid, *_ in sessions for m in store.marks(sid)),
        ),
        _csv(
            dest / "observations.csv",
            ["session", "series", "direction", "start_t", "end_t"],
            ((o.session, o.series, o.direction, o.start, o.end) for o in store.observations()),
        ),
        _csv(
            dest / "journal.csv",
            ["session", "t", "text", "tags"],
            ((n.session, n.t, n.text, ";".join(n.tags)) for n in store.notes()),
        ),
        _csv(
            dest / "context.csv",
            ["start_t", "end_t", "tag", "label"],
            ((c.start, c.end, c.tag, c.label) for c in store.context()),
        ),
    ]


def export_recording(folder: Path, dest: Path) -> list[Path]:
    """One session folder, opened and written back plain (the rig's format 1)."""
    session = load_session(folder)
    dest.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []
    for kind, (ts, data) in session.streams.items():
        f = dest / stream_filename(kind.value)
        f.write_bytes(np.column_stack([ts, data]).astype("<f8").tobytes())
        written.append(f)
    for name, records in (
        ("markers", session.markers),
        ("gaps", session.gaps),
        ("reconnects", session.reconnects),
    ):
        f = dest / f"{name}.jsonl"
        f.write_text("".join(json.dumps(asdict(r)) + "\n" for r in records), encoding="utf-8")
        written.append(f)
    manifest = {k: v for k, v in session.manifest.items() if k != "encryption"}
    f = dest / "manifest.json"
    f.write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    written.append(f)
    return written


def export_all(dest: Path, store: Store, recordings: Path) -> list[Path]:
    written = export_tables(dest, store)
    if recordings.exists():
        for folder in sorted(recordings.iterdir()):
            if (folder / "manifest.json").exists():
                written += export_recording(folder, dest / "recordings" / folder.name)
    return written
