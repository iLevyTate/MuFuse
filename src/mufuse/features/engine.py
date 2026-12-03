"""Feature frames, one per judged second, from samples only (003 decisions 1-10).

The engine runs its own quality engine, so it needs nothing but chunks. A frame for a second is
made once the quality answers reach `SETTLE_S` past it and the optics reach its end: by then every
blink that began in it is known and every optics sample it reads is in. So a recording gives the
same frames however its samples were delivered, live or replayed.
"""

from __future__ import annotations

from collections import deque
from collections.abc import Iterable, Mapping, Sequence
from dataclasses import dataclass, field
from typing import TYPE_CHECKING

import numpy as np

from mufuse.acquisition.optics import LED_ROWS, OPTICS_HZ, too_much_light
from mufuse.acquisition.types import Chunk, FloatArray, StreamKind
from mufuse.features.baseline import Baseline
from mufuse.features.params import FEATURES_VERSION, PARAMS, Params
from mufuse.features.pulse import Heart, combined, heart
from mufuse.features.spectrum import (
    alpha_above,
    alpha_peak,
    band_shares,
    fit_aperiodic,
    pair_spectrum,
    usable,
)
from mufuse.fnirs.live import LiveOxygen, OxygenSecond
from mufuse.quality.answer import FOREHEAD, Blink, QualityAnswer
from mufuse.quality.engine import JUDGE_STEP_S, QualityEngine
from mufuse.quality.rules import RULES_VERSION

if TYPE_CHECKING:
    from mufuse.recording.reader import LoadedSession

EEG_HZ = 256.0
SETTLE_S = 2.0  # a frame waits until the answers reach this far past its second
_KEEP_S = 70.0  # samples and answers older than this are never read again
_SENSOR_COLUMN = {"TP9": 0, "AF7": 1, "AF8": 2, "TP10": 3}  # in the EEG chunk, in this order
# 018: the ear sensors count in the seconds they read clean, as measures of their own; they never
# change the forehead measures, so a usual range keeps its meaning when ear contact comes and goes.
# 037: their clean seconds come one at a time, so each counts alone, over the last 30 s.
EARS = ("TP9", "TP10")
EAR_BANDS = ("theta", "alpha", "beta")
FIVE_BANDS = ("delta", "theta", "alpha", "beta", "gamma")

# The series of a frame, in the order a table shows them. The ones with a baseline come first.
WITH_BASELINE = (
    "exponent",
    "theta_share",
    "alpha_above",  # 039: the compared alpha measure; `alpha_share` is a plain number beside it
    "beta_share",
    "blinks_per_min",
    "hr_bpm",
    "ears_theta_share",  # 018
    "ears_alpha_share",
    "ears_beta_share",
)
PER_SENSOR_SHARES = tuple(
    f"{sensor}_{band}_share"
    for sensor in ("af7", "af8", "tp9", "tp10")
    for band in ("theta", "alpha", "beta")
)
OXYGEN = ("hbo_far", "hbo_near", "hbr_far", "hbr_near")  # 018/023: relative, Experimental
# 023: the rest of what the headband says each second, so every number can be looked at
BODY = ("acc_g", "gyro_dps", "moving", "eye_mark", "tension_mark", "battery_pct")
SERIES = (
    *WITH_BASELINE,
    "rmssd_ms",  # 039: measured, never compared: it reads about 2.3 times the ECG value here
    "alpha_share",  # 039: shown, never compared; `alpha_above` is
    "alpha_hz",
    "alpha_height",
    "fit_r2",
    "af7_exponent",
    "af8_exponent",
    "delta_share",  # 015: shown faded, never compared
    "gamma_share",
    *PER_SENSOR_SHARES,
    "tp9_exponent",
    "tp10_exponent",
    "ears_exponent",
    "ears_coverage",  # 037: the share of the last 30 s that a clean ear gave them, 0 to 1
    *OXYGEN,
    *BODY,
)


# Two judged seconds follow each other when one ends within this of the next one's start
# (2026-12-02: a real headband's jittered timing put them a few ms apart, so the rhythms were
# never measured).
TOUCH_S = 0.05


@dataclass(frozen=True)
class FeatureFrame:
    """The features of one second (`t` is its end), and their z-scores against the baseline."""

    t: float
    values: Mapping[str, float | None]
    z: Mapping[str, float | None]
    features: str = FEATURES_VERSION
    rules: str = RULES_VERSION
    # 037: the ears' theta, alpha and beta from this second alone, when an ear read clean in it;
    # for timed comparisons (eyes closed vs open), which the 30 s numbers would smear. Not a series.
    ears_now: Mapping[str, float] = field(default_factory=dict[str, float])


@dataclass
class _Buffer:
    t: deque[FloatArray] = field(default_factory=deque[FloatArray])
    x: deque[FloatArray] = field(default_factory=deque[FloatArray])

    def add(self, t: FloatArray, x: FloatArray) -> None:
        if t.size:
            self.t.append(t)
            self.x.append(x)

    def newest(self) -> float:
        return float(self.t[-1][-1]) if self.t else -np.inf

    def between(self, start: float, end: float) -> tuple[FloatArray, FloatArray]:
        """The samples with start <= t < end."""
        if not self.t:
            return np.empty(0), np.empty((0, 0))
        t, x = np.concatenate(self.t), np.vstack(self.x)
        keep = (t >= start) & (t < end)
        return t[keep], x[keep]

    def drop_before(self, t0: float) -> None:
        while self.t and self.t[0][-1] < t0:
            self.t.popleft()
            self.x.popleft()


class FeatureEngine:
    def __init__(self, params: Params = PARAMS, *, ignore: frozenset[str] = frozenset()) -> None:
        """`ignore`: reasons a second may have and still count as clean. Only for recordings that
        cannot have them answered, such as public datasets without motion data (016); live and
        replayed sessions of the headband leave it empty."""
        self._p = params
        self._ignore = ignore
        self._quality = QualityEngine()
        self._eeg, self._optics, self._motion = _Buffer(), _Buffer(), _Buffer()
        self._answers: deque[QualityAnswer] = deque()  # judged, kept for the windows that read them
        self._pending: deque[QualityAnswer] = deque()  # judged, no frame yet
        self._blinks: deque[Blink] = deque()
        self._pairs: dict[str, deque[tuple[float, FloatArray]]] = {s: deque() for s in FOREHEAD}
        # 037: each ear's clean seconds of the last `ears_window_s`, one 1 s spectrum each
        self._ear_seconds: dict[str, deque[tuple[float, FloatArray]]] = {s: deque() for s in EARS}
        self._oxygen = LiveOxygen()
        self.latest_oxygen = OxygenSecond("off")  # the newest frame's, for the monitor window
        self._freqs: FloatArray = np.fft.rfftfreq(params.pair_n, d=1 / EEG_HZ)
        self._ear_freqs: FloatArray = np.fft.rfftfreq(params.ears_n, d=1 / EEG_HZ)
        self._baselines = {name: Baseline() for name in WITH_BASELINE}

    @property
    def latest_answer(self) -> QualityAnswer | None:
        """The newest judged second with samples, or None before the first and after a gap."""
        newest = self._answers[-1] if self._answers else None
        return None if newest is None or newest.no_data else newest

    def blinks(self, end: float, span: float = 10.0) -> list[float]:
        """When the blinks of (end - span, end] began, oldest first (the monitor's Fit, 015)."""
        return [b.t for b in self._blinks if end - span < b.t <= end]

    def feed(self, chunks: Sequence[Chunk]) -> list[FeatureFrame]:
        for chunk in chunks:
            if chunk.kind is StreamKind.EEG:
                self._eeg.add(chunk.timestamps, chunk.data[:, :4])
            elif chunk.kind is StreamKind.MOTION:
                self._motion.add(chunk.timestamps, chunk.data)
            elif chunk.kind is StreamKind.OPTICS:
                self._optics.add(chunk.timestamps, chunk.data)
                if chunk.n_samples:
                    self._oxygen.feed(chunk.timestamps, chunk.data)
        judged = self._quality.feed(chunks)
        self._take(judged.answers, judged.blinks)
        return self._ready(final=False)

    def finish(self) -> list[FeatureFrame]:
        """The frames that still wait, made with the samples that exist."""
        judged = self._quality.finish()
        self._take(judged.answers, judged.blinks)
        return self._ready(final=True)

    def _take(self, answers: Iterable[QualityAnswer], blinks: Iterable[Blink]) -> None:
        self._blinks.extend(blinks)
        for answer in answers:
            self._answers.append(answer)
            if not answer.no_data:
                self._pending.append(answer)

    def _ready(self, *, final: bool) -> list[FeatureFrame]:
        reached = self._answers[-1].end if self._answers else -np.inf
        frames: list[FeatureFrame] = []
        while self._pending:
            answer = self._pending[0]
            settled = reached >= answer.end + SETTLE_S and self._optics.newest() >= answer.end
            if not (final or settled):
                break
            self._pending.popleft()
            frames.append(self._frame(answer))
        if frames:
            self._forget(frames[-1].t - _KEEP_S)
        return frames

    def _forget(self, t0: float) -> None:
        self._eeg.drop_before(t0)
        self._optics.drop_before(t0)
        self._motion.drop_before(t0)
        while self._answers and self._answers[0].end < t0:
            self._answers.popleft()
        while self._blinks and self._blinks[0].t < t0:
            self._blinks.popleft()

    # One frame ---------------------------------------------------------------------------------

    def _frame(self, answer: QualityAnswer) -> FeatureFrame:
        values: dict[str, float | None] = dict.fromkeys(SERIES)
        values.update(self._group(answer, FOREHEAD))
        ears, ears_now = self._ears(answer)
        values.update(ears)
        oxygen = self._oxygen.second(answer.end, moving=answer.movement == "moving")
        values["hbo_far"], values["hbo_near"] = oxygen.outer_hbo, oxygen.inner_hbo
        values["hbr_far"], values["hbr_near"] = oxygen.outer_hbr, oxygen.inner_hbr
        values.update(self._body(answer))
        self.latest_oxygen = oxygen
        values["blinks_per_min"] = self._blink_rate(answer.end)
        found = self._heart(answer.end)
        if found is not None:
            values["hr_bpm"], values["rmssd_ms"] = found.bpm, found.rmssd_ms
        z = {name: self._baselines[name].add(values[name], t=answer.end) for name in WITH_BASELINE}
        return FeatureFrame(t=answer.end, values=values, z=z, ears_now=ears_now)

    def _before(self, answer: QualityAnswer) -> QualityAnswer | None:
        """The judged second just before `answer`, if it touches it. A headband's samples come
        with jitter, about 256 Hz but not exactly, so one second's end (its start + 1 s) and the
        next one's start differ by a few ms either way; within TOUCH_S they still follow each
        other (a real gap is 0.25 s or more and arrives as no data)."""
        for earlier in reversed(self._answers):
            if earlier.start < answer.start - 1e-9:
                touches = not earlier.no_data and abs(earlier.end - answer.start) < TOUCH_S
                return earlier if touches else None
        return None

    def _group(self, answer: QualityAnswer, sensors: tuple[str, ...]) -> dict[str, float | None]:
        """Each forehead sensor's own numbers, then the forehead's, the main measures. A sensor
        counts only in the pairs of seconds it reads clean in both (by its own marks, rules v3).

        039: the shares and alpha above the line come from the pairs of the last 8 s, so they
        follow the eyes closing; the slope and the alpha peak from a sensor's newest `fit_pairs`
        clean pairs (a minute of clean signal), and a sensor's slope counts only when its line
        fits and falls (`usable`)."""
        p, out = self._p, dict[str, float | None]()
        before = self._before(answer)
        recent: list[FloatArray] = []  # each sensor's mean spectrum over the last 8 s
        fitted: list[tuple[float, FloatArray]] = []  # each usable slope, with its spectrum
        r2s: list[float] = []
        for sensor in sensors:
            pairs = self._pairs[sensor]
            name = sensor.lower()
            if before is not None and self._clean(answer, sensor) and self._clean(before, sensor):
                # the last `pair_n` samples of the two seconds: with jitter they hold 511 to 513
                _, x = self._eeg.between(before.start - TOUCH_S, answer.end)
                if x.shape[0] >= p.pair_n:
                    x = x[-p.pair_n :]
                    pairs.append(
                        (answer.end, pair_spectrum(x[:, _SENSOR_COLUMN[sensor]], EEG_HZ)[1])
                    )
            while pairs and (pairs[0][0] <= answer.end - p.fit_max_s or len(pairs) > p.fit_pairs):
                pairs.popleft()
            window = [s for t, s in pairs if t > answer.end - p.spectrum_window_s]
            if len(window) >= p.spectrum_min_pairs:
                psd = np.mean(window, axis=0)
                own = band_shares(self._freqs, psd, p)
                for band in ("theta", "alpha", "beta"):
                    out[f"{name}_{band}_share"] = getattr(own, band)
                recent.append(psd)
            if len(pairs) < p.fit_pairs:
                continue
            psd = np.mean([s for _, s in pairs], axis=0)
            fit = fit_aperiodic(self._freqs, psd, p)
            if fit is None:
                continue
            r2s.append(fit.r2)
            if usable(fit, p):
                out[f"{name}_exponent"] = fit.exponent
                fitted.append((fit.exponent, psd))
        if recent:
            psd = np.mean(recent, axis=0)  # both, when both count
            shares = band_shares(self._freqs, psd, p)
            out |= {f"{band}_share": getattr(shares, band) for band in FIVE_BANDS}
            # Alpha above the line of the same 8 s: at 10 Hz, near the middle of the fitted
            # points, the residual hardly moves with the line's slope, so no gate is needed here.
            line = fit_aperiodic(self._freqs, psd, p)
            out["alpha_above"] = None if line is None else alpha_above(self._freqs, psd, line, p)
        if r2s:
            out["fit_r2"] = float(np.mean(r2s))  # also when the gate refused the line
        if not fitted:
            return out
        out["exponent"] = float(np.mean([e for e, _ in fitted]))
        psd = np.mean([s for _, s in fitted], axis=0)
        fit = fit_aperiodic(self._freqs, psd, p)
        peak = None if fit is None else alpha_peak(self._freqs, psd, fit, p)
        out["alpha_hz"] = None if peak is None else peak.hz
        out["alpha_height"] = None if peak is None else peak.height
        return out

    def _ears(self, answer: QualityAnswer) -> tuple[dict[str, float | None], dict[str, float]]:
        """The ears' numbers (037): every second an ear reads clean gives a 1 s spectrum of its
        own, whatever its neighbours were; the spectra of the last `ears_window_s` are averaged
        (Welch's method without overlap, 1 Hz bins). An ear's own numbers need `ears_min_clean_s`
        of its clean seconds; the ears' together need that many seconds with a clean ear, and
        average every clean ear-second. Also: the share of the window with a clean ear, and the
        ears of this second alone."""
        p, out = self._p, dict[str, float | None]()
        start = answer.end - p.ears_window_s
        now: list[FloatArray] = []
        for sensor in EARS:
            kept = self._ear_seconds[sensor]
            if self._clean(answer, sensor):
                # the second's last `ears_n` samples: with jitter it holds 255 to 257, and a
                # sample borrowed from the second before gets no weight at a Hann window's edge
                _, x = self._eeg.between(answer.start - TOUCH_S, answer.end)
                if x.shape[0] >= p.ears_n:
                    column = x[-p.ears_n :, _SENSOR_COLUMN[sensor]]
                    kept.append((answer.end, pair_spectrum(column, EEG_HZ)[1]))
                    now.append(kept[-1][1])
            while kept and kept[0][0] <= start:
                kept.popleft()
            if len(kept) < p.ears_min_clean_s:
                continue
            own = self._ear_numbers(np.mean([s for _, s in kept], axis=0))
            out |= {f"{sensor.lower()}_{k}": v for k, v in own.items()}
        clean = [a for a in self._answers if start < a.end <= answer.end and self._either(a)]
        out["ears_coverage"] = min(1.0, sum(a.end - a.start for a in clean) / p.ears_window_s)
        pooled = [(t, s) for sensor in EARS for t, s in self._ear_seconds[sensor]]
        if len({t for t, _ in pooled}) >= p.ears_min_clean_s:
            both = self._ear_numbers(np.mean([s for _, s in pooled], axis=0))
            out |= {f"ears_{k}": v for k, v in both.items()}
        if not now:
            return out, {}
        shares = band_shares(self._ear_freqs, np.mean(now, axis=0), p)
        return out, {band: getattr(shares, band) for band in EAR_BANDS}

    def _ear_numbers(self, psd: FloatArray) -> dict[str, float]:
        """The ears' shares, and their slope when its line counts (039, as the forehead's)."""
        shares = band_shares(self._ear_freqs, psd, self._p)
        out = {f"{band}_share": getattr(shares, band) for band in EAR_BANDS}
        fit = fit_aperiodic(self._ear_freqs, psd, self._p)
        if fit is not None and usable(fit, self._p):
            out["exponent"] = fit.exponent
        return out

    def _either(self, answer: QualityAnswer) -> bool:
        return not answer.no_data and any(self._clean(answer, s) for s in EARS)

    def _body(self, answer: QualityAnswer) -> dict[str, float | None]:
        """Movement, the eye and muscle marks and the battery of one second (023)."""

        def mark(m: str, yes: str, no: str) -> float | None:
            return 1.0 if m == yes else (0.0 if m == no else None)

        out: dict[str, float | None] = {
            "moving": mark(answer.movement, "moving", "still"),
            "eye_mark": mark(answer.eye, "yes", "no"),
            "tension_mark": mark(answer.tension, "yes", "no"),
            "acc_g": None,
            "gyro_dps": None,
            "battery_pct": None,
        }
        _, motion = self._motion.between(answer.start, answer.end)
        if motion.shape[0] >= 2 and motion.shape[1] >= 6:
            acc = np.linalg.norm(motion[:, :3], axis=1)
            out["acc_g"] = float(np.std(acc))
            out["gyro_dps"] = float(np.mean(np.linalg.norm(motion[:, 3:6], axis=1)))
        _, optics = self._optics.between(answer.start, answer.end)
        if optics.shape[0] and optics.shape[1] == 17:
            out["battery_pct"] = float(optics[-1, -1])
        return out

    def _clean(self, answer: QualityAnswer, sensor: str) -> bool:
        return not set(answer.reasons(sensor)) - self._ignore

    def _blink_rate(self, end: float) -> float | None:
        """Blinks per minute over the last minute, if the eye mark was available all through it."""
        window = self._p.blink_window_s
        seen = [a for a in self._answers if a.end > end - window and a.end <= end]
        if not seen or seen[0].start > end - window + 1.0:  # less than a minute judged so far
            return None
        if any(a.no_data or a.eye == "unavailable" for a in seen):
            return None
        count = sum(1 for b in self._blinks if end - window < b.t <= end)
        return count * 60.0 / window

    def _heart(self, end: float) -> Heart | None:
        p = self._p
        start = end - p.pulse_window_s
        if any(a.movement == "moving" for a in self._answers if a.end > start and a.start < end):
            return None
        _, x = self._optics.between(start, end)
        if x.shape[0] < 0.95 * p.pulse_window_s * OPTICS_HZ:
            return None
        sixteen = x.shape[1] - 1 == 16
        if too_much_light(x, sixteen_channels=sixteen).any():
            return None
        rows = list(LED_ROWS if sixteen else range(x.shape[1] - 1))
        wave = combined(x[:, rows], OPTICS_HZ, p)
        # Already band-passed: a second pass of the same band changes nothing that matters here.
        return None if wave is None else heart(wave, OPTICS_HZ, p)


def extract(
    session: LoadedSession, params: Params = PARAMS, *, ignore: frozenset[str] = frozenset()
) -> list[FeatureFrame]:
    """The frames of a recorded session, the same as live (the recording is only read)."""
    engine = FeatureEngine(params, ignore=ignore)
    frames: list[FeatureFrame] = []
    streams = [(kind, ts, data) for kind, (ts, data) in session.streams.items() if ts.size]
    if streams:
        first = min(float(ts[0]) for _, ts, _ in streams)
        last = max(float(ts[-1]) for _, ts, _ in streams)
        steps = int((last - first) // JUDGE_STEP_S) + 1
        edges = first + JUDGE_STEP_S * np.arange(steps + 1)
        edges[-1] = np.inf
        cuts = [np.searchsorted(ts, edges) for _, ts, _ in streams]
        for step in range(steps):
            frames += engine.feed(
                [
                    Chunk(kind, ts[cut[step] : cut[step + 1]], data[cut[step] : cut[step + 1]])
                    for (kind, ts, data), cut in zip(streams, cuts, strict=True)
                    if cut[step + 1] > cut[step]
                ]
            )
    return frames + engine.finish()
