"""015 stage 1 inside `mufuse serve`: sessions are recorded sealed, and the app can ask for
everything to be deleted (the engine stops first; the CLI deletes once it has)."""

from __future__ import annotations

import json
import struct
from pathlib import Path

import numpy as np

from mufuse.acquisition.simulated import Rehearsal
from mufuse.companion.serve import Engine
from mufuse.companion.store import Store
from mufuse.recording.reader import load_session
from mufuse.security.vault import default_vault
from tests.conftest import FakeClock
from tests.integration.test_companion_serve import RESTING, Caught, _run


def _sealed_engine(tmp_path: Path) -> tuple[Engine, FakeClock, Caught]:
    clock = FakeClock()
    rehearsal = Rehearsal(RESTING, clock=clock, sleep=clock.advance)
    engine = Engine(
        rehearsal.source,
        Store(tmp_path / "mufuse.db"),
        clock,
        np.random.default_rng(0),
        out=tmp_path / "rec",
        vault=default_vault(),
    )
    caught = Caught(engine)
    engine.start()
    return engine, clock, caught


def test_a_serve_session_is_recorded_sealed(tmp_path: Path) -> None:
    engine, clock, _ = _sealed_engine(tmp_path)
    _run(engine, clock, 3.0)
    engine.stop()
    assert engine.writer is not None
    folder = engine.writer.session_dir
    manifest = json.loads((folder / "manifest.json").read_text(encoding="utf-8"))
    assert manifest["encryption"]["alg"] == "AES-256-GCM"
    session = load_session(folder)
    assert sum(len(ts) for ts, _ in session.streams.values()) > 0
    first = (folder / "eeg.f64").read_bytes()[:4]
    (n,) = struct.unpack("<I", first)
    assert n > 0  # a length-prefixed sealed record, not a raw float


def test_forget_asks_the_engine_to_stop_and_says_so(tmp_path: Path) -> None:
    engine, _, caught = _sealed_engine(tmp_path)
    assert engine.forget_requested is False
    reply = engine.command({"type": "forget"})
    assert reply["type"] == "ok"
    assert engine.forget_requested is True
    assert [m["type"] for m in caught.of("forgetting")] == ["forgetting"]
    engine.stop()
