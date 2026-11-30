"""024: MUFUSE_HOME keeps a demo or a test run away from the person's own data."""

from __future__ import annotations

from pathlib import Path

import pytest

from mufuse import paths
from mufuse.companion import serve, store
from mufuse.config import config_path
from mufuse.runlog import log_path


def test_every_folder_moves_into_mufuse_home(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    monkeypatch.setenv("MUFUSE_HOME", str(tmp_path / "demo"))
    monkeypatch.delenv("MUFUSE_LOG_DIR", raising=False)
    home = tmp_path / "demo"
    assert paths.data_home() == home
    assert paths.state_home() == home
    assert paths.config_home() == home
    assert paths.log_home() == home / "Logs"
    assert store.default_path() == home / "mufuse.db"
    assert serve.serve_file() == home / "serve.json"
    assert config_path() == home / "config.json"
    assert log_path() == home / "Logs" / "connect.jsonl"
    assert all(p.is_relative_to(home) for p in paths.all_homes())


def test_without_it_the_usual_folders_are_used(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.delenv("MUFUSE_HOME", raising=False)
    assert paths.data_home().name.lower() == "mufuse"
