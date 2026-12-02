# 038 — A chat that sees what the wearer sees

**Goal.** The owner, after the first real sitting: "the chat seems limited and not contextually
aware". Give the model the numbers, how they moved and the wearer's own marks and notes; make the
chat easier to start and to read.

**Gate.** Asked "what are you seeing?", "how has that changed since I started?" and "what is
theta?" on the local model, the replies use the session's real numbers and earlier turns; a reply
that reads a state into the signal is blocked; the strip names which baseline each panel uses.

## What was wrong
The model got three lines: how many forehead sensors read well, one word line against the last
half hour ("learning your baseline" all through a first session) and any open observation. It
was told to answer every question in the same three parts, in four sentences. So it knew nothing
to say and said it the same way each time.

## Decisions
1. The summary (still made by code, still all a model receives about the signal) adds: minutes
   into the session; per measure the value now (median of the last 10 s), about 5 minutes ago,
   in the session's first minutes (median of minute 2-3), against the last half hour and against
   the usual range; the wearer's marks (minutes ago) and this session's notes. Not RMSSD: on this
   headband it reads about 2.4 times the ECG value (`docs/research/2026-12-02-analysis-audit.md`).
2. The prompt answers what was asked first, builds on the conversation, may end with a question
   (not always), at most six sentences (`MAX_TOKENS` 260). The rules are unchanged.
3. The filter blocks a state read into the signal ("suggests a calmer state", "the body is
   settling", "relaxation and alertness states"), said of anyone. Every Learn note still passes.
4. The strip panel is "Now, against the last half hour"; a card says "against your usual range" or
   "no usual range yet". Lines fade under the top edge; "looking at your signal…" while an answer
   is on its way; three starter questions in an empty chat.

## Done
- [x] `measures(...)` lines, session, marks, notes in the summary (unit + engine tests)
- [x] Prompt and token cap; tried on Qwen3.5-4B with the sitting's numbers
- [x] Filter rule with tests, Learn notes still pass
- [x] Chat sheet: fade, thinking line, starters; baselines named

## Constitution Check
Describes signals against the wearer's own baselines; the filter now also catches states read into
the numbers. Notes and marks are the wearer's own words and go only to the chosen model (local by
default; cloud stays opt-in). Crisis path unchanged and still first.
