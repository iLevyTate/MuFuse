"""The installer script keeps people's data unless someone chose to delete it (015 decision 6)."""

from __future__ import annotations

import re
from pathlib import Path

ISS = Path(__file__).resolve().parents[2] / "packaging" / "mufuse.iss"


def test_a_silent_uninstall_never_asks_and_keeps_the_data() -> None:
    script = ISS.read_text(encoding="utf-8")
    assert "UninstallSilent()" in script
    assert not re.search(r"(?<!Suppressible)MsgBox\(", script)  # MsgBox ignores /SUPPRESSMSGBOXES
    assert "MB_DEFBUTTON2, IDNO)" in script  # a suppressed box answers No
