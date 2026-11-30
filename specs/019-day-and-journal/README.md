# 019 Your day and your journal: from a watcher to a tool you use — design note

**Goal.** The owner, on 2026-11-30: MuFuse should be "an introspective and internal state to
external state or brain function tool, not just a passive watcher". It should help them keep track
and journal when they want, track brain waves through the day, and be an intuitive,
UI/UX-centred experience.

Two things make that real:
- **A journal you can write in any time**, one key away, kept with its moment and the signal
  around it.
- **A Day view:** the whole day's rhythms (forehead and ears), heart and blood oxygen across every
  session, with your notes, check-ins and marks on the same line, so what you wrote sits next to
  what the signal did.

**Gate.**
- CI green.
- Writing a note takes one keystroke and under 5 seconds.
- The Day view renders today and earlier days without overflow at 1280 x 830 and 1024 x 768.
- The examples (`tests/data/serve_messages/day.json`) replay in the app tests.

## Decisions

1. **`journal_add` (engine).** It keeps a note with the time, the session and optional tags, in the
   existing sealed `journal` table (008). Empty notes are refused.
   - A note is the person's own words: it is never filtered.
   - If it holds crisis wording, the reply carries the fixed crisis reply (007), which the window
     shows beside the saved note.
2. **`day` (engine).** One local calendar day, across the sessions that touch it:
   - each minute's medians: forehead and ear rhythms, slope, heart, beat-to-beat swing, blinks,
     and blood oxygen (Experimental);
   - notes, answered check-ins, marks and observations;
   - your usual ranges;
   - the nearest days before and after that hold anything.
3. **Minutes keep more.** Minutes also keep the slope and blood oxygen. They are drawn, but never
   compared with a usual range.
4. **The window (app):**
   - A **Write** action on the strip, and a "Write a note" button in the monitor's header, each one
     key away: a small box, Enter saves, optional tags from your check-in answers.
   - **Look back opens on the Day.** Lanes from top to bottom: you (notes, check-ins, marks), then
     signal quality, the rhythms, heart, blood oxygen, and events. The day can be stepped one day
     at a time, and a session can still be opened on its own.
   - Hovering or clicking a note shows the signal around it: the rhythm shares, heart and blood
     oxygen in the minutes before and after.
5. **Words.** The Day view describes the signal against your usual and never names a state. Notes
   are shown exactly as written.

## Constitution Check

I: notes are sealed like every personal column and are removed by Delete everything. II: no state
words from MuFuse; the person's own words are theirs. III: crisis wording in a note brings the fixed
reply. V: patterns across days stay random-check-ins-only (008). VII: test-first.

## Done

- [x] a engine: `journal_add`, `day`, minutes keep the slope and blood oxygen, the example
- [x] b window: Write on the strip and the monitor, the Day view in Look back, the ears on screen
  (018 part b)
