"""Shared by the 039 checks (`muscle_check.py`, `exponent_check.py`, `alpha_check.py`).

The sessions they read and the clean 2 s pairs of seconds MuFuse's quality rules leave, cut the
way the feature engine cuts them. Personal recordings are only read; the checks print aggregates.

    uv run mufuse datasets fetch heroic
    uv run mufuse datasets fetch ravi-athena
"""

from __future__ import annotations

from collections.abc import Iterator, Sequence
from dataclasses import dataclass
from itertools import pairwise
from pathlib import Path

import numpy as np

from mufuse.acquisition.types import StreamKind
from mufuse.datasets.fetch import folder_of
from mufuse.datasets.heroic import load_heroic, sessions, subject_of
from mufuse.datasets.ravi import EEG_FILES, NO_MOTION, load_ravi
from mufuse.datasets.registry import DATASETS
from mufuse.features.spectrum import pair_spectrum
from mufuse.paths import recordings_home
from mufuse.quality.answer import FOREHEAD, QualityAnswer
from mufuse.quality.engine import judge
from mufuse.quality.rules import RULES, Rules
from mufuse.recording.reader import LoadedSession, load_session

FS = 256.0
PAIR_N = 512
TOUCH_S = 0.05
FREQS = np.fft.rfftfreq(PAIR_N, d=1 / FS)
CLOSED, OPEN = "eyes_closed_rest", "eyes_open_rest"


@dataclass(frozen=True)
class Source:
    """One session to read: where it comes from, a name, and how to load it."""

    dataset: str  # "owner", "ravi", "heroic"
    name: str
    person: str
    path: Path

    def load(self) -> LoadedSession:
        if self.dataset == "heroic":
            return load_heroic(self.path)
        if self.dataset == "ravi":
            return load_ravi(self.path)
        return load_session(self.path)

    @property
    def ignore(self) -> frozenset[str]:
        """The public sets carry no motion data (016): that reason is not held against them."""
        return frozenset() if self.dataset == "owner" else NO_MOTION


def owner_sources(folders: Sequence[Path] = ()) -> list[Source]:
    roots = list(folders) or [recordings_home()]
    found = sorted(
        {p.parent for root in roots for p in root.glob("*/manifest.json")}, key=lambda p: p.name
    )
    return [Source("owner", p.name, "owner", p) for p in found]


def heroic_sources() -> list[Source]:
    root = folder_of(DATASETS["heroic"]) / "public_software_paper_data"
    return [Source("heroic", f"{subject_of(f)}-{f.name}", subject_of(f), f) for f in sessions(root)]


def ravi_sources() -> list[Source]:
    root = folder_of(DATASETS["ravi-athena"]) / "failure-recordings" / "eeg"
    people = {EEG_FILES[0]: "ravi-1", EEG_FILES[1]: "ravi-2", EEG_FILES[2]: "ravi-2"}
    return [Source("ravi", n[:10], people[n], root / n) for n in EEG_FILES]


@dataclass(frozen=True)
class Pair:
    t: float  # the end of the second of the two
    psd: np.ndarray  # one-sided PSD at FREQS
    block: str | None  # the block label it lies in, if any


def _clean(answer: QualityAnswer, sensor: str, ignore: frozenset[str]) -> bool:
    return not answer.no_data and not set(answer.reasons(sensor)) - ignore


def blocks_of(session: LoadedSession) -> list[tuple[str, float, float]]:
    return [
        (a.label, a.t, b.t)
        for a, b in zip(session.markers[::2], session.markers[1::2], strict=False)
        if a.kind == "block_start"
    ]


def clean_pairs(
    session: LoadedSession,
    ignore: frozenset[str],
    rules: Rules = RULES,
    sensors: Sequence[str] = FOREHEAD,
) -> dict[str, list[Pair]]:
    """Each sensor's pairs of touching seconds that both read clean, as the engine pairs them."""
    quality = judge(session, rules)
    ts, data = session.streams[StreamKind.EEG]
    column = {"TP9": 0, "AF7": 1, "AF8": 2, "TP10": 3}
    blocks = blocks_of(session)
    out: dict[str, list[Pair]] = {s: [] for s in sensors}
    answers = quality.answers
    for before, answer in pairwise(answers):
        if before.no_data or answer.no_data or abs(before.end - answer.start) >= TOUCH_S:
            continue
        lo, hi = np.searchsorted(ts, [before.start - TOUCH_S, answer.end])
        if hi - lo < PAIR_N:
            continue
        label = next((b for b, a, z in blocks if a <= answer.end <= z), None)
        for s in sensors:
            if _clean(before, s, ignore) and _clean(answer, s, ignore):
                x = data[hi - PAIR_N : hi, column[s]]
                out[s].append(Pair(answer.end, pair_spectrum(x, FS)[1], label))
    return out


def local_exponent(psd: np.ndarray, band: tuple[float, float] = (15.0, 30.0)) -> float:
    """Minus the log-log slope over `band`: about 1-2.5 for EEG, near 0 or below when flat."""
    use = (band[0] <= FREQS) & (band[1] >= FREQS) & (psd > 0)
    slope = np.polyfit(np.log10(FREQS[use]), np.log10(psd[use]), 1)[0]
    return float(-slope)


def iterate(sources: Sequence[Source]) -> Iterator[tuple[Source, LoadedSession]]:
    for source in sources:
        session = source.load()
        if StreamKind.EEG in session.streams and session.streams[StreamKind.EEG][0].size:
            yield source, session
