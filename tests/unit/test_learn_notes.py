import pytest

from mufuse.chat.filter import check
from mufuse.learn.notes import TIERS, Note, find, for_series, load_notes, note_message, parse

NOTES = load_notes()


def test_every_note_has_a_tier_a_source_and_words() -> None:
    assert len(NOTES) >= 12
    ids = [n.id for n in NOTES]
    assert len(ids) == len(set(ids))
    for note in NOTES:
        assert note.tier in TIERS, note.id
        assert note.sources, note.id
        assert note.title, note.id
        assert len(note.body.split()) >= 30, note.id
        assert note.moves_it, note.id
        assert note.keywords, note.id


@pytest.mark.parametrize("note", NOTES, ids=lambda n: n.id)
def test_every_note_passes_the_language_filter(note: Note) -> None:
    for text in (note.title, note.body, note.moves_it):
        result = check(text)
        assert result.ok, (note.id, result.reasons)


def test_the_alpha_note_answers_an_alpha_question() -> None:
    assert find("why is my alpha up?")[0].id == "alpha"
    assert find("what does the heart number mean")[0].id == "heart-rate"
    assert find("is the blood oxygen thing real")[0].id == "blood-oxygen"


def test_a_measure_that_moved_lifts_its_note() -> None:
    assert find("what changed?", moved=["blinks_per_min"])[0].id == "blinks"


def test_find_returns_at_most_k_and_nothing_for_nothing() -> None:
    assert len(find("alpha theta beta heart blink", k=2)) == 2
    assert find("", k=2) == []


def test_each_measure_has_its_note() -> None:
    for series, note_id in [
        ("alpha_share", "alpha"),
        ("alpha_above", "alpha"),
        ("theta_share", "theta"),
        ("beta_share", "beta"),
        ("delta_share", "delta"),
        ("gamma_share", "gamma"),
        ("hr_bpm", "heart-rate"),
        ("rmssd_ms", "beat-to-beat"),
        ("blinks_per_min", "blinks"),
        ("exponent", "slope"),
    ]:
        note = for_series(series)
        assert note is not None
        assert note.id == note_id


def test_the_notes_say_what_039_changed() -> None:
    # docs/research/2026-12-02-analysis-audit.md, section 12
    by_id = {n.id: n for n in NOTES}
    for share in ("alpha", "theta", "beta"):
        assert "2 to 40 Hz" in by_id[share].body, share
    assert "above that background slope" in by_id["alpha"].body  # the compared alpha
    assert by_id["alpha"].tier == "Personal pattern"  # well established at the back of the head
    assert "drows" not in by_id["alpha"].moves_it
    assert "ECG" in by_id["beat-to-beat"].body
    assert "never compared" in by_id["beat-to-beat"].body
    assert "sideways" in by_id["blinks"].body
    assert "plainest" not in by_id["blinks"].body
    assert "drows" not in by_id["slope"].moves_it
    assert "sleep" in by_id["slope"].moves_it
    assert "minute" in by_id["slope"].body


def test_a_broken_note_is_refused() -> None:
    with pytest.raises(ValueError, match="front matter"):
        parse("no front matter here", "x.md")
    with pytest.raises(ValueError, match="tier"):
        parse("---\nid: x\ntitle: X\ntier: Certain\nsources:\n- A\n---\nbody", "x.md")


def test_a_note_as_the_app_receives_it() -> None:
    m = note_message(for_series("alpha_share"))  # type: ignore[arg-type]
    assert m["id"] == "alpha"
    assert m["tier"] == "Personal pattern"
    assert m["sources"][0].startswith("Berger H (1929)")
