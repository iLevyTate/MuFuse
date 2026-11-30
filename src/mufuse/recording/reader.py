"""Load a MuFuse session folder into aligned numpy arrays, plain (rig) or sealed (015)."""

from __future__ import annotations

import base64
import binascii
import json
import struct
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import numpy as np

from mufuse.acquisition.types import FloatArray, StreamKind
from mufuse.recording.format import Gap, Marker, ReconnectStep
from mufuse.security.vault import SealError, Vault, default_vault


@dataclass(frozen=True)
class LoadedSession:
    path: Path
    manifest: dict[str, Any]
    streams: dict[StreamKind, tuple[FloatArray, FloatArray]]  # kind -> (timestamps, data)
    markers: list[Marker]
    gaps: list[Gap]
    reconnects: list[ReconnectStep] = field(default_factory=list[ReconnectStep])

    @property
    def finalized(self) -> bool:
        return self.manifest["ended_at"] is not None


def load_session(path: Path, vault: Vault | None = None) -> LoadedSession:
    manifest: dict[str, Any] = json.loads((path / "manifest.json").read_text(encoding="utf-8"))
    opener = (vault or default_vault()) if "encryption" in manifest else None
    sid = str(manifest["session_id"])
    streams: dict[StreamKind, tuple[FloatArray, FloatArray]] = {}
    for kind_name, meta in manifest["streams"].items():
        n_cols = len(meta["columns"])
        if opener is not None:
            data = _open_records((path / meta["file"]).read_bytes(), opener, f"{sid}/{kind_name}")
            raw = np.frombuffer(data, dtype="<f8")
        else:
            raw = np.fromfile(path / meta["file"], dtype="<f8")
        rows = raw[: (raw.size // n_cols) * n_cols].reshape(-1, n_cols)  # drop a torn row
        streams[StreamKind(kind_name)] = (
            rows[:, 0].astype(np.float64),
            rows[:, 1:].astype(np.float64),
        )
    return LoadedSession(
        path=path,
        manifest=manifest,
        streams=streams,
        markers=[Marker(**r) for r in _read_jsonl(path, "markers", opener, sid)],
        gaps=[Gap(**r) for r in _read_jsonl(path, "gaps", opener, sid)],
        reconnects=[ReconnectStep(**r) for r in _read_jsonl(path, "reconnects", opener, sid)],
    )


def _open_records(data: bytes, vault: Vault, prefix: str) -> bytes:
    """The sealed chunks of one stream, in order; a chunk cut by a crash is left out."""
    out, pos, i = bytearray(), 0, 0
    while pos + 4 <= len(data):
        (n,) = struct.unpack_from("<I", data, pos)
        if pos + 4 + n > len(data):
            break
        out += vault.open(data[pos + 4 : pos + 4 + n], f"{prefix}/{i}".encode())
        pos, i = pos + 4 + n, i + 1
    return bytes(out)


def _read_jsonl(folder: Path, name: str, vault: Vault | None, sid: str) -> list[dict[str, Any]]:
    path = folder / f"{name}.jsonl"
    if not path.exists():
        return []
    lines = path.read_text(encoding="utf-8").splitlines()
    records: list[dict[str, Any]] = []
    for i, line in enumerate(lines):
        try:
            text = line
            if vault is not None:
                sealed = base64.b64decode(line, validate=True)
                text = vault.open(sealed, f"{sid}/{name}/{i}".encode()).decode("utf-8")
            records.append(json.loads(text))
        except (json.JSONDecodeError, binascii.Error, SealError):
            if vault is None or i == len(lines) - 1:
                break  # a torn final line after a crash (plain files stop at any bad line)
            raise
    return records
