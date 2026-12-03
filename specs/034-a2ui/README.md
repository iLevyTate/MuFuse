# 034 — A2UI cards in the chat

## Goal

The owner (2026-12-02) asked for A2UI: the chat shows small interactive pieces of UI, drawn
natively, not text only. A2UI (https://a2ui.org, Apache-2.0) is the open protocol for that; v1.0
is current (v0.9 is closed).

## Decisions

1. **Cards are built by code, never by a model.** After each chat answer (not after the crisis
   reply or the late-night pause) the engine sends one card, "What I looked at": alpha, theta,
   beta and heart rate, each with its value now, the person's usual range as a bar, and a word
   (below / within / above your usual, or "no usual range yet"). The model's words stay in the
   chat line behind the filter; every fixed word on a card passes the filter too (tested).
2. **A2UI v1.0 messages** over the existing stream: each is the `message` of an `a2ui` event;
   `createSurface` (with its `components` and `dataModel`), `updateDataModel`, `deleteSurface`.
   Components from the basic catalog (Card, Column, Row, Text, Button, Divider) and one of
   MuFuse's own (`UsualBar`: value, low, high; a line, `Trend`, since 044) under its own catalog
   id, which v1.0 allows on the same surface (`@catalogId`).
3. **Buttons send A2UI `action` messages** back as the `a2ui_action` command: `ask` (only the
   card's own fixed questions: "How far can I trust this?", "What is alpha?"), `keep` (the card's
   numbers as a note tagged `chat`, the button then reads "Kept") and `hide` (the card goes).
   Unknown actions, questions or cards are refused.
4. **A small renderer of our own** (`a2ui_model.dart`, pure Dart, and `a2ui.dart`) rather than
   `a2ui_flutter`: we need six components; the package is pre-1.0, changes its API, and pulls in
   video playback. Anything a card names that the strip does not draw is left out.
5. Under a card the "Now, against your baseline" panel scrolls with the chat instead of staying
   pinned: both show the same numbers, and the answer stays in sight.

## Open questions

- More cards: a check-in follow-up, a "what moved today" card on the Day, a chart of the last
  minutes. Each built by code the same way.

## Done

- [x] engine: `companion/a2ui.py`, cards after answers, `a2ui_action`; tests and a message example
- [x] app: model and renderer, the card as a chat line, buttons to the engine; tests, a screen

## Constitution Check

Words about the signal only, from code, against the person's own usual; the filter and the
crisis path stand in front of the chat as before, and no card follows the crisis reply.
