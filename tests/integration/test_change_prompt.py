"""015 stage 5: a gentle prompt when a measure moves away from the last half hour (decision 29),
with an optional soft tone, and the weeks-long patterns for Look back (decision 30)."""

from __future__ import annotations

from pathlib import Path

import pytest

from mufuse.companion.scheduler import Conditions
from mufuse.companion.serve import Engine
from mufuse.observe.observations import ObservationEvent
from tests.integration.test_companion_serve import _engine
from tests.integration.test_observe_serve import _feed


def test_the_prompt_says_what_moved_and_asks() -> None:
    e = ObservationEvent("start", "alpha_above", "higher", 100.0, 100.0)
    assert e.prompt == (
        "Alpha above the background slope has been higher than your last half hour for the last"
        " 15 seconds. What's going on?"
    )
    assert "usual" not in e.prompt


def _ready_for_a_shift(engine: Engine) -> None:
    """Good signal, the session's first spacing over, and plenty of random check-ins asked."""
    engine.conditions = lambda: Conditions(signal_good=True, moving=False, focus=False)  # type: ignore[method-assign]
    engine._scheduler._last_asked = -1e9  # pyright: ignore[reportPrivateUsage]
    engine._scheduler.asked["random"] = 5  # pyright: ignore[reportPrivateUsage]


def test_a_shift_check_in_carries_the_prompt_and_rings_once(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    rang: list[int] = []
    monkeypatch.setattr("mufuse.companion.serve.tone", lambda: rang.append(1))
    engine, clock, caught = _engine(tmp_path, record=False)
    _ready_for_a_shift(engine)
    _feed(engine, clock, 20, blinks_per_min=0.0)
    _feed(engine, clock, 20, blinks_per_min=3.0)
    shifts = [c for c in caught.of("checkin") if c["source"] == "shift"]
    assert len(shifts) == 1
    assert shifts[0]["prompt"].startswith("Blink rate has been higher than your last half hour")
    assert rang == [1]
    engine.stop()


def test_the_tone_can_be_switched_off(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    rang: list[int] = []
    monkeypatch.setattr("mufuse.companion.serve.tone", lambda: rang.append(1))
    engine, clock, caught = _engine(tmp_path, record=False)
    assert engine.command({"type": "tone", "on": False})["tone"] is False
    _ready_for_a_shift(engine)
    _feed(engine, clock, 20, blinks_per_min=0.0)
    _feed(engine, clock, 20, blinks_per_min=3.0)
    assert [c for c in caught.of("checkin") if c["source"] == "shift"]
    assert rang == []
    assert engine.command({"type": "tone", "on": True})["tone"] is True
    engine.stop()


def test_random_and_self_check_ins_have_no_prompt(tmp_path: Path) -> None:
    engine, _, caught = _engine(tmp_path, record=False)
    engine.command({"type": "checkin"})
    (asked,) = caught.of("checkin")
    assert asked["source"] == "self"
    assert asked["prompt"] is None
    engine.stop()


def test_patterns_come_from_random_check_ins_only(tmp_path: Path) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    reply = engine.command({"type": "patterns"})
    assert reply["type"] == "ok"
    assert reply["patterns"] == []
    assert reply["random_answered"] == 0
    engine.stop()
