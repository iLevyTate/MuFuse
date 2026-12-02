"""A2UI cards in the chat (034): small interactive cards the app draws natively, sent as A2UI v1.0
messages (https://a2ui.org) over the engine's event stream.

Cards are built here, by code, from the numbers: what each measure reads now, the person's usual
range as a bar, and a word for where it sits. A model never writes a card; its words stay in the
chat line, behind the filter (constitution II). The buttons send A2UI `action` messages back as
the `a2ui_action` command: `ask` (a fixed follow-up question), `keep` (the card's numbers as a
note) and `hide`.
"""

from __future__ import annotations

from collections.abc import Iterator, Mapping
from typing import Any

VERSION = "1.0"
BASIC = "https://a2ui.org/specification/v1_0/catalogs/basic/catalog.json"
# MuFuse's own small catalog: one component, UsualBar (value, low, high), drawn like Live's bars.
MUFUSE = "https://github.com/iLevyTate/MuFuse/catalogs/mufuse/1.0"

# The measures a card shows, in order: (series, name, how its value is written)
MEASURES: tuple[tuple[str, str, str], ...] = (
    ("alpha_above", "Alpha above the slope", "times"),  # 039: the compared alpha measure
    ("theta_share", "Theta", "share"),
    ("beta_share", "Beta", "share"),
    ("hr_bpm", "Heart rate", "bpm"),
)
# Follow-up questions a card offers: (button id, its label, the question it asks)
FOLLOW_UPS: tuple[tuple[str, str, str], ...] = (
    ("ask-trust", "How far can I trust this?", "How far can I trust this?"),
    ("ask-alpha", "What is alpha?", "What is alpha?"),
)
KEEP, KEPT = "Keep as a note", "Kept"

Message = dict[str, Any]


def _value_text(name: str, kind: str, value: float) -> str:
    if kind == "times":  # log10 above the background slope, written as times its power
        return f"{name} {10**value:.1f}x"
    return f"{name} {round(value * 100)}%" if kind == "share" else f"{name} {round(value)} bpm"


def _word(value: float, usual: tuple[float, float] | None) -> str:
    if usual is None:
        return "no usual range yet"
    low, high = usual
    if value < low:
        return "below your usual"
    if value > high:
        return "above your usual"
    return "within your usual"


def _against(usual: Mapping[str, tuple[float, float]] | None) -> str:
    return "against your usual range" if usual else "no usual range yet"


def reading_card(
    surface_id: str,
    values: Mapping[str, float | None],
    usual: Mapping[str, tuple[float, float]] | None,
) -> list[Message]:
    """The card for a chat answer: each measure's value, its usual bar and word, then the buttons.
    One `createSurface` carrying its components and data model."""
    comps: list[Message] = [
        {"id": "root", "component": "Card", "child": "col"},
        # 038: name the baseline, so it is not mistaken for the strip's last half hour
        {"id": "head", "component": "Text", "text": f"### What I looked at · {_against(usual)}"},
    ]
    rows: list[str] = []
    for series, name, kind in MEASURES:
        value = values.get(series)
        if value is None:
            continue
        rng = usual.get(series) if usual else None
        row = [f"value-{series}"]
        comps.append(
            {
                "id": f"value-{series}",
                "component": "Text",
                "text": _value_text(name, kind, value),
                "weight": 2,
            }
        )
        if rng is not None:
            row.append(f"bar-{series}")
            comps.append(
                {
                    "id": f"bar-{series}",
                    "component": "UsualBar",
                    "@catalogId": MUFUSE,
                    "value": round(value, 4),
                    "low": round(rng[0], 4),
                    "high": round(rng[1], 4),
                    "weight": 3,
                }
            )
        row.append(f"word-{series}")
        comps.append(
            {
                "id": f"word-{series}",
                "component": "Text",
                "text": _word(value, rng),
                "variant": "caption",
                "weight": 2,
            }
        )
        comps.append(
            {"id": f"row-{series}", "component": "Row", "children": row, "align": "center"}
        )
        rows.append(f"row-{series}")
    buttons: list[str] = []
    for bid, label, question in FOLLOW_UPS:
        comps.append({"id": f"{bid}-label", "component": "Text", "text": label})
        comps.append(
            {
                "id": bid,
                "component": "Button",
                "child": f"{bid}-label",
                "variant": "borderless",
                "action": {"event": {"name": "ask", "context": {"question": question}}},
            }
        )
        buttons.append(bid)
    summary = "; ".join(
        f"{_value_text(name, kind, v)} ({_word(v, usual.get(s) if usual else None)})"
        for s, name, kind in MEASURES
        if (v := values.get(s)) is not None
    )
    comps += [
        {"id": "keep-label", "component": "Text", "text": {"@path": "/keep"}},
        {
            "id": "keep",
            "component": "Button",
            "child": "keep-label",
            "variant": "primary",
            "action": {"event": {"name": "keep", "context": {"summary": summary}}},
        },
        {"id": "hide-label", "component": "Text", "text": "Hide"},
        {
            "id": "hide",
            "component": "Button",
            "child": "hide-label",
            "variant": "borderless",
            "action": {"event": {"name": "hide"}},
        },
        {
            "id": "buttons",
            "component": "Row",
            "children": [*buttons, "keep", "hide"],
            "justify": "start",
        },
        {"id": "col", "component": "Column", "children": ["head", *rows, "buttons"]},
    ]
    return [
        {
            "version": VERSION,
            "createSurface": {
                "surfaceId": surface_id,
                "catalogId": BASIC,
                "dataModel": {"keep": KEEP},
                "components": comps,
            },
        }
    ]


def kept(surface_id: str) -> Message:
    """The keep button's label once its note is written."""
    return {
        "version": VERSION,
        "updateDataModel": {"surfaceId": surface_id, "path": "/keep", "value": KEPT},
    }


def deleted(surface_id: str) -> Message:
    return {"version": VERSION, "deleteSurface": {"surfaceId": surface_id}}


def card_texts(message: Message) -> Iterator[str]:
    """Every fixed word a card shows, to check against the filter."""
    surface = message.get("createSurface", {})
    for c in surface.get("components", []):
        if isinstance(c.get("text"), str):
            yield c["text"]
    yield from (str(v) for v in surface.get("dataModel", {}).values())
