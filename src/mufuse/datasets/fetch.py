"""Fetch a dataset into `<data>/Cache/datasets/<name>`, check it, unpack it (016 decision 1).

The checksum is the one the host publishes; a mismatch deletes the download. A `SOURCE.json`
beside the files records where they came from and under which licence. Archives are unpacked
with every entry kept inside the folder.
"""

from __future__ import annotations

import hashlib
import json
import re
import shutil
import urllib.parse
import urllib.request
import zipfile
from collections.abc import Callable
from dataclasses import asdict
from pathlib import Path

from mufuse import paths
from mufuse.datasets.registry import Dataset, FileSet

CHUNK = 1 << 20


class ChecksumError(Exception):
    pass


_CONTENTS = re.compile(r"<Contents>(.*?)</Contents>", re.S)
_FIELD = {k: re.compile(rf"<{k}>(.*?)</{k}>", re.S) for k in ("Key", "ETag", "Size")}
_NEXT = re.compile(r"<NextContinuationToken>(.*?)</NextContinuationToken>")


def cache_dir() -> Path:
    return paths.data_home() / "Cache" / "datasets"


def folder_of(d: Dataset | FileSet) -> Path:
    return cache_dir() / d.name


def installed(d: Dataset | FileSet) -> bool:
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


def _get(url: str) -> str:  # pragma: no cover - network
    with urllib.request.urlopen(url, timeout=60) as r:
        return r.read().decode("utf-8")


def listing(d: FileSet, get: Callable[[str], str] = _get) -> list[tuple[str, str, int]]:
    """(key after the prefix, md5, bytes) of every file the set includes, from the bucket list."""
    found: list[tuple[str, str, int]] = []
    token = ""
    include = re.compile(d.include)
    while True:
        query = f"?list-type=2&prefix={urllib.parse.quote(d.prefix)}"
        if token:
            query += f"&continuation-token={urllib.parse.quote(token)}"
        page = get(f"{d.bucket}{query}")
        for block in _CONTENTS.findall(page):
            fields = {k: m.group(1) if (m := p.search(block)) else "" for k, p in _FIELD.items()}
            key = fields["Key"].removeprefix(d.prefix)
            if include.fullmatch(key):
                etag = fields["ETag"].replace("&quot;", "").strip('"')
                found.append((key, etag, int(fields["Size"] or 0)))
        nxt = _NEXT.search(page)
        if not nxt:
            return found
        token = nxt.group(1)


def _fetch_files(
    d: FileSet,
    download: Callable[[str, Path], None],
    get: Callable[[str], str],
    say: Callable[[str], None],
) -> Path:
    folder = folder_of(d)
    root = folder.resolve()
    files = listing(d, get)
    if not files:
        raise ChecksumError(f"{d.name}: the listing holds no file to fetch")
    say(f"Fetching {d.name}: {len(files)} files (about {d.mb} MB, {d.licence})")
    for i, (key, md5, _) in enumerate(files, 1):
        dest = (folder / key).resolve()
        if not dest.is_relative_to(root):
            continue
        if dest.exists() and ("-" in md5 or _digest(dest, "md5") == md5):
            continue
        dest.parent.mkdir(parents=True, exist_ok=True)
        part = dest.with_name(dest.name + ".partial")
        download(f"{d.bucket}/{d.prefix}{key}", part)
        if "-" not in md5 and _digest(part, "md5") != md5:  # a multipart ETag is not an md5
            part.unlink()
            raise ChecksumError(f"{key}: md5 is not the published {md5}")
        part.replace(dest)
        if i % 50 == 0:
            say(f"  {i} of {len(files)}")
    (folder / "SOURCE.json").write_text(json.dumps(asdict(d), indent=2), encoding="utf-8")
    return folder


def fetch(
    d: Dataset | FileSet,
    download: Callable[[str, Path], None] = _download,
    say: Callable[[str], None] = lambda _: None,
    get: Callable[[str], str] = _get,
) -> Path:
    folder = folder_of(d)
    if installed(d):
        return folder
    if isinstance(d, FileSet):
        return _fetch_files(d, download, get, say)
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
