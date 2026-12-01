"""030: a note keeps its paragraphs, so Learn can show them apart."""

from __future__ import annotations

from mufuse.learn.notes import load_notes


def test_a_note_keeps_its_paragraph_breaks() -> None:
    alpha = next(n for n in load_notes() if n.id == "alpha")
    parts = alpha.body.split("\n\n")
    assert len(parts) >= 3
    assert all("\n" not in p and "  " not in p for p in parts)  # each paragraph on one line
