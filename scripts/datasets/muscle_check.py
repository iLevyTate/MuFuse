"""039 item 1: muscle per sensor and the spectral-shape test (quality rules v3).

`calibrate` fixes the shape test's history on HEROIC sessions 21-65 (never the first 20, never
the owner's): for each candidate, the share of clean seconds it marks in sensor-sessions whose
spectrum is EEG-shaped (false marks) and in those whose spectrum is flat (catch).

`table` reruns the audit's table (docs/research/2026-12-02-analysis-audit.md, section 1): per
forehead sensor and session, the 15-30 Hz local exponent of the mean spectrum of its clean pairs,
under rules v2 and v3; "flat or rising" is ≤ 0. Aggregates only; no personal value is printed.

    uv run python scripts/datasets/muscle_check.py calibrate
    uv run python scripts/datasets/muscle_check.py table [--owner <recordings folder>]
"""

from __future__ import annotations

import argparse
from collections import defaultdict
from dataclasses import replace
from pathlib import Path

import numpy as np
from spectra_common import (
    Source,
    clean_pairs,
    heroic_sources,
    iterate,
    local_exponent,
    owner_sources,
    ravi_sources,
)

from mufuse.quality.answer import FOREHEAD
from mufuse.quality.engine import judge
from mufuse.quality.rules import RULES, RULES_V2

MIN_PAIRS = 10
HEALTHY, FLAT = 1.0, 0.0
CANDIDATES = (8, 16, 30, 60, 120)


def calibrate() -> None:
    sources = heroic_sources()[20:]
    false: dict[int, list[int]] = defaultdict(lambda: [0, 0])  # marked, seen
    catch: dict[int, list[int]] = defaultdict(lambda: [0, 0])
    kinds = {"healthy": 0, "flat": 0, "between": 0, "too few": 0}
    for source, session in iterate(sources):
        before = clean_pairs(session, source.ignore, RULES_V2)
        v2 = judge(session, RULES_V2).answers
        runs = {n: judge(session, replace(RULES, shape_n=n)).answers for n in CANDIDATES}
        for sensor in FOREHEAD:
            pairs = before[sensor]
            if len(pairs) < MIN_PAIRS:
                kinds["too few"] += 1
                continue
            slope = local_exponent(np.mean([p.psd for p in pairs], axis=0))
            kind = "healthy" if slope >= HEALTHY else "flat" if slope <= FLAT else "between"
            kinds[kind] += 1
            if kind == "between":
                continue
            target = false if kind == "healthy" else catch
            clean = [
                i
                for i, a in enumerate(v2)
                if not a.no_data and not set(a.reasons(sensor)) - source.ignore
            ]
            for n, answers in runs.items():
                marked = sum(
                    (m := answers[i].marks(sensor)) is not None and m.shape == "yes" for i in clean
                )
                target[n][0] += marked
                target[n][1] += len(clean)
    print(f"HEROIC sessions 21-{len(sources) + 20}, sensor-sessions: {kinds}")
    print("shape_n  false marks (healthy)   catch (flat)")
    for n in CANDIDATES:
        f, c = false[n], catch[n]
        fr = f[0] / f[1] if f[1] else float("nan")
        cr = c[0] / c[1] if c[1] else float("nan")
        print(f"{n:>7}  {fr:6.1%} of {f[1]:>6}       {cr:6.1%} of {c[1]:>6}")


def _row(sources: list[Source]) -> dict[str, dict[str, int]]:
    out: dict[str, dict[str, int]] = {}
    for name, rules in (("v2", RULES_V2), ("v3", RULES)):
        counted = flat = few = 0
        for source, session in iterate(sources):
            pairs = clean_pairs(session, source.ignore, rules)
            for sensor in FOREHEAD:
                if len(pairs[sensor]) < MIN_PAIRS:
                    few += 1
                    continue
                counted += 1
                flat += local_exponent(np.mean([p.psd for p in pairs[sensor]], axis=0)) <= FLAT
        out[name] = {"counted": counted, "flat": flat, "few": few}
    return out


def table(owner: list[Path]) -> None:
    sets = {
        "Owner, Athena": owner_sources(owner),
        "Ravi, Athena": ravi_sources(),
        "HEROIC, Muse 2 (sessions 1-20)": heroic_sources()[:20],
    }
    print("| Data | rules | sensor-sessions (>= 10 clean pairs) | flat or rising | fewer pairs |")
    print("|---|---|---|---|---|")
    for label, sources in sets.items():
        for rules, r in _row(sources).items():
            share = r["flat"] / r["counted"] if r["counted"] else float("nan")
            print(
                f"| {label} | {rules} | {r['counted']} | {r['flat']} ({share:.0%}) | {r['few']} |"
            )


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("what", choices=("calibrate", "table"))
    p.add_argument("--owner", type=Path, action="append", default=[])
    args = p.parse_args()
    if args.what == "calibrate":
        calibrate()
    else:
        table(args.owner)


if __name__ == "__main__":
    main()
