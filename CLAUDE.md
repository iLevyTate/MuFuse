# MuFuse — guidance for Claude

Local-first tools for the Muse S Athena headband. Not a medical device.
This repository is the research rig (acquisition, signal quality, signal research): a tool for others
to check attachment, calibrate on their own head and develop on, not the end product. The app plans in
`docs/ROADMAP.md` stay and may move to their own repository later.
Rules that override everything else here: `.specify/memory/constitution.md`.

## Commands
```bash
uv sync                                   # install
uv run ruff format && uv run ruff check   # format + lint
uv run pyright                            # strict types on src/
uv run pytest -m "not hardware"           # CI suite (no headband)
uv run pytest -m hardware -s              # needs headband on, Muse app closed
uv run mufuse stream --source sim         # live view without hardware
uv run python scripts/hw_acceptance.py             # every hardware check in one sitting
uv run python scripts/hw_acceptance.py --rehearse  # the same on the simulator, no headband
uv run mufuse quality label --source sim           # the 002 labelled session, simulated (9.5 min)
uv run python scripts/make_quality_reference.py    # after a meant rules change; raise RULES_VERSION
uv run python scripts/make_features_reference.py   # after a meant features change; raise FEATURES_VERSION
uv run python scripts/make_fnirs_reference.py      # after a meant fNIRS change; raise FNIRS_VERSION
uv run mufuse fnirs protocol --source sim          # the 004 validation protocol, simulated (12 min)
MUFUSE_SIM_WEARER=resting uv run mufuse record --source sim --duration 120   # data for `features`
```

## Workflow
- Each feature gets one design note, `specs/NNN-name/README.md` (goal, gate, decisions, open
  questions, done list, Constitution Check); full Spec Kit only where a wrong output can harm a
  person (007's crisis path). 001 and 002 keep their Spec Kit files. Roadmap: `docs/ROADMAP.md`.
- Test-first. One branch per feature; PR to `main`; merge only when CI (ubuntu + windows) is green.
- Coverage gate 80% (hardware-only modules `brainflow_athena.py`, `discovery.py` are excluded).

## Architecture (src/mufuse)
- `acquisition/source.py` — `HeadbandSource` protocol; implementations: `brainflow_athena.py` (real,
  BrainFlow board 67), `simulated.py` (deterministic, CI; EEG over a 1/f background since 039,
  `Wearer.muscle` for quiet muscle under one sensor), `playback.py` (recorded sessions).
- `acquisition/athena.py` — stream layout; a test asserts it matches installed BrainFlow descriptors.
- `acquisition/timing.py` — `Retimer`: BrainFlow stamps arrival time (~24% duplicate EEG stamps);
  never drop samples, retime them. Holes come from the headset's counters (`loss.py`), so a gap is
  exactly the lost samples; > 0.25 s is a `timestamp_jump` in gaps.jsonl. The stamps as they came are
  kept in `<stream>.arrivals.f64`.
- `acquisition/supervisor.py` — stall (3 s) detection, backoff reconnect, explicit gaps.
- `recording/` — append-only float64 LE files + JSON manifest + JSONL markers/gaps (crash-safe).
- `quality/` — feature 002: `engine.py` judges each 1 s stretch (contact, coverage, eye, tension,
  movement) from samples only, the same live and replayed; `labelled.py` the cued session and
  scorer; `public_set.py` the Muse 2 set. Rules: `specs/002-signal-quality/contracts/quality-rules.md`.
  Rules v2 (016) adds `clench.py`, a learned clench detector that may only add tension marks; its
  weights are plain numbers in `clench_weights.py`, written by `scripts/datasets/train_clench.py`.
  Rules v3 (039): AF7 and AF8 each have their own tension mark and a shape mark (`answer.marks(s)`;
  `tension.py` `ShapeTracker`: the median 15-30 Hz spectrum of the sensor's last 60 stretches, local
  exponent ≤ 0.3 = not EEG-shaped). A forehead sensor is clean by its own marks, an ear by the
  stretch's `tension` (either forehead sensor's), which the strip and the spans also read.
- `datasets/` — feature 016: `registry.py` (public sets with licence and published checksum),
  `fetch.py` (`mufuse datasets fetch`, into `<data>/Cache/datasets`, never the repo), importers
  `ravi.py` (Athena) and `heroic.py` (Muse 2) into `LoadedSession`; files without motion data pass
  `extract(..., ignore=NO_MOTION)`. Reports: `scripts/datasets/*.py`.
- `features/` — feature 003: `engine.py` makes one frame per judged second (exponent, alpha
  peak, band shares, blink rate, HR, RMSSD, z-scores vs a rolling personal baseline), the same
  live and replayed; constants in `params.py` (`FEATURES_VERSION`); golden frames in
  `tests/data/features_reference/` (`scripts/make_features_reference.py`). Since v6 (039): the
  exponent is fitted over 2-33 Hz (7-14 left out) on a sensor's newest 60 clean pairs and counts
  only with r² ≥ 0.8 and > 0.3 (`usable`); the alpha peak is a true local maximum, parabola-refined,
  from the same pairs; every share is of 2-40 Hz (8 s). Since v7 the compared alpha (z-score, usual
  range, observations, `attention_drift`) is `alpha_above`, log10 over 8-13 Hz above the line of the
  same 8 s (shown as "2.0×" the background); `alpha_share` is shown, never compared. RMSSD is in no
  z-score, usual range or observation (it reads ~2.3x an ECG, `scripts/datasets/pulse_check.py`).
- `companion/` — feature 005: `store.py` (SQLite in the user data folder: sessions, check-ins by
  source, marks), `scheduler.py` (random check-ins ≥ 30%, 15 min spacing, quiet times),
  `describe.py` (the baseline line, words for the signal only), `a2ui.py` (034: A2UI v1.0 cards after
  chat answers, built by code; `a2ui_action` for their buttons), `serve.py` (`Engine` + `Server`:
  127.0.0.1, per-run token in `serve.json`, SSE `/events`, `POST /command`; message examples in
  `tests/data/serve_messages/`; 045: with the headband off it waits, `link: "waiting"`, and
  says `headband` found/off/back, which the strip shows as notifications; `stop` ends it), `hotkey.py`
  (global mark key for serve, Windows only, 005c).
- `observe/` — feature 006: `observations.py` (15 s median z ≥ 2 starts, < 1 ends), `interpreters.py`
  (TOML manifests in `manifests/`, first-party `REGISTRY`, `attention_drift`), `evaluate.py` (random
  check-ins only, AUC, permutation shuffled within days, fixed looks), `ledger.py` (standing, early
  feedback). Scores of every check-in are kept (shadow mode); insights only when promoted or opted in.
- `chat/` — feature 007: `crisis.py` (fixed reply, US 988 first), `filter.py` (blocks statements about
  the person, conditions, diagnosis, treatment, accuracy claims, mind reading), `summary.py` (numbers
  from code, template answer), `models.py` (the local llama.cpp model through the engine, see stage 4 below; Ollama only as
  a fallback; Claude opt-in via the `cloud` extra,
  `claude-opus-5-5`, fallbacks on), `session.py`, `client.py`. Never let a model bypass filter or crisis.
- `voice/` — 007b (`voice` extra): `models.py` (pinned sherpa-onnx models + sha256, `mufuse voice fetch`
  is the only network step), `listen.py` (Silero VAD + Moonshine), `speak.py` (Pocket TTS; numbers to
  call are spelled out), `turn.py` (shown before spoken), `check.py`. Audio is never written to disk.
- `journal/` — feature 008: `timeline.py`, `patterns.py` (random check-ins only; n ≥ 3; every pattern
  shows n, effect in points and "hypothesis"), `calendar.py` (stdlib .ics, meetings), `review.py`
  (static escaped HTML in the user data folder).
- `app/` — features 005b and 005d: the Flutter desk strip; talks only to `mufuse serve` (serve.json, SSE,
  `POST /command`); state in `strip_state.dart` (pure Dart), look in `theme.dart` (IBM Plex bundled),
  parts `strip_bar` / `horizon` / `now_card` / `checkin_panel` / `chat_sheet`; on Windows the window
  takes its content's height (`window_fit.dart` + `mufuse/window` in the runner); neither window has a
  system title bar (029, `window_controls.dart`: the bars move the window and hold its buttons); the strip
  shrinks to a draggable pill (033, `mini_strip.dart`, `mini`/`unmini` on the channel; 040: right-click
  picks clock, activity line or both, kept in `mini_view` beside serve.json); `cd app && flutter
  test` replays `tests/data/serve_messages/` (layout tests load the real fonts, `test/fonts.dart`).
  Feature 015's monitor window is the same app started with `--monitor` (the strip's "monitor"
  pill; the runner opens it 1280 x 830, not topmost, no height fitting, and only once: a second `--monitor` start brings the open window forward and exits, 036): `monitor_controller.dart`
  (renews the 30 s `monitor` lease every 10 s, gives it back on close), `monitor_state.dart` (pure
  Dart: 8 s of raw, 2 min of seconds and of `features` frames, look back, the day; an ear counts
  only in the seconds its `counted` names it), screens `monitor_live` (Overview | Signals | All data:
  `monitor_all_data.dart`, every series grouped from the catalogue in `measures.dart`, 023) /
  `monitor_fit` / `monitor_day` (Look back opens on the whole day, `day`: lanes across its sittings,
  a note opens onto the signal around it; Show draws any measure of the minutes in the rhythms lane) /
  `monitor_lookback` (one sitting) / `monitor_learn` (notes from the `notes` command) /
  `monitor_try` (Fit › Check the signal since 026, there is no Try it tab: eyes closed vs open, jaw
  and movement, counting heartbeats; timed runs on the engine clock in `try_it_logic.dart`, the
  `chime` command),
  `monitor_settings` (model, tone, `export`, Delete everything = `forget`) and `first_run.dart`
  (until `first_run_done` sits beside serve.json); the head is the owner's renders (`monitor_renders.dart`, assets in `app/assets/renders/`; `monitor_head.dart` holds each sensor's mark: a small pad and 0-4 signal bars from `signalBars`, 036);
  `journal.dart` is the note box (`journal_add`) behind the strip's "write" pill and the window's
  "Write a note" or `n` key; `engine_launcher.dart` starts a bundled `engine/mufuse-engine.exe`
  when serve.json names no live engine (once per start; nothing in development). Command replies
  have examples beside the messages (`notes`, `patterns`, `model`, `export`, `day`);
  `test/monitor_screens_test.dart` writes the screens to `app/build/screens/`. The charts glide on
  `live_clock.dart` (025): drawn a moment behind the newest data and moved every frame by a ticker
  that stops once caught up; `MUFUSE_FILM=1 flutter test test/demo_film_test.dart` then
  `scripts/demo/make_video.py` makes the demo video from a simulated stream.
- `fnirs/` — feature 004 (EXPERIMENTAL): `mbll.py` (base-10 OD, Prahl ε, Scholkmann-Wolf DPF,
  estimated distances outer 3 cm / inner 1 cm, `FNIRS_VERSION`), `pipeline.py` (glare and moving
  seconds left out, 0.01-0.2 Hz zero-phase band-pass per piece, SQI, optional short-channel
  regression), `protocol.py` (guided validation, `f:` cues, scorer on outer detectors), `live.py`
  (016: the causal estimate `serve` sends in `monitor_second.oxygen` for the window's Signals card;
  on ds007554 the offline method rose at task start no more often than chance, and the card says so).
- `exercises/` — feature 009: `breathe.py` (paced-breathing guide, per-phase beat-interval swing as
  the primary measure, RMSSD experimental), `library.py` + `scripts/*.toml` (exercise scripts);
  the simulator's `Wearer.rsa` puts breathing into the pulse.
- `security/` + `paths.py` — feature 015 stage 1: `paths.py` names every folder (data, recordings,
  models, state, logs, config); `keystore.py` (the data key in the OS credential store via `keyring`;
  tests use `MemoryBackend`, set in `tests/conftest.py`), `vault.py` (AES-256-GCM seal/open, keyed
  fingerprint), `forget.py` (Delete everything: folders, then the key), `export.py` (plain CSV + raw
  samples). The store seals every personal column (ids, times, fixed codes stay plain; old databases
  are sealed once, `user_version` 2); `serve` records sealed sessions into the data folder (rig
  commands still write plain); `load_session` reads both.
- `companion/monitor.py` + `features/usual.py` — 015 stage 2a: the monitor window's data. `serve`
  streams `monitor_raw` (all four EEG sensors at 128 Hz, pulse at 32 Hz, four batches a second) and
  `monitor_second` while the window holds a 30 s `monitor` lease; frames fold into minutes (sealed,
  `minutes` table) and "your usual range" is the 10th-90th percentile of minute medians from the
  last 14 sessions with 10 clean minutes, ready after 7 (separate from the half-hour z baseline).
  Features v2 adds delta (2-4 Hz) and gamma (30-40 Hz) shares and per-sensor shares.
- `learn/` — 015 stage 3a: the knowledge base. `notes/*.md` (front matter: id, title, evidence tier,
  series, keywords, moves_it, sources; plain body that must pass `chat/filter.py`), `notes.py`
  (`load_notes`, `for_series`, `find` by keyword overlap, no embeddings). Feeds Learn, the window's
  "What you're seeing" card (`notes` command) and, in stage 4, the chat.
- `chat/llm_files.py` + `chat/llama.py` — 015 stage 4: the local model. A pinned llama.cpp build
  (`BUILD`) and pinned models with sha256 (`MODELS`, `RECOMMENDED`, `SMALL`), fetched only from
  huggingface.co and github.com/ggml-org into `<data>/Runtime` and `<data>/Models/llm` (any other
  `.gguf` there is "your own model"); `LlamaLocal` starts `llama-server` on 127.0.0.1 on the first
  chat (CUDA, Vulkan, CPU; the one that worked is remembered), replies capped at 160 tokens and
  shown whole after the filter. `scripts/bench_chat.py` compares candidates.
- `cli.py` — `devices / stream / record / inspect / features / serve / chat / timeline / journal /
  calendar / review / interpreters / breathe / exercise / quality / fnirs`; `banner.py` — header
  shown only on a TTY.

## Gotchas
- Only one device can connect to the headband; the phone Muse app must be closed.
- Never commit personal recordings (`recordings/` is git-ignored); the repo is public.
- Inject clocks (`tests/conftest.py::FakeClock`) for anything time-dependent.
- fNIRS hemoglobin is experimental until feature 004's validation passes (five headband sittings of
  `mufuse fnirs protocol`, ≥ 70% of blocks in the expected direction): label every ΔHbO/ΔHbR so,
  in relative units; one log base (base 10) with Prahl ε, never ln with them. BrainFlow optics rows are
  in wire order (OPT1-4 red, 5-8 ambient, 9-12 730 nm, 13-16 850 nm), not Mind Monitor's order;
  guided check F1 confirms it per unit (see `docs/research/2026-11-25-athena-fnirs-resources.md`).
- Ear sensors (TP9, TP10): their contact is fragile (issue #12). Since 018 they count only in
  the seconds their contact is `good` (which includes the mains-hum check), and only as measures
  of their own (`ears_*`, `tp9_*`, `tp10_*`). Since 037 each clean second counts alone (1 s
  spectra, 1 Hz bins) and their numbers average the clean seconds of the last 30 s (6 s at
  least); `ears_coverage` says how much of the 30 s that was. Never mix them into the forehead
  measures, never loosen P0 or H8 for them, and keep everything working on AF7/AF8 alone
  (`docs/KNOWN-ISSUES.md`, `specs/018-all-sensors/`, `specs/037-ears-more/`).
- User-facing language: describe signal changes vs. personal baseline; never "you are anxious".
- Brand tokens, logo rules and the InteraXon notice: `docs/BRAND.md`. Status colours grade
  signal quality only, never the person.
