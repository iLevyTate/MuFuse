"""019: a journal you can write in any time, and a whole day on one timeline."""

from __future__ import annotations

import json
from datetime import datetime
from pathlib import Path

from tests.integration.test_companion_serve import EXAMPLES, _engine, _run, _same_shape


def _today(t: float) -> str:
    return datetime.fromtimestamp(t).strftime("%Y-%m-%d")


def test_a_note_is_kept_with_its_moment_and_session(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, record=False)
    _run(engine, clock, 5.0)
    reply = engine.command(
        {"type": "journal_add", "text": "Coffee, then the planning call.", "tags": ["work"]}
    )
    assert reply["type"] == "ok"
    assert reply["crisis"] is None
    (note,) = engine.store.notes()
    assert note.text == "Coffee, then the planning call."
    assert note.tags == ("work",)
    assert note.session == engine.session
    assert abs(note.t - clock()) < 1.0
    engine.stop()


def test_an_empty_note_is_refused(tmp_path: Path) -> None:
    engine, _clock, _ = _engine(tmp_path, record=False)
    assert engine.command({"type": "journal_add", "text": "   "})["type"] == "error"
    assert engine.store.notes() == []
    engine.stop()


def test_crisis_words_in_a_note_bring_the_fixed_reply(tmp_path: Path) -> None:
    engine, _clock, _ = _engine(tmp_path, record=False)
    reply = engine.command({"type": "journal_add", "text": "I just want it to end"})
    assert reply["type"] == "ok"  # the note is still the person's own and is kept
    assert "988" in reply["crisis"]
    engine.stop()


def test_a_day_holds_its_minutes_notes_and_check_ins(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, record=False)
    _run(engine, clock, 20.0)
    engine.command({"type": "journal_add", "text": "Felt foggy after lunch."})
    engine.command({"type": "checkin"})
    (asked,) = caught.of("checkin")
    engine.command({"type": "answer", "id": asked["id"], "answer": asked["answers"][0]})
    _run(engine, clock, 130.0)
    day = engine.command({"type": "day"})["day"]
    assert day["date"] == _today(clock())
    assert [s["id"] for s in day["sessions"]] == [engine.session]
    assert len(day["minutes"]) >= 2
    assert {"alpha_share", "theta_share"} <= set(day["minutes"][0]["values"])
    assert [n["text"] for n in day["notes"]] == ["Felt foggy after lunch."]
    assert len(day["checkins"]) == 1
    assert day["previous"] is None
    assert day["next"] is None
    engine.stop()


def test_a_day_without_data_is_empty_not_an_error(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, record=False)
    reply = engine.command({"type": "day", "date": "2001-01-01"})
    assert reply["type"] == "ok"
    assert reply["day"]["minutes"] == []
    assert reply["day"]["next"] == _today(clock())  # the nearest day with data, forwards
    assert engine.command({"type": "day", "date": "yesterday-ish"})["type"] == "error"
    engine.stop()


def test_the_day_reply_has_the_shape_of_its_example(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, record=False)
    _run(engine, clock, 130.0)
    engine.command({"type": "journal_add", "text": "x"})
    reply = engine.command({"type": "day"})
    example = json.loads((EXAMPLES / "day.json").read_text(encoding="utf-8"))
    _same_shape({"v": reply["v"], "type": "day", **reply["day"]}, example)
    engine.stop()
