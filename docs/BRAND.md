# MuFuse brand

One source of truth for the CLI, docs and the future Flutter app. Direction: **Scientific
Modernism**, read as a lab instrument rather than a wellness app.

## Name and tagline

- **Name:** `MuFuse`. Always one weight and one colour. Never style `Mu` differently from
  `Fuse`; that keeps clear distance from InteraXon's "Muse" trademark.
- **Tagline:** `Punk EEG.`
- "Works with Muse S Athena" is fine as a compatibility statement. Nothing should suggest an
  official Muse product.

## Logo: Concept 7J-3, single-line impulse-to-μ trace

One continuous trace: a horizontal lead-in, a small pre-bump, then a sharp Signal Cobalt impulse
(the "something shifted" moment) that hands off to a Bench Paper lowercase `μ` (mu rhythm, µV)
and settles into a flat resting baseline.

| Asset | Use |
|---|---|
| [`assets/mufuse-banner-dark.svg`](../assets/mufuse-banner-dark.svg) | README and banners on dark backgrounds (transparent) |
| [`assets/mufuse-banner-light.svg`](../assets/mufuse-banner-light.svg) | Same on light backgrounds; μ, baseline and text in Carbon |
| [`assets/mufuse-icon.svg`](../assets/mufuse-icon.svg) | 1:1 app icon and favicon on Lab Slate with a Graticule grid; checked at 16×16 px |
| `src/mufuse/banner.py` | Terminal version as a plain-ASCII line trace (slashes, underscores, pipes), 5 lines × 80 columns |

Construction rules:
- The colour change happens at the μ's left stem. Cobalt is never used to the right of it.
- The μ stroke is heavier than the trace (8 vs 5 in the banner) so the letter reads at small sizes.
- Round caps and joins throughout. No gradients, glows or drop shadows.
- Leave clear space of at least the μ's height around the mark.

## Palette

| Token | Hex | Role |
|---|---|---|
| `lab-slate` | `#111315` | Primary dark canvas |
| `bench-paper` | `#F3F1EC` | Primary light canvas; the resting trace and μ on dark |
| `carbon` | `#181A1C` | Ink on light |
| `graticule` | `#2A2F36` | 1 px borders, plot gridlines |
| `signal-cobalt` | `#5B8DEF` | Active shift cue, impulse spike, primary accent (2026-11-30, replacing phosphor amber `#F59E0B`) |
| `scope-green` | `#22C55E` | Good electrode contact, stream lock, passing checks |
| `clip-red` | `#EF4444` | Dropped packets, poor contact, motion artifact |
| `fair-amber` | `#EAB308` | Touching but noisy, or settling: contact that is not good yet |

`fair-amber` is the only amber left: it grades contact. The accent is cobalt, so no warm accent is
mistaken for a contact grade.

Status colours describe **signal quality only** (contact, packets, artifacts). Never use them to
grade a person's state: there is no "red = bad mood".

The light banner's tagline uses a darker cobalt (`#2F5BB7`) so the text stays readable on white.
The mark itself always uses `signal-cobalt`. The one exception is the CLI banner, which draws the
impulse in a brighter cobalt (`#6E9BFF`) and the μ and baseline in white (`#FFFFFF`) so the ASCII
trace reads clearly in a terminal.

**Why cobalt and graphite (017, 2026-11-30).** The earlier warm canvas, cream ink and amber accent
read as Claude's dark interface. MuFuse keeps a look of its own: a cool graphite base and a cobalt
accent, distinct from Anthropic's warm charcoal, cream and clay orange and from Muse's navy and
teal.

## Typography (SIL Open Font License)

- **IBM Plex Mono:** headings, CLI, telemetry, numbers.
- **IBM Plex Sans:** body prose and journal text.

SVG text falls back to `ui-monospace, Menlo, Consolas, monospace` where Plex isn't installed.

## Desk app (features 005d, 015, 017)

The desk strip and the monitor window share one set of tokens in `app/lib/src/theme.dart`; no
colour is written anywhere else.

| Token | Value | Role |
|---|---|---|
| `canvas` | `#111315` (lab slate) | The background, and the Windows title bar |
| `surface` / `surfaceRaised` | `#EEF2F6` at 5% / 9% | Cards, chips, buttons |
| `ink` / `inkBody` / `inkSoft` / `caption` | `#F1F3F6` / `#C9CED6` / `#9AA3AE` / `#8E97A3` | Text, in four strengths |
| `inkFaint` | `#5D6570` | Lines and decoration only |
| `accent` | `signal-cobalt` | The shift cue, a mark, "Experimental", the one filled button |

- Cobalt is the shift cue (the horizon's rises, a shifting measure's dot) and the one filled
  button ("check in").
- Status colours still grade signal quality only.
- The brain map has its own scale (036): `mapLower` = `signal-cobalt`, `mapUsual` `#EEF2F6`,
  `mapHigher` `#FF8A3D`, and `mapNoReading` `#4A515B` where a sensor has no clean reading. Never
  a status colour, never good or bad.
- Type is IBM Plex, bundled with the app. Plex has no ✓ glyph, so ticks are drawn.
- Small text and captions use `caption` (`#8E97A3`, 5.4:1 on cards); `inkFaint` is too faint to
  read small and stays for lines and decoration only (015 decision 19).
- The horizon along the strip's bottom edge echoes the logo's resting baseline. It shows the
  session's events (shifts, marks, check-ins), never a score.

## Voice

Curious, warm, plain-spoken, a little rebellious. Confident about the data, humble about the
meaning. See constitution principle II, *Describe, Don't Label*.

- Describe signals and how confident we are, compared with *your* baseline: "Heart rate up 12
  bpm and blinks doubled vs this morning (fair signal quality). What was going on?"
- Never label mental states ("you're anxious", "you're stressed").
- Never make clinical or mind-reading claims ("clinically proven", "we decoded your thoughts").
- Medical or crisis topics follow the fixed safety path, not brand voice.

## Required notice

Wherever the product is described publicly:

> MuFuse is an independent, MIT-licensed open-source project and is not affiliated with, endorsed
> by, or sponsored by InteraXon Inc. Muse is a trademark of InteraXon Inc.

App-store text for any MuFuse app must say "Not an Official Muse application" in its first
paragraph, and never use "Muse" in the app's title, subtitle or URL (Muse brand guidelines).

## Contact view

The live view shows electrode contact as a plain position map of the sensors (forehead EEG, the
fNIRS detectors, the reference, the ear sensors) with a shape, a word and a colour per sensor.
It is never a horseshoe: Muse's brand guidelines forbid replicating their signal-quality
indicator or anything like it. The desk app shows each sensor as a small pad on the head with a
phone's four signal bars beside its name (036).
