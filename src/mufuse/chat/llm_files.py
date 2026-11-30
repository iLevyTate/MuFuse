"""The local language model's files (015 decisions 23-26): a pinned llama.cpp build and pinned
models, each with its sha256, fetched only when asked and only from huggingface.co and the
llama.cpp releases on github.com. A `.partial` file resumes where it stopped; a file whose sha256
does not match is deleted. Any other `*.gguf` in the models folder is "your own model".
"""

from __future__ import annotations

import hashlib
import shutil
import sys
import urllib.request
import zipfile
from collections.abc import Callable, Sequence
from dataclasses import dataclass
from pathlib import Path

from mufuse import paths

BUILD = "b12438"  # llama.cpp, 2026-11-16
_GH = f"https://github.com/ggml-org/llama.cpp/releases/download/{BUILD}"
_HF = "https://huggingface.co"
CHUNK = 1 << 20


@dataclass(frozen=True)
class Pinned:
    name: str  # the file as it is kept
    url: str
    sha256: str
    mb: int
    licence: str = ""


BUILDS = {
    "cpu": Pinned(
        "llama-cpu-x64.zip",
        f"{_GH}/llama-{BUILD}-bin-win-cpu-x64.zip",
        "ac5ca5a91320c1ad0d4b8db71c3f3dd67c436de2c3d17528225bbb18364f79d1",
        25,
        "MIT (llama.cpp)",
    ),
    "vulkan": Pinned(
        "llama-vulkan-x64.zip",
        f"{_GH}/llama-{BUILD}-bin-win-vulkan-x64.zip",
        "726d07e26dcc57325bb249bf804669916b02470ab0078b2ed9741a0c48bdd04f",
        38,
        "MIT (llama.cpp)",
    ),
    "cuda": Pinned(
        "llama-cuda-12.4-x64.zip",
        f"{_GH}/llama-{BUILD}-bin-win-cuda-12.4-x64.zip",
        "e00801da014aeef183d70c4a49ac487b7f014c92e2f563f4783eb14150d2bac9",
        320,
        "MIT (llama.cpp)",
    ),
    "cudart": Pinned(
        "cudart-12.4-x64.zip",
        f"{_GH}/cudart-llama-bin-win-cuda-12.4-x64.zip",
        "8c79a9b226de4b3cacfd1f83d24f962d0773be79f1e7b75c6af4ded7e32ae1d6",
        391,
        "NVIDIA CUDA runtime (redistributable)",
    ),
}

MODELS = {
    "qwen3.5-4b": Pinned(
        "Qwen3.5-4B-Q4_K_M.gguf",
        f"{_HF}/unsloth/Qwen3.5-4B-GGUF/resolve/main/Qwen3.5-4B-Q4_K_M.gguf",
        "00fe7986ff5f6b463e62455821146049db6f9313603938a70800d1fb69ef11a4",
        2741,
        "Apache-2.0 (Qwen3.5)",
    ),
    "qwen3-4b-instruct": Pinned(
        "Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf",
        f"{_HF}/bartowski/Qwen_Qwen3-4B-Instruct-2507-GGUF/resolve/main/"
        "Qwen_Qwen3-4B-Instruct-2507-Q4_K_M.gguf",
        "2fde00ce69dd4899c70d020845e2638353015bba0fdf161b3eb965f2bca4464e",
        2497,
        "Apache-2.0 (Qwen3)",
    ),
    "phi-4-mini": Pinned(
        "microsoft_Phi-4-mini-instruct-Q4_K_M.gguf",
        f"{_HF}/bartowski/microsoft_Phi-4-mini-instruct-GGUF/resolve/main/"
        "microsoft_Phi-4-mini-instruct-Q4_K_M.gguf",
        "01999f17c39cc3074afae5e9c539bc82d45f2dd7faa3917c66cbef76fce8c0c2",
        2492,
        "MIT (Phi-4-mini)",
    ),
    "granite-4.2-3b": Pinned(
        "granite-4.2-3b-Q4_K_M.gguf",
        f"{_HF}/ibm-granite/granite-4.2-3b-GGUF/resolve/main/granite-4.2-3b-Q4_K_M.gguf",
        "e0406663965846ae22a403456eb826ccce5f450840491f71952f18a7cb78e7d5",
        2244,
        "Apache-2.0 (Granite 4.2)",
    ),
    "qwen3.5-2b": Pinned(
        "Qwen3.5-2B-Q4_K_M.gguf",
        f"{_HF}/unsloth/Qwen3.5-2B-GGUF/resolve/main/Qwen3.5-2B-Q4_K_M.gguf",
        "aaf42c8b7c3cab2bf3d69c355048d4a0ee9973d48f16c731c0520ee914699223",
        1281,
        "Apache-2.0 (Qwen3.5)",
    ),
}
RECOMMENDED = MODELS["qwen3-4b-instruct"]  # the bench winner (scripts/bench_chat.py)
SMALL = MODELS["qwen3.5-2b"]  # for machines with under 8 GB of memory
SMALL_RAM = 8 * 2**30


def llm_dir() -> Path:
    """Where models live; put your own `.gguf` here (`%LOCALAPPDATA%\\mufuse\\Models\\llm`)."""
    return paths.models_home() / "llm"


def runtime_dir(backend: str) -> Path:
    return paths.data_home() / "Runtime" / "llama" / BUILD / backend


def sha256_of(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while chunk := f.read(CHUNK):
            h.update(chunk)
    return h.hexdigest()


class ChecksumError(Exception):
    pass


Download = Callable[[str, Path, int], None]  # url, where to append, bytes already there


def _download(url: str, to: Path, start: int) -> None:  # pragma: no cover - network
    request = urllib.request.Request(url, headers={"Range": f"bytes={start}-"} if start else {})
    with urllib.request.urlopen(request, timeout=60) as r:
        mode = "ab" if start and r.status == 206 else "wb"  # a server without ranges starts over
        with to.open(mode) as f:
            shutil.copyfileobj(r, f, CHUNK)


def fetch(
    pinned: Pinned,
    folder: Path,
    download: Download = _download,
    say: Callable[[str], None] = lambda _: None,
) -> Path:
    """Download and check one pinned file; nothing to do when it is already there and right."""
    target = folder / pinned.name
    if target.exists():
        return target
    folder.mkdir(parents=True, exist_ok=True)
    part = folder / (pinned.name + ".partial")
    start = part.stat().st_size if part.exists() else 0
    say(f"Fetching {pinned.name} ({pinned.mb} MB, {pinned.licence})")
    download(pinned.url, part, start)
    got = sha256_of(part)
    if got != pinned.sha256:
        part.unlink()
        raise ChecksumError(f"{pinned.name}: sha256 {got} is not the pinned {pinned.sha256}")
    part.replace(target)
    return target


def unpack(archive: Path, folder: Path) -> Path:
    """Unzip into `folder`, refusing any entry that would land outside it."""
    folder.mkdir(parents=True, exist_ok=True)
    root = folder.resolve()
    with zipfile.ZipFile(archive) as z:
        for info in z.infolist():
            dest = (folder / info.filename).resolve()
            if not dest.is_relative_to(root) or info.is_dir():
                continue
            dest.parent.mkdir(parents=True, exist_ok=True)
            dest.write_bytes(z.read(info))
    return folder


def own_models(folder: Path) -> list[Path]:
    pinned = {m.name for m in MODELS.values()}
    if not folder.exists():
        return []
    return sorted(p for p in folder.glob("*.gguf") if p.name not in pinned)


def installed_model(folder: Path, chosen: str | None) -> Path | None:
    """The model to run: the one chosen in settings, else the recommended, else the small one."""
    if chosen and (folder / chosen).exists():
        return folder / chosen
    for pinned in (RECOMMENDED, SMALL, *MODELS.values()):
        if (folder / pinned.name).exists():
            return folder / pinned.name
    own = own_models(folder)
    return own[0] if own else None


SERVER_EXE = "llama-server.exe" if sys.platform == "win32" else "llama-server"


def bundled_runtime_dir(backend: str) -> Path | None:
    """The build the installer put beside the frozen engine (`<install>/runtime/<backend>`)."""
    if not getattr(sys, "frozen", False):
        return None
    return Path(sys.executable).resolve().parent.parent / "runtime" / backend


def server_binary(backend: str) -> Path:
    """A downloaded build first (it may be newer), else the one the installer shipped."""
    downloaded = runtime_dir(backend) / SERVER_EXE
    bundled = bundled_runtime_dir(backend)
    if not downloaded.exists() and bundled is not None and (bundled / SERVER_EXE).exists():
        return bundled / SERVER_EXE
    return downloaded


def available_backends(
    remembered: str | None, order: Sequence[str] = ("cuda", "vulkan", "cpu")
) -> list[str]:
    """The unpacked backends, the one that worked last time first."""
    present = [b for b in order if server_binary(b).exists()]
    if remembered in present:
        present.remove(remembered)
        present.insert(0, remembered)
    return present


def install_runtime(
    backend: str, download: Download = _download, say: Callable[[str], None] = lambda _: None
) -> Path:
    """Fetch, check and unpack one backend (CUDA also needs its runtime DLLs beside it)."""
    folder = runtime_dir(backend)
    if server_binary(backend).exists():
        return folder
    cache = paths.data_home() / "Runtime" / "downloads"
    unpack(fetch(BUILDS[backend], cache, download, say), folder)
    if backend == "cuda":
        unpack(fetch(BUILDS["cudart"], cache, download, say), folder)
    return folder


def total_ram() -> int | None:
    """This computer's memory in bytes, or None when it cannot be told."""
    if sys.platform == "win32":
        import ctypes

        class _Status(ctypes.Structure):
            _fields_ = [
                ("length", ctypes.c_ulong),
                ("load", ctypes.c_ulong),
                ("total", ctypes.c_ulonglong),
                ("avail", ctypes.c_ulonglong),
                ("total_page", ctypes.c_ulonglong),
                ("avail_page", ctypes.c_ulonglong),
                ("total_virtual", ctypes.c_ulonglong),
                ("avail_virtual", ctypes.c_ulonglong),
                ("avail_extended", ctypes.c_ulonglong),
            ]

        status = _Status()
        status.length = ctypes.sizeof(_Status)
        if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
            return int(status.total)
        return None
    try:
        import os

        return int(os.sysconf("SC_PAGE_SIZE")) * int(os.sysconf("SC_PHYS_PAGES"))
    except (ValueError, OSError, AttributeError):
        return None


def progress(pinned: Pinned, folder: Path) -> tuple[int, int] | None:
    """(MB so far, MB in all) while a file is being fetched, else None."""
    part = folder / (pinned.name + ".partial")
    if not part.exists():
        return None
    return part.stat().st_size // 2**20, pinned.mb


def pick_model(ram_bytes: int | None) -> Pinned:
    """What setup offers: the small model on machines with under 8 GB of memory."""
    return SMALL if ram_bytes is not None and ram_bytes < SMALL_RAM else RECOMMENDED
