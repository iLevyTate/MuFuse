import os
from pathlib import Path

import pytest
from typer.testing import CliRunner

from mufuse import paths
from mufuse.cli import app
from mufuse.security import forget, keystore


def _homes(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    data = tmp_path / "mufuse"
    state = tmp_path / "state" / "mufuse"
    homes = {"data_home": data, "state_home": state, "log_home": data / "Logs", "config_home": data}
    for name, folder in homes.items():
        monkeypatch.setattr(paths, name, lambda folder=folder: folder)
    (data / "recordings" / "s1").mkdir(parents=True)
    (data / "recordings" / "s1" / "eeg.f64").write_bytes(b"x")
    (data / "mufuse.db").write_bytes(b"x")
    (data / "Logs").mkdir()
    (data / "Logs" / "run.log").write_text("x")
    (data / "Models" / "llm").mkdir(parents=True)
    (data / "Models" / "llm" / "m.gguf").write_bytes(b"x")
    state.mkdir(parents=True)
    (state / "serve.json").write_text("{}")
    return data


def test_everything_goes_but_the_models_by_default(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    data = _homes(tmp_path, monkeypatch)
    keystore.load_or_create_key()
    removed = forget.forget_all()
    assert not (data / "recordings").exists()
    assert not (data / "mufuse.db").exists()
    assert not (data / "Logs").exists()
    assert (data / "Models" / "llm" / "m.gguf").exists()
    assert not (tmp_path / "state" / "mufuse").exists()
    assert forget.KEY_LINE in removed
    assert keystore.delete_key() is False  # already gone


def test_models_too_when_asked(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = _homes(tmp_path, monkeypatch)
    forget.forget_all(keep_models=False)
    assert not data.exists()


def test_nothing_there_is_fine(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    for name in ("data_home", "state_home", "log_home", "config_home"):
        monkeypatch.setattr(paths, name, lambda: tmp_path / "none")
    assert forget.forget_all() == []


def test_a_live_process_is_seen(tmp_path: Path) -> None:
    assert forget.process_alive(os.getpid()) is True
    assert forget.process_alive(2**22 + 12345) is False


def test_engine_running_reads_serve_json(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    info = tmp_path / "serve.json"
    monkeypatch.setattr(forget, "serve_file", lambda: info)
    assert forget.engine_running() is False
    info.write_text(f'{{"pid": {os.getpid()}}}')
    assert forget.engine_running() is True
    info.write_text("not json")
    assert forget.engine_running() is False


runner = CliRunner()


def test_the_command_wants_all(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    _homes(tmp_path, monkeypatch)
    assert runner.invoke(app, ["forget"]).exit_code != 0


def test_the_command_deletes_with_yes(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = _homes(tmp_path, monkeypatch)
    monkeypatch.setattr(forget, "engine_running", lambda: False)
    result = runner.invoke(app, ["forget", "--all", "--yes"])
    assert result.exit_code == 0, result.output
    assert "removed" in result.output
    assert not (data / "mufuse.db").exists()


def test_the_command_asks_first(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = _homes(tmp_path, monkeypatch)
    monkeypatch.setattr(forget, "engine_running", lambda: False)
    result = runner.invoke(app, ["forget", "--all"], input="n\n")
    assert result.exit_code == 0
    assert (data / "mufuse.db").exists()


def test_the_command_waits_for_the_engine(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = _homes(tmp_path, monkeypatch)
    monkeypatch.setattr(forget, "engine_running", lambda: True)
    result = runner.invoke(app, ["forget", "--all", "--yes"])
    assert result.exit_code != 0
    assert "desk strip" in result.output
    assert (data / "mufuse.db").exists()
