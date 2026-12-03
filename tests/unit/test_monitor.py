from dataclasses import replace

import numpy as np
import pytest

from mufuse.companion.monitor import Decimator, lookback, second_message
from mufuse.companion.store import Store
from mufuse.features.engine import FeatureFrame
from mufuse.features.usual import NEEDED, Minute
from mufuse.quality.answer import ContactState, QualityAnswer


def _sine(hz: float, n: int, fs: float = 256.0) -> np.ndarray:
    return np.sin(2 * np.pi * hz * np.arange(n) / fs)


def _feed_in_uneven_pieces(d: Decimator, x: np.ndarray) -> np.ndarray:
    out, i, sizes = [], 0, [7, 33, 12, 64, 5]
    k = 0
    while i < x.shape[0]:
        n = sizes[k % len(sizes)]
        out.append(d.feed(x[i : i + n]))
        i, k = i + n, k + 1
    return np.concatenate(out)


def test_half_the_rate_out_whatever_the_pieces() -> None:
    d = Decimator(channels=4)
    y = _feed_in_uneven_pieces(d, np.zeros((512, 4)))
    assert y.shape == (256, 4)


def test_a_10_hz_rhythm_passes_and_100_hz_is_cut() -> None:
    keep = _feed_in_uneven_pieces(Decimator(channels=1), _sine(10, 2048)[:, None])
    cut = _feed_in_uneven_pieces(Decimator(channels=1), _sine(100, 2048)[:, None])
    assert np.abs(keep[200:]).max() > 0.9
    assert np.abs(cut[200:]).max() < 0.1


def test_no_seam_between_pieces() -> None:
    whole = Decimator(channels=1).feed(_sine(10, 1024)[:, None])
    pieces = _feed_in_uneven_pieces(Decimator(channels=1), _sine(10, 1024)[:, None])
    np.testing.assert_allclose(whole, pieces, atol=1e-12)


def _answer(states: dict[str, str]) -> QualityAnswer:
    contact = tuple(
        ContactState(sensor=s, state=v, reason=None, spread_uv=0.0, mains_share=0.0)  # type: ignore[arg-type]
        for s, v in states.items()
    )
    return replace(QualityAnswer.gap(0.0, 1.0), contact=contact, no_data=False)


VALUES = {
    "delta_share": 0.31,
    "theta_share": 0.18,
    "alpha_share": 0.27,
    "alpha_above": 0.31,
    "beta_share": 0.19,
    "gamma_share": 0.05,
    "af7_theta_share": 0.18,
    "af7_alpha_share": 0.28,
    "af7_beta_share": 0.19,
    "af8_theta_share": 0.17,
    "af8_alpha_share": 0.26,
    "af8_beta_share": 0.20,
    "hr_bpm": 64.0,
    "blinks_per_min": 9.0,
    "rmssd_ms": 41.0,
    "exponent": 1.3,
}
CONTACT = {"TP9": "good", "AF7": "good", "AF8": "good", "TP10": "settling"}


def test_the_second_message_before_the_usual_is_ready() -> None:
    m = second_message(FeatureFrame(t=10.0, values=VALUES, z={}), _answer(CONTACT), None, 3)
    assert m["shares"] == {"delta": 0.31, "theta": 0.18, "alpha": 0.27, "beta": 0.19, "gamma": 0.05}
    assert m["sensors"]["AF8"] == {"theta": 0.17, "alpha": 0.26, "beta": 0.20}
    assert m["contact"] == CONTACT
    assert m["counted"] == ["AF7", "AF8"]
    assert m["usual"] is None
    assert m["words"] == {}
    assert m["progress"] == {"sessions": 3, "needed": NEEDED}
    assert m["heart"] == {"bpm": 64.0, "rmssd_ms": 41.0}


def test_the_second_message_with_the_usual() -> None:
    usual = {"alpha_above": (0.15, 0.23), "theta_share": (0.14, 0.22), "hr_bpm": (58.0, 70.0)}
    m = second_message(FeatureFrame(t=10.0, values=VALUES, z={}), None, usual, NEEDED)
    assert m["usual"]["alpha_above"] == [0.15, 0.23]
    assert m["words"] == {"alpha_above": "above", "theta_share": "within", "hr_bpm": "within"}
    assert m["alpha_above"] == VALUES["alpha_above"]
    assert m["contact"] == {}


def _clean(states: dict[str, str]) -> QualityAnswer:
    """A judged second without eye, muscle or movement marks: a good sensor reads clean."""
    return replace(_answer(states), eye="no", tension="no", movement="still")


EARS_30_S = {
    "tp9_theta_share": 0.17,
    "tp9_alpha_share": 0.43,
    "tp9_beta_share": 0.11,
    "tp10_theta_share": 0.16,
    "tp10_alpha_share": 0.41,
    "tp10_beta_share": 0.12,
    "ears_theta_share": 0.165,
    "ears_alpha_share": 0.42,
    "ears_beta_share": 0.115,
    "ears_coverage": 0.4,
}


def test_an_ear_counts_in_the_second_it_reads_clean_not_while_its_number_lasts() -> None:
    # 037: an ear's numbers come from the clean seconds of the last 30 s, so they outlast its
    # contact; the window draws an ear as reading only in a second it reads clean
    frame = FeatureFrame(t=10.0, values=VALUES | EARS_30_S, z={})
    now = second_message(frame, _clean({**CONTACT, "TP10": "poor"}), None, 3)
    assert now["counted"] == ["AF7", "AF8", "TP9"]
    assert set(now["sensors"]) == {"AF7", "AF8", "TP9"}
    assert now["ears"] == {"theta": 0.165, "alpha": 0.42, "beta": 0.115}
    assert now["ears_coverage"] == 0.4
    assert second_message(frame, None, None, 3)["counted"] == ["AF7", "AF8"]


def test_the_ears_of_the_second_alone_reach_the_window() -> None:
    frame = FeatureFrame(
        t=10.0, values=VALUES, z={}, ears_now={"theta": 0.2, "alpha": 0.5, "beta": 0.1}
    )
    m = second_message(frame, None, None, 3)
    assert m["ears_now"] == {"theta": 0.2, "alpha": 0.5, "beta": 0.1}
    assert m["ears_coverage"] is None  # a frame without it
    plain = second_message(FeatureFrame(t=10.0, values=VALUES, z={}), None, None, 3)
    assert plain["ears_now"] == {"theta": None, "alpha": None, "beta": None}


def test_look_back_puts_the_numbers_together(tmp_path) -> None:
    s = Store(tmp_path / "m.db")
    sess = s.start_session(t=600.0)
    c = s.ask(sess, t=660.0, source="random", order=["worry", "planning"])
    s.answer(c, t=665.0, answer="planning")
    s.mark(sess, t=700.0, label="doesn't match how I feel", source="app")
    s.observation_started(sess, series="alpha_share", direction="higher", t=720.0)
    s.observation_ended(sess, series="alpha_share", t=780.0)
    for i, (good, alpha) in enumerate([(60, 0.10), (60, 0.20), (50, 0.30), (10, 0.9)]):
        s.add_minute(sess, Minute(t=600.0 + 60 * i, n_good=good, values={"alpha_above": alpha}))
    s.end_session(sess, t=840.0)
    body = lookback(s, sess, {"alpha_above": (0.15, 0.25)}, NEEDED)
    assert body["session"] == {"id": sess, "started": 600.0, "ended": 840.0}
    assert body["checkins"] == [
        {"t": 660.0, "source": "random", "answer": "planning", "text": None}
    ]
    assert body["marks"] == [{"t": 700.0, "label": "doesn't match how I feel"}]
    assert body["observations"] == [
        {"series": "alpha_share", "direction": "higher", "start": 720.0, "end": 780.0}
    ]
    assert len(body["minutes"]) == 4
    assert body["left_out_s"] == pytest.approx(240 - 180)
    assert body["compared"]["alpha_above"] == {"below": 1, "within": 1, "above": 1}
    s.close()
