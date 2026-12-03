"""045: the engine waits for the headband instead of exiting, says when it is found and when it
has been off a while, and stops when the app asks."""

from __future__ import annotations

import json
from dataclasses import replace
from pathlib import Path

import numpy as np

from mufuse.acquisition.simulated import Rehearsal
from mufuse.acquisition.source import HeadbandSource
from mufuse.acquisition.types import SourceError
from mufuse.cli import _serve_loop
from mufuse.companion.serve import OFF_NOTICE_S, Engine
from mufuse.companion.store import Store
from tests.conftest import FakeClock
from tests.integration.test_companion_serve import EXAMPLES, RESTING, Caught, _run, _same_shape


class _Refuses:
    """A headband that is off for its first `times` connection attempts (each a 16 s scan)."""

    def __init__(self, rehearsal: Rehearsal, clock: FakeClock, times: int) -> None:
        self.rehearsal, self.clock, self.left = rehearsal, clock, times

    def __call__(self) -> HeadbandSource:
        source = self.rehearsal.source()
        if self.left > 0:
            self.left -= 1

            def refuse() -> None:
                self.clock.advance(16.0)
                raise SourceError("No headband found.")

            source.start = refuse  # type: ignore[method-assign]
        return source


def _engine(
    tmp_path: Path, *, off_at_start: int = 0, wearer=RESTING
) -> tuple[Engine, FakeClock, Caught]:
    clock = FakeClock()
    rehearsal = Rehearsal(wearer, clock=clock, sleep=clock.advance)
    engine = Engine(
        _Refuses(rehearsal, clock, off_at_start),
        Store(tmp_path / "mufuse.db"),
        clock,
        np.random.default_rng(0),
        out=tmp_path / "rec",
    )
    caught = Caught(engine)
    engine.start()
    return engine, clock, caught


def _headband(caught: Caught) -> list[str]:
    return [m["state"] for m in caught.of("headband")]


def test_with_the_headband_off_the_engine_waits_and_says_so(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, off_at_start=99)
    _run(engine, clock, 5.0)
    assert engine.waiting
    assert engine.session == 0  # no session and no recording until the headband is on
    assert not (tmp_path / "rec").exists()
    assert caught.drain()[0]["type"] == "hello"
    status = caught.of("status")[-1]
    assert status["link"] == "waiting"
    assert status["line"] == "looking for the headband · turn it on"
    assert status["sensors"] == {}
    assert _headband(caught) == []
    engine.stop()


def test_once_the_headband_turns_on_it_starts_reading_and_says_so(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, off_at_start=2)
    _run(engine, clock, 60.0)
    assert not engine.waiting
    assert engine.session > 0
    assert engine.writer is not None
    assert engine.writer.session_dir.exists()
    [found] = caught.of("headband")
    assert found["state"] == "found"
    assert found["text"] == "Headband found · recording"
    assert caught.of("status")[-1]["link"] == "streaming"
    hellos = caught.of("hello")
    assert hellos[-1]["session"] == engine.session  # the app learns the new session
    engine.stop()


def test_with_the_headband_on_at_start_it_is_found_at_once(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path)
    _run(engine, clock, 2.0)
    assert _headband(caught) == ["found"]
    engine.stop()


def test_a_short_dropout_says_nothing(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, wearer=replace(RESTING, off=((20.0, 26.0),)))
    _run(engine, clock, 80.0)
    assert _headband(caught) == ["found"]
    engine.stop()


def test_off_a_while_says_so_then_says_when_it_is_back(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, wearer=replace(RESTING, off=((20.0, 120.0),)))
    up = clock.now  # the script's times count from the connection
    _run(engine, clock, 200.0)
    off, back = caught.of("headband")[1:]
    assert off["state"] == "off"
    assert off["text"] == "Headband off · paused, recording resumes when it is back"
    assert OFF_NOTICE_S <= off["t"] - (up + 20.0) < OFF_NOTICE_S + 8.0
    assert back["state"] == "back"
    assert back["text"] == "Headband back · recording"
    engine.stop()


def test_while_waiting_only_stop_and_forget_are_taken(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, off_at_start=99)
    _run(engine, clock, 2.0)
    reply = engine.command({"type": "mark"})
    assert reply == {**reply, "type": "error", "error": "the headband is not on yet"}
    assert engine.command({"type": "stop"})["type"] == "ok"
    engine.stop()


def test_stop_asks_the_loop_to_end_and_says_so(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path)
    assert engine.stop_requested is False
    assert engine.command({"type": "stop"})["type"] == "ok"
    assert engine.stop_requested is True
    [stopping] = caught.of("stopping")
    _same_shape(stopping, json.loads((EXAMPLES / "stopping.json").read_text(encoding="utf-8")))
    _serve_loop(engine, None, clock=clock, sleep=clock.advance)  # returns at once
    engine.stop()
