"""015 decision 31: an engine the app started stops when that app has gone; export runs outside the
engine lock so the headband loop never waits for it."""

from __future__ import annotations

import os
import threading
from pathlib import Path

import pytest

from mufuse.cli import _serve_loop, parent_watch
from tests.integration.test_companion_serve import _engine


class _Clock:
    def __init__(self) -> None:
        self.t = 0.0

    def __call__(self) -> float:
        return self.t

    def sleep(self, s: float) -> None:
        self.t += s


def test_the_loop_ends_when_it_is_no_longer_wanted(tmp_path: Path) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    clock = _Clock()
    asked: list[float] = []

    def wanted() -> bool:
        asked.append(clock.t)
        return clock.t < 5.0

    _serve_loop(engine, None, clock=clock, sleep=clock.sleep, wanted=wanted)
    assert 5.0 <= clock.t < 8.0
    assert len(asked) <= 5  # checked every couple of seconds, not every step
    engine.stop()


def test_without_a_parent_the_engine_is_always_wanted() -> None:
    assert parent_watch(None)() is True


def test_a_parent_that_is_gone_ends_the_watch(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setattr("mufuse.security.forget.process_alive", lambda pid: pid == os.getpid())
    assert parent_watch(os.getpid())() is True
    assert parent_watch(424242)() is False


def test_export_does_not_hold_the_engine_lock(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    inside = threading.Event()
    release = threading.Event()

    def slow_export(dest: Path, store: object, recordings: Path) -> list[Path]:
        inside.set()
        release.wait(5)
        return []

    monkeypatch.setattr("mufuse.companion.serve.export_all", slow_export)
    monkeypatch.setattr("mufuse.companion.serve.export_folder", lambda now: tmp_path / "out")
    worker = threading.Thread(target=engine.command, args=({"type": "export"},))
    worker.start()
    assert inside.wait(5)
    got = threading.Event()
    threading.Thread(target=lambda: (engine.status(), got.set())).start()
    assert got.wait(2), "status waited for the export"
    release.set()
    worker.join(5)
    engine.stop()
