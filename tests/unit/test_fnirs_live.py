"""016 stage d2: the causal blood-oxygen estimate for the monitor window."""

from __future__ import annotations

import numpy as np

from mufuse.acquisition.optics import OPTICS_HZ
from mufuse.fnirs.live import LiveOxygen
from mufuse.fnirs.mbll import DISTANCE_CM, intensities, rows_of

I0 = 20_000.0


def _optics(
    seconds: float, step: tuple[float, float] = (60.0, 80.0), um: float = 0.5
) -> tuple[np.ndarray, np.ndarray]:
    """17 columns (16 OPT + battery); the far detectors see a ΔHbO step, the near ones nothing."""
    t = np.arange(0, seconds, 1 / OPTICS_HZ)
    data = np.full((t.size, 17), I0)
    data[:, -1] = 90.0
    rise = np.where((t >= step[0]) & (t < step[1]), um, 0.0)
    for name in ("LI", "RI", "LO", "RO"):
        hbo = rise if name in ("LO", "RO") else np.zeros(t.size)
        hbr = -0.3 * hbo
        a, b = intensities(hbo, hbr, I0, I0, DISTANCE_CM[name])
        r730, r850 = rows_of(name)
        data[:, r730], data[:, r850] = a, b
    return t, data


def _run(live: LiveOxygen, t: np.ndarray, data: np.ndarray, *, moving_at: float | None = None):
    out = {}
    step = int(OPTICS_HZ)
    for k in range(0, t.size, step):
        live.feed(t[k : k + step], data[k : k + step])
        end = float(t[min(k + step, t.size) - 1])
        out[round(end)] = live.second(end, moving=moving_at is not None and round(end) == moving_at)
    return out


def test_without_sixteen_channels_it_is_off() -> None:
    live = LiveOxygen()
    live.feed(np.arange(64) / 64, np.ones((64, 5)))
    assert live.second(1.0).state == "off"
    assert live.second(1.0).message()["state"] == "off"


def test_it_settles_for_its_baseline_then_reads() -> None:
    t, data = _optics(40.0)
    out = _run(LiveOxygen(), t, data)
    assert out[10].state == "settling"
    assert 15 < (out[10].settle_left_s or 0) < 25
    assert out[35].state == "reading"
    assert out[35].message()["unit"] == "relative"


def test_a_rise_under_the_far_detectors_shows_there_and_not_near() -> None:
    t, data = _optics(120.0)
    out = _run(LiveOxygen(), t, data)
    before, during, later = out[55].outer_hbo, out[65].outer_hbo, out[79].outer_hbo
    assert before is not None
    assert during is not None
    assert later is not None
    assert during - before > 0.2  # most of the 0.5 µM step shows within seconds
    assert later < during / 2  # ... and fades: the trace shows changes, not levels
    assert abs(out[65].inner_hbo or 0.0) < 0.05
    assert (out[65].outer_hbr or 0.0) < 0.0


def test_a_moving_second_gives_no_number() -> None:
    t, data = _optics(50.0)
    out = _run(LiveOxygen(), t, data, moving_at=45)
    assert out[45].state == "reading"
    assert out[45].outer_hbo is None
    assert out[46].outer_hbo is not None


def test_glare_frames_give_no_number_and_a_gap_restarts_the_filter() -> None:
    t, data = _optics(70.0)
    glare = (t >= 44.0) & (t < 45.0)
    data[glare, :16] = 1e9  # saturated
    live = LiveOxygen()
    out = _run(live, t, data)
    assert out[45].outer_hbo is None
    assert out[47].outer_hbo is not None
    later = t + 100.0  # a long gap
    live.feed(later[:64], data[:64])
    assert live.second(float(later[63])).state == "reading"
