"""`mufuse serve`: the engine behind a local API for the desk strip (005 decisions 7-8).

`Engine` holds everything that runs (headband, quality, features, check-ins, store, recording)
and is stepped by its caller with an injected clock, so all of it is tested without a network.
`Server` puts it on 127.0.0.1 only: Server-Sent Events out on `GET /events`, commands in on
`POST /command`, a token made fresh each run on every request, and a Host check so a web page
elsewhere cannot reach it through a renamed address. Every message carries `"v": 1`.
"""

from __future__ import annotations

import contextlib
import json
import os
import queue
import secrets
import sys
import threading
from collections import deque
from collections.abc import Callable, Generator, Mapping, Sequence
from dataclasses import dataclass, field
from datetime import datetime
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any, cast
from urllib.parse import parse_qs, urlparse

import numpy as np

from mufuse import paths
from mufuse.acquisition.optics import LED_ROWS
from mufuse.acquisition.source import HeadbandSource
from mufuse.acquisition.supervisor import State, StreamSupervisor
from mufuse.acquisition.types import Chunk, SourceError, StreamKind
from mufuse.chat import llm_files
from mufuse.chat.crisis import CRISIS_REPLY, is_crisis
from mufuse.chat.llama import LlamaLocal, LlamaServer
from mufuse.chat.llm_files import (
    ChecksumError,
    available_backends,
    fetch,
    install_runtime,
    installed_model,
    llm_dir,
    own_models,
    pick_model,
    server_binary,
)
from mufuse.chat.models import Claude, Model, Ollama
from mufuse.chat.session import ChatSession
from mufuse.chat.summary import Summary, measures
from mufuse.companion import a2ui
from mufuse.companion.describe import baseline_line, said
from mufuse.companion.monitor import (
    EEG_COLUMNS,
    Decimator,
    date_of,
    day,
    lookback,
    second_message,
)
from mufuse.companion.scheduler import MEAN_WAIT_S, SPACING_S, Ask, Conditions, Scheduler
from mufuse.companion.store import Store
from mufuse.exercises.breathe import DEFAULT_RATE, phase_measure
from mufuse.features.engine import EARS, FeatureEngine, FeatureFrame
from mufuse.features.usual import MinuteFolder, progress, usual_range
from mufuse.journal import patterns
from mufuse.learn.notes import find, load_notes, note_message
from mufuse.observe.interpreters import Interpreter, load_all, window
from mufuse.observe.ledger import counts, review
from mufuse.observe.observations import ObservationDetector, ObservationEvent
from mufuse.quality.answer import FOREHEAD, QualityAnswer, Span
from mufuse.recording.format import Marker, MarkerSource
from mufuse.recording.writer import SessionWriter
from mufuse.security.export import export_all
from mufuse.security.vault import Vault
from mufuse.sound import tone

VERSION = 1
QUESTION = "What's on your mind?"
STATUS_EVERY_S = 1.0
RECENT_S = 120.0  # feature frames kept for the interpreters' windows
TRAIL_S = 720.0  # 038: a snapshot every TRAIL_EVERY_S, so the chat can say what moved
TRAIL_EVERY_S = 10.0
BEFORE_S = 300.0  # "about 5 minutes ago"
LOW_BATTERY_PCT = 20.0  # 042: the strip warns at this, in red at half of it
FIRST_S = 180.0  # "the session's first minutes": the median of minute 2 to 3
INSIGHT_EVERY_S = 15 * 60.0  # at most one insight this often
AFTER_INSIGHT_S = 10 * 60.0  # check-ins this soon after an insight are not evaluated
HEARTBEAT_S = 15.0
MAX_BODY = 64 * 1024  # a command is a few hundred bytes
MONITOR_LEASE_S = 30.0  # the window renews `monitor` within this, or the stream stops (015 dec. 9)
RAW_EVERY_S = 0.25  # monitor_raw: four batches a second
LIGHT_KEEP_S = 420.0  # light kept for Try it's slow breathing: a 5-minute run and some margin
WAIT_RETRY_S = 2.0  # 045: with the headband off, look again this soon after a scan gives up
OFF_NOTICE_S = 30.0  # 045: say the headband is off only after this long: short dropouts are usual
WAITING_LINE = "looking for the headband · turn it on"
HEADBAND_SAYS = {
    "found": "Headband found · recording",
    "off": "Headband off · paused, recording resumes when it is back",
    "back": "Headband back · recording",
}

Message = dict[str, Any]


def serve_file() -> Path:
    """Where the app finds the port and token of the running engine."""
    return paths.state_home() / "serve.json"


def export_folder(t: float) -> Path:
    """A new folder for Settings' Export: "MuFuse export YYYY-MM-DD HH-MM" in Documents (else the
    home folder), with " (2)" and on when that minute's folder is already there."""
    documents = Path.home() / "Documents"
    base = documents if documents.is_dir() else Path.home()
    name = f"MuFuse export {datetime.fromtimestamp(t).strftime('%Y-%m-%d %H-%M')}"
    folder, n = base / name, 1
    while folder.exists():
        n += 1
        folder = base / f"{name} ({n})"
    folder.mkdir(parents=True)
    return folder


# Fan-out to every connected app --------------------------------------------------------------


class Hub:
    """Hands every published message to every subscriber's queue."""

    def __init__(self) -> None:
        self._lock = threading.Lock()
        self._subscribers: list[queue.Queue[Message | None]] = []

    def publish(self, message: Message) -> None:
        with self._lock:
            for q in self._subscribers:
                q.put(message)

    @contextlib.contextmanager
    def subscribe(self) -> Generator[queue.Queue[Message | None]]:
        q: queue.Queue[Message | None] = queue.Queue()
        with self._lock:
            self._subscribers.append(q)
        try:
            yield q
        finally:
            with self._lock:
                self._subscribers.remove(q)

    def close(self) -> None:
        with self._lock:
            for q in self._subscribers:
                q.put(None)


# The engine ----------------------------------------------------------------------------------


@dataclass
class _Open:
    ask: Ask
    id: int
    order: tuple[str, ...]


@dataclass
class Engine:
    """One serve session. `step()` reads the headband once; `command()` takes one app command."""

    factory: Callable[[], HeadbandSource]
    store: Store
    clock: Callable[[], float]
    rng: np.random.Generator
    out: Path | None = None  # recordings folder; None records nothing
    hub: Hub = field(default_factory=Hub)
    mean_wait_s: float = MEAN_WAIT_S
    spacing_s: float = SPACING_S
    models: Callable[[bool], Sequence[Model]] | None = None  # cloud on? -> models to try, in order
    vault: Vault | None = None  # seals the recording (015 decision 3); None writes plain
    forget_requested: bool = False  # the app asked for Delete everything; the caller acts on it
    stop_requested: bool = False  # 045: the app's stop button; the caller ends the loop
    wait: bool = True  # 045: with the headband off, wait for it (False: start() raises, playback)

    def __post_init__(self) -> None:
        self._lock = threading.RLock()  # steps run on the main thread, commands on server threads
        self._sup = StreamSupervisor(self.factory, clock=self.clock)
        self._features = FeatureEngine()
        # Try it's slow breathing (017): the last minutes of light and of seconds judged moving
        self._light: deque[tuple[np.ndarray, np.ndarray]] = deque()
        self._moving: deque[Span] = deque()
        self._answer: QualityAnswer | None = None
        self._frame: FeatureFrame | None = None
        self._cards = 0  # A2UI cards sent so far (034), for their surface ids
        self._open_cards: set[str] = set()
        self._focus = False
        self._open: _Open | None = None
        self._last_status = -np.inf
        self._observer = ObservationDetector()
        self._observed_n = 0
        self._interpreters: list[Interpreter] = load_all()
        self._recent: deque[FeatureFrame] = deque()
        self._trail: deque[FeatureFrame] = deque()  # 038: one frame per TRAIL_EVERY_S
        self._first: dict[str, float | None] | None = None  # 038: the session's first minutes
        self._battery: float | None = None  # 042: the headband's last battery reading, percent
        self._last_insight = -np.inf
        self._chat = ChatSession(self._chat_models, clock=self.clock)
        self._local: LlamaLocal | None = None
        self._fetching: threading.Thread | None = None
        self._fetch_error: str | None = None
        self.writer: SessionWriter | None = None
        self.session = 0
        self.started = 0.0
        self._minutes = MinuteFolder()
        self._usual: dict[str, tuple[float, float]] | None = None
        self._progress = 0
        self._monitor_until = -np.inf
        self._raw_eeg = Decimator(channels=len(EEG_COLUMNS))
        self._raw_ppg = Decimator(channels=1)
        self._raw: list[np.ndarray] = []
        self._ppg: list[np.ndarray] = []
        self._raw_t: float | None = None
        self._last_raw = -np.inf
        self.waiting = False  # 045: started with the headband off; no session until it is on
        self._next_try = 0.0
        self._off_since: float | None = None  # 045: when the link was lost, while it is
        self._off_said = False

    # Start and stop ----------------------------------------------------------------------------

    def start(self) -> None:
        """Connect and begin the session; with the headband off (and `wait`), say hello and wait
        for it instead: `step()` looks again and begins once it is on (045)."""
        try:
            self._sup.start()
        except SourceError:
            if not self.wait:
                raise
            self.waiting = True
            self._next_try = self.clock() + WAIT_RETRY_S
            self.hub.publish(self.hello())
            return
        self._begin()

    def _begin(self) -> None:
        source = self._sup.source
        assert source is not None
        if self.out is not None:
            self.writer = SessionWriter.create(
                self.out,
                source.device,
                source.streams,
                notes="serve session",
                clock=self.clock,
                vault=self.vault,
            )
            self._sup.on_gap_closed = self.writer.add_gap
            self._sup.on_reconnect_step = self.writer.add_reconnect_step
        self.started = self.clock()
        recording = self.writer.session_dir.name if self.writer else None
        self.session = self.store.start_session(t=self.started, recording=recording)
        past = self.store.minutes_by_session(exclude=self.session)
        self._usual, self._progress = usual_range(past), progress(past)
        self._scheduler = Scheduler(
            self.rng, start_t=self.started, mean_wait_s=self.mean_wait_s, spacing_s=self.spacing_s
        )
        for interpreter in self._interpreters:
            review(self.store, interpreter)  # a look reached since the last run is judged now
        self.hub.publish(self.hello())
        self._say(
            "I'm here. Once there is a minute of good signal, I'll describe how it compares"
            " with your own baseline. Ask me anything about it."
        )
        self._headband("found")

    def _headband(self, state: str) -> None:
        """045: the headband found, off a while, or back; the app shows it as a notification."""
        self.hub.publish(
            self._message("headband", state=state, text=HEADBAND_SAYS[state], t=self.clock())
        )

    def _wait_step(self) -> None:
        if self.clock() >= self._next_try:
            try:
                self._sup.start()
            except SourceError:
                self._next_try = self.clock() + WAIT_RETRY_S
            else:
                with self._lock:
                    self.waiting = False
                    self._begin()
                return
        now = self.clock()
        if now - self._last_status >= STATUS_EVERY_S:
            self._last_status = now
            self.hub.publish(self.status())

    def stop(self) -> None:
        if self.waiting:  # never began: no session to end
            self.hub.publish(self._message("session", state="ended", recording=None))
            self.hub.close()
            self._close_local()
            return
        with self._lock:
            now = self.clock()
            if self._open is not None:
                self._close(now, answered=False)
            rows = self.store.checkins(self.session)
            answered = sum(r.answer is not None for r in rows)
            self._say(
                f"Session ended: {answered} of {len(rows)} check-ins answered,"
                f" {self._observed_n} observations. Thanks."
            )
            for minute in self._minutes.flush():
                self.store.add_minute(self.session, minute)
            self.store.end_session(self.session, t=now)
            if self.writer is not None:
                if self._sup.open_gap is not None:
                    self.writer.add_gap(self._sup.open_gap)
                self.writer.finalize(self._sup.lost_subpackets)
            self.hub.publish(self._message("session", state="ended", recording=self._recording))
            self.hub.close()
        with contextlib.suppress(Exception):
            self._sup.stop()
        self._close_local()

    def _chat_models(self) -> Sequence[Model]:
        cloud = self.store.setting("cloud") == "on"
        if self.models is not None:
            return self.models(cloud)
        local = self._local_model()
        here: list[Model] = [local] if local is not None else []
        return [Claude(), *here, Ollama()] if cloud else [*here, Ollama()]

    def _offer(self, small: bool = False) -> llm_files.Pinned:
        return llm_files.SMALL if small else pick_model(llm_files.total_ram())

    def _model_status(self) -> dict[str, Any]:
        offer = self._offer()
        model = installed_model(llm_dir(), self.store.setting("llm_model"))
        fetching = self._fetching is not None and self._fetching.is_alive()
        moving = None
        for pinned in (offer, llm_files.SMALL, llm_files.RECOMMENDED):
            done = llm_files.progress(pinned, llm_dir())
            if fetching and done is not None:
                moving = {"file": pinned.name, "done_mb": done[0], "total_mb": done[1]}
                break
        return {
            "installed": None if model is None else model.name,
            "offer": {"name": offer.name, "mb": offer.mb, "licence": offer.licence},
            "own": [p.name for p in own_models(llm_dir())],
            "folder": str(llm_dir()),  # Settings opens it (015 ux pass Se1)
            "backend": self.store.setting("llm_backend"),
            "fetching": fetching,
            "progress": moving,
            "error": self._fetch_error,
        }

    def _start_fetch(self, *, small: bool) -> None:
        """Fetch the runtime and the offered model on a thread of their own (decision 25)."""
        if self._fetching is not None and self._fetching.is_alive():
            return
        pinned = self._offer(small)

        def run() -> None:
            try:
                for backend in ("cpu", "vulkan"):
                    if not server_binary(backend).exists():
                        install_runtime(backend)
                fetch(pinned, llm_dir())
                self._fetch_error = None
            except (ChecksumError, OSError) as exc:
                self._fetch_error = str(exc)

        self._fetch_error = None
        self._fetching = threading.Thread(target=run, name="mufuse-model-fetch", daemon=True)
        self._fetching.start()

    def wait_for_fetch(self, timeout_s: float) -> None:
        if self._fetching is not None:
            self._fetching.join(timeout_s)

    def _close_local(self) -> None:
        if self._local is not None:
            self._local.close()
            self._local = None

    def _local_model(self) -> Model | None:
        """llama.cpp with the chosen or pinned model, if both are installed (015 decision 28)."""
        if self._local is None:
            model = installed_model(llm_dir(), self.store.setting("llm_model"))
            backends = available_backends(self.store.setting("llm_backend"))
            if model is None or not backends:
                return None
            self._local = LlamaLocal(
                model,
                backends=backends,
                server=lambda b: LlamaServer(server_binary(b), model, gpu=b != "cpu"),
                remember=lambda b: self.store.set_setting("llm_backend", b),
            )
        return self._local

    def _say(self, text: str) -> None:
        """The chat speaks first (007 decision 6): templates only, never a model."""
        self.hub.publish(
            self._message(
                "chat",
                role="assistant",
                text=text,
                source="template",
                model=None,
                cloud=False,
                t=self.clock(),
            )
        )

    @property
    def _recording(self) -> str | None:
        return self.writer.session_dir.name if self.writer else None

    def _message(self, kind: str, **body: Any) -> Message:
        return {"v": VERSION, "type": kind, **body}

    def hello(self) -> Message:
        source = self._sup.source
        return self._message(
            "hello",
            session=self.session,
            recording=self._recording,
            device=source.device.name if source else None,
            question=QUESTION,
            answers=list(self.store.answers()),
            cloud=self.store.setting("cloud") == "on",  # so the app's toggle starts right
            tone=self.store.setting("prompt_tone") != "off",  # the strip's tone switch, likewise
        )

    # One step ----------------------------------------------------------------------------------

    def step(self) -> None:
        if self.waiting:
            self._wait_step()
            return
        chunks = self._sup.poll()
        with self._lock:
            now = self.clock()
            self._notice_link(now)
            if self.writer is not None:
                self.writer.write(chunks)
            if now < self._monitor_until:
                self._monitor_raw(chunks, now)
            for chunk in chunks:
                if chunk.kind is StreamKind.OPTICS and chunk.n_samples:
                    self._light.append((chunk.timestamps, chunk.data))
                    while (
                        self._light and self._light[0][0][-1] < chunk.timestamps[-1] - LIGHT_KEEP_S
                    ):
                        self._light.popleft()
            for frame in self._features.feed(chunks):
                self._on_frame(frame)
            self._answer = self._features.latest_answer or self._answer
            if self._open is not None and self._scheduler.expired(now):
                self._close(now, answered=False)
            ask = self._scheduler.tick(now, self.conditions())
            if ask is not None:
                self._ask(ask)
            if now - self._last_status >= STATUS_EVERY_S:
                self._last_status = now
                self.hub.publish(self.status())

    def _notice_link(self, now: float) -> None:
        """045: "off" once the link has been gone OFF_NOTICE_S, "back" when it returns after."""
        if self._sup.state is State.RECONNECTING:
            if self._off_since is None:
                self._off_since = now
            elif not self._off_said and now - self._off_since >= OFF_NOTICE_S:
                self._off_said = True
                self._headband("off")
        elif self._off_since is not None:
            if self._off_said:
                self._headband("back")
            self._off_since, self._off_said = None, False

    def _waiting_status(self) -> Message:
        """045: the status while the engine waits for the headband: same fields, nothing read."""
        return self._message(
            "status",
            t=self.clock(),
            elapsed=0.0,
            link="waiting",
            sensors={},
            coverage=None,
            moving=False,
            focus=self._focus,
            snoozed=False,
            snoozed_until=None,
            battery=None,
            line=WAITING_LINE,
            open_checkin=None,
        )

    def _monitor_raw(self, chunks: Sequence[Chunk], now: float) -> None:
        """Every sensor's signal at half rate, and the pulse, four times a second (015 dec. 9)."""
        for chunk in chunks:
            if chunk.kind is StreamKind.EEG and chunk.n_samples:
                self._raw.append(self._raw_eeg.feed(chunk.data[:, : len(EEG_COLUMNS)]))
                self._raw_t = float(chunk.timestamps[-1])
            elif chunk.kind is StreamKind.OPTICS and chunk.n_samples:
                rows = list(LED_ROWS) if chunk.data.shape[1] - 1 == 16 else [0]
                self._ppg.append(self._raw_ppg.feed(chunk.data[:, rows].mean(axis=1)[:, None]))
        if now - self._last_raw < RAW_EVERY_S:
            return
        self._last_raw = now
        eeg = np.vstack(self._raw) if self._raw else np.empty((0, len(EEG_COLUMNS)))
        ppg = np.vstack(self._ppg)[:, 0] if self._ppg else np.empty(0)
        self._raw, self._ppg = [], []
        self.hub.publish(
            self._message(
                "monitor_raw",
                t=self._raw_t,
                hz=128.0,
                eeg={name: np.round(eeg[:, i], 2).tolist() for i, name in enumerate(EEG_COLUMNS)},
                ppg_hz=32.0,
                ppg=np.round(ppg, 2).tolist(),
            )
        )

    def _breathe(self, body: Mapping[str, Any]) -> dict[str, Any]:
        """009's per-phase measure (beat-interval swing per breath window) over the phases the
        window timed, from the light kept in memory. Nothing is written."""
        rate = float(body.get("rate") or DEFAULT_RATE)
        out: list[dict[str, Any]] = []
        if self._light:
            t = np.concatenate([c[0] for c in self._light])
            x = np.vstack([c[1] for c in self._light])
        else:
            t, x = np.empty(0), np.empty((0, 17))
        given: list[Any] = list(body.get("phases") or [])
        phases: list[dict[str, Any]] = [p for p in given if isinstance(p, dict)]
        for raw in phases:
            name = str(raw.get("name", ""))
            start, end = float(raw.get("start", 0.0)), float(raw.get("end", 0.0))
            inside = (t >= start) & (t < end)
            phase = phase_measure(name, t[inside], x[inside], 60.0 / rate, list(self._moving))
            out.append(
                {
                    "name": name,
                    "seconds": round(phase.seconds, 1),
                    "hr_bpm": None if phase.hr_bpm is None else round(phase.hr_bpm, 1),
                    "swing_ms": None if phase.swing_ms is None else round(phase.swing_ms, 1),
                    "windows": phase.windows,
                    "moving_s": round(phase.moving_s, 1),
                }
            )
        return {"rate": rate, "phases": out}

    def monitoring(self) -> bool:
        return self.clock() < self._monitor_until

    def _on_frame(self, frame: FeatureFrame) -> None:
        for minute in self._minutes.add(frame):
            self.store.add_minute(self.session, minute)
        moving = self._answer is not None and self._answer.movement == "moving"
        if moving and self._answer is not None:
            self._moving.append(Span("movement", self._answer.start, self._answer.end))
            while self._moving and self._moving[0].end < frame.t - LIGHT_KEEP_S:
                self._moving.popleft()
        oxygen = self._features.latest_oxygen.message()  # 018: a series of the frames now
        if self.monitoring():
            blinks = self._features.blinks(frame.t)
            body = second_message(frame, self._answer, self._usual, self._progress, blinks, oxygen)
            self.hub.publish(self._message("monitor_second", **body))
        self._frame = frame
        if (battery := frame.values.get("battery_pct")) is not None and battery > 0:
            self._battery = battery  # 0 until the band's first status packet: not a reading
        self._recent.append(frame)
        while self._recent and self._recent[0].t <= frame.t - RECENT_S:
            self._recent.popleft()
        if self._first is None and frame.t - self.started >= FIRST_S:
            self._first = _medians(list(self._recent)[-60:])
        if not self._trail or frame.t - self._trail[-1].t >= TRAIL_EVERY_S:
            self._trail.append(frame)
            while self._trail and self._trail[0].t <= frame.t - TRAIL_S:
                self._trail.popleft()
        self.hub.publish(
            self._message(
                "features",
                t=frame.t,
                values=dict(frame.values),
                z=dict(frame.z),
                words={k: said(k, v) for k, v in frame.z.items()},  # 005d: the strip shows these
            )
        )
        for event in self._observer.add(frame):
            self._observed(event)
        self._maybe_insight(frame.t)

    def _observed(self, event: ObservationEvent) -> None:
        self.hub.publish(
            self._message(
                "observation",
                state=event.kind,
                series=event.series,
                direction=event.direction,
                since=event.since,
                t=event.t,
                text=event.text,
            )
        )
        if event.kind == "end":
            self.store.observation_ended(self.session, series=event.series, t=event.t)
        if event.kind == "start":
            self.store.observation_started(
                self.session, series=event.series, direction=event.direction, t=event.t
            )
            self._observed_n += 1
            now = self.clock()
            if not self._scheduler.snoozed(now):
                good = self.summary().forehead_good
                self._say(
                    f"{event.text[0].upper()}{event.text[1:]}."
                    f" Signal is good on {good} of 2 forehead sensors."
                )
            ask = self._scheduler.shift(now, self.conditions())
            if ask is not None:
                self._ask(ask, prompt=event.prompt)
                if self.store.setting("prompt_tone") != "off":
                    tone()  # a soft tone with the prompt; quiet times never get this far

    def _maybe_insight(self, t: float) -> None:
        """An interpreter's statement, only when promoted or switched on for early feedback."""
        if self._open is not None or t - self._last_insight < INSIGHT_EVERY_S:
            return
        if self._scheduler.snoozed(self.clock()):  # 040: snooze quiets insights too
            return
        for interpreter in self._interpreters:
            m = interpreter.manifest
            standing = self.store.interpreter(m.id)
            promoted = standing.state == "promoted"
            if not (promoted or standing.early):
                continue
            score = interpreter.score(window(list(self._recent), t, m.window_s))
            if score is None or score < m.threshold:
                continue
            hits, fired = counts(self.store, interpreter)
            self._last_insight = t
            self.hub.publish(
                self._message(
                    "insight",
                    interpreter=m.id,
                    title=m.title,
                    tier=m.tier,
                    early=not promoted,
                    t=t,
                    text=m.say(hits=hits, fired=fired, early=not promoted),
                )
            )
            return

    def summary(self) -> Summary:
        """What the chat may know, made by code (007 decision 4)."""
        with self._lock:
            now = self.clock()
            answer = self._answer
            good = 0 if answer is None else sum(answer.state(s).state == "good" for s in FOREHEAD)
            ears = 0 if answer is None else sum(answer.state(s).state == "good" for s in EARS)
            z = {} if self._frame is None else dict(self._frame.z)
            fix = self._fix()
            rows = [r for r in self.store.checkins(self.session) if r.answer is not None]
            lines = self._measure_lines(z)
            marks = tuple((now - m.t) / 60.0 for m in reversed(self.store.marks(self.session)))[:5]
            notes = tuple(n.text[:200] for n in self.store.notes(since=self.started))[-3:]
            return Summary(
                forehead_good=good,
                fix=fix,
                line=baseline_line(z, fix=fix),
                observations=tuple(
                    (e.text, (now - e.since) / 60.0) for e in self._observer.active.values()
                ),
                last_answer=rows[-1].answer if rows else None,
                ears_good=ears,
                minutes_in=(now - self.started) / 60.0,
                measures=lines,
                marks=marks,
                notes=notes,
            )

    def _measure_lines(self, z: Mapping[str, float | None]) -> tuple[str, ...]:
        """038: each measure now (the median of the last 10 s, so one odd second does not lead),
        about 5 minutes ago, and against both baselines. Called with the lock held."""
        recent = list(self._recent)[-10:]
        if not recent:
            return ()
        now = _medians(recent)
        end = recent[-1].t
        then = [f for f in self._trail if abs(f.t - (end - BEFORE_S)) <= 60.0]
        before: Mapping[str, float | None] = then[len(then) // 2].values if then else {}
        return measures(now=now, before=before, start=self._first, z=z, usual=self._usual)

    def _reconnecting_line(self) -> str:
        """042: a low battery is the likeliest reason the band does not come back; say so."""
        if self._battery is not None and self._battery <= LOW_BATTERY_PCT:
            return f"headband reconnecting · battery was {round(self._battery)}%"
        return "headband reconnecting"

    def conditions(self) -> Conditions:
        good = self._answer is not None and any(
            self._answer.state(s).state == "good" for s in FOREHEAD
        )
        moving = self._answer is not None and self._answer.movement == "moving"
        return Conditions(signal_good=good, moving=moving, focus=self._focus)

    def _fix(self) -> str | None:
        """The forehead sensor to fix, when neither forehead sensor is good."""
        if self._answer is None:
            return None
        rank = {"none": 0, "noisy": 1, "settling": 2, "good": 3}
        states = {s: self._answer.state(s).state for s in FOREHEAD}
        if any(state == "good" for state in states.values()):
            return None
        return min(FOREHEAD, key=lambda s: rank[states[s]])  # the worst one first

    def status(self) -> Message:
        if self.waiting:
            return self._waiting_status()
        with self._lock:
            now = self.clock()
            # 041: while the headband reconnects nothing is read; the last answer is not shown
            linked = self._sup.state is State.STREAMING
            answer = self._answer if linked else None
            sensors = {} if answer is None else {c.sensor: c.state for c in answer.contact}
            fix = self._fix()
            z = {} if self._frame is None else dict(self._frame.z)
            return self._message(
                "status",
                t=now,
                elapsed=now - self.started,
                link=self._sup.state.value,
                sensors=sensors,
                coverage=None if answer is None else answer.coverage.level,
                moving=answer is not None and answer.movement == "moving",
                focus=self._focus,
                snoozed=self._scheduler.snoozed(now),
                snoozed_until=self._scheduler.snoozed_until(now),
                battery=None if self._battery is None else round(self._battery),
                line=(
                    self._reconnecting_line()
                    if not linked
                    else "waiting for signal"
                    if answer is None
                    else baseline_line(z, fix=fix)
                ),
                open_checkin=None if self._open is None else self._open.id,
            )

    # Check-ins ---------------------------------------------------------------------------------

    def _ask(self, ask: Ask, prompt: str | None = None) -> None:
        order = ask.order(self.store.answers())
        checkin = self.store.ask(self.session, t=ask.t, source=ask.source, order=order)
        self._open = _Open(ask, checkin, order)
        self._mark_recording(ask.t, f"checkin:{ask.source}:{checkin}")
        frames = list(self._recent)
        for interpreter in self._interpreters:  # shadow mode: every score is kept (006 decision 5)
            m = interpreter.manifest
            score = interpreter.score(window(frames, ask.t, m.window_s))
            self.store.add_score(
                checkin,
                interpreter=m.id,
                version=m.version,
                score=score,
                fired=score is not None and score >= m.threshold,
                after_insight=ask.t - self._last_insight < AFTER_INSIGHT_S,
            )
        self.hub.publish(
            self._message(
                "checkin",
                id=checkin,
                source=ask.source,
                t=ask.t,
                question=QUESTION,
                prompt=prompt,  # what moved, for a shift check-in (015 decision 29)
                answers=list(order),
            )
        )

    def _close(self, t: float, *, answered: bool) -> None:
        assert self._open is not None
        if not answered:
            self.store.expire(self._open.id, t=t)
        self.hub.publish(self._message("checkin_closed", id=self._open.id, answered=answered))
        self._open = None
        self._scheduler.close(t)

    def offer_shift(self) -> bool:
        """006 calls this when a signal shifts; True when a check-in was asked."""
        with self._lock:
            ask = self._scheduler.shift(self.clock(), self.conditions())
            if ask is not None:
                self._ask(ask)
            return ask is not None

    def _mark_recording(self, t: float, label: str, source: MarkerSource = "system") -> None:
        if self.writer is not None:
            kind = "system" if source == "system" else "moment"
            self.writer.add_marker(Marker(t=t, kind=kind, label=label, source=source))

    def mark(self, label: str = "moment", source: MarkerSource = "app") -> float:
        """A moment the person marked: from the strip (`app`) or the global hotkey (`keyboard`)."""
        with self._lock:
            now = self.clock()
            self.store.mark(self.session, t=now, label=label, source=source)
            self._mark_recording(now, label, source=source)
            return now

    # Commands ----------------------------------------------------------------------------------

    def command(self, body: Mapping[str, Any]) -> Message:
        """One command from the app. The reply says `ok` or names what was wrong."""
        kind = body.get("type")
        if kind == "stop":  # 045: the app's stop button; the serve loop ends and cleans up
            self.stop_requested = True
            self.hub.publish(self._message("stopping", t=self.clock()))
            return self._message("ok", t=self.clock())
        if self.waiting and kind != "forget":
            return self._message("error", error="the headband is not on yet")
        if kind == "ask":  # outside the lock: a slow model never holds up the headband loop
            return self._ask_cmd(body)
        if kind == "a2ui_action":  # a card's button (034); "ask" runs the chat, also unlocked
            return self._a2ui_cmd(body)
        if kind == "export":  # outside the lock too: writing files never holds up the headband
            now = self.clock()
            folder = export_folder(now)
            written = export_all(folder, self.store, paths.recordings_home())
            return self._message("ok", t=now, folder=str(folder), files=len(written))
        with self._lock:
            now = self.clock()
            if kind == "mark":
                return self._message("ok", t=self.mark(str(body.get("label") or "moment")))
            if kind == "checkin":
                if self._open is not None:
                    return self._message("error", error="a check-in is already open")
                self._ask(self._scheduler.self_checkin(now))
                return self._message("ok", t=now)
            if kind == "answer":
                return self._answer_cmd(body, now)
            if kind == "snooze":
                self._scheduler.snooze(now)
                return self._message("ok", t=now)
            if kind == "unsnooze":  # 040: the snoozed button resumes check-ins
                self._scheduler.unsnooze()
                return self._message("ok", t=now)
            if kind == "note":
                text = str(body.get("text") or "").strip()
                if not text:
                    return self._message("error", error="an empty note")
                raw = body.get("tags")
                tags = [str(t) for t in raw] if isinstance(raw, list) else []  # pyright: ignore[reportUnknownVariableType, reportUnknownArgumentType]
                self.store.note(t=now, text=text, tags=tags, session=self.session)
                return self._message("ok", t=now)
            if kind == "cloud":
                on = bool(body.get("on"))
                self.store.set_setting("cloud", "on" if on else "off")
                return self._message("ok", t=now, cloud=on)
            if kind == "focus":
                self._focus = bool(body.get("on"))
                return self._message("ok", t=now)
            if kind == "monitor":  # the window renews this lease while it is open
                on = bool(body.get("on"))
                if on and now >= self._monitor_until:
                    self._raw_eeg = Decimator(channels=len(EEG_COLUMNS))
                    self._raw_ppg = Decimator(channels=1)
                    self._raw, self._ppg, self._last_raw = [], [], -np.inf
                self._monitor_until = now + MONITOR_LEASE_S if on else -np.inf
                return self._message("ok", t=now, monitor=on)
            if kind == "tone":  # the soft tone with a change prompt, on by default
                on = bool(body.get("on"))
                self.store.set_setting("prompt_tone", "on" if on else "off")
                return self._message("ok", t=now, tone=on)
            if kind == "breathe_measure":  # Try it's slow breathing (017, the 009 measure)
                return self._message("breathe", t=now, **self._breathe(body))
            if kind == "chime":  # Try it marks each change of block with the tone (015 dec. 22)
                tone()
                return self._message("ok", t=now)
            if kind == "patterns":  # weeks of random check-ins, for Look back (015 dec. 30)
                since = float(body.get("since") or 0.0)
                found = patterns.find(self.store, since=since)
                answered = sum(
                    1
                    for c in self.store.checkins()
                    if c.source == "random" and c.answer is not None and c.asked_t >= since
                )
                rows = [
                    {
                        "when": p.when,
                        "answer": p.answer,
                        "hits": p.hits,
                        "n": p.n,
                        "share": p.share,
                        "base": p.base,
                        "effect_pts": p.effect_pts,
                        "label": p.label,
                    }
                    for p in found
                ]
                return self._message("ok", t=now, patterns=rows, random_answered=answered)
            if kind == "model":  # the chat model, for first run and settings (015)
                return self._message("ok", t=now, **self._model_status())
            if kind == "model_fetch":
                self._start_fetch(small=bool(body.get("small")))
                return self._message("ok", t=now)
            if kind == "model_use":
                name = str(body.get("file") or "")
                if not name or not (llm_dir() / name).is_file():
                    return self._message(
                        "error", error=f"{name or 'nothing'} is not in the models folder"
                    )
                self.store.set_setting("llm_model", name)
                self._close_local()
                return self._message("ok", t=now, installed=name)
            if kind == "notes":  # the knowledge base for Learn and "What you're seeing" (015)
                return self._message("ok", t=now, notes=[note_message(n) for n in load_notes()])
            if kind == "sessions":
                rows = [
                    {"id": i, "started": a, "ended": b} for i, a, b, _ in self.store.sessions_full()
                ]
                return self._message("ok", t=now, sessions=rows)
            if kind == "journal_add":  # 019: a note any time, kept with its moment and session
                text = str(body.get("text") or "").strip()
                if not text:
                    return self._message("error", error="a note needs words")
                given: list[Any] = list(body.get("tags") or [])
                tags = [str(x) for x in given if str(x).strip()]
                self.store.note(t=now, text=text, tags=tags, session=self.session)
                crisis = CRISIS_REPLY if is_crisis(text) else None
                return self._message("ok", t=now, crisis=crisis)
            if kind == "day":  # 019: one local day across its sessions
                date = str(body.get("date") or date_of(now))
                try:
                    data = day(self.store, date, self._usual)
                except ValueError:
                    return self._message("error", error="date is YYYY-MM-DD")
                return self._message("ok", t=now, day=data)
            if kind == "lookback":
                raw = body.get("session")
                session = self.session if raw is None else raw
                if not isinstance(session, int):
                    return self._message("error", error="session is a number")
                try:
                    data = lookback(self.store, session, self._usual, self._progress)
                except KeyError:
                    return self._message("error", error=f"no session {session}")
                return self._message("ok", t=now, lookback=data)
            if kind == "forget":  # Delete everything (015 decision 5): stop, then the CLI deletes
                self.forget_requested = True
                self.hub.publish(self._message("forgetting", t=now))
                return self._message("ok", t=now)
            return self._message("error", error=f"unknown command {kind!r}")

    def _ask_cmd(self, body: Mapping[str, Any]) -> Message:
        text = str(body.get("text") or "").strip()
        if not text:
            return self._message("error", error="nothing asked")
        with self._lock:
            moved = list(self._observer.active)
            # the card shows the numbers the answer was written from: the summary's "now" (the
            # median of the last 10 s) when asked, not a later second the model finished in (043)
            recent = list(self._recent)[-10:]
            asked = (_medians(recent) if recent else None, self._usual, self._card_trails())
        reply = self._chat.ask(text, self.summary(), notes=find(text, moved=moved))
        message = self._message(
            "chat",
            role="assistant",
            text=reply.text,
            source=reply.source,
            model=reply.model,
            cloud=reply.cloud,
            t=self.clock(),
        )
        self.hub.publish(message)
        if reply.source not in ("crisis", "late"):
            self._card(*asked)
        return {**message, "type": "ok", "reply": reply.text}

    def _card_trails(self) -> dict[str, list[float | None]]:
        """044: each card measure over the card's last minutes, one trail point every 10 s, for
        its line. Called with the lock held."""
        if not self._recent:
            return {}
        since = self._recent[-1].t - a2ui.TRAIL_MIN * 60.0
        frames = [f for f in self._trail if f.t > since]
        return {s: [f.values.get(s) for f in frames] for s, _, _ in a2ui.MEASURES}

    def _card(
        self,
        values: Mapping[str, float | None] | None,
        usual: Mapping[str, tuple[float, float]] | None,
        trails: Mapping[str, list[float | None]],
    ) -> None:
        """A card of what the answer looked at (034): the numbers, by code, as A2UI messages."""
        if values is None:
            return
        with self._lock:
            self._cards += 1
            surface = f"card-{self._cards}"
            self._open_cards.add(surface)
        for m in a2ui.reading_card(surface, values, usual, trails):
            self.hub.publish(self._message("a2ui", message=m))

    def _a2ui_cmd(self, body: Mapping[str, Any]) -> Message:
        """A button on a card (034): an A2UI `action` with `name`, `surfaceId` and `context`."""
        action = body.get("action")
        if not isinstance(action, Mapping):
            return self._message("error", error="no action")
        act = cast(Mapping[str, Any], action)
        name, surface = act.get("name"), str(act.get("surfaceId") or "")
        given = act.get("context")
        context: Mapping[str, Any] = (
            cast(Mapping[str, Any], given) if isinstance(given, Mapping) else {}
        )
        if surface not in self._open_cards:
            return self._message("error", error="no such card")
        if name == "ask":
            question = str(context.get("question") or "")
            if question not in {q for _, _, q in a2ui.FOLLOW_UPS}:
                return self._message("error", error="not a question this card offers")
            return self._ask_cmd({"text": question})
        if name == "keep":
            summary = str(context.get("summary") or "").strip()
            if not summary:
                return self._message("error", error="nothing to keep")
            with self._lock:
                now = self.clock()
                self.store.note(
                    t=now, text=f"From the chat: {summary}", tags=["chat"], session=self.session
                )
            self.hub.publish(self._message("a2ui", message=a2ui.kept(surface)))
            return self._message("ok", t=now)
        if name == "hide":
            self._open_cards.discard(surface)
            self.hub.publish(self._message("a2ui", message=a2ui.deleted(surface)))
            return self._message("ok", t=self.clock())
        return self._message("error", error=f"unknown action {name!r}")

    def _answer_cmd(self, body: Mapping[str, Any], now: float) -> Message:
        if self._open is None or body.get("id") != self._open.id:
            return self._message("error", error="no such open check-in")
        answer = body.get("answer")
        if answer not in self._open.order:
            return self._message("error", error="not one of the answers shown")
        text = body.get("text")
        said = None if text is None else str(text)
        self.store.answer(self._open.id, t=now, answer=str(answer), text=said)
        self._mark_recording(now, f"answer:{self._open.id}:{answer}")
        self._close(now, answered=True)
        self._say(f"Noted: {answer}.")
        return self._message("ok", t=now)


# The HTTP layer ------------------------------------------------------------------------------


class _QuietHTTPServer(ThreadingHTTPServer):
    """An app that goes away mid-connection is normal: no traceback for it on the console."""

    def handle_error(self, request: Any, client_address: Any) -> None:
        if isinstance(sys.exc_info()[1], ConnectionError):
            return
        super().handle_error(request, client_address)


class Server:
    """The engine on 127.0.0.1, on a free port, behind a token made fresh for this run."""

    def __init__(self, engine: Engine, *, port: int = 0, token: str | None = None) -> None:
        self.engine = engine
        self.token = token or secrets.token_urlsafe(24)
        self._httpd = _QuietHTTPServer(("127.0.0.1", port), _handler(self))
        self._httpd.daemon_threads = True
        self.port = int(self._httpd.server_address[1])
        self._thread = threading.Thread(target=self._httpd.serve_forever, daemon=True)

    def start(self) -> None:
        self._thread.start()

    def stop(self) -> None:
        self.engine.hub.close()
        self._httpd.shutdown()
        self._httpd.server_close()

    def write_serve_file(self, path: Path | None = None) -> Path:
        path = path or serve_file()
        path.parent.mkdir(parents=True, exist_ok=True)
        info = {"v": VERSION, "port": self.port, "token": self.token, "pid": os.getpid()}
        path.write_text(json.dumps(info), encoding="utf-8")
        with contextlib.suppress(OSError):
            path.chmod(0o600)  # the token is for this user only
        return path


def _handler(server: Server) -> type[BaseHTTPRequestHandler]:
    class Handler(BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, format: str, *args: Any) -> None:
            pass  # requests carry the token; nothing about them is logged

        def _allowed(self) -> bool:
            allowed_hosts = {f"127.0.0.1:{server.port}", f"localhost:{server.port}"}
            if self.headers.get("Host") not in allowed_hosts:
                self._reply(403, {"v": VERSION, "type": "error", "error": "wrong host"})
                return False
            query = parse_qs(urlparse(self.path).query)
            given = self.headers.get("Authorization", "").removeprefix("Bearer ").strip()
            given = given or (query.get("token") or [""])[0]
            if not secrets.compare_digest(given, server.token):
                self._reply(401, {"v": VERSION, "type": "error", "error": "token"})
                return False
            return True

        def _reply(self, code: int, body: Message) -> None:
            data = json.dumps(body).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            self.wfile.write(data)

        def do_GET(self) -> None:
            if not self._allowed():
                return
            route = urlparse(self.path).path
            if route == "/state":
                self._reply(200, {**server.engine.status(), "hello": server.engine.hello()})
            elif route == "/events":
                self._events()
            else:
                self._reply(404, {"v": VERSION, "type": "error", "error": "not found"})

        def do_POST(self) -> None:
            if not self._allowed():
                return
            if urlparse(self.path).path != "/command":
                self._reply(404, {"v": VERSION, "type": "error", "error": "not found"})
                return
            try:
                body = json.loads(self._body() or b"{}")
            except (ValueError, json.JSONDecodeError):
                self.close_connection = True  # what is left of the body is not a next request
                self._reply(400, {"v": VERSION, "type": "error", "error": "not JSON"})
                return
            if not isinstance(body, dict):
                self._reply(400, {"v": VERSION, "type": "error", "error": "not an object"})
                return
            reply = server.engine.command(body)  # pyright: ignore[reportUnknownArgumentType]
            self._reply(200 if reply["type"] == "ok" else 400, reply)

        def _body(self) -> bytes:
            """The request body, sent with a length or in chunks (as Dart's HttpClient may)."""
            if "chunked" not in self.headers.get("Transfer-Encoding", "").lower():
                return self.rfile.read(int(self.headers.get("Content-Length", "0")))
            out = b""
            while True:
                size = int(self.rfile.readline(64).split(b";")[0].strip() or b"0", 16)
                if size == 0:
                    self.rfile.readline(64)  # the empty line that ends the body
                    return out
                if len(out) + size > MAX_BODY:
                    raise ValueError("body too long")
                out += self.rfile.read(size)
                self.rfile.readline(64)  # the line end after each chunk

        def _events(self) -> None:
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-cache")
            self.end_headers()
            with server.engine.hub.subscribe() as q:
                try:
                    self._send(server.engine.hello())
                    self._send(server.engine.status())
                    while True:
                        try:
                            message = q.get(timeout=HEARTBEAT_S)
                        except queue.Empty:
                            self.wfile.write(b": still here\n\n")
                            self.wfile.flush()
                            continue
                        if message is None:
                            return
                        self._send(message)
                except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
                    return

        def _send(self, message: Message) -> None:
            self.wfile.write(f"event: {message['type']}\ndata: {json.dumps(message)}\n\n".encode())
            self.wfile.flush()

    return Handler


def _median(values: Sequence[float | None]) -> float | None:
    kept = [v for v in values if v is not None]
    return float(np.median(kept)) if kept else None


def _medians(frames: Sequence[FeatureFrame]) -> dict[str, float | None]:
    names = {k for f in frames for k in f.values}
    return {k: _median([f.values.get(k) for f in frames]) for k in names}
