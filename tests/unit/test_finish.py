"""017 part d: the owner's remaining headband checks in one guided sitting."""

from __future__ import annotations

from mufuse.finish import STEPS, commands, run_sitting


def test_the_sitting_is_the_ear_retest_the_gate_session_and_a_first_fnirs_sitting() -> None:
    assert [s.key for s in STEPS] == ["ears", "gate", "fnirs"]
    cmds = commands(rehearse=False)
    assert cmds[0][-2:] == ["P0", "H8"]
    assert cmds[1][-4:] == ["quality", "label", "--source", "athena"]
    assert cmds[2][-4:] == ["fnirs", "protocol", "--source", "athena"]
    assert sum(s.minutes for s in STEPS) <= 40


def test_a_rehearsal_runs_the_same_steps_on_the_simulator() -> None:
    cmds = commands(rehearse=True)
    assert "--rehearse" in cmds[0]
    assert cmds[1][-1] == "sim"
    assert cmds[2][-1] == "sim"


def test_each_step_runs_in_order_with_a_pause_and_a_way_to_skip_or_stop() -> None:
    ran: list[list[str]] = []
    said: list[str] = []
    answers = iter(["", "s", ""])  # go, skip the gate, go

    def runner(cmd: list[str]) -> int:
        ran.append(cmd)
        return 0

    codes = run_sitting(
        commands(rehearse=True), runner=runner, ask=lambda _: next(answers), say=said.append
    )
    assert len(ran) == 2  # ears and fNIRS; the gate was skipped
    assert codes == {"ears": 0, "gate": None, "fnirs": 0}
    assert any("skipped" in line for line in said)


def test_stopping_ends_the_sitting() -> None:
    ran: list[list[str]] = []
    codes = run_sitting(
        commands(rehearse=True),
        runner=lambda c: ran.append(c) or 0,
        ask=lambda _: "q",
        say=lambda _: None,
    )
    assert ran == []
    assert codes == {"ears": None, "gate": None, "fnirs": None}


def test_a_failed_step_is_reported_and_the_sitting_goes_on() -> None:
    said: list[str] = []
    codes = run_sitting(
        commands(rehearse=True), runner=lambda c: 1, ask=lambda _: "", say=said.append
    )
    assert codes == {"ears": 1, "gate": 1, "fnirs": 1}
    assert any("did not finish" in line for line in said)


def test_no_keyboard_stops_rather_than_running_unattended() -> None:
    def no_input(_: str) -> str:
        raise EOFError

    ran: list[list[str]] = []
    codes = run_sitting(
        commands(rehearse=True),
        runner=lambda c: ran.append(c) or 0,
        ask=no_input,
        say=lambda _: None,
    )
    assert ran == []
    assert set(codes.values()) == {None}
