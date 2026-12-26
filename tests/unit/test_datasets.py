"""016 stage a: the public datasets, fetched into the cache and read as sessions."""

from __future__ import annotations

import gzip
import hashlib
import io
import json
import zipfile
from pathlib import Path

import numpy as np
import pytest

from mufuse import paths
from mufuse.acquisition.simulated import resting_eeg
from mufuse.acquisition.types import StreamKind
from mufuse.datasets import registry
from mufuse.datasets.fetch import ChecksumError, fetch, installed
from mufuse.datasets.heroic import load_heroic, sessions, subject_of
from mufuse.datasets.ravi import EEG_FILES, NO_MOTION, device_clock, load_ravi
from mufuse.features.engine import extract


@pytest.fixture
def home(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    monkeypatch.setattr(paths, "data_home", lambda: tmp_path / "mufuse")
    return tmp_path / "mufuse"


def test_every_dataset_names_its_licence_source_and_checksum() -> None:
    for d in registry.DATASETS.values():
        assert d.licence
        assert d.url.startswith(("https://zenodo.org/", "https://s3.amazonaws.com/openneuro.org/"))
        if isinstance(d, registry.Dataset):
            assert d.checksum.split(":")[0] in {"md5", "sha256"}
    assert registry.DATASETS["ravi-athena"].mb == 38


def _zip_with(name: str, data: bytes) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr(name, data)
        z.writestr("__MACOSX/folder/._readme.md", b"mac")
        z.writestr("folder/.DS_Store", b"mac")
        z.writestr("../outside.txt", b"never")
    return buf.getvalue()


def test_fetch_checks_the_checksum_and_unpacks(home: Path) -> None:
    payload = _zip_with("folder/readme.md", b"hello")
    d = registry.Dataset(
        "demo",
        "Demo",
        "https://zenodo.org/x.zip",
        "x.zip",
        "md5:" + hashlib.md5(payload).hexdigest(),
        "CC0",
        1,
    )

    def download(url: str, to: Path) -> None:
        to.write_bytes(payload)

    folder = fetch(d, download=download)
    assert (folder / "folder" / "readme.md").read_bytes() == b"hello"
    assert not (folder / "__MACOSX").exists()
    assert not (folder / "folder" / ".DS_Store").exists()
    assert not (folder.parent / "outside.txt").exists()
    assert installed(d)
    assert json.loads((folder / "SOURCE.json").read_text())["licence"] == "CC0"
    assert fetch(d, download=lambda u, t: pytest.fail("fetched twice")) == folder


def test_a_wrong_download_is_deleted(home: Path) -> None:
    d = registry.Dataset(
        "demo", "Demo", "https://zenodo.org/x.zip", "x.zip", "md5:" + "0" * 32, "CC0", 1
    )

    def wrong(url: str, to: Path) -> None:
        to.write_bytes(b"wrong")

    with pytest.raises(ChecksumError):
        fetch(d, download=wrong)
    assert not installed(d)


def _ravi_file(path: Path, seconds: float = 4.0) -> None:
    rows = [
        json.dumps({"header": True, "protocol": [{"segment": "eyes_closed_rest", "seconds": 2}]})
    ]
    n = int(seconds * 256)
    t0 = 1_789_417_344_518
    # a real head is never silent, and its spectrum falls as EEG's does (rules v3 read that)
    noise = resting_eeg(np.arange(n) / 256, 1.5) + np.random.default_rng(1).normal(0, 1, (n, 4))
    for i in range(n):
        seg = "eyes_closed_rest" if i < n / 2 else "eyes_open_rest"
        alpha = 20 * np.sin(2 * np.pi * 10 * i / 256) if seg == "eyes_closed_rest" else 0.0
        stamp = t0 + (i // 12) * 47  # arrival in bursts, as the dataset says
        rows.append(
            json.dumps(
                {
                    "kind": "eeg",
                    "mono_ts_ms": stamp,
                    "segment": seg,
                    "tp9": 800.0 + noise[i, 0],
                    "af7": 800.0 + alpha + noise[i, 1],
                    "af8": 800.0 + alpha + noise[i, 2],
                    "tp10": 800.0 + noise[i, 3],
                }
            )
        )
        if i % 256 == 0:
            rows.append(json.dumps({"kind": "status", "mono_ts_ms": stamp, "battery_percent": 50}))
    path.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(path, "wt", encoding="utf-8") as f:
        f.write("\n".join(rows) + "\n")


def test_ravi_reads_as_a_session_with_its_segments(tmp_path: Path) -> None:
    f = tmp_path / "eeg" / "2026-09-14_raw.jsonl.gz"
    _ravi_file(f)
    session = load_ravi(f)
    assert session.manifest["timing_version"] == "2"
    # The files hold arrival times and do not say what they count from, nor the signal's scale.
    assert session.manifest["clock"] == {
        "source": "host",
        "epoch": None,
        "retimed": True,
        "gap_threshold_s": 0.25,
    }
    assert "lsb" not in session.manifest["streams"]["eeg"]
    ts, data = session.streams[StreamKind.EEG]
    assert data.shape == (1024, 8)
    assert np.all(np.diff(ts) > 0)  # retimed: strictly increasing
    assert abs((ts[-1] - ts[0]) - 1023 / 256) < 0.2
    assert abs(float(np.median(data[:, 1]))) < 5  # the ~800 µV offset is removed
    labels = [(m.kind, m.label) for m in session.markers]
    assert labels[:2] == [("block_start", "eyes_closed_rest"), ("block_end", "eyes_closed_rest")]
    assert ("block_start", "eyes_open_rest") in labels


def test_the_raw_files_are_named() -> None:
    assert "2026-09-14_raw.jsonl.gz" in EEG_FILES


def test_the_device_clock_keeps_even_steps_and_real_gaps() -> None:
    arrivals = np.r_[
        np.repeat(np.arange(0, 1, 0.05), 13)[:256], 2.0 + np.repeat(np.arange(0, 1, 0.05), 13)[:256]
    ]
    ts = device_clock(arrivals, 256.0)
    np.testing.assert_allclose(np.diff(ts[:256]), 1 / 256)
    assert ts[256] - ts[255] > 0.25


def test_a_burst_cannot_hide_the_gap_before_the_next_packet() -> None:
    arrivals = 1_700_000_000.0 + np.repeat([0.0, 0.251, 0.501], 12)
    ts = device_clock(arrivals, 256.0)
    assert ts.size == arrivals.size
    assert np.all(np.diff(ts) > 0)
    assert np.flatnonzero(np.diff(ts) > 0.25).tolist() == [11]


def test_an_old_arrival_does_not_create_a_gap_when_the_clock_recovers() -> None:
    ts = device_clock(np.array([1000.0, 999.69, 1000.01, 1000.27]), 256.0)
    np.testing.assert_allclose(np.diff(ts[:3]), 1 / 256)
    assert ts[3] - ts[2] > 0.25


def test_the_cli_lists_and_refuses_unknown_names(home: Path) -> None:
    from typer.testing import CliRunner

    from mufuse.cli import app

    runner = CliRunner()
    listed = runner.invoke(app, ["datasets", "list"])
    assert listed.exit_code == 0, listed.output
    assert "ravi-athena" in listed.output
    assert runner.invoke(app, ["datasets", "fetch", "nope"]).exit_code != 0


def test_without_motion_data_spectra_need_the_explicit_allowance(tmp_path: Path) -> None:
    f = tmp_path / "eeg" / "x.jsonl.gz"
    _ravi_file(f, seconds=20.0)
    session = load_ravi(f)
    assert not any(fr.values.get("alpha_share") is not None for fr in extract(session))
    allowed = extract(session, ignore=NO_MOTION)
    assert any(fr.values.get("alpha_share") is not None for fr in allowed)


def _heroic_folder(root: Path) -> Path:
    folder = root / "sub003" / "in_lab" / "20240114-114110_RemoteStudy_Participant"
    folder.mkdir(parents=True)
    noise = np.random.default_rng(2).normal(0.0, 4.0, size=(256 * 30, 4))
    lines = ["timestamps,TP9,AF7,AF8,TP10,marker"]
    for i in range(256 * 30):
        t = 1_705_250_476.0 + (i // 12) * 0.047
        second = i / 256
        mark = 0
        if i % 256 == 0 and 5 <= second < 15:
            mark = 3
        elif i % 256 == 0 and 15 <= second < 25:
            mark = 4
        x = noise[i]
        lines.append(f"{t:.3f},{x[0]:.3f},{x[1]:.3f},{x[2]:.3f},{x[3]:.3f},{mark}")
    (folder / "EEG.csv").write_text("\n".join(lines) + "\n", encoding="utf-8")
    return folder


def test_heroic_marks_become_eyes_closed_and_open_blocks(tmp_path: Path) -> None:
    folder = _heroic_folder(tmp_path)
    assert sessions(tmp_path) == [folder]
    assert subject_of(folder) == "sub003"
    session = load_heroic(folder)
    ts, data = session.streams[StreamKind.EEG]
    assert data.shape == (256 * 30, 8)
    assert np.all(np.diff(ts) > 0)
    # Each packet shares a timestamp. A marker belongs to its own row in that packet.
    assert [m.t for m in session.markers] == [ts[s * 256] for s in (5, 15, 15, 25)]
    assert session.manifest["timing_version"] == "2"
    # The files hold arrival times and do not say what they count from, nor the signal's scale.
    assert session.manifest["clock"] == {
        "source": "host",
        "epoch": None,
        "retimed": True,
        "gap_threshold_s": 0.25,
    }
    assert "lsb" not in session.manifest["streams"]["eeg"]
    found = [(m.kind, m.label, round(m.t - float(ts[0]))) for m in session.markers]
    assert found == [
        ("block_start", "eyes_closed_rest", 5),
        ("block_end", "eyes_closed_rest", 15),
        ("block_start", "eyes_open_rest", 15),
        ("block_end", "eyes_open_rest", 25),
    ]
