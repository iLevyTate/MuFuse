"""032: the demo's stand-in chat model words what the summary says, and passes the filter."""

from __future__ import annotations

from mufuse.chat.filter import check
from mufuse.chat.models import DemoModel
from mufuse.chat.session import SYSTEM


def _system(line: str, good: int = 2, observation: str | None = None) -> str:
    lines = [f"Signal: {good} of 2 forehead sensors good", f"Against the wearer's baseline: {line}"]
    if observation:
        lines.append(f"Observation: {observation} for about 2 minutes")
    lines.append("Ear sensors: 1 of 2 reading clean; their numbers are their own measures.")
    return SYSTEM.format(summary="\n".join(lines))


def test_it_says_what_moved_and_asks_back() -> None:
    reply = DemoModel().reply(
        _system("alpha a little higher · heart rate steady"),
        [{"role": "user", "content": "What changed?"}],
    )
    assert "alpha a little higher" in reply
    assert "heart rate steady" in reply
    assert reply.rstrip().endswith("?")
    assert check(reply).ok


def test_a_shift_comes_first_and_poor_signal_is_said_plainly() -> None:
    reply = DemoModel().reply(
        _system("alpha higher", observation="Alpha has been higher than your last half hour"), []
    )
    assert reply.startswith("For about 2 minutes")
    assert check(reply).ok
    poor = DemoModel().reply(_system("alpha usual", good=0), [])
    assert "can't read" in poor
    assert check(poor).ok


def test_it_is_local_and_named_demo() -> None:
    m = DemoModel()
    assert (m.name, m.cloud) == ("demo", False)


def test_with_the_measures_it_answers_from_the_numbers_since_the_start() -> None:
    # 043: the demo reel asks "what has changed since I started?"; the stand-in answers from the
    # measure lines the engine now gives every model (038), like the local model does
    lines = [
        "Signal: 2 of 2 forehead sensors good",
        "Against the wearer's baseline: alpha a little higher",
        "Session so far: 9 minutes",
        "Measures (the wearer's own signal, made by code):",
        "- alpha share of the forehead signal: 21% now, 17% about 5 minutes ago,"
        " 14% in the session's first minutes, a little higher than the last half hour,"
        " above the wearer's usual range (12-18%)",
        "- theta share of the forehead signal: 24% now, 25% about 5 minutes ago,"
        " 26% in the session's first minutes, about the same as the last half hour",
        "- heart rate: 68 bpm now, 71 bpm in the session's first minutes",
    ]
    reply = DemoModel().reply(SYSTEM.format(summary="\n".join(lines)), [])
    assert (
        "Alpha share of the forehead signal is 21% now, up from 14% in your first minutes" in reply
    )
    assert "above your usual range" in reply
    assert "Theta share of the forehead signal is 24% now, down from 26%" in reply  # two at most
    assert "9 minutes" in reply
    assert reply.rstrip().endswith("?")
    assert check(reply).ok
