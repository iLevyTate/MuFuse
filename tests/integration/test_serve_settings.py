"""015 stages 3b, 5 and 6 for the window: Settings' Export, the chime Try it rings at each block
change, the tone switch's first state in `hello`, and the command replies the window reads (their
examples live beside the messages, for the Dart side and a later port)."""

from __future__ import annotations

import csv
import json
from datetime import datetime
from pathlib import Path

import pytest

from mufuse import paths
from mufuse.companion import serve
from tests.integration.test_companion_serve import EXAMPLES, _engine, _run, _same_shape


@pytest.fixture
def documents(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    home = tmp_path / "home"
    (home / "Documents").mkdir(parents=True)
    monkeypatch.setattr(Path, "home", lambda: home)
    monkeypatch.setattr(paths, "recordings_home", lambda: tmp_path / "rec")
    return home / "Documents"


def test_export_writes_a_plain_dated_folder_in_documents(tmp_path: Path, documents: Path) -> None:
    engine, clock, _ = _engine(tmp_path)  # records into tmp_path / "rec"
    _run(engine, clock, 3.0)
    engine.command({"type": "checkin"})
    reply = engine.command({"type": "export"})
    assert reply["type"] == "ok"
    folder = Path(reply["folder"])
    stamp = datetime.fromtimestamp(clock()).strftime("%Y-%m-%d %H-%M")
    assert folder == documents / f"MuFuse export {stamp}"
    assert reply["files"] > 0
    assert (folder / "sessions.csv").is_file()
    with (folder / "checkins.csv").open(encoding="utf-8") as fh:
        rows = list(csv.DictReader(fh))
    assert [r["source"] for r in rows] == ["self"]
    assert list((folder / "recordings").iterdir())  # the session being recorded, as raw samples
    engine.stop()


def test_export_goes_to_the_home_folder_without_documents(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    home = tmp_path / "bare"
    home.mkdir()
    monkeypatch.setattr(Path, "home", lambda: home)
    monkeypatch.setattr(paths, "recordings_home", lambda: tmp_path / "none")
    engine, _, _ = _engine(tmp_path, record=False)
    reply = engine.command({"type": "export"})
    assert Path(reply["folder"]).parent == home
    assert Path(reply["folder"]).name.startswith("MuFuse export ")
    engine.stop()


def test_a_second_export_in_the_same_minute_gets_its_own_folder(
    tmp_path: Path, documents: Path
) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    first = engine.command({"type": "export"})["folder"]
    second = engine.command({"type": "export"})["folder"]
    assert first != second
    assert Path(second).parent == documents
    engine.stop()


def test_chime_rings_the_tone_once(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    rang: list[int] = []
    monkeypatch.setattr("mufuse.companion.serve.tone", lambda: rang.append(1))
    engine, _, _ = _engine(tmp_path, record=False)
    assert engine.command({"type": "chime"})["type"] == "ok"
    assert rang == [1]
    engine.stop()


def test_hello_says_whether_the_prompt_tone_is_on(tmp_path: Path) -> None:
    engine, _, caught = _engine(tmp_path, record=False)
    assert caught.of("hello")[0]["tone"] is True  # on by default (015 decision 29)
    engine.command({"type": "tone", "on": False})
    assert engine.hello()["tone"] is False
    engine.stop()


def _example(name: str) -> dict[str, object]:
    return json.loads((EXAMPLES / f"{name}.json").read_text(encoding="utf-8"))


def test_command_replies_have_the_shape_of_their_examples(tmp_path: Path, documents: Path) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    for kind in ("notes", "patterns", "model", "export"):
        reply = engine.command({"type": kind, "since": 0.0})
        assert reply["type"] == "ok", reply
        example = _example(kind)
        _same_shape({**reply, "type": kind}, example)
    notes = engine.command({"type": "notes"})["notes"]
    _same_shape(notes[0], _example("notes")["notes"][0])  # type: ignore[index]
    engine.stop()


def test_the_pattern_and_model_examples_carry_a_row_and_progress() -> None:
    pattern = _example("patterns")["patterns"][0]  # type: ignore[index]
    assert set(pattern) == {"when", "answer", "hits", "n", "share", "base", "effect_pts", "label"}
    progress = _example("model")["progress"]
    assert set(progress) == {"file", "done_mb", "total_mb"}  # type: ignore[arg-type]
    assert serve.VERSION == 1


def test_the_model_reply_names_the_models_folder(tmp_path: Path) -> None:
    # Settings' "Open the models folder" (015 ux pass Se1) opens the folder the engine reads.
    engine, _, _ = _engine(tmp_path, record=False)
    reply = engine.command({"type": "model"})
    assert reply["folder"] == str(serve.llm_dir())
    engine.stop()
