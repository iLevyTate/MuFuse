import sqlite3
from pathlib import Path

from mufuse.companion.store import Store
from mufuse.features.usual import Minute
from mufuse.security.vault import MAGIC


def test_minutes_are_kept_sealed_and_read_back(tmp_path: Path) -> None:
    path = tmp_path / "m.db"
    s = Store(path)
    a = s.start_session(t=0.0)
    b = s.start_session(t=1000.0)
    s.add_minute(a, Minute(t=60.0, n_good=58, values={"alpha_share": 0.21, "hr_bpm": 62.0}))
    s.add_minute(a, Minute(t=120.0, n_good=60, values={"alpha_share": 0.25}))
    s.add_minute(b, Minute(t=1020.0, n_good=40, values={"hr_bpm": 70.0}))
    assert s.minutes(a) == [
        Minute(t=60.0, n_good=58, values={"alpha_share": 0.21, "hr_bpm": 62.0}),
        Minute(t=120.0, n_good=60, values={"alpha_share": 0.25}),
    ]
    assert [len(m) for m in s.minutes_by_session()] == [2, 1]
    assert [len(m) for m in s.minutes_by_session(exclude=b)] == [2]
    s.close()
    db = sqlite3.connect(path)
    ((raw,),) = db.execute('SELECT "values" FROM minutes LIMIT 1').fetchall()
    db.close()
    assert isinstance(raw, bytes)
    assert raw.startswith(MAGIC)
