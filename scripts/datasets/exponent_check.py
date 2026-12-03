"""039 item 3: how reliable the aperiodic exponent is, per fit range and amount of data.

Units: each forehead sensor of each session with at least 120 s of clean data (60 clean pairs of
seconds that do not overlap), cleaned by the quality rules in force. A unit's pairs are split
odd/even; a W-second estimate is the line through the mean spectrum of the first W/2 pairs of a
half (7-14 Hz always left out, as the engine fits it). Reliability is the Pearson r across units
between the odd and the even estimate; an estimate the gate refuses (r² < 0.8 or exponent ≤ 0.3)
counts as missing (Kałamała et al. 2025 for the method; specs/039-analysis-v3 for the rule).
Aggregates only.

    uv run python scripts/datasets/exponent_check.py [--owner <recordings folder>]
"""

from __future__ import annotations

import argparse
from dataclasses import replace
from pathlib import Path

import numpy as np
from spectra_common import FREQS, Pair, Source, clean_pairs, heroic_sources, iterate, owner_sources

from mufuse.features.params import PARAMS
from mufuse.features.spectrum import fit_aperiodic, usable
from mufuse.quality.answer import FOREHEAD

RANGES = ((2.0, 40.0), (3.0, 30.0), (2.0, 33.0))
WINDOWS_S = (8, 30, 60)
MIN_PAIRS = 60  # 120 s of clean data, so every window fits twice


def apart(pairs: list[Pair]) -> list[Pair]:
    """Pairs that share no second: each starts where the last one ended or later."""
    out: list[Pair] = []
    for p in sorted(pairs, key=lambda p: p.t):
        if not out or p.t >= out[-1].t + 2.0 - 1e-6:
            out.append(p)
    return out


def units(sources: list[Source]) -> list[list[Pair]]:
    found: list[list[Pair]] = []
    for source, session in iterate(sources):
        pairs = clean_pairs(session, source.ignore)
        for sensor in FOREHEAD:
            kept = apart(pairs[sensor])
            if len(kept) >= MIN_PAIRS:
                found.append(kept)
    return found


def estimate(pairs: list[Pair], fit_hz: tuple[float, float]) -> tuple[float | None, float | None]:
    """(gated, ungated) exponent of the mean spectrum of `pairs`."""
    p = replace(PARAMS, fit_hz=fit_hz)
    fit = fit_aperiodic(FREQS, np.mean([x.psd for x in pairs], axis=0), p)
    if fit is None:
        return None, None
    return (fit.exponent if usable(fit, p) else None), fit.exponent


def reliability(
    found: list[list[Pair]], fit_hz: tuple[float, float], window: int
) -> dict[str, float]:
    k = window // 2
    gated: list[tuple[float, float]] = []
    raw: list[tuple[float, float]] = []
    refused = total = 0
    for pairs in found:
        odd, even = estimate(pairs[0::2][:k], fit_hz), estimate(pairs[1::2][:k], fit_hz)
        total += 2
        refused += (odd[0] is None) + (even[0] is None)
        if odd[0] is not None and even[0] is not None:
            gated.append((odd[0], even[0]))
        if odd[1] is not None and even[1] is not None:
            raw.append((odd[1], even[1]))

    def r(xs: list[tuple[float, float]]) -> float:
        a = np.asarray(xs)
        return float(np.corrcoef(a[:, 0], a[:, 1])[0, 1]) if len(a) > 2 else float("nan")

    return {"r": r(gated), "n": len(gated), "r_raw": r(raw), "refused": refused / total}


def table(label: str, found: list[list[Pair]]) -> None:
    print(f"\n{label}: {len(found)} sensor-sessions with >= {MIN_PAIRS * 2} s of clean data")
    print("| fit range | " + " | ".join(f"{w} s" for w in WINDOWS_S) + " |")
    print("|---|" + "---|" * len(WINDOWS_S))
    for fit_hz in RANGES:
        cells = []
        for w in WINDOWS_S:
            x = reliability(found, fit_hz, w)
            cells.append(
                f"r = {x['r']:.2f} (n {x['n']}; ungated {x['r_raw']:.2f};"
                f" refused {x['refused']:.0%})"
            )
        print(f"| {fit_hz[0]:g}-{fit_hz[1]:g} Hz | " + " | ".join(cells) + " |")


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--owner", type=Path, action="append", default=[])
    args = p.parse_args()
    table("HEROIC, Muse 2 (all sessions, rest)", units(heroic_sources()))
    table("Owner, Athena", units(owner_sources(args.owner)))


if __name__ == "__main__":
    main()
