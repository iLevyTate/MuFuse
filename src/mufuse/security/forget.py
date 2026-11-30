"""Delete everything (015 decision 5): every MuFuse folder, then the key.

Deleting the key is what makes any copy left behind (a backup, a file another program held open)
unreadable. Downloaded models hold nothing personal and are kept unless asked.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
from pathlib import Path

from mufuse import paths
from mufuse.security import keystore, vault

KEY_LINE = "credential store: mufuse / data-key-1"


def serve_file() -> Path:
    """Where a running engine says it is (the same file `mufuse serve` writes)."""
    return paths.state_home() / "serve.json"


def forget_all(*, keep_models: bool = True) -> list[str]:
    """Deletes every MuFuse folder (models kept unless asked) and the key; lists what went."""
    removed: list[str] = []
    models = paths.models_home()
    for home in paths.all_homes():
        if not home.exists():
            continue
        for child in sorted(home.iterdir()):
            if keep_models and child == models:
                continue
            if child.is_dir():
                shutil.rmtree(child)
            else:
                child.unlink()
            removed.append(str(child))
        if not any(home.iterdir()):
            home.rmdir()
    if keystore.delete_key():
        removed.append(KEY_LINE)
    vault.reset_default()
    return removed


def process_alive(pid: int) -> bool:
    if sys.platform == "win32":
        import ctypes

        kernel32 = ctypes.windll.kernel32
        handle = kernel32.OpenProcess(0x1000, False, pid)  # PROCESS_QUERY_LIMITED_INFORMATION
        if not handle:
            return False
        try:
            code = ctypes.c_ulong()
            kernel32.GetExitCodeProcess(handle, ctypes.byref(code))
            return code.value == 259  # STILL_ACTIVE
        finally:
            kernel32.CloseHandle(handle)
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def engine_running() -> bool:
    """True when `serve.json` names a process that is still running."""
    try:
        info = json.loads(serve_file().read_text(encoding="utf-8"))
        return process_alive(int(info["pid"]))
    except (OSError, ValueError, KeyError, TypeError):
        return False
