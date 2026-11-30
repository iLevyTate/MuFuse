"""Fetch a dataset into `<data>/Cache/datasets/<name>`, check it, unpack it (016 decision 1).

The checksum is the one the host publishes; a mismatch deletes the download. A `SOURCE.json`
beside the files records where they came from and under which licence. Archives are unpacked
with every entry kept inside the folder.
"""

from __future__ import annotations

import hashlib
import json
import shutil
import urllib.request
import zipfile
from collections.abc import Callable
from dataclasses import asdict
from pathlib import Path

from mufuse import paths
from mufuse.datasets.registry import Dataset

CHUNK = 1 << 20


class ChecksumError(Exception):
    pass


def cache_dir() -> Path:
    return paths.data_home() / "Cache" / "datasets"


def folder_of(d: Dataset) -> Path:
    return cache_dir() / d.name


def installed(d: Dataset) -> bool:
    return (folder_of(d) / "SOURCE.json").exists()


def _digest(path: Path, algo: str) -> str:
    h = hashlib.new(algo)
    with path.open("rb") as f:
        while chunk := f.read(CHUNK):
            h.update(chunk)
    return h.hexdigest()


def _download(url: str, to: Path) -> None:  # pragma: no cover - network
    with urllib.request.urlopen(url, timeout=60) as r, to.open("wb") as f:
        shutil.copyfileobj(r, f, CHUNK)


def fetch(
    d: Dataset,
    download: Callable[[str, Path], None] = _download,
    say: Callable[[str], None] = lambda _: None,
) -> Path:
    folder = folder_of(d)
    if installed(d):
        return folder
    folder.mkdir(parents=True, exist_ok=True)
    part = folder / (d.file + ".partial")
    say(f"Fetching {d.name} ({d.mb} MB, {d.licence})")
    download(d.url, part)
    algo, want = d.checksum.split(":", 1)
    got = _digest(part, algo)
    if got != want:
        part.unlink()
        raise ChecksumError(f"{d.file}: {algo} {got} is not the published {want}")
    archive = folder / d.file
    part.replace(archive)
    if zipfile.is_zipfile(archive):
        root = folder.resolve()
        with zipfile.ZipFile(archive) as z:
            for info in z.infolist():
                dest = (folder / info.filename).resolve()
                junk = info.filename.startswith("__MACOSX/") or info.filename.endswith(".DS_Store")
                if info.is_dir() or junk or not dest.is_relative_to(root):
                    continue
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(z.read(info))
    (folder / "SOURCE.json").write_text(json.dumps(asdict(d), indent=2), encoding="utf-8")
    return folder
