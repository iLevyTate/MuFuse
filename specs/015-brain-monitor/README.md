# 015 Brain monitor: a live view, a way to learn, a local chat, safe data, an installer — design note

**Goal.** Someone downloads MuFuse, puts the headband on and goes. A larger window opens from the
desk strip and shows what the signal is doing (forehead EEG, heart, the experimental blood-oxygen
estimate and, shown raw, the ear sensors), teaches what each rhythm is, lets them try simple
experiments on themselves, and looks back over a session and over weeks. A local language model,
grounded in a small curated knowledge base, explains what they are seeing in a few sentences.
Everything stays on the machine, encrypted, and goes in one action.

**Gate.** Per stage, below. For the whole feature: the owner installs from the installer on a clean
Windows account, gets through first run (model download included) to a reading, uses each tab
during a real sitting, then runs Delete everything and finds nothing left. CI: every test listed.

Built on the Python engine (`mufuse serve`) and the 005d desk app, like 005 and 007; the Dart port
(010, 011) can replace the engine later. Research: `reports/Brain monitor UI UX research.md` and
its notes in `research_notes/Brain monitor UI UX research/`. Screens (simulated data):
`mockups/live-overview.png`, `live-signals.png`, `fit.png`, `try-it.png`, `look-back.png`.

## Stages (one PR each, in this order)

| # | Stage | Gate |
|---|-------|------|
| 1 | Data home, encryption, Delete everything, export | Tests; by hand: a serve session is unreadable without the key, Delete everything leaves no file and no key |
| 2 | Monitor stream and the monitor window: Live (Overview, Signals), Fit, Look back (one session) | Widget tests replay `monitor` messages; screenshots on the simulator match the mockups |
| 3 | Knowledge base, Learn tab, Try it | Every note passes the note checks; owner runs "eyes closed vs open" on the headband |
| 4 | Local chat: `llama-server`, model bench, model download, own models | Bench report; red-team set passes; replies ≤ 160 tokens; owner chats with the model offline |
| 5 | Change prompt and the weeks-long patterns view | Scheduler tests; owner gets a prompt during a sitting |
| 6 | Installer and first run | Owner's clean-account install (the feature gate) |

## Decisions (defaults taken; change them here first)

### Data and security (stage 1)

1. **One data home.** The app keeps everything under `platformdirs.user_data_path("mufuse")`
   (`%LOCALAPPDATA%\mufuse` on Windows), beside `mufuse.db` and `Models`: `recordings/`,
   `review/`, `exports/` (only if the person exports there). `serve` records there by default; the
   rig commands (`record`, `quality label`, `fnirs protocol`) keep `--out recordings` for research.
2. **Encryption without setup.** On first run the engine makes a random 256-bit key and stores it in
   the OS credential store with `keyring` (Windows Credential Manager; service `mufuse`, name
   `data-key-1`). The Flutter app never holds the key; only the engine reads and writes data.
   Where no credential store exists, the engine says so and stores nothing encrypted until the
   person chooses (Windows always has one).
3. **Recordings: AES-256-GCM per chunk.** Each append the `SessionWriter` already makes becomes one
   sealed record: length, 12-byte random nonce, ciphertext and tag, with the file id and chunk
   index as associated data (so chunks cannot be reordered or swapped between files). Crash safety
   is unchanged: a crash loses at most the chunk being written. The manifest records
   `encryption: {alg: "AES-256-GCM", key: "data-key-1"}`. Playback, `inspect` and `features` read
   both plain (rig) and sealed (app) recordings.
4. **The database: field-level.** Ids, foreign keys, times and fixed codes (check-in `source`,
   evidence tier, observation `direction`) stay plain so queries work; every other column (the
   person's words, labels, journal and chat text, context labels, scores) is sealed with the same
   scheme. A `vault` module does sealing and opening; the store calls it, nothing else does.
5. **Delete everything.** One button in settings ("Delete everything", then one confirm that names
   what goes) and `mufuse forget --all`. It stops the engine, deletes the data home, the state and
   log folders (`serve.json`, run logs), and the key in the credential store, then lists what was
   removed. Downloaded models are kept unless the person ticks "models too" (they hold no personal
   data). Deleting the key is what makes stray copies unreadable.
6. **Export** (`mufuse export DEST`) writes plain CSV (sessions, check-ins, marks, observations,
   journal, context) and every recording as raw samples (`.f64`, JSONL and the manifest, rig
   format 1) to a folder the person picks, after saying it will not be encrypted. Features per
   second are remade from the exported recordings with `mufuse features`. Free in every build.
7. **New Windows profile, new key.** First run says plainly that data is tied to this Windows
   account and cannot be read elsewhere. No key backup in this feature.
8. Dependencies: `cryptography` (AESGCM) and `keyring`, both in the base install.

### Live data path (stage 2)

9. **A `monitor` stream, only while the window is open.** `POST /command {"type": "monitor",
   "on": true}` is a 30 s lease the window renews; without it the stream stops. Message version 1,
   examples in `tests/data/serve_messages/monitor_raw.json` and `monitor_second.json`; Look back
   asks `{"type": "sessions"}` and `{"type": "lookback", "session": id}` (`lookback.json`):
   - `monitor_raw`, 4 a second: AF7, AF8, TP9, TP10 at 128 Hz (256 Hz decimated with a causal
     anti-alias filter), 32 samples per channel, plus the second they belong to.
   - `monitor_second`, once a second: the five shares (pair and per forehead sensor), quality per
     sensor, heart rate and the last beats, the start times of the blinks seen on the forehead in
     the last 10 s (`blinks`, for Fit's "blink twice"), and (when on) the live blood-oxygen estimate.
10. **Five rhythms.** Shares stay fractions of 2–40 Hz power (`band_shares`); the frame gains
    `delta_share` (2–4 Hz) and `gamma_share` (30–40 Hz), and per-sensor `af7_*`/`af8_*` shares.
    `FEATURES_VERSION` goes up and the golden frames are made again
    (`scripts/make_features_reference.py`). Delta and gamma are always shown faded with "mostly
    eye movement here" / "mostly muscle here" and never get a usual range or an observation.
11. **Ear sensors (issue #12).** Raw signal and contact only; no shares, no baseline, no
    observation, nothing counted. Shown with a dashed ring and "shown raw, not counted yet".
12. **Blood oxygen live** (moved to stage 3, with the Learn note that explains it). The 004 pipeline is zero-phase and offline; live uses a causal
    0.01–0.2 Hz band-pass, so the live trace will not match `mufuse fnirs show` exactly (said in
    its Learn note). Off and collapsed by default, labelled Experimental, relative units, the scalp
    (inner) signal beside the outer one when opened. No heat map, no 3D brain.

### The window (stage 2; screens in `mockups/`)

13. **A second window, same app.** The strip's "Open monitor" starts the app again with
    `--monitor` (a second process, not a Flutter multi-window plugin, which 005b found fragile);
    both read `serve.json` and talk to the same engine. 1280 x 830 by default, resizable, content
    reflows down to 1024 wide.
14. **Tabs:** Live, Fit, Try it, Look back, Learn. Live has two views, Overview and Signals
    (a small switch under the tabs). Status pills on the right: signal, "Recording · private",
    Quiet.
15. **The head is drawn from above** (brain outline with a few main grooves, nose at the top, the
    band, the light pad, all four EEG sensors at their positions), on Live and Fit. It is never
    coloured by activity: four sensors cannot make a map. Sensors carry shape, word and colour;
    colours grade the signal only. *Superseded 2026-11-30:* the head is now the owner's renders
    (020), and the constitution 1.3.0 allows a brain map of the sensor points (022).
16. **Quality comes first.** Every second gets a quality tick; a bad second is a hatched gap with
    its reason ("no reading · movement") and nothing is drawn over it. Artefacts are named where
    they happen ("blink · your eyes, not your brain", "clench · jaw muscle").
17. **Two comparisons, named apart.**
    - **Your usual range** (new, across sessions): for each counted measure, the 10th to 90th
      percentile of per-minute medians of good seconds from the last 14 sessions that had at least
      10 minutes of clean forehead signal. Ready after 7 such sessions; until then the window says
      "Learning your usual · session n of 7" and makes no comparisons. Computed in the engine,
      stored sealed with the features version that made it. It draws the shaded bands, the words
      (below / within / above usual), the headline and Look back's "time compared with your usual".
    - **The last half hour** (existing): the rolling 30-minute baseline behind the z-scores, the
      strip's line and 006 observations, unchanged. Wherever it shows in the window it is called
      "your last half hour", never "usual".
18. **Look back** puts the person's check-ins first, then quality, heart and alpha against usual,
    then events; says what was left out and why; summarises as time below / within / above usual
    (no score); lists "Didn't match how you felt" moments. "Doesn't match how I feel" and "Mark
    this moment" are on every live view.
19. **Readable small text.** Captions use `#979083` (4.8:1 on cards); `#6E685E` stays for lines and
    decoration only. `docs/BRAND.md` is updated to say so. Plex has no ✓: ticks are drawn.

### Knowledge base, Learn and Try it (stage 3)

20. **Notes as files.** `src/mufuse/learn/notes/*.md`, one per topic (each rhythm, heart rate,
    beat-to-beat swing, blinks, blood oxygen, artefacts, what a baseline is, what the headband
    cannot tell). Front matter: `id`, `title`, `tier` (Well established / Personal pattern /
    Experimental / Not shown), `sources` (at least one), `moves_it` (what else changes it),
    `keywords`. Plain words, describe the signal, never the person.
21. **One source, three uses:** Learn cards, "What you're seeing" on Live, chat grounding.
    Retrieval ranks notes by keyword overlap with the question and the measures that moved; no
    embeddings.
22. **Try it** experiments follow predict → do → see → what else could explain it, with no points
    or streaks: eyes closed vs open (with an optional soft tone that follows alpha share), the
    artefact tour (blink, jaw, move), count your heartbeat (guess, then the real count), slow
    breathing (009), blood oxygen blocks (004 protocol, Experimental), before and after (a tag and
    two short readings). "No difference is a real result too."

### Local chat (stage 4; full rigour, it touches the filter)

23. **Runtime:** llama.cpp's `llama-server`, a pinned release with a sha256 table, on 127.0.0.1
    with an OpenAI-compatible API, started by the engine on the first chat and stopped with it.
    The CPU and Vulkan builds ship in the installer; the CUDA build is an optional download. The
    engine tries CUDA, then Vulkan, then CPU, and remembers what worked.
24. **One recommended model, chosen by a bench.** Candidates: 3–4B instruction models at Q4_K_M
    (about 2.5 GB). A smaller tier (1–2B) is picked automatically when the machine has under
    8 GB of RAM. Only permissive (Apache-2.0 or MIT), ungated models, so setup needs no account.
    The bench (`scripts/bench_chat.py`) scores each on a fixed question set: share of replies the
    filter passes untouched, use of only the given facts, length, and tokens per second on CPU.
    The winner is pinned in `models.toml` (Hugging Face resolve URL, size, sha256).
25. **Download** follows the voice-model pattern (`mufuse voice fetch`): huggingface.co only,
    `.partial` files resumed with Range requests, sha256 checked, into `Models/llm/`. Setup offers
    it ("For the journaling chat MuFuse needs its local language model, about 2.5 GB");
    skipping is fine.
26. **Own models.** Any `*.gguf` in `Models/llm/` is listed in settings as "your own model"; same
    prompt, same cap, same filter and crisis path.
27. **Short and fast.** At most 160 output tokens, temperature 0.3, thinking off. The reply is
    shown whole, after the filter has read all of it (constitution II), so it is never streamed
    to the window token by token; the cap keeps it quick. Input:
    the summary facts (`chat/summary.py`, numbers from code) and the two best notes, with their
    tiers. The system prompt keeps 007's rules (only these facts, at most four sentences, no
    states).
28. **Safety unchanged.** `crisis.py` runs before the model and its reply is fixed; `filter.py`
    runs on every model reply; a blocked reply falls back to the template answer. Llama-server
    becomes the default model; Ollama and Claude (opt-in, cloud badge) stay. With no model,
    chat answers from templates and note text. Each reply records the model file and its sha256.

### Change prompt and patterns (stage 5)

29. **The change prompt is the existing shift check-in**, reworded and shown on the strip when an
    observation starts: "Alpha has been higher than your last half hour for the last 15 seconds.
    What's going on?" (an observation starts once the 15 s median has moved), carried as `prompt`
    in the `checkin` message, with
    the measure that moved, an optional soft tone (off in quiet times), at most one every 15
    minutes, snooze in one action. It only fires while random check-ins stay ≥ 30%
    (`scheduler.py`, unchanged).
30. **Patterns over weeks** in Look back: from random check-ins only (`journal/patterns.py`, n ≥ 3,
    effect in points, "hypothesis"). Before/after context tags need 5 sessions each way and say
    "Not enough yet: 3 of 5" until then. Export from the same view.

### Installer and first run (stage 6)

31. **The engine as a standalone folder** (PyInstaller one-folder, BrainFlow's DLLs included), no
    Python needed on the machine. The app starts it in the background if `serve.json` shows none
    running, with `--parent-pid` set to the window that started it; `serve` stops by itself once
    that window has gone.
32. **Installer:** Inno Setup, per user (`%LOCALAPPDATA%\Programs\MuFuse`), no admin rights;
    Start menu entry; uninstall offers Delete everything. Unsigned at first (SmartScreen warns;
    say so on the download page); signing later.
33. **First run:** welcome and "Not an Official Muse application" → privacy (what is kept, that it
    is encrypted on this account, Delete everything) → the model download (skip allowed) → find
    the headband ("close the Muse app on your phone") → Fit → start learning your usual.

## Words

Use: "alpha share", "above your usual", "reading", "settling", "no reading", "shown raw, not
counted yet", "Experimental", "relative units", "your usual range". Never: scores, "brain age",
"calm", "focused", "stressed", "anxious", states of any kind, "fNIRS" in the app (say "blood
oxygen"). Never Muse's names (birds, recovery, Calm Score) or the horseshoe (`docs/BRAND.md`).

## Tests

- Stage 1: seal/open round trip; tampered chunk, reordered chunk and wrong key fail loudly;
  a recording cut mid-chunk opens up to the last whole chunk; store round trip with sealed
  columns; queries by time and source still work; `forget --all` removes every path and the key
  (fake keyring); export writes plain CSV that matches the frames.
- Stage 2: the usual range needs 7 qualifying sessions, ignores bad seconds and short sessions,
  and moves as old sessions drop out; `monitor` messages match the examples; decimation keeps 0–40 Hz within tolerance;
  shares sum to 1 over 2–40 Hz; new golden frames; ear channels never reach shares or the
  baseline; Flutter: each tab renders from replayed messages with no overflow at 1280 and 1024
  wide; gaps are drawn as gaps.
- Stage 3: every note has a tier, a source and passes `filter.py`; retrieval picks the alpha note
  for "why is alpha up?"; Try it steps advance on the simulator wearer.
- Stage 4: download resume and checksum (local test server); backend probe order (faked);
  replies capped; crisis wins over the model; filter on every reply; the red-team set from 007
  on the bench winner; own-model listing.
- Stage 5: prompt rate limit, quiet times, snooze; shift prompts stop when random share < 30%;
  patterns use random check-ins only.
- Stage 6: the frozen engine starts, writes `serve.json` and answers `/events` (Windows CI job).

## Constitution Check

I: everything stays on the machine; the only network use is downloading pinned files (model,
runtime) from huggingface.co and github.com, with consent and progress shown; data is encrypted at
rest; Delete everything finally meets the one-action rule. II: words describe the signal against
the person's usual; tiers on every card and note; the filter covers chat and notes; "Doesn't match
how I feel" and self-report first in Look back. III: crisis path and filter wrap every model;
prompts snooze in one action; no claims of treatment. IV: `FEATURES_VERSION` raised with new
golden frames; the monitor message is versioned; models and runtime pinned by sha256 and recorded
per reply. V: patterns from random check-ins only; shift prompts keep the ≥ 30% random share;
evidence tiers shown. VI: the model is only in chat; numbers come from code. VII: test-first,
simulator for hardware, message replays for the app. VIII: the monitor message is documented with
examples for the Dart port. IX: blood oxygen stays Experimental; ear sensors not counted; no brain
map; built in stages.

## Open questions

- Field-level sealing or SQLCipher for the database? Field-level needs no native code; SQLCipher
  hides the schema too but needs wheels for Python 3.15 on Windows.
- PyInstaller on Python 3.15 with BrainFlow: if it fails, ship python-build-standalone with the
  packages installed by `uv` instead.
- Which model wins the bench, and its exact licence.
- Rig recordings: should `mufuse record` seal by default too?
- Should 006 observations later use the usual range instead of the last half hour? Not before an
  interpreter has been evaluated both ways on random check-ins.
- When issue #12 is fixed, the ear sensors join the shares and the dashed ring goes.
- Linux and macOS: credential store, installer and window behaviour after Windows works.

## Done

- [x] research report and the five screens (approved 2026-11-29)
- [x] design note (this file)
- [x] stage 1: data home, encryption, Delete everything, export (`paths.py`, `security/`, sealed
  store and recordings, `mufuse forget --all`, the `forget` command, `mufuse export`)
- [x] stage 2a: the engine side (features v2, minutes and the usual range, `monitor_raw`,
  `monitor_second`, `sessions`, `lookback`)
- [x] stage 2b: the monitor window (Live, Fit, Look back): the app with `--monitor` (the strip's
  "monitor" pill starts it; the Windows runner opens it 1280 x 830, not topmost), the lease
  renewed every 10 s and given back on close, `monitor_state.dart` replayed in tests, the head from
  above ported from the mockups, caption colour `#979083` (decision 19). Screens rendered from
  replayed messages to `app/build/screens/` by `test/monitor_screens_test.dart`. Left for later:
  naming artefacts where they happen ("blink · your eyes, not your brain") needs a per-second
  artefact flag from the engine; Look back's reasons for left-out time ("70% movement") need the
  engine to keep them; no hover callout on the timeline; check-ins sit on one line (answers
  carry no pleasant/unpleasant scale yet). Try it and Learn were shown greyed until stage 3b. The
  by-hand gate (screens on the simulator beside the mockups) is the owner's.
- [x] stage 3a: the knowledge base (`learn/notes/*.md`, `learn/notes.py`, the `notes` command)
- [x] stage 3b: Learn and Try it in the window. Learn lists every note (title, tier chip, the
  measures it explains) and shows its text, "What else moves it" and sources; Live › Signals'
  "What you're seeing" shows the note of the measure that moved last (from `observation`), else
  alpha's. Try it: the step bar Predict → Do → See → What else?, no points or streaks; "Eyes
  closed vs open" (3 rounds of 20 s open + 20 s closed, ring timer, the new `chime` command at
  the end of each block, per-block alpha means from `monitor_second`, "no reading" under 10
  values), "Eyes, jaw and movement" (3 × 10 s with the live AF7/AF8 trace, seconds left out per
  prompt, then the `not-your-brain` note), "Count your heartbeat" (30 s, the person's count
  against mean heart rate × 0.5, the gap, then the `heartbeat-counting` note); slow breathing,
  blood oxygen blocks and before and after are listed as "Coming in a later update". Timed runs
  go by the engine clock (`try_it_logic.dart`). Not done: the soft tone that follows alpha share
  while the eyes are closed (the chime marks block ends instead); a run is not kept when the
  tab changes; results are not saved to the session. The owner's run on the headband is the gate.
- [x] stage 4 (engine): `chat/llm_files.py` (llama.cpp b12438 and five candidate models, pinned by
  sha256; resumable checked downloads; your own `.gguf`), `chat/llama.py` (`llama-server` on
  127.0.0.1, CUDA then Vulkan then CPU, 160-token cap, thinking off), notes in the prompt, the
  `model`, `model_fetch`, `model_use` commands, `mufuse model fetch/list/use`,
  `scripts/bench_chat.py`
- [x] the bench (`docs/research/2026-11-30-chat-model-bench.md`): Qwen3.5-4B recommended, Qwen3.5-2B
  for small machines; the filter now blocks medical reassurance
- [x] stage 5 (engine): the change prompt (`prompt` on shift check-ins, the `tone` command, tone on
  by default), the `patterns` command; the strip and Look back show them in the window stage
- [x] stage 5 (window): the strip shows a shift check-in's `prompt` above the question, with a
  tone switch (first state from `hello.tone`); Look back's Patterns card asks `patterns` for the
  last 60 days: "When you answered “…” … (n = …)", the effect in points and "Hypothesis", or
  "Patterns appear after a few weeks of random check-ins (k answered so far)". Before/after
  context tags (decision 30) are not shown yet.
- [x] stage 6 (app parts): `engine_launcher.dart` (a bundled `engine/mufuse-engine.exe` started
  detached with `serve` when serve.json names no live process; once per app start, not again
  within a minute of the other window's start; nothing in development), first run in the
  monitor window (welcome and "not an official Muse application" → privacy → the chat model,
  downloaded with progress from `model` polled each second, error and retry → find the headband
  → Fit; `first_run_done` beside serve.json, also written on skip; again from Settings), Settings
  from the gear (chat model with own models and "Use", the tone, `export` into
  `Documents/MuFuse export YYYY-MM-DD HH-MM`, Delete everything with one confirm naming what goes,
  then the window closes once the engine has gone).
- [x] stage 6: the engine stops with the app (`--parent-pid`, decision 31), the PyInstaller engine
  folder, the Inno Setup per-user installer (`.github/workflows/installer.yml`), silent install,
  run and uninstall checked; a silent uninstall keeps the data (#50)
- [ ] the owner's clean-account install (gate)
