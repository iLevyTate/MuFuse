"""034 inside `mufuse serve`: a card follows a chat answer; its buttons ask, keep and hide."""

from __future__ import annotations

import dataclasses
from collections.abc import Sequence
from pathlib import Path

from mufuse.chat.models import Turn
from mufuse.companion import a2ui
from mufuse.companion.serve import Engine, _medians  # pyright: ignore[reportPrivateUsage]
from tests.integration.test_chat_serve import Slow, _engine
from tests.integration.test_companion_serve import _run


def _cards(caught) -> list[dict]:
    return [m["message"] for m in caught.of("a2ui")]


def _action(name: str, surface: str, **context: str) -> dict:
    return {
        "type": "a2ui_action",
        "action": {
            "name": name,
            "surfaceId": surface,
            "sourceComponentId": name,
            "timestamp": "2026-12-02T10:00:00Z",
            "context": context,
        },
    }


def test_an_answer_brings_a_card_of_what_was_looked_at(tmp_path: Path) -> None:
    engine, clock, caught, _ = _engine(tmp_path, Slow())
    _run(engine, clock, 20.0)
    engine.command({"type": "ask", "text": "what are you seeing?"})
    [card] = _cards(caught)
    assert card["version"] == "1.0"
    surface = card["createSurface"]
    ids = {c["id"] for c in surface["components"]}
    assert {"root", "value-alpha_above", "keep", "hide", "ask-trust"} <= ids
    engine.stop()


class _MovesOn(Slow):
    """A model that takes a while: the signal moves on before its answer comes back."""

    engine: Engine

    def reply(self, system: str, turns: Sequence[Turn]) -> str:
        frame = self.engine._frame  # pyright: ignore[reportPrivateUsage]
        assert frame is not None
        moved = {**frame.values, "alpha_above": 9.9, "theta_share": 0.9}
        self.engine._frame = dataclasses.replace(frame, values=moved)  # pyright: ignore[reportPrivateUsage]
        return super().reply(system, turns)


def test_the_card_shows_the_numbers_the_answer_was_written_from(tmp_path: Path) -> None:
    # Seen in the 043 reel: the words said one thing and the card under them another. The card
    # now shows the summary's "now" (the median of the last 10 s) as it was when asked, not the
    # single second after the model finished.
    model = _MovesOn()
    engine, clock, caught, _ = _engine(tmp_path, model)
    model.engine = engine
    _run(engine, clock, 20.0)
    recent = list(engine._recent)[-10:]  # pyright: ignore[reportPrivateUsage]
    asked = _medians(recent)
    usual = engine._usual  # pyright: ignore[reportPrivateUsage]
    engine.command({"type": "ask", "text": "what are you seeing?"})
    [card] = _cards(caught)
    comps = {c["id"]: c for c in card["createSurface"]["components"]}
    assert comps["value-alpha_above"] == next(
        c
        for c in a2ui.reading_card("card-1", asked, usual)[0]["createSurface"]["components"]
        if c["id"] == "value-alpha_above"
    )
    assert asked != engine._frame.values  # pyright: ignore[reportPrivateUsage, reportOptionalMemberAccess]
    engine.stop()


def test_the_card_draws_the_last_minutes_as_a_line_ending_on_the_answer(tmp_path: Path) -> None:
    # 044: a line of each measure's last minutes (one point every 10 s) instead of a slider bar
    engine, clock, caught, _ = _engine(tmp_path, Slow())
    _run(engine, clock, 90.0)
    asked = _medians(list(engine._recent)[-10:])  # pyright: ignore[reportPrivateUsage]
    engine.command({"type": "ask", "text": "what are you seeing?"})
    [card] = _cards(caught)
    comps = {c["id"]: c for c in card["createSurface"]["components"]}
    line = comps["line-alpha_above"]
    assert line["component"] == "Trend"
    assert len(line["points"]) >= 8
    assert line["points"][-1] == round(asked["alpha_above"] or 0.0, 4)
    engine.stop()


def test_no_card_after_the_crisis_reply(tmp_path: Path) -> None:
    engine, clock, caught, _ = _engine(tmp_path, Slow())
    _run(engine, clock, 20.0)
    engine.command({"type": "ask", "text": "I want to kill myself"})
    assert _cards(caught) == []
    engine.stop()


def test_ask_keep_and_hide(tmp_path: Path) -> None:
    engine, clock, caught, _ = _engine(tmp_path, Slow())
    _run(engine, clock, 20.0)
    engine.command({"type": "ask", "text": "what are you seeing?"})
    surface = _cards(caught)[0]["createSurface"]["surfaceId"]

    reply = engine.command(_action("ask", surface, question="How far can I trust this?"))
    assert reply["type"] == "ok"
    assert caught.of("chat")[-1]["text"] == "Signal is good."  # asked as if typed
    assert len([c for c in _cards(caught) if "createSurface" in c]) == 2  # with its own card

    assert (
        engine.command(_action("keep", surface, summary="Alpha 29% (above your usual)"))["type"]
        == "ok"
    )
    notes = engine.store.notes()
    assert notes[-1].text == "From the chat: Alpha 29% (above your usual)"
    assert "chat" in notes[-1].tags
    assert _cards(caught)[-1] == {
        "version": "1.0",
        "updateDataModel": {"surfaceId": surface, "path": "/keep", "value": "Kept"},
    }

    assert engine.command(_action("hide", surface))["type"] == "ok"
    assert _cards(caught)[-1] == {"version": "1.0", "deleteSurface": {"surfaceId": surface}}
    engine.stop()


def test_an_unknown_action_or_card_is_refused(tmp_path: Path) -> None:
    engine, clock, _, _ = _engine(tmp_path, Slow())
    _run(engine, clock, 5.0)
    assert engine.command(_action("launch", "card-1"))["type"] == "error"
    assert engine.command({"type": "a2ui_action", "action": "nonsense"})["type"] == "error"
    assert engine.command(_action("keep", "card-99", summary="x"))["type"] == "error"
    engine.stop()


def test_a_card_has_the_shape_of_its_stored_example(tmp_path: Path) -> None:
    import json

    from tests.integration.test_companion_serve import EXAMPLES, _same_shape

    engine, clock, caught, _ = _engine(tmp_path, Slow())
    _run(engine, clock, 20.0)
    engine.command({"type": "ask", "text": "what are you seeing?"})
    engine.stop()
    example = json.loads((EXAMPLES / "a2ui.json").read_text(encoding="utf-8"))
    sent = caught.of("a2ui")[0]
    _same_shape(sent, example)
    assert set(sent["message"]) == set(example["message"]) == {"version", "createSurface"}
