<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/mufuse-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/mufuse-banner-light.svg">
    <img alt="MuFuse: Punk EEG." src="assets/mufuse-banner-light.svg" width="520">
  </picture>
</p>

> **Punk EEG.** Local-first, open-source tools for the Muse S Athena headband: check that it sits
> right, check how far its signals can be trusted on your own head, and build on that.

## Two ways in

### The desk app (Windows)

Download `MuFuse-Setup` from [Releases](https://github.com/iLevyTate/MuFuse/releases), install it
for your account (no admin), and open MuFuse. The installer is not code-signed yet, so Windows may
say "Windows protected your PC": choose **More info → Run anyway**.

What it does, in one loop:

1. **Put it on.** First run walks you through privacy, the optional chat model (about 2.7 GB, on
   this computer only), finding the headband, and **Fit**: each sensor shown on the head, with
   what to fix, until the reading is good.
2. **Work.** A small strip sits at the top of the screen. When a measure moves away from your
   usual for a while it plays a soft tone and asks one question: what's going on? Now and then it
   asks at random too, which is how it learns what a reading means for you.
3. **Look when curious.**
   - **Live:** what the signal is doing, against your own usual, and how far to trust each part.
   - **Try it:** small experiments (eyes closed, counting heartbeats, slow breathing).
   - **Learn:** what each rhythm is.
   - **Chat:** ask anything; a local model answers from the numbers.
4. **Look back.** After a session you see your words beside the signal, and what time was spent
   above or below your usual.

It describes signal changes against your own baseline and never labels you ("alpha higher than
your last half hour", never "you are relaxed"). Everything stays on your computer, encrypted, and
**Delete everything** in Settings removes it in one step. Blood oxygen is shown as Experimental:
on public research data its method rose at a task's start no more often than chance.

### The research rig (command line)

A tool for anyone with a Muse S Athena:

- **Check the attachment.** The live view grades the contact of every sensor each second and says
  how much of the head is covered. A preflight check judges the fit before anything else runs.
- **Calibrate on your own head and your own unit.** One guided sitting checks the headband itself
  (rates, sample loss, battery, the order of the optics rows). A second guided session cues blinks,
  jaw clenches, head turns and sensor lifts, and scores how many of them the quality marks find.
- **Develop on it.** One `HeadbandSource` interface with a real headband, a deterministic
  simulator and playback of recorded sessions; an open recording format; quality answers that are
  the same live and replayed. Every test except the hardware ones runs without a headband.

Everything stays on your machine. Recordings are never uploaded and never enter the repository.

## What it is not

- Not mind reading. It can't see your thoughts.
- Not a mental-state labeller. It never tells you "you are anxious".
- Not a medical device, diagnosis or therapy, and not a replacement for professional care.

## Status

**Built:**
- the rig: acquisition, signal quality with rules v2's learned clench detector, features;
- the desk app: strip, monitor window, local chat, encryption, installer;
- check-ins and the hidden interpreters that must beat chance before they speak;
- journal, breathing, and the public-data checks of feature 016.

**Still open, and why:**

- **Ear sensors (TP9, TP10).** Their contact is fragile on the developer's unit: they are shown
  raw and nothing is drawn from them ([#12](https://github.com/iLevyTate/MuFuse/issues/12),
  [`docs/KNOWN-ISSUES.md`](docs/KNOWN-ISSUES.md)).
- **Checks that need a headband and time:**
  - the signal-quality gate sitting;
  - five blood-oxygen sittings on different days;
  - two to three weeks of real check-ins before any interpreter can earn a verdict.

  `python scripts/finish_sitting.py` runs the first sitting's three checks back to back
  (about 28 minutes).
- **Not planned now:** Linux and macOS builds, the phone, code signing. The roadmap in
  [`docs/ROADMAP.md`](docs/ROADMAP.md) keeps the longer plan.

## Commands (the rig)

| Command | What it does |
|---|---|
| `mufuse devices` | Scan for nearby Muse headbands |
| `mufuse stream` | Live signal view with contact, coverage, blinks, muscle activity and head movement (`--source sim` works without a headband) |
| `mufuse record` | Record a session with keyboard markers |
| `mufuse inspect` | Summarize a recorded session, ending with its signal quality |
| `mufuse quality label` | Check the fit, then record the guided 9.5-minute labelled session (cued blinks, jaw clenches, head turns, sensor lifts) and score it |
| `mufuse quality score` | Score a labelled recording, or the public Muse 2 set with `--public DIR` |
| `mufuse serve` | Run the engine for the desk strip: live quality, features against your baseline, check-ins ("What's on your mind?") stored by source in a local SQLite file; listens on 127.0.0.1 only, with a token made fresh each run; `ctrl+alt+m` marks a moment from any window (Windows; `--hotkey` to change, `none` for off) |
| `mufuse timeline` / `mufuse journal` / `mufuse calendar import` / `mufuse review` | Look back: a serve session as a timeline, your own notes, meetings from an exported `.ics` file, and a weekly reflection whose patterns each show n, the effect and the word "hypothesis", also written as a review page on disk |
| `mufuse chat` | Ask the running engine what the signal is doing; its local model (llama.cpp, downloaded once with `mufuse model fetch`) words the answer, the Claude API only with `--cloud` (summary only, never raw signal; `uv sync --extra cloud`); a fixed filter and crisis path stand in front of every reply; `--voice` to speak the question and hear the answer |
| `mufuse voice fetch` / `check` | Download the speech models once (pinned, checked; `uv sync --extra voice`), then time speaking and hearing on this computer. Audio is never saved; models and licences in [`docs/NOTICES.md`](docs/NOTICES.md) |
| `mufuse interpreters` | Each interpreter's standing on your own random check-ins (shadow or promoted, hit rate against the base rate, AUC, p, next look); `feedback on\|off` switches early feedback, tagged "speculative · unproven for you" |
| `mufuse fnirs` | **Experimental.** `show <session>`: relative ΔHbO/ΔHbR per optical detector (modified Beer-Lambert, estimated distances, `--csv`, `--short-channel`); `protocol`: the guided 12-minute validation (rest, breath-holds, counting down by 7) with the fit check first, then its score; `score <session>`: score it again |
| `mufuse breathe` | Paced breathing (6 a minute by default): 2 min quiet, N min paced, 2 min quiet, then the beat-interval swing, heart rate and RMSSD (experimental) per phase, before against during |
| `mufuse exercise defusion` / `urge` | Four-minute on-screen exercises: stepping back from a thought, watching an urge; `--source` records them too |
| `mufuse features` | Per-second EEG and pulse features of a recording (aperiodic exponent, alpha peak, band shares, blink rate, heart rate, RMSSD), each against your own baseline; `--csv` writes them out |
| `python scripts/hw_acceptance.py` | Every hardware check of the headband in one guided sitting (`--rehearse` plays it on the simulator) |
| `python scripts/finish_sitting.py` | The remaining checks in one sitting: the ear retest, the signal-quality gate session, the first blood-oxygen sitting (`--rehearse` on the simulator) |

- Rules: [`.specify/memory/constitution.md`](.specify/memory/constitution.md)
- Brand: [`docs/BRAND.md`](docs/BRAND.md)
- Evidence: [`reports/`](reports/) and [`docs/research/`](docs/research/)

## Setup

Requires Windows 10 (build 19041+) or 11 with Bluetooth, and [uv](https://docs.astral.sh/uv/).

```bash
uv sync
uv run mufuse stream --source sim     # works without a headband
```

## Connecting the Muse S Athena

No Windows pairing is needed. The headband advertises over Bluetooth LE and MuFuse connects
directly. If you previously paired it in Windows settings, remove it there first.

1. Close the Muse app on your phone (or turn phone Bluetooth off). Only one device can be
   connected to the headband at a time.
2. Turn the headband on. Moving or blinking lights mean it is waiting for a connection.
3. `uv run mufuse devices` should list something like `MuseS-XXXX`.
4. Put it on: hair away from the forehead sensors, behind-ear sensors on skin. Slightly
   dampening the sensors helps.
5. `uv run mufuse stream`. The first run scans and remembers your headband. Within about 15 s
   the EEG row should read `ok` for TP9, AF7, AF8, TP10 at roughly 256/52/64 Hz. Press `q` to quit.

TP9 or TP10 not reading `ok`? Ear contact is fragile: see `docs/KNOWN-ISSUES.md` for what to
try. Everything in signal quality works on the two forehead sensors alone.

Not found? Power-cycle the headband, toggle Windows Bluetooth, make sure the phone isn't
connected, and stay within about 2 m.

## Checking your own headband

With the headband on and the phone Muse app closed:

```bash
uv run mufuse stream                                   # fit: each sensor should read ok
uv run python scripts/hw_acceptance.py                 # the unit: every hardware check, guided
uv run mufuse quality label --source athena            # your head: 9.5 min of cues, ends with a score
uv run mufuse quality score recordings/<session_id>    # score that recording again later
uv run mufuse features recordings/<session_id> --csv f.csv   # per-second features (003)
uv run mufuse serve --source sim                         # the engine for the desk strip (005)
cd app && flutter run -d windows                         # the desk strip, while serve runs
```

Without a headband, `scripts/hw_acceptance.py --rehearse` and `mufuse quality label --source sim`
play the same sittings on the simulator. What each check asks of you and how it is judged:
[`tests/hardware/README.md`](tests/hardware/README.md). The quality limits were checked on one
person and one headband, so a score from your own head is the number that counts for you.

## Recording

```bash
uv run mufuse record --notes "deep work" --duration 600
uv run mufuse inspect recordings/<session_id>
```

While recording: `space` drops a moment marker, `1`–`9` start/end numbered blocks, `q` stops.
Recordings stay in `recordings/` on your machine (git-ignored) in an open format described in
[`specs/001-headband-acquisition/contracts/recording-format.md`](specs/001-headband-acquisition/contracts/recording-format.md).

## Development

```bash
uv run ruff format && uv run ruff check && uv run pyright
uv run pytest -m "not hardware"       # CI suite, no headband needed
uv run pytest -m hardware -s          # with the headband on (see tests/hardware/README.md)
```

Each feature is planned in one design note (`specs/NNN-name/README.md`) and built test-first,
one branch per feature, merged when CI is green. The first two features used
[Spec Kit](https://github.com/github/spec-kit) in full; it stays available for the risky ones.

---

<sub>MuFuse is an independent, MIT-licensed open-source project and is not affiliated with,
endorsed by, or sponsored by InteraXon Inc. Muse is a trademark of InteraXon Inc. Not an Official
Muse application.</sub>
