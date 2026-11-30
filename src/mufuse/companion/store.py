"""The check-in store: sessions, check-ins with their source, marks, and the wearer's answer list.

One SQLite file in the user's own data folder (constitution I). A check-in's source never changes
and hit rates are never counted across sources (005 decision 1). Every personal column is sealed
with the data key (015 decision 4); ids, times and fixed codes stay plain so queries work.
"""

from __future__ import annotations

import json
import sqlite3
from collections.abc import Sequence
from dataclasses import dataclass
from pathlib import Path
from typing import Literal, get_args

from platformdirs import user_data_path

from mufuse.features.usual import Minute
from mufuse.security.vault import Vault, default_vault

Source = Literal["random", "shift", "self"]
SOURCES: tuple[Source, ...] = get_args(Source)

DEFAULT_ANSWERS = (
    "on task",
    "planning",
    "daydreaming",
    "worry",
    "stuck on a thought",
    "memory",
    "urge",
    "feeling low",
    "nothing much",
    "own words",
)

_SCHEMA = """
CREATE TABLE IF NOT EXISTS sessions (
    id INTEGER PRIMARY KEY, started_t REAL NOT NULL, ended_t REAL, recording TEXT
);
CREATE TABLE IF NOT EXISTS checkins (
    id INTEGER PRIMARY KEY,
    session INTEGER NOT NULL REFERENCES sessions(id),
    asked_t REAL NOT NULL,
    source TEXT NOT NULL CHECK (source IN ('random', 'shift', 'self')),
    shown_order TEXT NOT NULL,
    answer TEXT,
    text TEXT,
    answered_t REAL,
    closed_t REAL
);
CREATE TABLE IF NOT EXISTS marks (
    id INTEGER PRIMARY KEY,
    session INTEGER NOT NULL REFERENCES sessions(id),
    t REAL NOT NULL, label TEXT NOT NULL, source TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS settings (key TEXT PRIMARY KEY, value TEXT NOT NULL);
CREATE TABLE IF NOT EXISTS scores (
    checkin INTEGER NOT NULL REFERENCES checkins(id),
    interpreter TEXT NOT NULL,
    version INTEGER NOT NULL,
    score REAL,
    fired INTEGER NOT NULL,
    after_insight INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (checkin, interpreter)
);
CREATE TABLE IF NOT EXISTS observations (
    id INTEGER PRIMARY KEY,
    session INTEGER NOT NULL REFERENCES sessions(id),
    series TEXT NOT NULL, direction TEXT NOT NULL, start_t REAL NOT NULL, end_t REAL
);
CREATE TABLE IF NOT EXISTS journal (
    id INTEGER PRIMARY KEY, session INTEGER, t REAL NOT NULL, text TEXT NOT NULL,
    tags TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS context (
    id INTEGER PRIMARY KEY, start_t REAL NOT NULL, end_t REAL NOT NULL, tag TEXT NOT NULL,
    label TEXT NOT NULL, source TEXT NOT NULL,
    UNIQUE (start_t, end_t, tag, label, source)
);
CREATE TABLE IF NOT EXISTS minutes (
    id INTEGER PRIMARY KEY,
    session INTEGER NOT NULL REFERENCES sessions(id),
    t REAL NOT NULL, n_good INTEGER NOT NULL, "values" BLOB NOT NULL
);
CREATE TABLE IF NOT EXISTS interpreters (
    id TEXT PRIMARY KEY,
    state TEXT NOT NULL DEFAULT 'shadow',
    last_look INTEGER NOT NULL DEFAULT 0,
    early INTEGER NOT NULL DEFAULT 0
);
"""

SCHEMA_VERSION = 2
SEALED: dict[str, tuple[str, ...]] = {
    "checkins": ("shown_order", "answer", "text"),
    "marks": ("label",),
    "settings": ("value",),
    "scores": ("score",),
    "observations": ("series",),
    "journal": ("text", "tags"),
    "context": ("tag", "label"),
    "minutes": ('"values"',),
}


def default_path() -> Path:
    return user_data_path("mufuse", appauthor=False) / "mufuse.db"


@dataclass(frozen=True)
class CheckIn:
    id: int
    session: int
    asked_t: float
    source: Source
    order: tuple[str, ...]
    answer: str | None
    text: str | None
    answered_t: float | None
    closed_t: float | None


@dataclass(frozen=True)
class Mark:
    t: float
    label: str
    source: str


class Store:
    def __init__(self, path: Path | None = None, *, vault: Vault | None = None) -> None:
        self.path = path or default_path()
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self._v = vault or default_vault()
        # The server answers requests on several threads; every write is one short statement.
        self._db = sqlite3.connect(self.path, check_same_thread=False, isolation_level=None)
        self._db.executescript(_SCHEMA)
        self._migrate()

    def _migrate(self) -> None:
        """Seal a database written before 015, once; give context its fingerprint column."""
        (version,) = self._db.execute("PRAGMA user_version").fetchone()
        if version >= SCHEMA_VERSION:
            return
        self._db.execute("BEGIN")
        try:
            columns = {row[1] for row in self._db.execute("PRAGMA table_info(context)")}
            if "fp" not in columns:
                self._db.execute("ALTER TABLE context ADD COLUMN fp TEXT NOT NULL DEFAULT ''")
            for table, sealed_columns in SEALED.items():
                for column in sealed_columns:
                    rows = self._db.execute(
                        f"SELECT rowid, {column} FROM {table}"
                        f" WHERE typeof({column}) IN ('text', 'real', 'integer')"
                    ).fetchall()
                    for rowid, value in rows:
                        sealed = (
                            self._v.seal_float(float(value))
                            if table == "scores"
                            else self._s(str(value))
                        )
                        self._db.execute(
                            f"UPDATE {table} SET {column} = ? WHERE rowid = ?",
                            (sealed, rowid),
                        )
            rows = self._db.execute(
                "SELECT rowid, tag, label FROM context WHERE fp = ''"
            ).fetchall()
            for rowid, tag, label in rows:
                fp = self._v.fingerprint(self._o(tag) or "", self._o(label) or "")
                self._db.execute("UPDATE context SET fp = ? WHERE rowid = ?", (fp, rowid))
            self._db.execute(
                "CREATE UNIQUE INDEX IF NOT EXISTS context_once"
                " ON context(start_t, end_t, source, fp)"
            )
            self._db.execute(f"PRAGMA user_version = {SCHEMA_VERSION}")
            self._db.execute("COMMIT")
        except BaseException:
            self._db.execute("ROLLBACK")
            raise

    def _s(self, text: str | None) -> bytes | None:
        return self._v.seal_text(text)

    def _o(self, value: object) -> str | None:
        return self._v.open_text(value)

    def close(self) -> None:
        self._db.close()

    # Sessions and marks ------------------------------------------------------------------------

    def start_session(self, *, t: float, recording: str | None = None) -> int:
        cur = self._db.execute(
            "INSERT INTO sessions (started_t, recording) VALUES (?, ?)", (t, recording)
        )
        return int(cur.lastrowid or 0)

    def end_session(self, session: int, *, t: float) -> None:
        self._db.execute("UPDATE sessions SET ended_t = ? WHERE id = ?", (t, session))

    def mark(self, session: int, *, t: float, label: str, source: str) -> None:
        self._db.execute(
            "INSERT INTO marks (session, t, label, source) VALUES (?, ?, ?, ?)",
            (session, t, self._s(label), source),
        )

    def marks(self, session: int) -> list[Mark]:
        rows = self._db.execute(
            "SELECT t, label, source FROM marks WHERE session = ? ORDER BY t", (session,)
        )
        return [Mark(float(t), self._o(label) or "", str(source)) for t, label, source in rows]

    # Check-ins ---------------------------------------------------------------------------------

    def ask(self, session: int, *, t: float, source: Source, order: Sequence[str]) -> int:
        if source not in SOURCES:
            raise ValueError(f"unknown source {source!r}: one of {', '.join(SOURCES)}")
        cur = self._db.execute(
            "INSERT INTO checkins (session, asked_t, source, shown_order) VALUES (?, ?, ?, ?)",
            (session, t, source, self._s(json.dumps(list(order)))),
        )
        return int(cur.lastrowid or 0)

    def answer(self, checkin: int, *, t: float, answer: str, text: str | None = None) -> None:
        cur = self._db.execute(
            "UPDATE checkins SET answer = ?, text = ?, answered_t = ?, closed_t = ?"
            " WHERE id = ? AND closed_t IS NULL",
            (self._s(answer), self._s(text), t, t, checkin),
        )
        if cur.rowcount == 0:
            raise ValueError(f"check-in {checkin} is closed or unknown")

    def expire(self, checkin: int, *, t: float) -> None:
        self._db.execute(
            "UPDATE checkins SET closed_t = ? WHERE id = ? AND closed_t IS NULL", (t, checkin)
        )

    def checkins(self, session: int | None = None) -> list[CheckIn]:
        query = (
            "SELECT id, session, asked_t, source, shown_order, answer, text, answered_t, closed_t"
            " FROM checkins"
        )
        args: tuple[int, ...] = ()
        if session is not None:
            query, args = query + " WHERE session = ?", (session,)
        out: list[CheckIn] = []
        for row in self._db.execute(query + " ORDER BY asked_t", args):
            id_, sess, asked, source, order, answer, text, answered, closed = row
            out.append(
                CheckIn(
                    int(id_),
                    int(sess),
                    float(asked),
                    source,
                    tuple(json.loads(self._o(order) or "[]")),
                    self._o(answer),
                    self._o(text),
                    answered,
                    closed,
                )
            )
        return out

    def compliance(self) -> dict[Source, tuple[int, int]]:
        """Per source: (answered, asked), over every session."""
        counts: dict[Source, tuple[int, int]] = dict.fromkeys(SOURCES, (0, 0))
        rows = self._db.execute(
            "SELECT source, COUNT(answer), COUNT(*) FROM checkins GROUP BY source"
        )
        for source, answered, asked in rows:
            counts[source] = (int(answered), int(asked))
        return counts

    # The answer list ---------------------------------------------------------------------------

    def answers(self) -> tuple[str, ...]:
        row = self._db.execute("SELECT value FROM settings WHERE key = 'answers'").fetchone()
        return DEFAULT_ANSWERS if row is None else tuple(json.loads(self._o(row[0]) or "[]"))

    def setting(self, key: str) -> str | None:
        row = self._db.execute("SELECT value FROM settings WHERE key = ?", (key,)).fetchone()
        return None if row is None else self._o(row[0])

    def set_setting(self, key: str, value: str) -> None:
        self._db.execute(
            "INSERT INTO settings (key, value) VALUES (?, ?)"
            " ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            (key, self._s(value)),
        )

    def set_answers(self, answers: Sequence[str]) -> None:
        self._db.execute(
            "INSERT INTO settings (key, value) VALUES ('answers', ?)"
            " ON CONFLICT(key) DO UPDATE SET value = excluded.value",
            (self._s(json.dumps(list(answers))),),
        )

    # Interpreters (006) ------------------------------------------------------------------------

    def add_score(
        self,
        checkin: int,
        *,
        interpreter: str,
        version: int,
        score: float | None,
        fired: bool,
        after_insight: bool = False,
    ) -> None:
        self._db.execute(
            "INSERT OR REPLACE INTO scores VALUES (?, ?, ?, ?, ?, ?)",
            (
                checkin,
                interpreter,
                version,
                self._v.seal_float(score),
                int(fired),
                int(after_insight),
            ),
        )

    def score_rows(self) -> list[tuple[str, float | None, bool, bool]]:
        """Every stored score: (interpreter, score, fired, after_insight), in insert order."""
        rows = self._db.execute(
            "SELECT interpreter, score, fired, after_insight FROM scores ORDER BY rowid"
        )
        return [(str(i), self._v.open_float(sc), bool(f), bool(a)) for i, sc, f, a in rows]

    def scored(self, interpreter: str) -> list[Scored]:
        """Answered random check-ins with a score, in time order: what an evaluation reads.

        Check-ins of another source, without a score, or asked soon after an insight was shown
        are left out (constitution V; 006 decisions 6 and 9).
        """
        rows = self._db.execute(
            "SELECT c.asked_t, s.score, c.answer FROM scores s JOIN checkins c ON c.id = s.checkin"
            " WHERE s.interpreter = ? AND c.source = 'random' AND c.answer IS NOT NULL"
            " AND s.score IS NOT NULL AND s.after_insight = 0 ORDER BY c.asked_t",
            (interpreter,),
        )
        out: list[Scored] = []
        for t, score, answer in rows:
            value = self._v.open_float(score)
            if value is not None:
                out.append(Scored(float(t), value, self._o(answer) or ""))
        return out

    def interpreter(self, id_: str) -> InterpreterState:
        row = self._db.execute(
            "SELECT state, last_look, early FROM interpreters WHERE id = ?", (id_,)
        ).fetchone()
        if row is None:
            return InterpreterState(id_, "shadow", 0, False)
        return InterpreterState(id_, row[0], int(row[1]), bool(row[2]))

    def set_interpreter(self, state: InterpreterState) -> None:
        self._db.execute(
            "INSERT INTO interpreters (id, state, last_look, early) VALUES (?, ?, ?, ?)"
            " ON CONFLICT(id) DO UPDATE SET state = excluded.state,"
            " last_look = excluded.last_look, early = excluded.early",
            (state.id, state.state, state.last_look, int(state.early)),
        )

    # Journal, observations, context (008) -----------------------------------------------------

    def observation_started(self, session: int, *, series: str, direction: str, t: float) -> int:
        cur = self._db.execute(
            "INSERT INTO observations (session, series, direction, start_t) VALUES (?, ?, ?, ?)",
            (session, self._s(series), direction, t),
        )
        return int(cur.lastrowid or 0)

    def observation_ended(self, session: int, *, series: str, t: float) -> None:
        rows = self._db.execute(
            "SELECT id, series FROM observations WHERE session = ? AND end_t IS NULL", (session,)
        ).fetchall()
        for id_, sealed in rows:
            if self._o(sealed) == series:
                self._db.execute("UPDATE observations SET end_t = ? WHERE id = ?", (t, id_))

    def observations(self, *, since: float = 0.0, session: int | None = None) -> list[Observed]:
        query = (
            "SELECT session, series, direction, start_t, end_t FROM observations WHERE start_t >= ?"
        )
        args: tuple[float | int, ...] = (since,)
        if session is not None:
            query, args = query + " AND session = ?", (since, session)
        rows = self._db.execute(query + " ORDER BY start_t", args)
        return [Observed(int(a), self._o(b) or "", str(c), float(d), e) for a, b, c, d, e in rows]

    def note(
        self, *, t: float, text: str, tags: Sequence[str] = (), session: int | None = None
    ) -> int:
        cur = self._db.execute(
            "INSERT INTO journal (session, t, text, tags) VALUES (?, ?, ?, ?)",
            (session, t, self._s(text), self._s(json.dumps(list(tags)))),
        )
        return int(cur.lastrowid or 0)

    def notes(self, *, since: float = 0.0, until: float = float("inf")) -> list[Note]:
        rows = self._db.execute(
            "SELECT session, t, text, tags FROM journal WHERE t >= ? AND t <= ? ORDER BY t",
            (since, until if until != float("inf") else 1e18),
        )
        return [
            Note(s, float(t), self._o(x) or "", tuple(json.loads(self._o(g) or "[]")))
            for s, t, x, g in rows
        ]

    def add_context(self, *, start: float, end: float, tag: str, label: str, source: str) -> bool:
        """A time window with a tag; False when the same window was imported before."""
        cur = self._db.execute(
            "INSERT OR IGNORE INTO context (start_t, end_t, tag, label, source, fp)"
            " VALUES (?, ?, ?, ?, ?, ?)",
            (start, end, self._s(tag), self._s(label), source, self._v.fingerprint(tag, label)),
        )
        return cur.rowcount > 0

    def context(self, *, since: float = 0.0, until: float = 1e18) -> list[Context]:
        rows = self._db.execute(
            "SELECT start_t, end_t, tag, label FROM context WHERE end_t >= ? AND start_t <= ?"
            " ORDER BY start_t",
            (since, until),
        )
        return [
            Context(float(a), float(b), self._o(c) or "", self._o(d) or "") for a, b, c, d in rows
        ]

    # Minutes for the usual range (015 decision 17) ---------------------------------------------

    def add_minute(self, session: int, minute: Minute) -> None:
        self._db.execute(
            'INSERT INTO minutes (session, t, n_good, "values") VALUES (?, ?, ?, ?)',
            (session, minute.t, minute.n_good, self._s(json.dumps(dict(minute.values)))),
        )

    def _minute_rows(self, query: str, args: tuple[int, ...]) -> list[tuple[int, Minute]]:
        out: list[tuple[int, Minute]] = []
        for sess, t, n, values in self._db.execute(query, args):
            parsed: dict[str, float] = json.loads(self._o(values) or "{}")
            out.append((int(sess), Minute(t=float(t), n_good=int(n), values=parsed)))
        return out

    def minutes(self, session: int) -> list[Minute]:
        rows = self._minute_rows(
            'SELECT session, t, n_good, "values" FROM minutes WHERE session = ? ORDER BY t',
            (session,),
        )
        return [m for _, m in rows]

    def minutes_by_session(self, *, exclude: int | None = None) -> list[list[Minute]]:
        """Every session's minutes, oldest first; `exclude` leaves one out (the open one)."""
        rows = self._minute_rows(
            'SELECT m.session, m.t, m.n_good, m."values" FROM minutes m'
            " JOIN sessions s ON s.id = m.session WHERE m.session != ?"
            " ORDER BY s.started_t, m.t",
            (-1 if exclude is None else exclude,),
        )
        grouped: dict[int, list[Minute]] = {}
        for sess, m in rows:
            grouped.setdefault(sess, []).append(m)
        return list(grouped.values())

    def sessions_full(self) -> list[tuple[int, float, float | None, str | None]]:
        """Every session: (id, started_t, ended_t, recording folder name)."""
        rows = self._db.execute(
            "SELECT id, started_t, ended_t, recording FROM sessions ORDER BY started_t"
        )
        return [(int(i), float(a), b, r) for i, a, b, r in rows]

    def sessions(self, *, since: float = 0.0) -> list[tuple[int, float, float | None]]:
        rows = self._db.execute(
            "SELECT id, started_t, ended_t FROM sessions WHERE started_t >= ? ORDER BY started_t",
            (since,),
        )
        return [(int(i), float(a), b) for i, a, b in rows]


@dataclass(frozen=True)
class Observed:
    session: int
    series: str
    direction: str
    start: float
    end: float | None


@dataclass(frozen=True)
class Note:
    session: int | None
    t: float
    text: str
    tags: tuple[str, ...]


@dataclass(frozen=True)
class Context:
    start: float
    end: float
    tag: str
    label: str


@dataclass(frozen=True)
class Scored:
    asked_t: float
    score: float
    answer: str


@dataclass(frozen=True)
class InterpreterState:
    id: str
    state: str  # "shadow" | "promoted"
    last_look: int
    early: bool  # early feedback switched on for it
