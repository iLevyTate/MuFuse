# 029 — Frameless windows

## Goal

The owner (2026-12-01) wanted the real app to look like the demo: the strip a rounded bar with
no Windows title bar, and the monitor window one piece, designed in Flutter.

## Decisions

1. **The runner removes the title bar and keeps the frame** (`WM_NCCALCSIZE` in
   `flutter_window.cpp`): Windows still rounds the corners (028), draws the shadow, snaps, and
   resizes from the sides and bottom. A maximised window keeps its top on the screen.
2. **Flutter draws the bar** (`window_controls.dart`): dragging an empty part of the strip's bar
   or the monitor's top bar moves the window (`startDrag`); a click is not a drag. Minimise and
   close on both, maximise and double-click to maximise on the monitor window only. Buttons and
   text inside the bars work as before.
3. **No new dependency**: the calls go over the existing `mufuse/window` channel; without a
   runner (tests, other systems) they do nothing.

## Done

- [x] runner: no title bar, `startDrag`, `minimize`, `toggleMaximize`, `close`
- [x] `WindowDrag` and `WindowButtons` with tests; in the strip bar and the monitor top bar
- [x] checked on screen: both windows frameless, rounded, with their buttons

## Constitution Check

Window chrome only; nothing about measures or wording changes.
