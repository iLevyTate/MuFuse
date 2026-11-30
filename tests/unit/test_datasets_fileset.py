"""016 stage d: a dataset of many files from an S3 listing, each checked against its ETag."""

from __future__ import annotations

import hashlib
from pathlib import Path

import pytest

from mufuse import paths
from mufuse.datasets import registry
from mufuse.datasets.fetch import ChecksumError, fetch, installed, listing

_SET = registry.FileSet(
    "demo-set",
    "Demo",
    "https://s3.amazonaws.com/openneuro.org",
    "dsX/",
    r"sub-\d+/a\.txt",
    "CC0",
    1,
)


@pytest.fixture
def home(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    monkeypatch.setattr(paths, "data_home", lambda: tmp_path / "mufuse")
    return tmp_path / "mufuse"


def _md5(b: bytes) -> str:
    return hashlib.md5(b).hexdigest()


def _page(entries: list[tuple[str, bytes]], token: str = "") -> str:
    blocks = "".join(
        f"<Contents><Key>dsX/{k}</Key><ETag>&quot;{_md5(v)}&quot;</ETag>"
        f"<Size>{len(v)}</Size></Contents>"
        for k, v in entries
    )
    more = f"<NextContinuationToken>{token}</NextContinuationToken>" if token else ""
    return f"<ListBucketResult>{blocks}{more}</ListBucketResult>"


def test_the_fnirs_set_takes_only_the_cognitive_tasks() -> None:
    d = registry.DATASETS["ds007554"]
    assert isinstance(d, registry.FileSet)
    keep = "sub-001/ses-01/nirs/sub-001_ses-01_task-mentalarithmetic_nirs.snirf"
    assert d.licence == "CC0"
    assert listing(d, lambda url: _page([]).replace("dsX/", "ds007554/")) == []
    import re

    assert re.fullmatch(d.include, keep)
    assert re.fullmatch(d.include, keep.replace("nirs.snirf", "events.tsv"))
    assert not re.fullmatch(d.include, keep.replace("mentalarithmetic", "activemotor"))


def test_a_file_set_is_listed_across_pages_and_filtered() -> None:
    pages = {
        "": _page([("sub-1/a.txt", b"one"), ("sub-1/b.txt", b"no")], token="T"),
        "T": _page([("sub-2/a.txt", b"two")]),
    }

    def get(url: str) -> str:
        return pages["T" if "continuation-token=T" in url else ""]

    found = listing(_SET, get)
    assert [k for k, _, _ in found] == ["sub-1/a.txt", "sub-2/a.txt"]
    assert found[0][1] == _md5(b"one")


def test_a_file_set_is_fetched_and_checked_file_by_file(home: Path) -> None:
    files = {"sub-1/a.txt": b"one", "sub-2/a.txt": b"two"}
    page = _page(list(files.items()))

    def download(url: str, to: Path) -> None:
        to.write_bytes(files[url.split("dsX/", 1)[1]])

    folder = fetch(_SET, download=download, get=lambda url: page)
    assert (folder / "sub-2" / "a.txt").read_bytes() == b"two"
    assert installed(_SET)


def test_a_wrong_file_in_a_set_stops_the_fetch(home: Path) -> None:
    page = _page([("sub-1/a.txt", b"one")])

    def wrong(url: str, to: Path) -> None:
        to.write_bytes(b"not one")

    with pytest.raises(ChecksumError):
        fetch(_SET, download=wrong, get=lambda url: page)
    assert not installed(_SET)


def test_an_empty_listing_is_an_error(home: Path) -> None:
    with pytest.raises(ChecksumError, match="no file"):
        fetch(_SET, download=lambda u, t: None, get=lambda url: _page([]))
