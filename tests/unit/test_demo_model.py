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
