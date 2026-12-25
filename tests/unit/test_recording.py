from __future__ import annotations

import json
from pathlib import Path
from typing import IO

import numpy as np
import pytest

from mufuse.acquisition.athena import ATHENA_STREAMS, brainflow_streams
from mufuse.acquisition.types import Chunk, DeviceInfo, FloatArray, SampleClock, StreamKind
from mufuse.recording.format import FORMAT_VERSION, Gap, Marker, ReconnectStep, new_session_id
from mufuse.recording.reader import load_session
from mufuse.recording.writer import SessionWriter
from mufuse.security.vault import default_vault
from tests.conftest import FakeClock

DEVICE = DeviceInfo(name="MuseS-TEST", preset="p1041", driver="simulated")


def _eeg(t0: float, n: int) -> Chunk:
    ts = t0 + np.arange(n) / 256
    return Chunk(StreamKind.EEG, ts, np.tile(np.arange(n, dtype=float)[:, None], (1, 8)))


@pytest.fixture
def writer(tmp_path: Path, clock: FakeClock) -> SessionWriter:
    return SessionWriter.create(tmp_path, DEVICE, ATHENA_STREAMS, notes="unit", clock=clock)


def test_session_id_format() -> None:
    sid = new_session_id(1_700_000_000.0)
    assert sid.startswith("20231114T221320Z-")
    assert len(sid.split("-")[1]) == 4


def test_manifest_written_at_start(writer: SessionWriter) -> None:
    manifest = json.loads((writer.session_dir / "manifest.json").read_text())
    assert manifest["format_version"] == FORMAT_VERSION
    assert manifest["ended_at"] is None
    assert manifest["device"]["name"] == "MuseS-TEST"
    assert manifest["streams"]["eeg"]["columns"][:5] == ["t", "TP9", "AF7", "AF8", "TP10"]


def test_round_trip(writer: SessionWriter, clock: FakeClock) -> None:
    writer.write([_eeg(clock.now, 256)])
    writer.write([_eeg(clock.now + 1.0, 256)])
    writer.add_marker(Marker(t=clock.now + 0.5, kind="moment", label="hi", source="keyboard"))
    clock.advance(2.0)
    writer.finalize()

    session = load_session(writer.session_dir)
    ts, data = session.streams[StreamKind.EEG]
    assert ts.shape == (512,)
    assert data.shape == (512, 8)
    assert session.finalized
    assert session.markers[0].label == "hi"
    assert session.manifest["completeness"]["eeg"] == {"expected": 512, "received": 512}


def test_completeness_counts_missing_samples(writer: SessionWriter, clock: FakeClock) -> None:
    writer.write([_eeg(clock.now, 256)])
    writer.write([_eeg(clock.now + 2.0, 256)])  # one second (256 samples) missing
    writer.finalize()
    assert load_session(writer.session_dir).manifest["completeness"]["eeg"] == {
        "expected": 768,
        "received": 512,
    }


def test_gaps_persist(writer: SessionWriter, clock: FakeClock) -> None:
    writer.add_gap(Gap(stream="eeg", start=clock.now, end=clock.now + 3, reason="stall"))
    writer.finalize()
    gap = load_session(writer.session_dir).gaps[0]
    assert gap.reason == "stall"
    assert gap.end == pytest.approx(gap.start + 3)


def test_reconnect_steps_persist(writer: SessionWriter, clock: FakeClock) -> None:
    steps = [
        ReconnectStep(clock.now, "lost", "stall"),
        ReconnectStep(clock.now + 1.0, "attempt"),
        ReconnectStep(clock.now + 17.0, "failed", "no device"),
    ]
    for step in steps:
        writer.add_reconnect_step(step)
    writer.close_files()  # as after a crash: every step was flushed when it happened
    assert load_session(writer.session_dir).reconnects == steps


def test_session_from_before_reconnect_steps_has_none(writer: SessionWriter) -> None:
    writer.finalize()
    (writer.session_dir / "reconnects.jsonl").unlink()
    assert load_session(writer.session_dir).reconnects == []


def test_unfinalized_session_with_partial_row_is_readable(writer: SessionWriter) -> None:
    writer.write([_eeg(0.0, 10)])
    writer.close_files()  # simulate a crash: no finalize
    with (writer.session_dir / "eeg.f64").open("ab") as fh:
        fh.write(b"\x00" * 13)  # torn trailing row
    session = load_session(writer.session_dir)
    assert not session.finalized
    assert session.streams[StreamKind.EEG][0].shape == (10,)


def test_finalize_is_idempotent(writer: SessionWriter) -> None:
    writer.finalize()
    writer.finalize()


def test_lost_subpackets_are_stored_next_to_completeness(
    writer: SessionWriter, clock: FakeClock
) -> None:
    writer.write([_eeg(clock.now, 256)])
    writer.finalize(lost_subpackets={StreamKind.EEG: 3, StreamKind.MOTION: 0, StreamKind.OPTICS: 1})
    manifest = load_session(writer.session_dir).manifest
    assert manifest["lost_subpackets"] == {"eeg": 3, "motion": 0, "optics": 1}
    assert manifest["completeness"]["eeg"] == {"expected": 256, "received": 256}


def test_sessions_without_lost_subpackets_still_load(writer: SessionWriter) -> None:
    writer.finalize()  # as written before the field existed
    session = load_session(writer.session_dir)
    assert session.finalized
    assert "lost_subpackets" not in session.manifest


# Clock and scale -----------------------------------------------------------------------------


def test_manifest_states_the_clock_the_source_gives(tmp_path: Path, clock: FakeClock) -> None:
    stated = SampleClock(source="host", epoch="unix", retimed=True, gap_threshold_s=0.25)
    device = DeviceInfo(name="MuseS-TEST", preset="p1041", driver="brainflow-5.24.0", clock=stated)
    writer = SessionWriter.create(tmp_path, device, ATHENA_STREAMS, clock=clock)
    manifest = json.loads((writer.session_dir / "manifest.json").read_text())  # before close
    writer.finalize()
    expected = {"source": "host", "epoch": "unix", "retimed": True, "gap_threshold_s": 0.25}
    assert manifest["clock"] == expected
    assert load_session(writer.session_dir).manifest["clock"] == expected
    assert "clock" not in manifest["device"]


def test_a_source_that_states_no_clock_or_scale_leaves_both_out(writer: SessionWriter) -> None:
    writer.finalize()  # also how sessions looked before the keys existed
    manifest = load_session(writer.session_dir).manifest
    assert "clock" not in manifest
    assert "clock" not in manifest["device"]
    assert all("lsb" not in stream for stream in manifest["streams"].values())


@pytest.mark.parametrize("sealed", [False, True])
def test_every_eeg_code_survives_a_save_and_load_within_one_lsb(
    tmp_path: Path, clock: FakeClock, sealed: bool
) -> None:
    """A reader needs the manifest alone: columns, units and LSB line up."""
    streams = brainflow_streams("5.24.0")
    codes = np.arange(2**14, dtype=np.float64)
    # muse_athena.cpp, BrainFlow 5.24.0: (raw - 8192) * (1450.0 / 16383.0)
    uv = (codes - 8192.0) * (1450.0 / 16383.0)
    vault = default_vault() if sealed else None
    writer = SessionWriter.create(tmp_path, DEVICE, streams, clock=clock, vault=vault)
    ts = clock.now + np.arange(codes.size) / 256
    writer.write([Chunk(StreamKind.EEG, ts, np.tile(uv[:, None], (1, 8)))])
    writer.finalize()

    session = load_session(writer.session_dir, vault=vault)
    meta = session.manifest["streams"]["eeg"]
    assert len(meta["lsb"]) == len(meta["units"]) == len(meta["columns"])
    assert meta["lsb"][0] is None  # the time column has no scale
    _, data = session.streams[StreamKind.EEG]
    for column, lsb in zip(data.T, meta["lsb"][1:], strict=True):
        assert np.abs(column - uv).max() <= lsb
        np.testing.assert_array_equal(np.round(column / lsb) + 8192, codes)


# Arrivals: the driver's own stamps, kept beside the evened-out ones ---------------------------


def _with_arrivals(t0: float, stamps: list[float]) -> Chunk:
    chunk = _eeg(t0, len(stamps))
    kept = np.column_stack([stamps, np.arange(len(stamps), dtype=float)])
    return Chunk(chunk.kind, chunk.timestamps, chunk.data, kept)


@pytest.fixture(params=[False, True], ids=["plain", "sealed"])
def keeper(tmp_path: Path, clock: FakeClock, request: pytest.FixtureRequest) -> SessionWriter:
    vault = default_vault() if request.param else None
    return SessionWriter.create(
        tmp_path, DEVICE, brainflow_streams("5.24.0"), clock=clock, vault=vault
    )


def test_arrivals_are_kept_row_for_row_and_repeats_are_counted(
    keeper: SessionWriter, clock: FakeClock
) -> None:
    keeper.write([_with_arrivals(clock.now, [1.0, 1.0, 1.0, 2.0])])
    keeper.write([_with_arrivals(clock.now + 1, [2.0, 3.0])])  # repeats the read before
    keeper.finalize()
    session = load_session(keeper.session_dir)
    kept = session.arrivals[StreamKind.EEG]
    assert kept[:, 0].tolist() == [1.0, 1.0, 1.0, 2.0, 2.0, 3.0]
    assert kept[:, 1].tolist() == [0.0, 1.0, 2.0, 3.0, 0.0, 1.0]
    assert session.manifest["streams"]["eeg"]["arrivals"] == {
        "file": "eeg.arrivals.f64",
        "columns": ["t", "package"],
    }
    shares = session.manifest["duplicate_share"]
    assert shares == {"eeg": 0.5, "motion": None, "optics": None}


def test_a_crash_between_arrivals_and_samples_leaves_a_readable_session(
    keeper: SessionWriter, clock: FakeClock, monkeypatch: pytest.MonkeyPatch
) -> None:
    keeper.write([_with_arrivals(clock.now, [1.0, 2.0])])
    append = keeper._append  # pyright: ignore[reportPrivateUsage]

    def cut(fh: IO[bytes], name: str, kind: StreamKind, rows: FloatArray) -> None:
        if name == "eeg":
            raise OSError("disk full")
        append(fh, name, kind, rows)

    monkeypatch.setattr(keeper, "_append", cut)
    with pytest.raises(OSError, match="disk full"):
        keeper.write([_with_arrivals(clock.now + 1, [3.0, 4.0])])
    keeper.close_files()
    session = load_session(keeper.session_dir)
    assert session.streams[StreamKind.EEG][0].size == 2
    assert session.arrivals[StreamKind.EEG][:, 0].tolist() == [1.0, 2.0]


def test_samples_without_arrivals_do_not_shift_the_rows(
    keeper: SessionWriter, clock: FakeClock
) -> None:
    keeper.write([_eeg(clock.now, 2)])
    keeper.write([_with_arrivals(clock.now + 1, [5.0])])
    keeper.finalize()
    kept = load_session(keeper.session_dir).arrivals[StreamKind.EEG][:, 0]
    np.testing.assert_array_equal(kept, [np.nan, np.nan, 5.0])


def test_a_source_that_keeps_no_arrivals_records_as_before(writer: SessionWriter) -> None:
    writer.finalize()  # also how sessions looked before arrivals were kept
    session = load_session(writer.session_dir)
    assert session.arrivals == {}
    assert "duplicate_share" not in session.manifest
    assert all("arrivals" not in stream for stream in session.manifest["streams"].values())
    assert not list(writer.session_dir.glob("*.arrivals.f64"))


def test_a_chunk_needs_one_arrival_per_sample() -> None:
    with pytest.raises(ValueError, match="arrivals"):
        Chunk(StreamKind.EEG, np.arange(3.0), np.zeros((3, 8)), np.zeros((2, 2)))
