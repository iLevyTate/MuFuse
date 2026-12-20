import struct
from pathlib import Path

import numpy as np
import pytest

from mufuse.acquisition.athena import ATHENA_STREAMS
from mufuse.acquisition.types import Chunk, DeviceInfo, StreamKind
from mufuse.recording.format import Gap, Marker
from mufuse.recording.reader import load_session
from mufuse.recording.writer import SessionWriter
from mufuse.security.vault import SealError, Vault, default_vault

DEVICE = DeviceInfo(name="sim", preset="p1041", driver="sim")
EEG = {StreamKind.EEG: ATHENA_STREAMS[StreamKind.EEG]}


def _chunk(t0: float, n: int = 8) -> Chunk:
    width = len(EEG[StreamKind.EEG].channel_names)
    ts = t0 + np.arange(n) / 256.0
    return Chunk(StreamKind.EEG, ts, np.full((n, width), 7.25))


def _write(root: Path, vault: Vault | None, chunks: int = 3) -> Path:
    w = SessionWriter.create(root, DEVICE, EEG, clock=lambda: 1_700_000_000.0, vault=vault)
    for i in range(chunks):
        w.write([_chunk(float(i))])
    w.add_marker(Marker(t=1.0, kind="moment", label="coffee", source="app"))
    w.add_gap(Gap(stream="eeg", start=1.5, end=2.0, reason="stall"))
    w.finalize()
    return w.session_dir


@pytest.mark.parametrize("sealed", [False, True])
def test_each_marker_can_be_read_on_the_sample_clock_before_close(
    tmp_path: Path, sealed: bool
) -> None:
    vault = default_vault() if sealed else None
    writer = SessionWriter.create(tmp_path, DEVICE, EEG, vault=vault)
    try:
        chunk = _chunk(1_700_000_000.0)
        writer.write([chunk])
        for index in (1, 7):
            stamp = float(chunk.timestamps[index])
            writer.add_marker(Marker(t=stamp, kind="moment", label="test", source="app"))
            live = load_session(writer.session_dir, vault=vault)
            assert not live.finalized
            assert live.markers[-1].t == live.streams[StreamKind.EEG][0][index]
    finally:
        writer.finalize()


def test_a_sealed_session_reads_back_the_same_as_a_plain_one(tmp_path: Path) -> None:
    plain = load_session(_write(tmp_path / "p", None))
    sealed_dir = _write(tmp_path / "s", default_vault())
    assert struct.pack("<d", 7.25) not in (sealed_dir / "eeg.f64").read_bytes()
    assert b"coffee" not in (sealed_dir / "markers.jsonl").read_bytes()
    sealed = load_session(sealed_dir)
    for kind, (ts, data) in plain.streams.items():
        np.testing.assert_array_equal(sealed.streams[kind][0], ts)
        np.testing.assert_array_equal(sealed.streams[kind][1], data)
    assert sealed.markers == plain.markers
    assert sealed.gaps == plain.gaps
    assert sealed.manifest["encryption"]["alg"] == "AES-256-GCM"
    assert "encryption" not in plain.manifest


def test_a_cut_last_chunk_loses_only_that_chunk(tmp_path: Path) -> None:
    d = _write(tmp_path, default_vault(), chunks=3)
    f = d / "eeg.f64"
    f.write_bytes(f.read_bytes()[:-5])
    ts, _ = load_session(d).streams[StreamKind.EEG]
    assert len(ts) == 16


def test_a_cut_last_line_is_dropped(tmp_path: Path) -> None:
    d = _write(tmp_path, default_vault())
    f = d / "markers.jsonl"
    f.write_bytes(f.read_bytes()[:-9])
    assert load_session(d).markers == []


def test_swapped_chunks_are_refused(tmp_path: Path) -> None:
    d = _write(tmp_path, default_vault(), chunks=2)
    raw = (d / "eeg.f64").read_bytes()
    (n,) = struct.unpack("<I", raw[:4])
    (d / "eeg.f64").write_bytes(raw[4 + n :] + raw[: 4 + n])
    with pytest.raises(SealError):
        load_session(d)


def test_another_key_cannot_read_it(tmp_path: Path) -> None:
    d = _write(tmp_path, default_vault())
    with pytest.raises(SealError):
        load_session(d, vault=Vault(b"\x02" * 32))
