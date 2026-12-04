# 045 — Waits for the headband, says when it comes and goes, stops and starts

**Goal.** The owner: a way to start and stop the app, or a notification that it starts by itself
once the headband is picked up and stops when it is turned off. Chosen: wait for the headband,
Windows notifications, and a Start/Stop button (not start with Windows).

**Gate.** `mufuse serve` with the headband off waits instead of exiting, and begins the session
once it is on; the strip shows a notification when the headband is found, off for 30 s, and back;
the strip's stop button ends the session and the engine; Start (installed app) starts it again.

## What there was
With the headband off, `serve` exited at once (`EXIT_CONNECT`), so the installed app's engine died
and the strip said "Engine not running" for good. Mid-session the supervisor reconnects forever
(one session with a gap), shown only as a red dot and "reconnecting". The engine stopped only when
the window that started it closed; no notification anywhere.

## Decisions
1. `Engine.start()` with the headband off (and `wait`, all but `--source play`) says hello and
   waits: status `link: "waiting"`, line "looking for the headband · turn it on", no session, no
   recording; `step()` looks again 2 s after each scan gives up and begins once it is on. While
   waiting only `stop` and `forget` are taken ("the headband is not on yet").
2. A `headband` message (`state`: found, off, back; `text`; `t`): found when the session begins,
   off once the link has been lost `OFF_NOTICE_S` (30 s; short dropouts are usual and say
   nothing), back when it returns after that. The session goes on with a gap, as before.
3. The strip shows each as a notification (`mufuse/window` `notify`: a tray icon's balloon,
   added on the first, removed with the window); only the strip, not the monitor window.
4. `stop` command: `stopping` message, the serve loop ends and saves as on Ctrl+C. The strip's
   power button sends it. With no engine, the installed strip offers Start
   (`EngineLauncher.ensure(force: true)`: again, even within a minute; never a second engine);
   in development it still offers the command to copy. "No headband" greys the dot: no headband
   is not a poor signal.

## Found while recording, fixed
- Asked the same question again, the local model gave its earlier answer back word for word, old
  numbers and all, under a card with the new ones. An answer that repeats an earlier one with its
  numbers is now not shown (the template answer is, `blocked: repeats an earlier answer`); a short
  answer with no numbers may come again.

## Open
- An app started with the headband already on misses "found": the engine says it before the
  strip has connected. The strip shows "forehead reading" at once, so nothing is lost.
- The simulator cannot start switched off (`Wearer.off` counts from the first connection), so the
  wait is tested with a source that refuses its first scans.

## Done
- [x] Engine: wait, found/off/back, stop (tests); CLI waits except for playback
- [x] Strip: notification, grey "no headband", stop and Start (tests); runner `notify` (builds)

## Constitution Check
Says only what the headband is doing, never anything about the person; no recording until the
headband is on; a stop saves the session like Ctrl+C. Notifications respect Windows quiet time.
