"""034: A2UI cards in the chat, built by code from the numbers (never by a model)."""

from __future__ import annotations

from mufuse.chat.filter import check
from mufuse.companion.a2ui import (
    BASIC,
    MUFUSE,
    VERSION,
    card_texts,
    deleted,
    kept,
    reading_card,
)

VALUES = {"alpha_above": 0.3, "theta_share": 0.21, "beta_share": 0.15, "hr_bpm": 71.6}
USUAL = {
    "alpha_above": (0.12, 0.24),
    "theta_share": (0.15, 0.21),
    "beta_share": (0.17, 0.25),
    "hr_bpm": (59.0, 68.0),
}
# 044: the last minutes of each measure, one point every 10 s, oldest first (a gap is None)
TRAILS = {
    "alpha_above": [0.2, 0.22, None, 0.26, 0.28],
    "theta_share": [0.2, 0.21],
    "hr_bpm": [70.0, 71.0, 72.0],
}


def _components(message: dict) -> dict[str, dict]:
    return {c["id"]: c for c in message["createSurface"]["components"]}


def test_a_card_is_one_v1_create_surface_with_a_root() -> None:
    [message] = reading_card("card-1", VALUES, USUAL)
    assert message["version"] == VERSION == "1.0"
    surface = message["createSurface"]
    assert surface["surfaceId"] == "card-1"
    assert surface["catalogId"] == BASIC
    comps = _components(message)
    assert comps["root"]["component"] == "Card"
    for c in comps.values():  # every child it names is there
        for ref in [c.get("child"), *c.get("children", [])]:
            assert ref is None or ref in comps


def test_each_measure_is_its_value_a_line_of_its_last_minutes_and_a_word() -> None:
    comps = _components(reading_card("card-1", VALUES, USUAL, TRAILS)[0])
    # 039: alpha above the background slope, written as times the background's power
    assert comps["value-alpha_above"]["text"] == "Alpha above the slope 2.0x"
    line = comps["line-alpha_above"]
    assert (line["component"], line["@catalogId"]) == ("Trend", MUFUSE)
    # 044: the minutes before, then the value the answer was written from, last
    assert line["points"] == [0.2, 0.22, None, 0.26, 0.28, 0.3]
    assert (line["low"], line["high"]) == (0.12, 0.24)
    assert line["tone"] == "alpha"  # drawn in Live's alpha colour
    assert comps["word-alpha_above"]["text"] == "above your usual"
    assert comps["word-theta_share"]["text"] == "within your usual"
    assert comps["word-beta_share"]["text"] == "below your usual"
    assert comps["value-hr_bpm"]["text"] == "Heart rate 72 bpm"
    assert comps["head"]["text"] == "### What I looked at · last 5 min · against your usual range"


def test_no_slider_bars_any_more() -> None:
    # 044, the owner: the bars with a dot read as sliders to drag, which they are not
    comps = _components(reading_card("card-1", VALUES, USUAL, TRAILS)[0])
    assert all(c["component"] != "UsualBar" for c in comps.values())


def test_a_measure_without_minutes_yet_is_its_usual_band_and_the_value() -> None:
    comps = _components(reading_card("card-1", VALUES, USUAL, TRAILS)[0])
    assert comps["line-beta_share"]["points"] == [0.15]
    assert (comps["line-beta_share"]["low"], comps["line-beta_share"]["high"]) == (0.17, 0.25)


def test_without_a_usual_range_yet_the_line_has_no_band() -> None:
    comps = _components(reading_card("card-1", VALUES, None, TRAILS)[0])
    assert comps["line-alpha_above"]["points"][-1] == 0.3
    assert "low" not in comps["line-alpha_above"]
    assert "line-beta_share" not in comps  # one point and no band: nothing to draw
    assert comps["word-alpha_above"]["text"] == "no usual range yet"
    assert comps["head"]["text"] == "### What I looked at · last 5 min · no usual range yet"


def test_without_minutes_or_a_usual_range_there_is_no_line() -> None:
    comps = _components(reading_card("card-1", VALUES, None)[0])
    assert not any(c["component"] == "Trend" for c in comps.values())
    assert comps["head"]["text"] == "### What I looked at · no usual range yet"


def test_buttons_ask_follow_ups_keep_a_note_and_hide() -> None:
    message = reading_card("card-1", VALUES, USUAL)[0]
    comps = _components(message)
    events = {c["id"]: c["action"]["event"] for c in comps.values() if c["component"] == "Button"}
    assert events["ask-trust"]["name"] == "ask"
    assert events["ask-trust"]["context"]["question"] == "How far can I trust this?"
    assert events["keep"]["name"] == "keep"
    assert events["hide"]["name"] == "hide"
    assert comps["keep-label"]["text"] == {"@path": "/keep"}
    assert message["createSurface"]["dataModel"]["keep"] == "Keep as a note"


def test_every_word_on_a_card_passes_the_filter() -> None:
    for text in card_texts(reading_card("card-1", VALUES, USUAL)[0]):
        assert check(text).ok, text


def test_kept_and_deleted() -> None:
    assert kept("card-1") == {
        "version": "1.0",
        "updateDataModel": {"surfaceId": "card-1", "path": "/keep", "value": "Kept"},
    }
    assert deleted("card-1") == {"version": "1.0", "deleteSurface": {"surfaceId": "card-1"}}
