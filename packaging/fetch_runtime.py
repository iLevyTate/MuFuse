"""Put the pinned llama.cpp builds the installer ships (CPU and Vulkan, 015 decision 23) into
build/runtime/<backend>/, each checked against its sha256. CUDA stays an optional download.

    uv run python packaging/fetch_runtime.py
"""

from __future__ import annotations

from pathlib import Path

from mufuse.chat.llm_files import BUILDS, fetch, unpack

ROOT = Path(__file__).resolve().parents[1] / "build"


def main() -> None:
    cache = ROOT / "downloads"
    for backend in ("cpu", "vulkan"):
        archive = fetch(BUILDS[backend], cache, say=print)
        print("unpacked", unpack(archive, ROOT / "runtime" / backend))


if __name__ == "__main__":
    main()
