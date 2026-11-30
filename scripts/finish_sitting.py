"""The owner's remaining headband checks in one guided sitting (017): see `mufuse.finish`.

uv run python scripts/finish_sitting.py              # with the headband on, Muse app closed
uv run python scripts/finish_sitting.py --rehearse   # the same on the simulator
"""

from __future__ import annotations

import sys
from pathlib import Path

from mufuse.finish import main

if __name__ == "__main__":
    sys.exit(main(repo=Path(__file__).resolve().parent.parent))
