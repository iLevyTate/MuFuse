"""The knowledge base (015 decisions 20-21): short curated notes, one per topic, as files.

Each note has front matter (id, title, evidence tier, the series it explains, keywords, what else
moves it, sources) and a body in plain words. The same notes feed the Learn tab, the window's
"What you're seeing" card and the chat. Finding notes is keyword overlap; no embeddings.
"""

from __future__ import annotations

import re
from collections.abc import Sequence
from dataclasses import dataclass
from functools import cache
from importlib import resources
from typing import Any

TIERS = ("Well established", "Personal pattern", "Experimental", "Mostly not brain")
_WORD = re.compile(r"[a-z0-9/]+")
_STOP = frozenset(
    {
        "a",
        "an",
        "and",
        "are",
        "about",
        "at",
        "be",
        "can",
        "do",
        "does",
        "for",
        "from",
        "how",
        "i",
        "in",
        "is",
        "it",
        "its",
        "me",
        "my",
        "of",
        "on",
        "or",
        "the",
        "this",
        "to",
        "up",
        "was",
        "what",
        "when",
        "which",
        "why",
        "with",
        "you",
        "your",
        "thing",
        "mean",
        "means",
        "real",
    }
)


@dataclass(frozen=True)
class Note:
    id: str
    title: str
    tier: str
    series: tuple[str, ...]
    keywords: frozenset[str]
    moves_it: str
    sources: tuple[str, ...]
    body: str


def _words(text: str) -> set[str]:
    return {w for w in _WORD.findall(text.lower()) if w not in _STOP}


def parse(text: str, name: str) -> Note:
    lines = text.replace("\r\n", "\n").split("\n")
    if not lines or lines[0].strip() != "---" or "---" not in (s.strip() for s in lines[1:]):
        raise ValueError(f"{name}: no front matter between --- lines")
    end = next(i for i in range(1, len(lines)) if lines[i].strip() == "---")
    fields: dict[str, str] = {}
    sources: list[str] = []
    for line in lines[1:end]:
        if line.startswith("- "):
            sources.append(line[2:].strip())
        elif ":" in line:
            key, value = line.split(":", 1)
            fields[key.strip()] = value.strip()
    tier = fields.get("tier", "")
    if tier not in TIERS:
        raise ValueError(f"{name}: tier {tier!r} is not one of {', '.join(TIERS)}")

    def split(key: str) -> tuple[str, ...]:
        return tuple(s.strip() for s in fields.get(key, "").split(",") if s.strip())

    return Note(
        id=fields.get("id", ""),
        title=fields.get("title", ""),
        tier=tier,
        series=split("series"),
        keywords=frozenset(w.lower() for w in split("keywords")),
        moves_it=fields.get("moves_it", ""),
        sources=tuple(sources),
        body=_paragraphs(lines[end + 1 :]),
    )


@cache
def load_notes() -> tuple[Note, ...]:
    folder = resources.files("mufuse.learn").joinpath("notes")
    files = sorted((f for f in folder.iterdir() if f.name.endswith(".md")), key=lambda f: f.name)
    return tuple(parse(f.read_text(encoding="utf-8"), f.name) for f in files)


def for_series(series: str) -> Note | None:
    """The note that explains one measure."""
    return next((n for n in load_notes() if series in n.series), None)


def find(question: str, *, moved: Sequence[str] = (), k: int = 2) -> list[Note]:
    """The `k` notes that best match a question and the measures that moved, best first."""
    asked = _words(question)
    scored: list[tuple[float, str, Note]] = []
    for note in load_notes():
        score = 3.0 * len(asked & note.keywords) + len(asked & _words(note.title))
        score += 4.0 * sum(1 for s in moved if s in note.series)
        if score > 0:
            scored.append((score, note.id, note))
    scored.sort(key=lambda x: (-x[0], x[1]))
    return [note for _, _, note in scored[:k]]


def _paragraphs(lines: list[str]) -> str:
    """The body's paragraphs, each on one line, a blank line between them (030: Learn shows them
    apart; before, the whole body ran together)."""
    text = "\n".join(lines)
    parts = [" ".join(p.split()) for p in re.split(r"\n\s*\n", text)]
    return "\n\n".join(p for p in parts if p)


def note_message(note: Note) -> dict[str, Any]:
    """A note as the app receives it."""
    return {
        "id": note.id,
        "title": note.title,
        "tier": note.tier,
        "series": list(note.series),
        "moves_it": note.moves_it,
        "sources": list(note.sources),
        "body": note.body,
    }
