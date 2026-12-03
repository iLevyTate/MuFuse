"""015 stage 2 inside `mufuse serve`: the monitor stream on a lease, minutes for the usual range,
the session list and Look back, all on the simulator with an injected clock."""

from __future__ import annotations

import json
from dataclasses import replace
from pathlib import Path

from mufuse.companion.monitor import EEG_COLUMNS
from mufuse.features.usual import Minute
from tests.integration.test_companion_serve import (
    EXAMPLES,
    RESTING,
    _engine,
    _run,
    _same_shape,
)


def test_nothing_is_streamed_until_the_window_asks(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, record=False)
    _run(engine, clock, 6.0)
    assert caught.of("monitor_raw") == []
    assert caught.of("monitor_second") == []
    engine.stop()


def test_the_window_gets_four_raw_batches_a_second_and_one_frame_message(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, record=False)
    _run(engine, clock, 4.0)
    reply = engine.command({"type": "monitor", "on": True})
    assert reply["monitor"] is True
    _run(engine, clock, 10.0)
    raw = caught.of("monitor_raw")
    assert 36 <= len(raw) <= 44
    assert set(raw[-1]["eeg"]) == set(EEG_COLUMNS)
    per_second = sum(len(m["eeg"]["AF7"]) for m in raw[-8:]) / 2.0
    assert 120 <= per_second <= 136  # 128 a second
    seconds = caught.of("monitor_second")
    assert seconds
    last = seconds[-1]
    assert set(last["shares"]) == {"delta", "theta", "alpha", "beta", "gamma"}
    assert last["counted"][:2] == ["AF7", "AF8"]  # the ears join in the seconds they read clean
    assert set(last["counted"]) <= {"AF7", "AF8", "TP9", "TP10"}
    assert set(last["ears"]) == {"theta", "alpha", "beta"}
    assert last["usual"] is None
    engine.stop()


def test_blinks_on_the_forehead_reach_the_window_with_their_times(tmp_path: Path) -> None:
    # Fit's "blink twice" (015 ux pass Fi2): the seconds' blink times, the last 10 s of them.
    engine, clock, caught = _engine(
        tmp_path, wearer=replace(RESTING, blinks=((6.0, 9.0),)), record=False
    )
    engine.command({"type": "monitor", "on": True})
    _run(engine, clock, 14.0)
    seconds = caught.of("monitor_second")
    assert all(isinstance(m["blinks"], list) for m in seconds)
    seen = max(seconds, key=lambda m: len(m["blinks"]))
    assert len(seen["blinks"]) >= 2  # blinking once a second for 3 s
    assert all(seen["t"] - 10.0 < b <= seen["t"] for b in seen["blinks"])
    assert seen["blinks"] == sorted(seen["blinks"])
    engine.stop()


def test_no_blinks_means_an_empty_list(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, record=False)
    engine.command({"type": "monitor", "on": True})
    _run(engine, clock, 8.0)
    assert all(m["blinks"] == [] for m in caught.of("monitor_second"))
    engine.stop()


def test_the_stream_stops_when_the_lease_runs_out(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, record=False)
    engine.command({"type": "monitor", "on": True})
    _run(engine, clock, 31.0)
    caught.drain()
    caught.messages.clear()
    _run(engine, clock, 3.0)
    assert caught.of("monitor_raw") == []
    engine.command({"type": "monitor", "on": True})
    _run(engine, clock, 2.0)
    assert caught.of("monitor_raw")
    engine.command({"type": "monitor", "on": False})
    caught.messages.clear()
    _run(engine, clock, 2.0)
    assert caught.of("monitor_raw") == []
    engine.stop()


def test_minutes_reach_the_store_and_look_back_reads_them(tmp_path: Path) -> None:
    engine, clock, _ = _engine(tmp_path, record=False)
    _run(engine, clock, 130.0)
    sessions = engine.command({"type": "sessions"})["sessions"]
    assert [s["id"] for s in sessions] == [engine.session]
    body = engine.command({"type": "lookback"})["lookback"]
    assert body["session"]["id"] == engine.session
    assert len(body["minutes"]) >= 1
    assert engine.command({"type": "lookback", "session": 999})["type"] == "error"
    assert engine.command({"type": "lookback", "session": "x"})["type"] == "error"
    engine.stop()
    assert engine.store.minutes(engine.session)


def test_a_usual_from_earlier_sessions_reaches_the_window(tmp_path: Path) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    engine.stop()
    for k in range(7):  # seven earlier sessions with twelve clean minutes each
        sess = engine.store.start_session(t=1_000.0 + k * 10_000)
        for i in range(12):
            engine.store.add_minute(
                sess,
                Minute(t=1_000.0 + k * 10_000 + 60 * i, n_good=60, values={"alpha_above": 0.2}),
            )
    engine2, clock2, caught2 = _engine(tmp_path, record=False)
    engine2.command({"type": "monitor", "on": True})
    _run(engine2, clock2, 12.0)
    last = caught2.of("monitor_second")[-1]
    assert last["usual"]["alpha_above"] == [0.2, 0.2]
    assert last["progress"]["sessions"] == 7
    engine2.stop()


def test_monitor_messages_have_the_shape_of_their_examples(tmp_path: Path) -> None:
    engine, clock, caught = _engine(tmp_path, record=False)
    engine.command({"type": "monitor", "on": True})
    _run(engine, clock, 12.0)
    for kind in ("monitor_raw", "monitor_second"):
        example = json.loads((EXAMPLES / f"{kind}.json").read_text(encoding="utf-8"))
        _same_shape(caught.of(kind)[-1], example)
    reply = engine.command({"type": "lookback"})
    example = json.loads((EXAMPLES / "lookback.json").read_text(encoding="utf-8"))
    _same_shape({"v": reply["v"], "type": "lookback", **reply["lookback"]}, example)
    engine.stop()


def test_the_window_can_read_the_knowledge_base(tmp_path: Path) -> None:
    engine, _, _ = _engine(tmp_path, record=False)
    notes = engine.command({"type": "notes"})["notes"]
    assert {"alpha", "heart-rate", "blood-oxygen"} <= {n["id"] for n in notes}
    engine.stop()


def test_blood_oxygen_settles_for_its_baseline_then_reaches_the_window(tmp_path: Path) -> None:
    # 016 stage d2: the live estimate, fed from the start so the window rarely waits for it
    engine, clock, caught = _engine(tmp_path, record=False)
    engine.command({"type": "monitor", "on": True})
    _run(engine, clock, 10.0)
    early = caught.of("monitor_second")[-1]["oxygen"]
    assert early["state"] in ("settling", "off")
    if early["state"] == "off":  # a simulator without the 16-channel optics preset
        engine.stop()
        return
    assert early["settle_left_s"] > 0
    for _ in range(4):  # keep the lease while 30 s of light are gathered
        engine.command({"type": "monitor", "on": True})
        _run(engine, clock, 10.0)
    late = caught.of("monitor_second")[-1]["oxygen"]
    assert late["state"] == "reading"
    assert late["unit"] == "relative"
    assert isinstance(late["outer"]["hbo"], float)
    engine.stop()
