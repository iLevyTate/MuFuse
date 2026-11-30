# 016 Public datasets: cleaner rhythms, checked blood oxygen, and interpreters that must prove themselves — design note

**Goal.** Use public datasets to make every measure MuFuse shows more trustworthy, processing
first: find blinks, jaw clenches and movement better, so delta and gamma can be cleaned and
theta, alpha and beta carry less of the face; check the rhythms on real heads; check the blood-
oxygen pipeline on a dataset with known task responses, and show it live. Then, second, train a
workload interpreter on a public Muse S dataset that runs in shadow mode and is only ever shown if
it beats chance on the wearer's own random check-ins.

**Gate.** Per stage below. Nothing a dataset teaches changes what the window says until it has
been measured against what MuFuse does today, on data neither was tuned on.

Background: `docs/research/2026-11-26-prior-art-and-datasets-survey.md` (sections 3.2-3.7, 4). Key
facts from it: across-person state models barely beat chance (AUC 0.51-0.63), forehead "attention
indices" did not separate easy from hard tasks, and no open dataset pairs a Muse-class headband
with thought probes. So datasets are for checking processing; state models only ever as
interpreters in shadow mode (constitution V).

## Stages (one PR each)

| # | Stage | Gate |
|---|-------|------|
| a | Datasets layer: registry, fetch, importers | Each importer reads its dataset into `LoadedSession`; tests on small synthetic files of the same format |
| b | Artefact detector (blink, clench) and cleaned delta/gamma | Beats rules v1 on held-out subjects of the public sets (blinks 70.6%, clenches 22.7% today) without losing the labelled-session passes; new `RULES_VERSION` and golden files only then |
| c | Rhythm checks on Athena and Muse resting data | A report; Learn notes updated with what was found |
| d | Blood oxygen: pipeline on ds007554, live estimate in the window | ≥ 70% of task blocks in the expected direction on the outer channels, as 004's gate; live trace labelled Experimental |
| e | Workload interpreter from UNIVERSE, in shadow mode | Manifest, frozen weights, evaluation on random check-ins (006); nothing surfaced unless promoted |

## Decisions (defaults taken; change them here first)

1. **Datasets never enter the repository.** `mufuse datasets fetch NAME` downloads into
   `<data>/Cache/datasets/NAME`, checked against the checksum the host publishes (Zenodo md5,
   OpenNeuro/S3 ETag or a pinned sha256), with the licence recorded beside it. `mufuse datasets
   list` shows what is there. Delete everything removes the cache with the rest.
2. **Registry** (`mufuse/datasets/registry.py`): Ravi Athena (Zenodo 23744414, CC BY 4.0, 38 MB),
   HEROIC Muse 2 resting (Zenodo 11493897, CC BY 4.0, 86 MB; data only, its software is GPL),
   Lee and Ahn Muse 2 artefacts (figshare 30162868, CC BY 4.0; already fetched by
   `scripts/fetch_muse2_set.py`), OpenNeuro ds007554 fNIRS (CC0; the mental-arithmetic and n-back
   runs only), UNIVERSE (Zenodo 10371068, CC BY 4.0, 20 GB; fetched only for stage e).
3. **Importers read into `LoadedSession`**, the same object playback and `features` read, so the
   engine runs on a dataset exactly as on the wearer's own recordings. Files are read as data,
   never executed: no serialised Python objects (the survey's ROAMM warning stands).
4. **SNIRF needs h5py, which has no Python 3.15 wheel.** `scripts/datasets/snirf_to_npz.py` runs
   under `uv run --no-project --python 3.13 --with h5py --with numpy` and writes plain `.npz` files
   (intensity per channel and wavelength, times, events); the engine side reads only the `.npz`.
5. **Models ship as numbers, not libraries.** Training scripts fit with numpy. What ships is a
   generated module of plain numbers (weights, scaler, threshold, version and the hashes of the
   datasets it was trained on), so the quality engine still reads no file. No ML runtime in the
   engine.
6. **Held-out evaluation is by person.** Every score is leave-subjects-out; a model is compared
   with the current rules on the same held-out people, and with the wearer's own labelled session.
7. **Artefacts first (stage b).** Per 1 s stretch and forehead sensor: peak-to-peak and slope of
   the 1-10 Hz envelope, 30-40 Hz power, line length, and the IMU when present; logistic regression
   for blink and for clench. Seconds marked as blink keep their frame but leave delta's share out
   (`delta_share_clean`); seconds marked as clench leave gamma out. If cleaned delta shows a usual
   range that holds on Ravi and HEROIC, delta's note moves from "Not shown" to "Experimental".
8. **Rhythm checks (stage c)** are reports, not comparisons: MuFuse never compares the wearer with
   other people. They answer: does alpha rise with eyes closed at AF7/AF8 on Athena; where does the
   noise floor start; how stable are theta and beta over minutes.
9. **Blood oxygen (stage d).** The 004 pipeline on ds007554's prefrontal channels (distances from
   the dataset, not the Athena's estimate); the live estimate in the window uses a causal 0.01-0.2
   Hz filter on the outer detectors with the inner (scalp) beside it, relative units, Experimental.
   **Owner's decision (2026-11-30):** the check on ds007554 failed (52% of blocks up). The owner
   chose to show the trace anyway, Experimental, with that result stated beside it.
10. **Workload interpreter (stage e).** Forehead-only features from UNIVERSE's Muse S recordings,
    logistic regression, frozen; an interpreter manifest in `observe/manifests/` with tier
    "Speculative"; shadow mode, evaluated on random check-ins only, promoted only by 006's rules.

## Constitution Check

I: datasets are cached locally and removed by Delete everything; nothing about the wearer leaves.
II: artefact detection describes the signal; the workload interpreter says nothing until promoted,
and then only with its tier. IV: quality rules and features get new versions with new golden files;
shipped weights carry their version and training hashes. V: the interpreter starts in shadow mode
and is judged on random check-ins. VI: no model in the fast path; the artefact detector is a few
numbers. VII: importers and models are tested on small synthetic files; training is a script.
IX: fNIRS stays Experimental; cross-person models are not trusted for the person.

## Open questions

- A blink detector that tells blinks from eye movements under closed lids: needs eyes-closed
  examples with known eye movements, which no open Muse set labels.

- The ear sensors show the eyes-closed rise far better than the forehead on other people's
  headbands. Once issue #12 is fixed, Try it's eyes round could read them; until then it may not.

- UNIVERSE's companion code has no licence: read its paper, write our own loader.
- Lee and Ahn's labels are cue beeps, not movement onsets (research R12): the detector is trained
  on windows around cues and checked on the wearer's own labelled session.
- ds007554's fNIRS distances and wavelengths come from its SNIRF probe; check they are 2
  wavelengths per channel before using MBLL.

## Done

- [x] design note (this file)
- [x] a datasets layer: registry, checked fetch (Mac junk and paths outside the folder skipped),
  `mufuse datasets list/fetch`, importers for Ravi (`ravi.py`, put on the device clock) and HEROIC
  (`heroic.py`); `extract(..., ignore=NO_MOTION)` lets files without motion data be measured
- [x] b artefact detector: rules v2 adds a learned clench detector (`quality/clench.py`,
  `scripts/datasets/train_clench.py`, `docs/research/2026-11-30-clench-detector.md`). Held out:
  69.2% of clenches against v1's 22.7%, at 0.87 false spans per minute of eyes-closed rest. The
  owner's sittings keep every pass. Blinks were not adopted: on the owner's eyes-closed minute they
  counted eye movements as blinks. Delta and gamma need no new series, because features already
  leave tension and eye seconds out of every share. Zenodo 8429740 was set aside (its labels are
  the headband's own flags).
- [x] c rhythm checks: `scripts/datasets/rhythm_check.py`,
  `docs/research/2026-11-30-rhythm-check.md`. Found: at the forehead, eyes closed raises alpha
  x1.1 for the median of 14 people (the pair rose in 18 of 63 sessions), x2.3 behind the ears. The
  alpha note no longer calls it reliable; Try it sets that expectation (app, with 015m)
- [x] d1 blood oxygen checked on ds007554: `mufuse datasets fetch ds007554` (S3 listing, each
  file against its md5 ETag), `scripts/datasets/snirf_to_npz.py` (Python 3.13 + h5py),
  `datasets/openneuro_nirs.py`, `scripts/datasets/fnirs_check.py`, 760 nm in `mbll.py`. Result:
  **fail**. HbO rose in 122 of 234 blocks (52%, chance) by 004's own rule; the average shows no
  clear response (`docs/research/2026-11-30-fnirs-check.md`). The blood-oxygen note says so.
- [x] d2 live estimate in the window, on the owner's word (2026-11-30: "Show it, Experimental"):
  `fnirs/live.py` (`LiveOxygen`: I0 from the first 30 s, forward-only band-pass, same solve),
  fed from every optics chunk in `serve`, an `oxygen` block in `monitor_second`. The Signals card
  shows the far and near detectors' last 2 minutes, Experimental and relative, with the ds007554
  result beside the trace. The trace shows changes, not levels: a lasting change fades in ~20 s.
- [ ] e workload interpreter: **skipped for now** on the owner's word (20 GB download, cross-person
  models expected near chance)
