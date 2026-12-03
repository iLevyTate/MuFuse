"""039 item 4: which alpha measure shows the eyes closing best and most reliably, and the peak.

On HEROIC (Muse 2, 14 people, eyes closed and open), per session and as the engine pairs the
forehead (the mean of AF7's and AF8's spectra, each from its clean pairs):

- three alpha measures: share of 2-40 Hz (before 039), share of 4-30 Hz (039) and alpha above the
  line (the mean log10 residual over 8-13 Hz above the aperiodic fit);
- the eyes-closed over eyes-open effect: d_z of the per-session log ratio (the difference for
  alpha above the line), sessions as units;
- reliability: the odd/even split of each block's clean pairs that share no second, the measure
  from each half, Pearson r across sessions; the mean of the eyes-closed and eyes-open r;
- the alpha peak, old rule (largest residual in 7-14 Hz from 8 s, fit 2-40 Hz) against the 039
  rule (a true local maximum from the newest 60 clean pairs, fit as the engine fits): how often
  a peak is found in eyes-closed seconds, how many found peaks sit on an edge bin, and the
  within-person spread of the session peak.

Aggregates only. `--frames` also runs the feature engine itself and compares its own per-second
`alpha_share` and `alpha_above` (features v7) the same way, per eyes-closed and eyes-open block.

    uv run python scripts/datasets/alpha_check.py [--frames]
"""

from __future__ import annotations

import argparse
from collections import defaultdict
from dataclasses import replace

import numpy as np
from exponent_check import apart
from spectra_common import (
    CLOSED,
    FREQS,
    OPEN,
    Pair,
    blocks_of,
    clean_pairs,
    heroic_sources,
    iterate,
)

from mufuse.datasets.ravi import NO_MOTION
from mufuse.features.engine import extract
from mufuse.features.params import PARAMS, Params
from mufuse.features.spectrum import AlphaPeak, AperiodicFit, alpha_peak, fit_aperiodic
from mufuse.quality.answer import FOREHEAD

MIN_PAIRS = 10
OLD = replace(PARAMS, fit_hz=(2.0, 40.0))


def _sum(lo: float, hi: float, psd: np.ndarray, *, closed: bool = False) -> float:
    inside = (lo <= FREQS) & ((hi >= FREQS) if closed else (hi > FREQS))
    return float(psd[inside].sum())


def measures(psd: np.ndarray) -> dict[str, float]:
    alpha = _sum(8, 13, psd)
    fit = fit_aperiodic(FREQS, psd)
    look = (FREQS >= 8) & (FREQS < 13)
    above = float(np.mean(np.log10(psd[look]) - fit.at(FREQS[look]))) if fit is not None else np.nan
    return {
        "share of 2-40 Hz": alpha / _sum(2, 40, psd, closed=True),
        "share of 4-30 Hz": alpha / _sum(4, 30, psd),
        "above the line": above,
    }


def group(by_sensor: dict[str, list[Pair]]) -> np.ndarray | None:
    """The forehead's spectrum: the mean of each sensor's mean, sensors with enough pairs."""
    means = [np.mean([p.psd for p in ps], axis=0) for ps in by_sensor.values() if len(ps) >= 2]
    return np.mean(means, axis=0) if means else None


def old_peak(psd: np.ndarray, fit: AperiodicFit, p: Params) -> AlphaPeak | None:
    """Before 039: the largest residual within 7-14 Hz, on a bin, edge or not."""
    look = (p.alpha_hz[0] <= FREQS) & (p.alpha_hz[1] >= FREQS) & (psd > 0)
    above = np.log10(psd[look]) - fit.at(FREQS[look])
    i = int(np.argmax(above))
    return (
        None if above[i] < p.peak_min_log10 else AlphaPeak(float(FREQS[look][i]), float(above[i]))
    )


def peaks_in_frames(pairs: dict[str, list[Pair]]) -> dict[str, list[float | None]]:
    """Each eyes-closed frame's peak, old (8 s) and new (newest `fit_pairs` within `fit_max_s`)."""
    out: dict[str, list[float | None]] = {"old": [], "new": []}
    closed = {
        s: sorted((p for p in ps if p.block == CLOSED), key=lambda p: p.t)
        for s, ps in pairs.items()
    }
    times = sorted({p.t for ps in closed.values() for p in ps})
    for t in times:
        old = group({s: [p for p in ps if t - 8.0 < p.t <= t] for s, ps in closed.items()})
        if old is not None and (fit := fit_aperiodic(FREQS, old, OLD)) is not None:
            peak = old_peak(old, fit, OLD)
            out["old"].append(None if peak is None else peak.hz)
        newest = {
            s: [p for p in ps if t - PARAMS.fit_max_s < p.t <= t][-PARAMS.fit_pairs :]
            for s, ps in closed.items()
        }
        newest = {s: ps for s, ps in newest.items() if len(ps) >= PARAMS.fit_pairs}
        new = group(newest)
        if new is not None and (fit := fit_aperiodic(FREQS, new)) is not None:
            peak = alpha_peak(FREQS, new, fit)
            out["new"].append(None if peak is None else peak.hz)
    return out


def main() -> None:
    effects: dict[str, list[float]] = defaultdict(list)
    halves: dict[tuple[str, str], list[tuple[float, float]]] = defaultdict(list)
    frames: dict[str, list[float | None]] = {"old": [], "new": []}
    session_peaks: dict[str, dict[str, list[float]]] = {
        "old": defaultdict(list),
        "new": defaultdict(list),
    }
    sessions = 0
    for source, session in iterate(heroic_sources()):
        pairs = clean_pairs(session, source.ignore)
        blocks = {
            b: {s: [p for p in pairs[s] if p.block == b] for s in FOREHEAD} for b in (CLOSED, OPEN)
        }
        enough = {
            b: {s: ps for s, ps in by.items() if len(ps) >= MIN_PAIRS} for b, by in blocks.items()
        }
        found = {b: group(by) for b, by in enough.items()}
        closed, open_ = found[CLOSED], found[OPEN]
        if closed is None or open_ is None:
            continue
        sessions += 1
        c, o = measures(closed), measures(open_)
        for name in c:
            effects[name].append(
                c[name] - o[name] if name == "above the line" else np.log(c[name] / o[name])
            )
        for b, by in enough.items():
            split = {s: apart(ps) for s, ps in by.items()}
            odd = group({s: ps[0::2] for s, ps in split.items()})
            even = group({s: ps[1::2] for s, ps in split.items()})
            if odd is None or even is None:
                continue
            mo, me = measures(odd), measures(even)
            for name in mo:
                halves[(name, b)].append((mo[name], me[name]))
        result = peaks_in_frames(pairs)
        for rule in frames:
            frames[rule] += result[rule]
        for rule, psd in (("old", closed), ("new", closed)):
            p = OLD if rule == "old" else PARAMS
            fit = fit_aperiodic(FREQS, psd, p)
            if fit is None:
                continue
            peak = old_peak(psd, fit, p) if rule == "old" else alpha_peak(FREQS, psd, fit, p)
            if peak is not None:
                session_peaks[rule][source.person].append(peak.hz)
    print(f"HEROIC sessions with eyes closed and open: {sessions}")
    print("| alpha measure | eyes closed vs open, d_z | reliability (closed, open, mean) |")
    print("|---|---|---|")
    for name, xs in effects.items():
        a = np.asarray(xs)
        rs = []
        for b in (CLOSED, OPEN):
            h = np.asarray(halves[(name, b)])
            rs.append(float(np.corrcoef(h[:, 0], h[:, 1])[0, 1]))
        print(
            f"| {name} | {a.mean() / a.std(ddof=1):.2f} |"
            f" {rs[0]:.2f}, {rs[1]:.2f}, {np.mean(rs):.2f} |"
        )
    print()
    print(
        "| alpha peak rule | eyes-closed frames with a peak | peaks on an edge bin"
        " | within-person SD (Hz) |"
    )
    print("|---|---|---|---|")
    for rule in ("old", "new"):
        hz = [h for h in frames[rule] if h is not None]
        edge = sum(min(abs(h - PARAMS.alpha_hz[0]), abs(h - PARAMS.alpha_hz[1])) < 1e-9 for h in hz)
        spread = [float(np.std(v, ddof=1)) for v in session_peaks[rule].values() if len(v) >= 2]
        seen = len(frames[rule])
        print(
            f"| {rule} | {len(hz)} of {seen} ({len(hz) / max(seen, 1):.0%})"
            f" | {edge} ({edge / max(len(hz), 1):.0%}) | {np.median(spread):.2f}"
            f" (median of {len(spread)} people) |"
        )


def frames() -> None:
    """The engine's own seconds: per session, the mean of each measure over its eyes-closed and
    eyes-open blocks; d_z of closed against open, and the odd/even reliability of 10 s chunks."""
    names = ("alpha_share", "alpha_above")
    diffs: dict[str, list[float]] = defaultdict(list)
    halves: dict[tuple[str, str], list[tuple[float, float]]] = defaultdict(list)
    for _, session in iterate(heroic_sources()):
        found = extract(session, ignore=NO_MOTION)
        spans = blocks_of(session)
        means: dict[tuple[str, str], float] = {}
        for block in (CLOSED, OPEN):
            inside = [
                f
                for f in found
                if any(b == block and a <= f.t <= z for b, a, z in spans)
                and all(f.values[n] is not None for n in names)
            ]
            if len(inside) < 10:
                break
            for n in names:
                xs = np.array([f.values[n] for f in inside], dtype=float)
                means[(n, block)] = float(xs.mean())
                chunks = [xs[i : i + 10].mean() for i in range(0, xs.size - 9, 10)]
                if len(chunks) >= 2:
                    halves[(n, block)].append(
                        (float(np.mean(chunks[0::2])), float(np.mean(chunks[1::2])))
                    )
        else:
            for n in names:
                c, o = means[(n, CLOSED)], means[(n, OPEN)]
                diffs[n].append(np.log(c / o) if n == "alpha_share" else c - o)
    print(f"\nEngine frames (features v7), {len(diffs['alpha_share'])} sessions:")
    print("| frame series | eyes closed vs open, d_z | reliability (closed, open, mean) |")
    print("|---|---|---|")
    for n in names:
        a = np.asarray(diffs[n])
        rs = []
        for block in (CLOSED, OPEN):
            h = np.asarray(halves[(n, block)])
            rs.append(float(np.corrcoef(h[:, 0], h[:, 1])[0, 1]))
        effect = a.mean() / a.std(ddof=1)
        print(f"| {n} | {effect:.2f} | {rs[0]:.2f}, {rs[1]:.2f}, {np.mean(rs):.2f} |")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--frames", action="store_true")
    if parser.parse_args().frames:
        frames()
    else:
        main()
