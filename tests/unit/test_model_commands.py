"""015 stage 4 for the window: the chat model's status, fetching it in the background with
progress, and choosing one (first run offers the download; decisions 25-26, 33)."""

from __future__ import annotations

import threading
from pathlib import Path

import pytest

from mufuse import paths
from mufuse.chat import llm_files
from tests.integration.test_companion_serve import _engine


@pytest.fixture
def home(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    data = tmp_path / "mufuse"
    monkeypatch.setattr(paths, "data_home", lambda: data)
    monkeypatch.setattr(paths, "models_home", lambda: data / "Models")
    monkeypatch.setattr(llm_files, "total_ram", lambda: 16 * 2**30)
    return data


def test_status_before_anything_is_installed(home: Path, tmp_path: Path) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    status = engine.command({"type": "model"})
    assert status["installed"] is None
    assert status["offer"]["name"] == llm_files.RECOMMENDED.name
    assert status["offer"]["mb"] == llm_files.RECOMMENDED.mb
    assert status["fetching"] is False
    assert status["progress"] is None
    assert status["own"] == []
    engine.stop()


def test_small_machines_are_offered_the_small_model(
    home: Path, tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setattr(llm_files, "total_ram", lambda: 6 * 2**30)
    engine, _, _ = _engine(tmp_path, record=False)
    assert engine.command({"type": "model"})["offer"]["name"] == llm_files.SMALL.name
    engine.stop()


def test_fetching_runs_in_the_background_and_reports_progress(
    home: Path, tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    gate = threading.Event()
    seen: list[str] = []

    def fake_runtime(backend: str) -> Path:
        seen.append(backend)
        return llm_files.runtime_dir(backend)

    def fake_fetch(pinned: llm_files.Pinned, folder: Path, *a: object, **k: object) -> Path:
        folder.mkdir(parents=True, exist_ok=True)
        staged = folder / (pinned.name + ".staged")
        staged.write_bytes(b"x" * (2**20))
        staged.replace(folder / (pinned.name + ".partial"))  # appears whole, as 1 MB
        gate.wait(5)
        (folder / (pinned.name + ".partial")).replace(folder / pinned.name)
        return folder / pinned.name

    monkeypatch.setattr("mufuse.companion.serve.install_runtime", fake_runtime)
    monkeypatch.setattr("mufuse.companion.serve.fetch", fake_fetch)
    engine, _, _ = _engine(tmp_path, record=False)
    assert engine.command({"type": "model_fetch"})["type"] == "ok"
    status = engine.command({"type": "model"})
    for _ in range(200):
        status = engine.command({"type": "model"})
        if status["progress"] is not None:
            break
        threading.Event().wait(0.01)
    assert status["fetching"] is True
    moving = status["progress"]
    assert moving is not None
    assert moving["file"] == llm_files.RECOMMENDED.name
    assert moving["done_mb"] == 1
    assert engine.command({"type": "model_fetch"})["type"] == "ok"  # a second ask is harmless
    gate.set()
    engine.wait_for_fetch(5)
    status = engine.command({"type": "model"})
    assert status["fetching"] is False
    assert status["installed"] == llm_files.RECOMMENDED.name
    assert status["error"] is None
    assert seen == ["cpu", "vulkan"]
    engine.stop()


def test_a_failed_fetch_says_why(
    home: Path, tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    def broken(*a: object, **k: object) -> Path:
        raise llm_files.ChecksumError("sha256 does not match")

    monkeypatch.setattr("mufuse.companion.serve.install_runtime", lambda b: Path())
    monkeypatch.setattr("mufuse.companion.serve.fetch", broken)
    engine, _, _ = _engine(tmp_path, record=False)
    engine.command({"type": "model_fetch"})
    engine.wait_for_fetch(5)
    assert "sha256" in engine.command({"type": "model"})["error"]
    engine.stop()


def test_choosing_a_model(home: Path, tmp_path: Path) -> None:
    folder = llm_files.llm_dir()
    folder.mkdir(parents=True)
    (folder / "mine.gguf").write_bytes(b"x")
    engine, _, _ = _engine(tmp_path, record=False)
    assert engine.command({"type": "model_use", "file": "gone.gguf"})["type"] == "error"
    assert engine.command({"type": "model_use", "file": "mine.gguf"})["type"] == "ok"
    status = engine.command({"type": "model"})
    assert status["installed"] == "mine.gguf"
    assert status["own"] == ["mine.gguf"]
    engine.stop()


def test_total_ram_is_a_number() -> None:
    ram = llm_files.total_ram()
    assert ram is None or ram > 2**28
