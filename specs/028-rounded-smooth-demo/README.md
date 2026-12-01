# 028 — Rounded windows, a smoother demo

## Goal

The owner (2026-12-01): round the bar's corners and use the same on every screen; a better
example computer in the demo; better recording quality; not choppy.

## Decisions

1. **Rounded corners are asked of Windows** for both windows, the strip and the monitor
   (`DWMWA_WINDOW_CORNER_PREFERENCE` = round in `flutter_window.cpp`; Windows 11, older ignore it).
   Inside, cards and panels were already rounded.
2. **The film is drawn at 30 frames a second** (it was 8, each shown about four times, which made
   it choppy), the window at 1.5x and the strip at 2x, and every stream is fed by film time.
3. **The video is 2560 x 1440**, streamed into the encoder (x264, CRF 14), with short crossfades
   between parts. Each window is rounded and shadowed on a made-up desktop: a document being
   typed, a mail window behind, a taskbar. Nothing in it copies a real system's look. A plain
   pointer glides to each button before it is pressed.

## Done

- [x] rounded corners on both windows
- [x] film at 30 fps in three parts (strip, window 1, window 2)
- [x] desktop, pointer, crossfades, 1440p encode in `scripts/demo/make_video.py`

## Constitution Check

The video's data is simulated and its chat replies are examples; the title card says so.
