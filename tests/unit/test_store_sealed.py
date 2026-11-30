import sqlite3
from pathlib import Path

import pytest

from mufuse.companion.store import Store
from mufuse.security.vault import MAGIC, SealError, Vault


def _raw(path: Path, sql: str) -> list[tuple[object, ...]]:
    db = sqlite3.connect(path)
    try:
        return db.execute(sql).fetchall()
    finally:
        db.close()


def _fill(path: Path) -> int:
    s = Store(path)
    sess = s.start_session(t=1.0)
    c = s.ask(sess, t=2.0, source="random", order=["planning", "worry"])
    s.answer(c, t=3.0, answer="worry", text="the deadline")
    s.mark(sess, t=4.0, label="coffee", source="app")
    s.note(t=5.0, text="slept badly", tags=["sleep"], session=sess)
    s.observation_started(sess, series="alpha_share", direction="higher", t=6.0)
    s.add_score(c, interpreter="attention_drift", version=1, score=1.5, fired=True)
    s.set_setting("cloud", "off")
    s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics")
    s.close()
    return sess


@pytest.mark.parametrize(
    ("table", "column"),
    [
        ("checkins", "shown_order"),
        ("checkins", "answer"),
        ("checkins", "text"),
        ("marks", "label"),
        ("journal", "text"),
        ("journal", "tags"),
        ("observations", "series"),
        ("scores", "score"),
        ("settings", "value"),
        ("context", "tag"),
        ("context", "label"),
    ],
)
def test_personal_columns_are_sealed_on_disk(tmp_path: Path, table: str, column: str) -> None:
    path = tmp_path / "m.db"
    _fill(path)
    values = [v for (v,) in _raw(path, f"SELECT {column} FROM {table}")]
    assert values
    for value in values:
        assert isinstance(value, bytes)
        assert value.startswith(MAGIC)


def test_fixed_codes_and_times_stay_plain(tmp_path: Path) -> None:
    path = tmp_path / "m.db"
    _fill(path)
    assert _raw(path, "SELECT source, asked_t FROM checkins") == [("random", 2.0)]
    assert _raw(path, "SELECT direction FROM observations") == [("higher",)]


def test_everything_reads_back_through_the_store(tmp_path: Path) -> None:
    path = tmp_path / "m.db"
    sess = _fill(path)
    s = Store(path)
    (row,) = s.checkins(sess)
    assert (row.answer, row.text, row.order) == ("worry", "the deadline", ("planning", "worry"))
    assert [m.label for m in s.marks(sess)] == ["coffee"]
    assert [(n.text, n.tags) for n in s.notes()] == [("slept badly", ("sleep",))]
    assert [o.series for o in s.observations()] == ["alpha_share"]
    assert s.score_rows() == [("attention_drift", 1.5, True, False)]
    assert s.setting("cloud") == "off"
    assert [(c.tag, c.label) for c in s.context()] == [("meeting", "standup")]
    assert s.compliance()["random"] == (1, 1)
    s.observation_ended(sess, series="alpha_share", t=9.0)
    assert s.observations()[0].end == 9.0


def test_context_windows_are_imported_once(tmp_path: Path) -> None:
    s = Store(tmp_path / "m.db")
    assert s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics") is True
    assert s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics") is False
    assert s.add_context(start=1, end=2, tag="meeting", label="retro", source="ics") is True


def test_an_old_plain_database_is_sealed_once(tmp_path: Path) -> None:
    path = tmp_path / "old.db"
    db = sqlite3.connect(path)
    db.executescript(
        """
        CREATE TABLE sessions (id INTEGER PRIMARY KEY, started_t REAL NOT NULL, ended_t REAL,
            recording TEXT);
        CREATE TABLE checkins (id INTEGER PRIMARY KEY, session INTEGER NOT NULL, asked_t REAL
            NOT NULL, source TEXT NOT NULL, shown_order TEXT NOT NULL, answer TEXT, text TEXT,
            answered_t REAL, closed_t REAL);
        CREATE TABLE scores (checkin INTEGER NOT NULL, interpreter TEXT NOT NULL,
            version INTEGER NOT NULL, score REAL, fired INTEGER NOT NULL,
            after_insight INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (checkin, interpreter));
        CREATE TABLE context (id INTEGER PRIMARY KEY, start_t REAL NOT NULL, end_t REAL NOT NULL,
            tag TEXT NOT NULL, label TEXT NOT NULL, source TEXT NOT NULL,
            UNIQUE (start_t, end_t, tag, label, source));
        INSERT INTO sessions VALUES (1, 1.0, NULL, NULL);
        INSERT INTO checkins VALUES (1, 1, 2.0, 'random', '["worry"]', 'worry', NULL, 3.0, 3.0);
        INSERT INTO scores VALUES (1, 'attention_drift', 1, 0.5, 0, 0);
        INSERT INTO context VALUES (1, 1.0, 2.0, 'meeting', 'standup', 'ics');
        """
    )
    db.close()
    s = Store(path)
    assert s.checkins()[0].answer == "worry"
    assert s.score_rows() == [("attention_drift", 0.5, False, False)]
    assert s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics") is False
    s.close()
    ((answer,),) = _raw(path, "SELECT answer FROM checkins")
    assert isinstance(answer, bytes)
    assert _raw(path, "PRAGMA user_version") == [(2,)]
    Store(path).close()  # opening again changes nothing
    assert _raw(path, "SELECT answer FROM checkins") == [(answer,)]


def test_another_key_cannot_read_the_store(tmp_path: Path) -> None:
    path = tmp_path / "m.db"
    s = Store(path)
    s.mark(s.start_session(t=1.0), t=2.0, label="x", source="app")
    s.close()
    other = Store(path, vault=Vault(b"\x01" * 32))
    with pytest.raises(SealError):
        other.marks(1)
