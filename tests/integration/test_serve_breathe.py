"""017: Try it's slow breathing asks the engine for 009's measure over the phases it timed."""

from __future__ import annotations

import json
from dataclasses import replace
from pathlib import Path

from tests.integration.test_companion_serve import EXAMPLES, RESTING, _engine, _run, _same_shape

# breathing as usual (15 a minute, a small swing), then paced at 6 a minute (a larger swing)
WEARER = replace(RESTING, rsa=((0.0, 70.0, 15.0, 30.0), (70.0, 150.0, 6.0, 150.0)))


def _phases(t0: float) -> list[dict[str, object]]:
    return [
        {"name": "before", "start": t0 + 10.0, "end": t0 + 70.0},
        {"name": "pace", "start": t0 + 72.0, "end": t0 + 142.0},
    ]


def test_the_swing_is_larger_while_pacing(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, wearer=WEARER, record=False)
    t0 = clock()
    _run(engine, clock, 145.0)
    reply = engine.command({"type": "breathe_measure", "rate": 6, "phases": _phases(t0)})
    assert reply["type"] == "breathe"
    before, pace = reply["phases"]
    assert (before["name"], pace["name"]) == ("before", "pace")
    assert before["swing_ms"] is not None
    assert pace["swing_ms"] is not None
    assert pace["swing_ms"] > before["swing_ms"]
    assert pace["windows"] >= 5
    engine.stop()


def test_phases_without_light_give_no_number(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, wearer=WEARER, record=False)
    _run(engine, clock, 5.0)
    reply = engine.command(
        {"type": "breathe_measure", "phases": [{"name": "before", "start": 0.0, "end": 1.0}, 7]}
    )
    assert reply["rate"] == 6.0
    assert reply["phases"] == [
        {
            "name": "before",
            "seconds": 0.0,
            "hr_bpm": None,
            "swing_ms": None,
            "windows": 0,
            "moving_s": 0.0,
        }
    ]
    engine.stop()


def test_the_reply_has_the_shape_of_its_example(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, wearer=WEARER, record=False)
    t0 = clock()
    _run(engine, clock, 145.0)
    reply = engine.command({"type": "breathe_measure", "rate": 6, "phases": _phases(t0)})
    example = json.loads((EXAMPLES / "breathe.json").read_text(encoding="utf-8"))
    _same_shape(reply, example)
    _same_shape(reply["phases"][0], example["phases"][0])
    engine.stop()
