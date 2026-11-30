"""Where MuFuse keeps things on this computer (015 decision 1).

`MUFUSE_HOME` puts everything in one other folder instead: for a demo or a test run that must
never touch the person's own data (024). The data key in the OS credential store is shared.
"""

from __future__ import annotations

import os
from pathlib import Path

from platformdirs import user_config_path, user_data_path, user_log_path, user_state_path

APP = "mufuse"


def _home() -> Path | None:
    override = os.environ.get("MUFUSE_HOME")
    return Path(override) if override else None


def data_home() -> Path:
    """Recordings, the store, models: `%LOCALAPPDATA%\\mufuse` on Windows."""
    return _home() or user_data_path(APP, appauthor=False)


def recordings_home() -> Path:
    return data_home() / "recordings"


def models_home() -> Path:
    return data_home() / "Models"


def state_home() -> Path:
    return _home() or user_state_path(APP, appauthor=False)


def log_home() -> Path:
    home = _home()
    return home / "Logs" if home else user_log_path(APP, appauthor=False)


def config_home() -> Path:
    return _home() or user_config_path(APP, appauthor=False)


def all_homes() -> list[Path]:
    """Every folder MuFuse writes, once each (on Windows several are the same folder)."""
    out: list[Path] = []
    for p in (data_home(), state_home(), log_home(), config_home()):
        if p not in out:
            out.append(p)
    return out
