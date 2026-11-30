"""The owner's remaining headband checks in one guided sitting (017 decision 5).

Three existing commands, back to back, each connecting to the headband on its own:
1. the ear-sensor retest (issue #12: checks P0 and H8 of `scripts/hw_acceptance.py`);
2. the labelled gate session of 002 (`mufuse quality label`, about 10 minutes);
3. the first of 004's five fNIRS validation sittings (`mufuse fnirs protocol`, about 12 minutes).

Before each step the sitting waits for Enter, and `s` skips the step or `q` stops. Each command
saves and scores its own results where it always does. `--rehearse` runs the same on the simulator.
"""

from __future__ import annotations

import subprocess
import sys
from collections.abc import Callable, Sequence
from dataclasses import dataclass
from pathlib import Path


@dataclass(frozen=True)
class Step:
    key: str
    title: str
    minutes: float
    before: str  # what to do before pressing Enter


STEPS = (
    Step(
        "ears",
        "Ear sensors: the contact retest (issue #12)",
        6.0,
        "Wipe the ear pads and the skin behind your ears with a damp cloth (no alcohol), tuck "
        "hair away, and seat the band so the ear pads touch.",
    ),
    Step(
        "gate",
        "Signal quality: the labelled session that decides 002's gate",
        10.0,
        "Sit comfortably. You will be cued to blink, clench your jaw, turn your head, lift a "
        "sensor and rest with eyes open and closed. A tone ends each block.",
    ),
    Step(
        "fnirs",
        "Blood oxygen: the first of five validation sittings (004)",
        12.0,
        "Sit still in even light, away from a bright window. You will be cued to hold your breath "
        "and to count backwards; rest between.",
    ),
)
COOLDOWN_NOTE = "Give the headband about 10 seconds between steps."


def commands(*, rehearse: bool, repo: Path | None = None) -> list[list[str]]:
    """The command of each step, in order."""
    root = repo or Path.cwd()
    py = [sys.executable]
    source = "sim" if rehearse else "athena"
    ears = [*py, str(root / "scripts" / "hw_acceptance.py")]
    if rehearse:
        ears.append("--rehearse")
    ears += ["P0", "H8"]
    mufuse = [*py, "-m", "mufuse"]
    return [
        ears,
        [*mufuse, "quality", "label", "--source", source],
        [*mufuse, "fnirs", "protocol", "--source", source],
    ]


def _run(cmd: list[str]) -> int:  # pragma: no cover - runs the real commands
    return subprocess.call(cmd)


def run_sitting(
    cmds: Sequence[list[str]],
    *,
    runner: Callable[[list[str]], int] = _run,
    ask: Callable[[str], str] = input,
    say: Callable[[str], None] = print,
) -> dict[str, int | None]:
    """Run the steps; the exit code of each, or None when it was skipped or the sitting stopped."""
    codes: dict[str, int | None] = {s.key: None for s in STEPS}
    total = sum(s.minutes for s in STEPS)
    say(f"The finish sitting: {len(STEPS)} steps, about {total:.0f} minutes. {COOLDOWN_NOTE}")
    for n, (step, cmd) in enumerate(zip(STEPS, cmds, strict=True), 1):
        say("")
        say(f"Step {n} of {len(STEPS)}: {step.title} (about {step.minutes:.0f} min)")
        say(step.before)
        try:
            answer = ask("Enter to start, s to skip, q to stop: ").strip().lower()
        except EOFError:  # no keyboard: stop rather than run unattended
            answer = "q"
        if answer == "q":
            say("Stopped. Run it again any time; finished steps keep their results.")
            break
        if answer == "s":
            say(f"Step {n} skipped.")
            continue
        code = runner(cmd)
        codes[step.key] = code
        if code != 0:
            say(f"Step {n} did not finish (exit {code}); its own output above says why.")
    say("")
    say("Results: the ear retest under %LOCALAPPDATA%\\mufuse\\Logs\\acceptance, the labelled and")
    say("blood-oxygen sessions under recordings/, each scored at its end. The other four")
    say("blood-oxygen sittings are one a day: uv run mufuse fnirs protocol --source athena")
    return codes


def main(argv: Sequence[str] | None = None, repo: Path | None = None) -> int:  # pragma: no cover
    args = list(sys.argv[1:] if argv is None else argv)
    codes = run_sitting(commands(rehearse="--rehearse" in args, repo=repo))
    return 0 if all(c in (0, None) for c in codes.values()) else 1
