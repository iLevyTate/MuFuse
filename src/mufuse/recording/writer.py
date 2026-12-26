"""Append-only, crash-safe session writer.

Every chunk is appended as little-endian float64 rows (t, channels...) and flushed, so a crash
at any instant leaves a readable session; the manifest is replaced atomically on finalize.
With a vault (015 decision 3) each chunk becomes one sealed record (u32 length + sealed bytes)
bound to its session, stream and index, and each JSONL line is sealed the same way.
"""

from __future__ import annotations

import base64
import json
import os
import struct
import time
from collections.abc import Callable, Iterable, Mapping
from dataclasses import asdict
from importlib.metadata import version
from pathlib import Path
from typing import IO, Any

import numpy as np

from mufuse.acquisition.types import Chunk, DeviceInfo, FloatArray, StreamKind, StreamSpec
from mufuse.recording.format import (
    ARRIVAL_COLUMNS,
    FORMAT_VERSION,
    Gap,
    Marker,
    ReconnectStep,
    arrivals_filename,
    new_session_id,
    stream_filename,
)
from mufuse.security.keystore import NAME as KEY_NAME
from mufuse.security.vault import Vault

_LE_F64 = np.dtype("<f8")


class SessionWriter:
    def __init__(
        self,
        session_dir: Path,
        manifest: dict[str, Any],
        streams: Mapping[StreamKind, StreamSpec],
        clock: Callable[[], float],
        vault: Vault | None = None,
    ) -> None:
        self.session_dir = session_dir
        self._vault = vault
        self._chunks = dict.fromkeys(streams, 0)
        self._lines: dict[str, int] = dict.fromkeys(("markers", "gaps", "reconnects"), 0)
        self._manifest = manifest
        self._streams = streams
        self._clock = clock
        self._files: dict[StreamKind, IO[bytes]] = {
            k: (session_dir / stream_filename(k.value)).open("ab") for k in streams
        }
        self._jsonl = {
            name: (session_dir / f"{name}.jsonl").open("a", encoding="utf-8")
            for name in ("markers", "gaps", "reconnects")
        }
        self._arrivals: dict[StreamKind, IO[bytes]] = {
            k: (session_dir / arrivals_filename(k.value)).open("ab")
            for k, spec in streams.items()
            if spec.arrivals
        }
        self._repeated = dict.fromkeys(self._arrivals, 0)
        self._last_arrival: dict[StreamKind, float] = {}
        self._received = dict.fromkeys(streams, 0)
        self._first_t: dict[StreamKind, float] = {}
        self._last_t: dict[StreamKind, float] = {}
        self._finalized = False

    @classmethod
    def create(
        cls,
        root: Path,
        device: DeviceInfo,
        streams: Mapping[StreamKind, StreamSpec],
        *,
        notes: str = "",
        clock: Callable[[], float] = time.time,
        vault: Vault | None = None,
    ) -> SessionWriter:
        started_at = clock()
        session_id = new_session_id(started_at)
        session_dir = root / session_id
        session_dir.mkdir(parents=True, exist_ok=False)
        about = asdict(device)
        sample_clock = about.pop("clock")
        manifest: dict[str, Any] = {
            "format_version": FORMAT_VERSION,
            "session_id": session_id,
            "started_at": started_at,
            "ended_at": None,
            "notes": notes,
            "software_version": version("mufuse"),
            "device": about,
            "streams": {
                k.value: {
                    "file": stream_filename(k.value),
                    "columns": ["t", *spec.channel_names],
                    "sampling_rate": spec.sampling_rate,
                    "units": ["s", *spec.units],
                    # Optional, like "clock" below: left out when the source does not state it.
                    **({} if spec.lsb is None else {"lsb": [None, *spec.lsb]}),
                    **(_arrivals_entry(k) if spec.arrivals else {}),
                }
                for k, spec in streams.items()
            },
            "completeness": None,
        }
        if sample_clock is not None:
            manifest["clock"] = sample_clock
        if vault is not None:
            manifest["encryption"] = {
                "alg": "AES-256-GCM",
                "key": KEY_NAME,
                "records": "u32 little-endian length + sealed chunk",
            }
        _write_json_atomic(session_dir / "manifest.json", manifest)
        return cls(session_dir, manifest, streams, clock, vault)

    def write(self, chunks: Iterable[Chunk]) -> None:
        for chunk in chunks:
            if chunk.n_samples == 0:
                continue
            kind = chunk.kind
            if kind in self._arrivals:
                # Before the samples, so a crash can leave arrivals without a sample (the reader
                # drops them) but never a sample without its arrival.
                self._append(self._arrivals[kind], f"{kind.value}.arrivals", kind, self._raw(chunk))
            rows = np.column_stack([chunk.timestamps, chunk.data])
            self._append(self._files[kind], kind.value, kind, rows)
            self._chunks[kind] += 1
            self._received[chunk.kind] += chunk.n_samples
            self._first_t.setdefault(chunk.kind, float(chunk.timestamps[0]))
            self._last_t[chunk.kind] = float(chunk.timestamps[-1])

    def _raw(self, chunk: Chunk) -> FloatArray:
        """The chunk's arrival rows, with the repeated stamps counted on the way."""
        if chunk.arrivals is None:  # keep the rows aligned with the samples
            return np.full((chunk.n_samples, len(ARRIVAL_COLUMNS)), np.nan)
        stamps = chunk.arrivals[:, 0]
        before = self._last_arrival.get(chunk.kind, np.nan)
        previous = np.concatenate([[before], stamps[:-1]])
        self._repeated[chunk.kind] += int(np.count_nonzero(stamps == previous))
        self._last_arrival[chunk.kind] = float(stamps[-1])
        return chunk.arrivals

    def _append(self, fh: IO[bytes], name: str, kind: StreamKind, rows: FloatArray) -> None:
        payload = rows.astype(_LE_F64, copy=False).tobytes()
        if self._vault is not None:
            aad = f"{self._manifest['session_id']}/{name}/{self._chunks[kind]}".encode()
            blob = self._vault.seal(payload, aad)
            payload = struct.pack("<I", len(blob)) + blob
        fh.write(payload)
        fh.flush()

    def add_marker(self, marker: Marker) -> None:
        self._append_jsonl("markers", asdict(marker))

    def add_gap(self, gap: Gap) -> None:
        self._append_jsonl("gaps", asdict(gap))

    def add_reconnect_step(self, step: ReconnectStep) -> None:
        self._append_jsonl("reconnects", asdict(step))

    def finalize(self, lost_subpackets: Mapping[StreamKind, int] | None = None) -> None:
        if self._finalized:
            return
        self.close_files()
        self._manifest["ended_at"] = self._clock()
        self._manifest["completeness"] = {
            k.value: {"expected": self._expected(k), "received": self._received[k]}
            for k in self._streams
        }
        if self._arrivals:
            # How often a sample came with the same stamp as the one before it: the driver
            # stamps packets as they arrive, not samples.
            self._manifest["duplicate_share"] = {
                k.value: round(n / self._received[k], 4) if self._received[k] else None
                for k, n in self._repeated.items()
            }
        if lost_subpackets is not None:
            # Lost on the headset link, by the device's own counter. An optional key of
            # format 1: sessions written before it existed do not have it.
            self._manifest["lost_subpackets"] = {
                k.value: int(n) for k, n in lost_subpackets.items()
            }
        _write_json_atomic(self.session_dir / "manifest.json", self._manifest)
        self._finalized = True

    def close_files(self) -> None:
        for fh in (*self._files.values(), *self._arrivals.values(), *self._jsonl.values()):
            if not fh.closed:
                fh.close()

    def _expected(self, kind: StreamKind) -> int:
        if kind not in self._first_t:
            return 0
        span = self._last_t[kind] - self._first_t[kind]
        return round(span * self._streams[kind].sampling_rate) + 1

    def _append_jsonl(self, name: str, record: dict[str, Any]) -> None:
        fh = self._jsonl[name]
        line = json.dumps(record)
        if self._vault is not None:
            i = self._lines[name]
            aad = f"{self._manifest['session_id']}/{name}/{i}".encode()
            line = base64.b64encode(self._vault.seal(line.encode(), aad)).decode("ascii")
            self._lines[name] = i + 1
        fh.write(line + "\n")
        fh.flush()


def _arrivals_entry(kind: StreamKind) -> dict[str, Any]:
    return {"arrivals": {"file": arrivals_filename(kind.value), "columns": list(ARRIVAL_COLUMNS)}}


def _write_json_atomic(path: Path, payload: dict[str, Any]) -> None:
    tmp = path.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(payload, indent=2), encoding="utf-8")
    os.replace(tmp, path)
