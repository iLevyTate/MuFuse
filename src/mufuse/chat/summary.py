"""What the chat knows, as a summary made by code, and the three-part answer made from it alone.

The summary is all a model ever receives about the signal (007 decision 4): no raw samples, no
recordings. The template answer is what is sent when no model answers or the filter blocks one.
"""

from __future__ import annotations

from collections.abc import Callable, Mapping, Sequence
from dataclasses import dataclass, field

from mufuse.companion.describe import word

QUESTION_BACK = "What was going on for you just then?"
PARK = "We can park this for later; it will keep."


@dataclass(frozen=True)
class Summary:
    forehead_good: int  # 0-2 forehead sensors with good contact
    fix: str | None  # the sensor to fix when neither is good
    line: str  # describe.baseline_line: words for the signal against the baseline
    observations: Sequence[tuple[str, float]] = field(default_factory=tuple[tuple[str, float]])
    last_answer: str | None = None  # the newest check-in answer, if any
    ears_good: int = 0  # 0-2 ear sensors reading clean (018: counted as measures of their own)
    # 038: what the wearer is looking at, so the chat can answer about it
    minutes_in: float | None = None  # how long this session has run
    measures: Sequence[str] = field(default_factory=tuple[str])  # `measures(...)` lines
    marks: Sequence[float] = field(default_factory=tuple[float])  # minutes ago, newest first
    notes: Sequence[str] = field(default_factory=tuple[str])  # the wearer's notes this session

    def as_text(self) -> str:
        """The summary as plain lines, for a model."""
        lines = [
            f"Signal: {self.forehead_good} of 2 forehead sensors good"
            + (f"; fix {self.fix} first" if self.fix else ""),
            f"Against the wearer's baseline: {self.line}",
        ]
        for text, minutes in self.observations:
            lines.append(f"Observation: {text} for about {_minutes(minutes)}")
        if self.last_answer:
            lines.append(f"Last check-in answer: {self.last_answer}")
        lines.append(
            f"Ear sensors: {self.ears_good} of 2 reading clean; their numbers are their own"
            " measures, counted only while they read clean."
        )
        if self.minutes_in is not None:
            lines.append(f"Session so far: {_minutes(self.minutes_in)}")
        if self.measures:
            lines.append("Measures (the wearer's own signal, made by code):")
            lines.extend(f"- {m}" for m in self.measures)
        if self.marks:
            ago = " and ".join(str(round(m)) for m in self.marks)
            lines.append(f"Marks the wearer set: {ago} minutes ago")
        if self.notes:
            said = "; ".join(f'"{n}"' for n in self.notes)
            lines.append(f"Notes the wearer wrote this session: {said}")
        return "\n".join(lines)


# The measures the chat may talk about, as the wearer sees them: series, name, number, unit.
# Not RMSSD: from the forehead light it reads about 2.3 to 2.4 times the ECG value
# (docs/research/2026-12-02-analysis-audit.md, scripts/datasets/pulse_check.py), so it is not a
# number to talk about. 039: alpha above the background slope is the compared alpha measure;
# the shares are of the 2-40 Hz forehead signal, and say so.
SERIES: tuple[tuple[str, str, Callable[[float], str], str], ...] = (
    (
        "alpha_above",
        "alpha above the background slope",
        lambda v: f"{10**v:.1f}",
        " times the background",
    ),
    (
        "alpha_share",
        "alpha share of the 2-40 Hz forehead signal",
        lambda v: f"{v * 100:.0f}",
        "%",
    ),
    (
        "theta_share",
        "theta share of the 2-40 Hz forehead signal",
        lambda v: f"{v * 100:.0f}",
        "%",
    ),
    ("beta_share", "beta share of the 2-40 Hz forehead signal", lambda v: f"{v * 100:.0f}", "%"),
    ("alpha_hz", "alpha peak", lambda v: f"{v:.1f}", " Hz"),
    ("exponent", "1/f slope (aperiodic exponent)", lambda v: f"{v:.2f}", ""),
    ("blinks_per_min", "blink rate", lambda v: f"{v:.0f}", " per minute"),
    ("hr_bpm", "heart rate", lambda v: f"{v:.0f}", " bpm"),
    ("ears_alpha_share", "alpha share behind the ears", lambda v: f"{v * 100:.0f}", "%"),
)


def measures(
    *,
    now: Mapping[str, float | None],
    before: Mapping[str, float | None],
    start: Mapping[str, float | None] | None = None,
    z: Mapping[str, float | None],
    usual: Mapping[str, tuple[float, float]] | None,
) -> tuple[str, ...]:
    """One line per measure with a value: now, about 5 minutes ago, in the session's first
    minutes, against the last half hour and against the usual range. Numbers only from the
    engine; words only for the signal."""
    out: list[str] = []
    for series, name, number, unit in SERIES:
        value = now.get(series)
        if value is None:
            continue
        parts = [f"{number(value)}{unit} now"]
        if (then := before.get(series)) is not None:
            parts.append(f"{number(then)}{unit} about 5 minutes ago")
        if (first := (start or {}).get(series)) is not None:
            parts.append(f"{number(first)}{unit} in the session's first minutes")
        w = word(z.get(series))
        if w == "usual":
            parts.append("about the same as the last half hour")
        elif w is not None:
            parts.append(f"{w} than the last half hour")
        if (rng := (usual or {}).get(series)) is not None:
            lo, hi = rng
            where = "below" if value < lo else "above" if value > hi else "within"
            parts.append(f"{where} the wearer's usual range ({number(lo)}-{number(hi)}{unit})")
        out.append(f"{name}: " + ", ".join(parts))
    return tuple(out)


def _minutes(m: float) -> str:
    return "1 minute" if round(m) <= 1 else f"{round(m)} minutes"


def template_answer(s: Summary, *, heavy: bool = False) -> str:
    """What changed, how far to trust it, and a question back (or a pause after a heavy answer)."""
    if s.forehead_good == 0:
        return (
            f"I can't read anything right now: the signal is poor (fix {s.fix or 'the forehead'}"
            " first). Once it is good again I can tell you what changes."
        )
    if s.observations:
        changed = "; ".join(f"{t} for about {_minutes(m)}" for t, m in s.observations)
        what = changed[0].upper() + changed[1:] + "."
    elif s.line == "learning your baseline":
        what = "I'm still learning your baseline, so I can't compare yet."
    else:
        what = f"Nothing stands out against your baseline: {s.line}."
    trust = f"Signal is good on {s.forehead_good} of 2 forehead sensors."
    return f"{what} {trust} {PARK if heavy else QUESTION_BACK}"
