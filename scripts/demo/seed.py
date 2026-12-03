"""Seed a demo data folder (024): a week of past sessions so "your usual" is ready, and today's
earlier sessions with notes, check-ins and marks so Look back's Day has something to show.

    MUFUSE_HOME=<empty folder> uv run python scripts/demo/seed.py [--lively]

Made-up numbers around the simulator's typical values; never run without MUFUSE_HOME, so the
person's own data is never touched.
"""

from __future__ import annotations

import math
import os
import random
import sys
from datetime import datetime, timedelta

from mufuse import paths
from mufuse.companion.store import Store
from mufuse.features.usual import Minute

# The simulator's resting wearer, measured (tests/data/serve_messages/features.json), with the
# usual set a little below it for alpha so Live has something to describe.
TYPICAL = {
    "theta_share": 0.25,
    "alpha_share": 0.15,
    "alpha_above": 0.2,  # 039: the compared alpha, log10 above the background slope
    "beta_share": 0.16,
    "delta_share": 0.38,
    "gamma_share": 0.04,
    "exponent": 1.5,
    "hr_bpm": 70.0,
    "rmssd_ms": 52.0,
    "blinks_per_min": 9.0,
    "ears_theta_share": 0.25,
    "ears_alpha_share": 0.16,
    "ears_beta_share": 0.15,
    "hbo_far": 0.0,
    "hbo_near": 0.0,
    "hbr_far": 0.0,
    "hbr_near": 0.0,
    "acc_g": 0.01,
    "gyro_dps": 0.5,
    "moving": 0.0,
    "eye_mark": 0.0,
    "tension_mark": 0.0,
    "battery_pct": 85.0,
}
# The lively wearer (032) swings alpha between about 10% and 50% of the signal; with
# `--lively` (043) the usual sits in the middle of its swings, so the brain map turns blue below it
# and orange above it as alpha comes and goes, instead of reading "higher" everywhere.
if "--lively" in sys.argv:
    TYPICAL.update({"alpha_share": 0.30, "theta_share": 0.18, "beta_share": 0.12})
    TYPICAL.update({"ears_alpha_share": 0.28, "ears_theta_share": 0.18, "ears_beta_share": 0.12})
for s in ("af7", "af8", "tp9", "tp10"):
    base = "ears" if s.startswith("tp") else ""
    for b in ("theta", "alpha", "beta"):
        TYPICAL[f"{s}_{b}_share"] = TYPICAL[f"{base + '_' if base else ''}{b}_share"]


def minute_values(rng: random.Random, i: int, *, drift: float = 0.0) -> dict[str, float]:
    out: dict[str, float] = {}
    for k, v in TYPICAL.items():
        if k in ("moving", "eye_mark", "tension_mark"):
            out[k] = 1.0 if rng.random() < 0.04 else 0.0
        elif k.startswith(("hbo", "hbr")):
            out[k] = 0.05 * math.sin(i / 6 + rng.random()) * (1 if k.startswith("hbo") else -0.4)
        elif k == "battery_pct":
            out[k] = max(20.0, v - i * 0.15)
        else:
            out[k] = v * (1 + rng.gauss(0, 0.06) + drift)
    return out


def session(store: Store, start: datetime, minutes: int, rng: random.Random, *, drift=None) -> int:
    t0 = start.timestamp()
    sid = store.start_session(t=t0)
    for i in range(minutes):
        d = drift(i) if drift else 0.0
        store.add_minute(
            sid,
            Minute(
                t=math.floor(t0 / 60 + i) * 60.0, n_good=55, values=minute_values(rng, i, drift=d)
            ),
        )
    store.end_session(sid, t=t0 + minutes * 60)
    return sid


def main() -> int:
    if not os.environ.get("MUFUSE_HOME"):
        print("Set MUFUSE_HOME to an empty folder first: the demo never touches real data.")
        return 2
    home = paths.data_home()
    home.mkdir(parents=True, exist_ok=True)
    (home / "first_run_done").write_text("demo\n", encoding="utf-8")
    rng = random.Random(7)
    store = Store()
    now = datetime.now()
    today = now.replace(hour=0, minute=0, second=0, microsecond=0)
    for day in range(8, 0, -1):  # a week of past work sessions: the usual range is ready
        session(store, today - timedelta(days=day) + timedelta(hours=10), 25, rng)
    # today, earlier: a morning block and an early-afternoon block
    morning = today + timedelta(hours=9, minutes=10)
    if morning < now - timedelta(minutes=50):
        sid = session(store, morning, 40, rng, drift=lambda i: 0.18 if 18 <= i < 26 else 0.0)
        t = morning.timestamp()
        store.note(
            t=t + 120,
            text="Coffee, then straight into the planning doc.",
            tags=["work"],
            session=sid,
        )
        c = store.ask(sid, t=t + 600, source="random", order=["on task", "daydreaming"])
        store.answer(c, t=t + 610, answer="on task")
        store.mark(sid, t=t + 1100, label="moment", source="app")
        store.note(
            t=t + 1250,
            text="Stuck on the same paragraph for twenty minutes, then it came.",
            tags=[],
            session=sid,
        )
        c = store.ask(sid, t=t + 1500, source="shift", order=["daydreaming", "planning"])
        store.answer(c, t=t + 1510, answer="daydreaming")
    lunch = today + timedelta(hours=13, minutes=30)
    if lunch < now - timedelta(minutes=40):
        sid = session(store, lunch, 30, rng, drift=lambda i: -0.12 if i < 10 else 0.0)
        t = lunch.timestamp()
        store.note(
            t=t + 300,
            text="Walked round the block after lunch. Felt clearer.",
            tags=["walk"],
            session=sid,
        )
        c = store.ask(sid, t=t + 900, source="random", order=["planning", "nothing much"])
        store.answer(c, t=t + 910, answer="planning")
    store.close()
    print(f"Seeded {home}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
