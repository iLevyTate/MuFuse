# 015 stage 1: data home, encryption, Delete everything, export — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Everything the app keeps lives in one data folder, is sealed with a key held in the OS credential store, can be exported in plain form, and goes in one action (`mufuse forget --all` or the engine's `forget` command).

**Architecture:** A new `mufuse.security` package: `keystore` (the 256-bit key in `keyring`, swappable backend for tests), `vault` (AES-256-GCM seal/open plus a keyed fingerprint), `forget` and `export`. A new `mufuse.paths` names every folder. `Store` seals every personal column (ids, times and fixed codes stay plain) and migrates an old plain database once. `SessionWriter` seals each appended chunk as a length-prefixed record bound to its session, stream and index; `load_session` opens both plain and sealed sessions. `serve` records into the data home with a vault.

**Tech Stack:** Python 3.13+, `cryptography` (AESGCM), `keyring`, SQLite, numpy, typer, pytest.

Spec: `specs/015-brain-monitor/README.md`, decisions 1–8.

---

## File structure

- Create `src/mufuse/paths.py`: data, recordings, models, state, log and config folders.
- Create `src/mufuse/security/__init__.py` (empty), `keystore.py`, `vault.py`, `forget.py`, `export.py`.
- Modify `src/mufuse/companion/store.py`: sealed columns, migration to `user_version` 2, context fingerprint, `score_rows()`.
- Modify `src/mufuse/recording/writer.py`, `reader.py`: sealed chunks and lines.
- Modify `src/mufuse/companion/serve.py`: `vault` field, `forget` command, `forget_requested`.
- Modify `src/mufuse/cli.py`: `serve` records into the data home with the vault and forgets on request; new `forget` and `export` commands.
- Modify `tests/conftest.py`: an in-memory key for every test.
- Modify `tests/integration/test_observe_serve.py`: read scores through `score_rows()`.
- Tests: `tests/unit/test_vault.py`, `test_keystore.py`, `test_store_sealed.py`, `test_recording_sealed.py`, `test_forget.py`, `test_export.py`, `tests/integration/test_serve_forget.py`.
- Modify `pyproject.toml`/`uv.lock`: add `cryptography`, `keyring`.

---

### Task 1: dependencies and folders

**Files:** Modify `pyproject.toml`; Create `src/mufuse/paths.py`, `tests/unit/test_paths.py`

- [ ] **Step 1:** `uv add "cryptography>=46" "keyring>=25"` (writes `pyproject.toml` and `uv.lock`).
- [ ] **Step 2: failing test** `tests/unit/test_paths.py`:

```python
from mufuse import paths


def test_recordings_and_models_live_in_the_data_home() -> None:
    assert paths.recordings_home().parent == paths.data_home()
    assert paths.models_home().parent == paths.data_home()


def test_every_folder_is_named_for_mufuse() -> None:
    for folder in paths.all_homes():
        assert "mufuse" in str(folder).lower()
```

- [ ] **Step 3:** run `uv run pytest tests/unit/test_paths.py -q` → FAIL (no module).
- [ ] **Step 4: implement** `src/mufuse/paths.py`:

```python
"""Where MuFuse keeps things on this computer (015 decision 1)."""

from __future__ import annotations

from pathlib import Path

from platformdirs import user_config_path, user_data_path, user_log_path, user_state_path

APP = "mufuse"


def data_home() -> Path:
    """Recordings, the store, models: `%LOCALAPPDATA%\\mufuse` on Windows."""
    return user_data_path(APP, appauthor=False)


def recordings_home() -> Path:
    return data_home() / "recordings"


def models_home() -> Path:
    return data_home() / "Models"


def state_home() -> Path:
    return user_state_path(APP, appauthor=False)


def log_home() -> Path:
    return user_log_path(APP, appauthor=False)


def config_home() -> Path:
    return user_config_path(APP, appauthor=False)


def all_homes() -> list[Path]:
    """Every folder MuFuse writes, once each (on Windows several are the same folder)."""
    out: list[Path] = []
    for p in (data_home(), state_home(), log_home(), config_home()):
        if p not in out:
            out.append(p)
    return out
```

- [ ] **Step 5:** run the test → PASS. Commit `feat(015): paths for every MuFuse folder; cryptography and keyring`.

### Task 2: the key

**Files:** Create `src/mufuse/security/__init__.py`, `src/mufuse/security/keystore.py`, `tests/unit/test_keystore.py`

- [ ] **Step 1: failing tests** `tests/unit/test_keystore.py`:

```python
import base64

import pytest

from mufuse.security import keystore
from mufuse.security.keystore import MemoryBackend, NoKeyStoreError


def test_a_key_is_made_once_and_then_read_back() -> None:
    backend = MemoryBackend()
    keystore.use_backend(backend)
    first = keystore.load_or_create_key()
    assert len(first) == 32
    assert keystore.load_or_create_key() == first


def test_a_damaged_key_is_refused() -> None:
    backend = MemoryBackend()
    backend.set(base64.b64encode(b"short").decode())
    keystore.use_backend(backend)
    with pytest.raises(ValueError, match="32 bytes"):
        keystore.load_or_create_key()


def test_delete_says_whether_there_was_a_key() -> None:
    keystore.use_backend(MemoryBackend())
    keystore.load_or_create_key()
    assert keystore.delete_key() is True
    assert keystore.delete_key() is False


def test_no_credential_store_is_said_plainly(monkeypatch: pytest.MonkeyPatch) -> None:
    import keyring
    from keyring.backends import fail

    monkeypatch.setattr(keyring, "get_keyring", lambda: fail.Keyring())
    with pytest.raises(NoKeyStoreError, match="credential store"):
        keystore.KeyringBackend().get()
```

- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement** `src/mufuse/security/keystore.py`:

```python
"""The data key, kept in the operating system's credential store (015 decision 2).

A random 256-bit key made on first use. Windows keeps it in Credential Manager; the engine is the
only reader. Tests swap in `MemoryBackend` so they never touch the real store.
"""

from __future__ import annotations

import base64
import secrets
from typing import Protocol

SERVICE = "mufuse"
NAME = "data-key-1"
KEY_BYTES = 32


class NoKeyStoreError(RuntimeError):
    """This computer has no credential store to keep the key in."""


class KeyBackend(Protocol):
    def get(self) -> str | None: ...
    def set(self, value: str) -> None: ...
    def delete(self) -> bool: ...


class KeyringBackend:
    """The real one: `keyring`, which is Credential Manager on Windows."""

    def _keyring(self):  # noqa: ANN202 - the keyring module
        import keyring
        from keyring.backends import fail

        if isinstance(keyring.get_keyring(), fail.Keyring):
            raise NoKeyStoreError(
                "This computer has no credential store, so MuFuse cannot keep a key to encrypt"
                " your data."
            )
        return keyring

    def get(self) -> str | None:
        return self._keyring().get_password(SERVICE, NAME)

    def set(self, value: str) -> None:
        self._keyring().set_password(SERVICE, NAME, value)

    def delete(self) -> bool:
        from keyring.errors import PasswordDeleteError

        try:
            self._keyring().delete_password(SERVICE, NAME)
        except PasswordDeleteError:
            return False
        return True


class MemoryBackend:
    """A key held in memory, for tests."""

    def __init__(self) -> None:
        self.value: str | None = None

    def get(self) -> str | None:
        return self.value

    def set(self, value: str) -> None:
        self.value = value

    def delete(self) -> bool:
        had, self.value = self.value is not None, None
        return had


_backend: KeyBackend = KeyringBackend()


def use_backend(backend: KeyBackend) -> KeyBackend:
    """Swap the backend; returns the one it replaced."""
    global _backend
    previous, _backend = _backend, backend
    return previous


def load_or_create_key() -> bytes:
    stored = _backend.get()
    if stored is None:
        key = secrets.token_bytes(KEY_BYTES)
        _backend.set(base64.b64encode(key).decode("ascii"))
        return key
    key = base64.b64decode(stored)
    if len(key) != KEY_BYTES:
        raise ValueError(f"the stored key is {len(key)} bytes, not {KEY_BYTES} bytes")
    return key


def delete_key() -> bool:
    return _backend.delete()
```

- [ ] **Step 4:** run → PASS (add `# pyright: ignore[...]` on the keyring lines only if pyright strict flags missing stubs). Commit `feat(015): the data key in the credential store`.

### Task 3: the vault

**Files:** Create `src/mufuse/security/vault.py`, `tests/unit/test_vault.py`; Modify `tests/conftest.py`

- [ ] **Step 1: failing tests** `tests/unit/test_vault.py`:

```python
import secrets

import pytest

from mufuse.security.vault import MAGIC, SealError, Vault


def _vault() -> Vault:
    return Vault(secrets.token_bytes(32))


def test_round_trip_and_every_seal_differs() -> None:
    v = _vault()
    a, b = v.seal(b"hello", b"ctx"), v.seal(b"hello", b"ctx")
    assert a != b and a.startswith(MAGIC)
    assert v.open(a, b"ctx") == b"hello"


@pytest.mark.parametrize("change", ["aad", "byte", "key"])
def test_anything_changed_fails_loudly(change: str) -> None:
    v = _vault()
    sealed = v.seal(b"hello", b"ctx")
    with pytest.raises(SealError):
        if change == "aad":
            v.open(sealed, b"other")
        elif change == "byte":
            v.open(sealed[:-1] + bytes([sealed[-1] ^ 1]), b"ctx")
        else:
            _vault().open(sealed, b"ctx")


def test_text_and_numbers() -> None:
    v = _vault()
    assert v.open_text(v.seal_text("ok")) == "ok"
    assert v.seal_text(None) is None and v.open_text(None) is None
    assert v.open_text("written before sealing") == "written before sealing"
    assert v.open_float(v.seal_float(1.5)) == 1.5
    assert v.seal_float(None) is None and v.open_float(None) is None
    assert v.open_float(2.0) == 2.0


def test_not_sealed_bytes_are_refused() -> None:
    with pytest.raises(SealError, match="not a sealed value"):
        _vault().open(b"plain")


def test_fingerprint_is_stable_and_keyed() -> None:
    v = _vault()
    assert v.fingerprint("a", "b") == v.fingerprint("a", "b")
    assert v.fingerprint("a", "b") != v.fingerprint("ab", "")
    assert v.fingerprint("a", "b") != _vault().fingerprint("a", "b")


def test_a_key_must_be_32_bytes() -> None:
    with pytest.raises(ValueError, match="32"):
        Vault(b"short")
```

- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement** `src/mufuse/security/vault.py`:

```python
"""Seal and open values with AES-256-GCM (015 decisions 3-4).

A sealed value is `MF1` + a 12-byte random nonce + ciphertext and tag. Associated data binds a
value to where it belongs (a recording chunk to its session, stream and index), so it cannot be
moved. `fingerprint` is a keyed hash for the few places that must find equal values.
"""

from __future__ import annotations

import hashlib
import hmac
import os
import struct

from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

from mufuse.security.keystore import load_or_create_key

MAGIC = b"MF1"
_NONCE = 12
_TAG = 16


class SealError(ValueError):
    """A sealed value that cannot be opened: wrong key, changed bytes, or not sealed at all."""


class Vault:
    def __init__(self, key: bytes) -> None:
        if len(key) != 32:
            raise ValueError(f"a key is 32 bytes, not {len(key)}")
        self._aead = AESGCM(key)
        self._fp_key = hmac.new(key, b"mufuse fingerprint 1", hashlib.sha256).digest()

    def seal(self, data: bytes, aad: bytes = b"") -> bytes:
        nonce = os.urandom(_NONCE)
        return MAGIC + nonce + self._aead.encrypt(nonce, data, aad)

    def open(self, sealed: bytes, aad: bytes = b"") -> bytes:
        if not sealed.startswith(MAGIC) or len(sealed) < len(MAGIC) + _NONCE + _TAG:
            raise SealError("not a sealed value")
        nonce = sealed[len(MAGIC) : len(MAGIC) + _NONCE]
        try:
            return self._aead.decrypt(nonce, sealed[len(MAGIC) + _NONCE :], aad)
        except InvalidTag as exc:
            raise SealError("cannot open: the key is wrong or the data was changed") from exc

    def seal_text(self, text: str | None) -> bytes | None:
        return None if text is None else self.seal(text.encode("utf-8"))

    def open_text(self, value: object) -> str | None:
        """Opens a sealed value; None and plain text (written before sealing) pass through."""
        if value is None or isinstance(value, str):
            return value
        if not isinstance(value, bytes):
            raise SealError(f"not a sealed value: {type(value).__name__}")
        return self.open(value).decode("utf-8")

    def seal_float(self, x: float | None) -> bytes | None:
        return None if x is None else self.seal(struct.pack("<d", x))

    def open_float(self, value: object) -> float | None:
        if value is None:
            return None
        if isinstance(value, int | float):
            return float(value)
        if not isinstance(value, bytes):
            raise SealError(f"not a sealed value: {type(value).__name__}")
        return float(struct.unpack("<d", self.open(value))[0])

    def fingerprint(self, *parts: str) -> str:
        joined = "\x1f".join(parts).encode("utf-8")
        return hmac.new(self._fp_key, joined, hashlib.sha256).hexdigest()


_default: Vault | None = None


def default_vault() -> Vault:
    """The vault for this computer's key, made on first use."""
    global _default
    if _default is None:
        _default = Vault(load_or_create_key())
    return _default


def reset_default() -> None:
    global _default
    _default = None
```

- [ ] **Step 4: conftest** — add to `tests/conftest.py` after the other autouse fixtures:

```python
@pytest.fixture(autouse=True)
def _memory_key():
    """Every test gets its own in-memory data key; the real credential store is never touched."""
    from mufuse.security import keystore, vault

    previous = keystore.use_backend(keystore.MemoryBackend())
    vault.reset_default()
    yield
    keystore.use_backend(previous)
    vault.reset_default()
```

- [ ] **Step 5:** run `uv run pytest tests/unit/test_vault.py tests/unit/test_keystore.py -q` → PASS. Commit `feat(015): the vault (AES-256-GCM seal, open, fingerprint)`.

### Task 4: the store seals personal columns

**Files:** Modify `src/mufuse/companion/store.py`; Create `tests/unit/test_store_sealed.py`; Modify `tests/integration/test_observe_serve.py`

- [ ] **Step 1: failing tests** `tests/unit/test_store_sealed.py`:

```python
import sqlite3
from pathlib import Path

import pytest

from mufuse.companion.store import Store
from mufuse.security.vault import MAGIC, SealError, Vault, default_vault


def _raw(path: Path, sql: str) -> list[tuple[object, ...]]:
    db = sqlite3.connect(path)
    try:
        return db.execute(sql).fetchall()
    finally:
        db.close()


def test_personal_columns_are_sealed_on_disk_and_open_through_the_store(tmp_path: Path) -> None:
    path = tmp_path / "m.db"
    s = Store(path)
    sess = s.start_session(t=1.0)
    c = s.ask(sess, t=2.0, source="random", order=["planning", "worry"])
    s.answer(c, t=3.0, answer="worry", text="the deadline")
    s.mark(sess, t=4.0, label="coffee", source="app")
    s.note(t=5.0, text="slept badly", tags=["sleep"], session=sess)
    s.observation_started(sess, series="alpha_share", direction="higher", t=6.0)
    s.add_score(c, interpreter="attention_drift", version=1, score=1.5, fired=True)
    s.set_setting("cloud", "off")
    s.close()

    for value, in _raw(path, "SELECT answer FROM checkins") + _raw(path, "SELECT label FROM marks") \
            + _raw(path, "SELECT text FROM journal") + _raw(path, "SELECT series FROM observations") \
            + _raw(path, "SELECT score FROM scores") + _raw(path, "SELECT value FROM settings"):
        assert isinstance(value, bytes) and value.startswith(MAGIC)
    assert _raw(path, "SELECT source FROM checkins") == [("random",)]  # fixed codes stay plain

    s = Store(path)
    (row,) = s.checkins(sess)
    assert (row.answer, row.text, row.order) == ("worry", "the deadline", ("planning", "worry"))
    assert [m.label for m in s.marks(sess)] == ["coffee"]
    assert [(n.text, n.tags) for n in s.notes()] == [("slept badly", ("sleep",))]
    assert [o.series for o in s.observations()] == ["alpha_share"]
    assert s.score_rows() == [("attention_drift", 1.5, True, False)]
    assert s.setting("cloud") == "off"
    s.observation_ended(sess, series="alpha_share", t=9.0)
    assert s.observations()[0].end == 9.0


def test_context_windows_are_imported_once(tmp_path: Path) -> None:
    s = Store(tmp_path / "m.db")
    assert s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics") is True
    assert s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics") is False
    assert [c.label for c in s.context()] == ["standup"]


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
        CREATE TABLE context (id INTEGER PRIMARY KEY, start_t REAL NOT NULL, end_t REAL NOT NULL,
            tag TEXT NOT NULL, label TEXT NOT NULL, source TEXT NOT NULL,
            UNIQUE (start_t, end_t, tag, label, source));
        INSERT INTO sessions VALUES (1, 1.0, NULL, NULL);
        INSERT INTO checkins VALUES (1, 1, 2.0, 'random', '["worry"]', 'worry', NULL, 3.0, 3.0);
        INSERT INTO context VALUES (1, 1.0, 2.0, 'meeting', 'standup', 'ics');
        """
    )
    db.close()
    s = Store(path)
    assert s.checkins()[0].answer == "worry"
    assert s.add_context(start=1, end=2, tag="meeting", label="standup", source="ics") is False
    s.close()
    ((answer,),) = _raw(path, "SELECT answer FROM checkins")
    assert isinstance(answer, bytes)
    assert _raw(path, "PRAGMA user_version") == [(2,)]


def test_another_key_cannot_read_the_store(tmp_path: Path) -> None:
    path = tmp_path / "m.db"
    s = Store(path)
    s.mark(s.start_session(t=1.0), t=2.0, label="x", source="app")
    s.close()
    other = Store(path, vault=Vault(b"\x01" * 32))
    with pytest.raises(SealError):
        other.marks(1)
    assert default_vault() is not other._v  # pyright: ignore[reportPrivateUsage]
```

- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement** in `store.py`:
  - imports: `from mufuse.security.vault import Vault, default_vault`.
  - after `_SCHEMA`: 

```python
SCHEMA_VERSION = 2
# Every column that holds something personal; ids, times and fixed codes stay plain so queries
# work (015 decision 4).
SEALED: dict[str, tuple[str, ...]] = {
    "checkins": ("shown_order", "answer", "text"),
    "marks": ("label",),
    "settings": ("value",),
    "scores": ("score",),
    "observations": ("series",),
    "journal": ("text", "tags"),
    "context": ("tag", "label"),
}
```

  - `__init__(self, path: Path | None = None, *, vault: Vault | None = None)`: set `self._v = vault or default_vault()` before connecting; after `executescript`, call `self._migrate()`.
  - add:

```python
    def _migrate(self) -> None:
        """Seal a database written before 015, once; give context its fingerprint column."""
        (version,) = self._db.execute("PRAGMA user_version").fetchone()
        if version >= SCHEMA_VERSION:
            return
        self._db.execute("BEGIN")
        try:
            cols = {r[1] for r in self._db.execute("PRAGMA table_info(context)")}
            if "fp" not in cols:
                self._db.execute("ALTER TABLE context ADD COLUMN fp TEXT NOT NULL DEFAULT ''")
            for table, columns in SEALED.items():
                for column in columns:
                    rows = self._db.execute(
                        f"SELECT rowid, {column} FROM {table}"  # noqa: S608 - names from SEALED
                        f" WHERE typeof({column}) IN ('text', 'real', 'integer')"
                    ).fetchall()
                    for rowid, value in rows:
                        sealed = (
                            self._v.seal_float(float(value))
                            if table == "scores"
                            else self._v.seal_text(str(value))
                        )
                        self._db.execute(
                            f"UPDATE {table} SET {column} = ? WHERE rowid = ?",  # noqa: S608
                            (sealed, rowid),
                        )
            for rowid, tag, label in self._db.execute(
                "SELECT rowid, tag, label FROM context WHERE fp = ''"
            ).fetchall():
                fp = self._v.fingerprint(self._o(tag) or "", self._o(label) or "")
                self._db.execute("UPDATE context SET fp = ? WHERE rowid = ?", (fp, rowid))
            self._db.execute(
                "CREATE UNIQUE INDEX IF NOT EXISTS context_once ON context(start_t, end_t, source, fp)"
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
```

  - change each method to seal on write and open on read:
    - `mark`: `(session, t, self._s(label), source)`; `marks`: `Mark(float(t), self._o(label) or "", str(source))`.
    - `ask`: `self._s(json.dumps(list(order)))`.
    - `answer`: `(self._s(answer), self._s(text), t, t, checkin)`.
    - `checkins`: `tuple(json.loads(self._o(order) or "[]"))`, `self._o(answer)`, `self._o(text)`.
    - `answers`: `json.loads(self._o(row[0]) or "[]")`; `setting`: `self._o(row[0])`; `set_setting`/`set_answers`: seal the value.
    - `add_score`: `self._v.seal_float(score)`; `scored`: open with `self._v.open_float(score)` and `self._o(answer)`; filter out None scores after opening.
    - new:

```python
    def score_rows(self) -> list[tuple[str, float | None, bool, bool]]:
        """Every stored score: (interpreter, score, fired, after_insight), in insert order."""
        rows = self._db.execute(
            "SELECT interpreter, score, fired, after_insight FROM scores ORDER BY rowid"
        )
        return [(str(i), self._v.open_float(s), bool(f), bool(a)) for i, s, f, a in rows]
```

    - `observation_started`: seal `series`. `observation_ended`:

```python
    def observation_ended(self, session: int, *, series: str, t: float) -> None:
        rows = self._db.execute(
            "SELECT id, series FROM observations WHERE session = ? AND end_t IS NULL", (session,)
        ).fetchall()
        for id_, sealed in rows:
            if self._o(sealed) == series:
                self._db.execute("UPDATE observations SET end_t = ? WHERE id = ?", (t, id_))
```

    - `observations`: `Observed(int(a), self._o(b) or "", str(c), float(d), e)`.
    - `note`: seal `text` and `json.dumps(list(tags))`; `notes`: open both.
    - `add_context`:

```python
        cur = self._db.execute(
            "INSERT OR IGNORE INTO context (start_t, end_t, tag, label, source, fp)"
            " VALUES (?, ?, ?, ?, ?, ?)",
            (start, end, self._s(tag), self._s(label), source, self._v.fingerprint(tag, label)),
        )
```

    - `context`: open tag and label.
- [ ] **Step 4: update** `tests/integration/test_observe_serve.py`: replace the two `_db` reads with `engine.store.score_rows()` — `assert [(i, s, f) for i, s, f, _ in engine.store.score_rows()] == [("attention_drift", 1.5, True)]` and `((*_, after),) = engine.store.score_rows(); assert after is True`.
- [ ] **Step 5:** run `uv run pytest tests -m "not hardware" -q` → all PASS. Commit `feat(015): the store seals personal columns and migrates old databases`.

### Task 5: sealed recordings

**Files:** Modify `src/mufuse/recording/writer.py`, `src/mufuse/recording/reader.py`; Create `tests/unit/test_recording_sealed.py`

- [ ] **Step 1: failing tests** `tests/unit/test_recording_sealed.py`:

```python
import struct
from pathlib import Path

import numpy as np
import pytest

from mufuse.acquisition.athena import ATHENA_STREAMS
from mufuse.acquisition.types import Chunk, DeviceInfo, StreamKind
from mufuse.recording.format import Marker
from mufuse.recording.reader import load_session
from mufuse.recording.writer import SessionWriter
from mufuse.security.vault import SealError, Vault, default_vault

DEVICE = DeviceInfo(name="sim", address="00", firmware=None, serial=None, preset="p1041")
EEG = {StreamKind.EEG: ATHENA_STREAMS[StreamKind.EEG]}


def _chunk(t0: float, n: int = 8) -> Chunk:
    width = len(EEG[StreamKind.EEG].channel_names)
    ts = t0 + np.arange(n) / 256.0
    return Chunk(StreamKind.EEG, ts, np.full((n, width), 7.25))


def _write(root: Path, vault: Vault | None, chunks: int = 3) -> Path:
    w = SessionWriter.create(root, DEVICE, EEG, clock=lambda: 1_700_000_000.0, vault=vault)
    for i in range(chunks):
        w.write([_chunk(float(i))])
    w.add_marker(Marker(t=1.0, kind="moment", label="coffee", source="app"))
    w.finalize()
    return w.session_dir


def test_a_sealed_session_reads_back_the_same_as_a_plain_one(tmp_path: Path) -> None:
    plain = load_session(_write(tmp_path / "p", None))
    sealed_dir = _write(tmp_path / "s", default_vault())
    raw = (sealed_dir / "eeg.f64").read_bytes()
    assert struct.pack("<d", 7.25) not in raw
    assert b"coffee" not in (sealed_dir / "markers.jsonl").read_bytes()
    sealed = load_session(sealed_dir)
    for kind, (ts, data) in plain.streams.items():
        np.testing.assert_array_equal(sealed.streams[kind][0], ts)
        np.testing.assert_array_equal(sealed.streams[kind][1], data)
    assert sealed.markers == plain.markers
    assert sealed.manifest["encryption"]["alg"] == "AES-256-GCM"


def test_a_cut_last_chunk_loses_only_that_chunk(tmp_path: Path) -> None:
    d = _write(tmp_path, default_vault(), chunks=3)
    f = d / "eeg.f64"
    f.write_bytes(f.read_bytes()[:-5])
    ts, _ = load_session(d).streams[StreamKind.EEG]
    assert len(ts) == 16


def test_swapped_chunks_are_refused(tmp_path: Path) -> None:
    d = _write(tmp_path, default_vault(), chunks=2)
    raw = (d / "eeg.f64").read_bytes()
    (n,) = struct.unpack("<I", raw[:4])
    first, second = raw[: 4 + n], raw[4 + n :]
    (d / "eeg.f64").write_bytes(second + first)
    with pytest.raises(SealError):
        load_session(d)
```

(`DeviceInfo` and `Chunk` argument names: check `src/mufuse/acquisition/types.py` and match them.)

- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement.** In `writer.py`: add `vault: Vault | None = None` to `__init__` and `create`; in `create`, when a vault is given set `manifest["encryption"] = {"alg": "AES-256-GCM", "key": NAME, "records": "u32le length + sealed chunk"}`; keep `self._chunks = dict.fromkeys(streams, 0)` and `self._lines = dict.fromkeys(("markers", "gaps", "reconnects"), 0)`. In `write`:

```python
            payload = rows.tobytes()
            if self._vault is not None:
                n = self._chunks[chunk.kind]
                aad = f"{self._manifest['session_id']}/{chunk.kind.value}/{n}".encode()
                blob = self._vault.seal(payload, aad)
                payload = struct.pack("<I", len(blob)) + blob
                self._chunks[chunk.kind] = n + 1
            fh.write(payload)
```

and in `_append_jsonl`:

```python
        line = json.dumps(record)
        if self._vault is not None:
            i = self._lines[name]
            aad = f"{self._manifest['session_id']}/{name}/{i}".encode()
            line = base64.b64encode(self._vault.seal(line.encode(), aad)).decode("ascii")
            self._lines[name] = i + 1
        fh.write(line + "\n")
```

  In `reader.py`: `load_session(path, vault: Vault | None = None)`; if `"encryption" in manifest`, `vault = vault or default_vault()` and read each stream with:

```python
def _open_records(data: bytes, vault: Vault, prefix: str) -> bytes:
    out, pos, i = bytearray(), 0, 0
    while pos + 4 <= len(data):
        (n,) = struct.unpack_from("<I", data, pos)
        if pos + 4 + n > len(data):
            break  # the last chunk was cut by a crash
        out += vault.open(data[pos + 4 : pos + 4 + n], f"{prefix}/{i}".encode())
        pos, i = pos + 4 + n, i + 1
    return bytes(out)
```

  with `prefix = f"{manifest['session_id']}/{kind_name}"`, then `np.frombuffer(..., dtype="<f8")`; JSONL lines: `_read_jsonl(path, vault, f"{sid}/{name}")` decodes base64 and opens each line with index `i`, and stops at a line that is not valid base64 or fails only if it is the last line (a torn write); a bad line in the middle raises `SealError`.
- [ ] **Step 4:** run the new tests and `tests -m "not hardware"` → PASS. Commit `feat(015): sealed recordings, one record per appended chunk`.

### Task 6: serve records sealed into the data home; the forget command

**Files:** Modify `src/mufuse/companion/serve.py`, `src/mufuse/cli.py`; Create `tests/integration/test_serve_forget.py`

- [ ] **Step 1: failing test** `tests/integration/test_serve_forget.py`: build an `Engine` the same way `tests/integration/test_observe_serve.py::_engine` does but with `out=tmp_path`, `vault=default_vault()`; step it for 3 simulated seconds; assert `engine.writer.session_dir / "manifest.json"` has `encryption`; assert `engine.command({"type": "forget"})["type"] == "ok"` and `engine.forget_requested is True`.
- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement.** `Engine` gains `vault: Vault | None = None` and `forget_requested: bool = False` (dataclass fields); `start()` passes `vault=self.vault` to `SessionWriter.create`; `command()` gains

```python
            if kind == "forget":
                self.forget_requested = True
                self.hub.publish(self._message("forgetting", t=now))
                return self._message("ok", t=now)
```

  In `cli.py` `serve`: `out` becomes `Path | None = None` (help "Recordings folder; default: the data folder"); `out = out or recordings_home()`; `Engine(..., vault=default_vault() if record else None)`; `_serve_loop` also stops when `engine.forget_requested`; after the `finally` block, `if engine.forget_requested: _forget_and_report()`.
- [ ] **Step 4:** run → PASS. Commit `feat(015): serve records sealed into the data folder; forget command`.

### Task 7: Delete everything

**Files:** Create `src/mufuse/security/forget.py`, `tests/unit/test_forget.py`; Modify `src/mufuse/cli.py`

- [ ] **Step 1: failing tests** `tests/unit/test_forget.py`:

```python
from pathlib import Path

import pytest

from mufuse import paths
from mufuse.security import forget, keystore


def _homes(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    data = tmp_path / "mufuse"
    for name, folder in {"data_home": data, "state_home": tmp_path / "state" / "mufuse",
                         "log_home": tmp_path / "log" / "mufuse", "config_home": data}.items():
        monkeypatch.setattr(paths, name, lambda folder=folder: folder)
    (data / "recordings" / "s1").mkdir(parents=True)
    (data / "recordings" / "s1" / "eeg.f64").write_bytes(b"x")
    (data / "mufuse.db").write_bytes(b"x")
    (data / "Models" / "llm").mkdir(parents=True)
    (data / "Models" / "llm" / "m.gguf").write_bytes(b"x")
    (tmp_path / "state" / "mufuse").mkdir(parents=True)
    (tmp_path / "state" / "mufuse" / "serve.json").write_text("{}")
    return data


def test_everything_goes_but_the_models_by_default(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = _homes(tmp_path, monkeypatch)
    keystore.load_or_create_key()
    removed = forget.forget_all()
    assert not (data / "recordings").exists() and not (data / "mufuse.db").exists()
    assert (data / "Models" / "llm" / "m.gguf").exists()
    assert not (tmp_path / "state" / "mufuse").exists()
    assert forget.KEY_LINE in [str(p) for p in removed]
    assert keystore.delete_key() is False  # already gone


def test_models_too_when_asked(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    data = _homes(tmp_path, monkeypatch)
    forget.forget_all(keep_models=False)
    assert not data.exists()
```

- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement** `src/mufuse/security/forget.py`:

```python
"""Delete everything (015 decision 5): every MuFuse folder, then the key.

Deleting the key is what makes any copy left behind (a backup, a file another program held open)
unreadable. Downloaded models hold nothing personal and are kept unless asked.
"""

from __future__ import annotations

import shutil
from pathlib import Path

from mufuse import paths
from mufuse.security import keystore, vault

KEY_LINE = "credential store: mufuse / data-key-1"


def forget_all(*, keep_models: bool = True) -> list[Path]:
    removed: list[Path] = []
    models = paths.models_home()
    for home in paths.all_homes():
        if not home.exists():
            continue
        for child in sorted(home.iterdir()):
            if keep_models and child == models:
                continue
            if child.is_dir():
                shutil.rmtree(child)
            else:
                child.unlink()
            removed.append(child)
        if not any(home.iterdir()):
            home.rmdir()
    if keystore.delete_key():
        removed.append(Path(KEY_LINE))
    vault.reset_default()
    return removed
```

  CLI command in `cli.py`:

```python
@app.command()
def forget(
    all_: Annotated[bool, typer.Option("--all", help="Everything MuFuse keeps on this computer")] = False,
    models: Annotated[bool, typer.Option(help="Downloaded models too")] = False,
    yes: Annotated[bool, typer.Option("--yes", help="Do not ask first")] = False,
) -> None:
    """Delete everything: recordings, check-ins, journal, chat, settings, logs and the key."""
    from mufuse.security.forget import forget_all

    if not all_:
        console.print("Say --all: MuFuse deletes everything at once.", markup=False)
        raise typer.Exit(EXIT_BAD_ARGS)
    if _engine_running():
        console.print("Close the desk strip (the engine is running) and try again.", markup=False)
        raise typer.Exit(EXIT_BAD_ARGS)
    if not yes and not typer.confirm(
        "Delete every recording, check-in, note, chat, setting and log, and the key? This cannot"
        " be undone."
    ):
        raise typer.Exit(0)
    for p in forget_all(keep_models=not models):
        console.print(f"removed {p}", markup=False, highlight=False)
```

  where `_engine_running()` reads `serve_file()` and returns True when the file exists and its `pid` is alive (`psutil` is not a dependency: use `os.kill(pid, 0)` in a `try` on POSIX and `ctypes.windll.kernel32.OpenProcess` on Windows; one helper, tested with the current pid and a dead one). Add `_forget_and_report()` used by `serve` (Task 6) that calls `forget_all()` and prints the same lines.
- [ ] **Step 4:** tests for the CLI with `typer.testing.CliRunner`: `forget` without `--all` exits non-zero; `forget --all --yes` with monkeypatched homes removes files. Run → PASS. Commit `feat(015): Delete everything (mufuse forget --all)`.

### Task 8: export

**Files:** Create `src/mufuse/security/export.py`, `tests/unit/test_export.py`; Modify `src/mufuse/cli.py`

- [ ] **Step 1: failing test** `tests/unit/test_export.py`: make a store with one session, a check-in answered "worry", a mark and a note; write a sealed recording (reuse `_write` from Task 5's test, copied in); call `export_all(dest, store, recordings_root)`; assert `dest/checkins.csv` contains `worry`, `dest/marks.csv` and `dest/journal.csv` exist, and `load_session(dest / "recordings" / <id>)` reads without a vault and its manifest has no `encryption` and its samples equal the sealed session's.
- [ ] **Step 2:** run → FAIL.
- [ ] **Step 3: implement** `export_all(dest: Path, store: Store, recordings: Path) -> list[Path]`: writes `sessions.csv`, `checkins.csv` (id, session, asked_t, source, answer, text, answered_t, closed_t), `marks.csv`, `observations.csv`, `journal.csv`, `context.csv` with `csv.writer`; for each folder in `recordings` with a `manifest.json`, `load_session` it and write `<kind>.f64` as plain `np.column_stack([ts, data]).astype("<f8").tobytes()`, the manifest without `encryption`, and the three JSONL files in plain form; return the written paths. CLI `export(dest: Path)` prints "These files are not encrypted." then the paths.
- [ ] **Step 4:** run → PASS. Commit `feat(015): export to plain CSV and raw samples`.

### Task 9: finish

- [ ] `uv run ruff format && uv run ruff check && uv run pyright && uv run pytest -m "not hardware" --cov --cov-fail-under=80` all clean.
- [ ] By hand: `uv run mufuse serve --source sim --duration 20` writes a sealed session under the data home; `uv run mufuse inspect <that folder>` reads it; `uv run mufuse export <tmp>` writes plain files; `uv run mufuse forget --all --yes` lists what went and leaves no `mufuse` folder (models kept) and no key.
- [ ] Update `specs/015-brain-monitor/README.md` Done list (stage 1) and decision 6 (features are remade from exported recordings with `mufuse features`); CLAUDE.md architecture line for `security/` and `paths.py`.
- [ ] Commit, push, open the PR, merge when CI (ubuntu + windows) is green.
