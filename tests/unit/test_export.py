import csv
import json
from pathlib import Path

import numpy as np
import pytest
from typer.testing import CliRunner

from mufuse import paths
from mufuse.acquisition.athena import brainflow_streams
from mufuse.acquisition.types import Chunk, DeviceInfo, StreamKind
from mufuse.cli import app
from mufuse.companion.store import Store
from mufuse.recording.reader import load_session
from mufuse.recording.writer import SessionWriter
from mufuse.security.export import export_all
from mufuse.security.vault import default_vault
from tests.conftest import FakeClock
from tests.unit.test_recording_sealed import _write


def _store(path: Path) -> Store:
    s = Store(path)
    sess = s.start_session(t=1.0, recording="r1")
    c = s.ask(sess, t=2.0, source="random", order=["worry"])
    s.answer(c, t=3.0, answer="worry", text="the deadline")
    s.mark(sess, t=4.0, label="coffee", source="app")
    s.note(t=5.0, text="slept badly", tags=["sleep"], session=sess)
    s.observation_started(sess, series="alpha_share", direction="higher", t=6.0)
    s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics")
    return s


def _rows(path: Path) -> list[dict[str, str]]:
    with path.open(encoding="utf-8", newline="") as fh:
        return list(csv.DictReader(fh))


def test_tables_and_recordings_come_out_plain(tmp_path: Path) -> None:
    store = _store(tmp_path / "m.db")
    sealed = _write(tmp_path / "rec", default_vault())
    dest = tmp_path / "out"
    written = export_all(dest, store, tmp_path / "rec")
    assert _rows(dest / "checkins.csv")[0]["answer"] == "worry"
    assert _rows(dest / "checkins.csv")[0]["text"] == "the deadline"
    assert _rows(dest / "marks.csv")[0]["label"] == "coffee"
    assert _rows(dest / "journal.csv")[0]["tags"] == "sleep"
    assert _rows(dest / "observations.csv")[0]["series"] == "alpha_share"
    assert _rows(dest / "context.csv")[0]["label"] == "standup"
    assert _rows(dest / "sessions.csv")[0]["recording"] == "r1"

    plain_dir = dest / "recordings" / sealed.name
    manifest = json.loads((plain_dir / "manifest.json").read_text(encoding="utf-8"))
    assert "encryption" not in manifest
    original, copy = load_session(sealed), load_session(plain_dir)
    for kind, (ts, data) in original.streams.items():
        np.testing.assert_array_equal(copy.streams[kind][0], ts)
        np.testing.assert_array_equal(copy.streams[kind][1], data)
    assert copy.markers == original.markers
    assert plain_dir / "manifest.json" in written


def test_a_recording_comes_out_with_its_arrivals(tmp_path: Path, clock: FakeClock) -> None:
    device = DeviceInfo(name="MuseS-TEST", preset="p1041", driver="brainflow-5.24.0")
    writer = SessionWriter.create(
        tmp_path / "rec",
        device,
        brainflow_streams("5.24.0"),
        clock=clock,
        vault=default_vault(),
    )
    ts, kept = clock.now + np.arange(8) / 256, np.arange(16.0).reshape(8, 2)
    writer.write([Chunk(StreamKind.EEG, ts, np.zeros((8, 8)), kept)])
    writer.finalize()
    export_all(tmp_path / "out", _store(tmp_path / "m.db"), tmp_path / "rec")
    copy = load_session(tmp_path / "out" / "recordings" / writer.session_dir.name)
    np.testing.assert_array_equal(copy.arrivals[StreamKind.EEG], kept)


def test_no_recordings_folder_is_fine(tmp_path: Path) -> None:
    store = _store(tmp_path / "m.db")
    written = export_all(tmp_path / "out", store, tmp_path / "none")
    assert (tmp_path / "out" / "checkins.csv") in written


def test_the_command_says_it_is_not_encrypted(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(paths, "recordings_home", lambda: tmp_path / "rec")
    monkeypatch.setattr("mufuse.companion.store.default_path", lambda: tmp_path / "m.db")
    _store(tmp_path / "m.db").close()
    result = CliRunner().invoke(app, ["export", str(tmp_path / "out")])
    assert result.exit_code == 0, result.output
    assert "not encrypted" in result.output
    assert (tmp_path / "out" / "checkins.csv").exists()


def test_every_measure_comes_out_per_minute_and_per_second(tmp_path: Path) -> None:
    # 023: all the data, viewable without MuFuse
    from mufuse.features.engine import SERIES
    from mufuse.features.usual import Minute

    store = _store(tmp_path / "m.db")
    (sid, *_), *_ = store.sessions_full()
    store.add_minute(sid, Minute(t=60.0, n_good=50, values={"alpha_share": 0.3, "hbo_far": 0.02}))
    sealed = _write(tmp_path / "rec", default_vault())
    dest = tmp_path / "out"
    export_all(dest, store, tmp_path / "rec")
    (minute,) = _rows(dest / "minutes.csv")
    assert minute["alpha_share"] == "0.3"
    assert minute["hbo_far"] == "0.02"
    assert set(SERIES) <= set(minute)
    assert "minutes.csv" in (dest / "README.txt").read_text(encoding="utf-8")
    features = dest / "recordings" / sealed.name / "features.csv"
    assert features.exists()
    with features.open(encoding="utf-8", newline="") as fh:
        header = next(csv.reader(fh))
    assert header[0] == "t"
    assert {"alpha_share", "tp9_alpha_share", "hbr_far", "gyro_dps", "battery_pct"} <= set(header)
