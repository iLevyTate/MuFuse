"""Where MuFuse keeps things on this computer (015 decision 1)."""

from __future__ import annotations

from pathlib import Path

from platformdirs import user_config_path, user_data_path, user_log_path, user_state_path

APP = "mufuse"


def data_home() -> Path:
    """Recordings, the store, models: `%LOCALAPPDATA%\\mufuse` on Windows."""
    return user_data_path(APP, appauthor=False)


def recordings_home() -> Path:
    return data_home() / "recordings"


def models_home() -> Path:
    return data_home() / "Models"


def state_home() -> Path:
    return user_state_path(APP, appauthor=False)


def log_home() -> Path:
    return user_log_path(APP, appauthor=False)


def config_home() -> Path:
    return user_config_path(APP, appauthor=False)


def all_homes() -> list[Path]:
    """Every folder MuFuse writes, once each (on Windows several are the same folder)."""
    out: list[Path] = []
    for p in (data_home(), state_home(), log_home(), config_home()):
        if p not in out:
            out.append(p)
    return out
