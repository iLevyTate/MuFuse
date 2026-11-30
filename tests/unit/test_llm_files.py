import hashlib
import zipfile
from pathlib import Path

import pytest

from mufuse.chat import llm_files
from mufuse.chat.llm_files import (
    BUILDS,
    MODELS,
    RECOMMENDED,
    SMALL,
    ChecksumError,
    Pinned,
    fetch,
    installed_model,
    own_models,
    pick_model,
    unpack,
)


def _sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def test_every_pinned_file_has_a_sha256_and_comes_from_an_allowed_host() -> None:
    for pinned in [*BUILDS.values(), *MODELS.values()]:
        assert len(pinned.sha256) == 64
        assert pinned.url.startswith(("https://huggingface.co/", "https://github.com/ggml-org/"))
    assert RECOMMENDED in MODELS.values()
    assert SMALL in MODELS.values()


def test_fetch_checks_the_sha256_and_resumes(tmp_path: Path) -> None:
    data = b"x" * 600 + b"y" * 400
    pinned = Pinned("m.gguf", "https://huggingface.co/a/b/resolve/main/m.gguf", _sha(data), 1)
    calls: list[int] = []

    def download(url: str, to: Path, start: int) -> None:
        calls.append(start)
        with to.open("ab") as f:
            f.write(data[start:])

    part = tmp_path / "m.gguf.partial"
    part.write_bytes(data[:200])  # a download cut off earlier
    path = fetch(pinned, tmp_path, download=download)
    assert path.read_bytes() == data
    assert calls == [200]
    assert not part.exists()
    assert fetch(pinned, tmp_path, download=download) == path  # already there: nothing to do
    assert calls == [200]


def test_a_wrong_download_is_deleted(tmp_path: Path) -> None:
    pinned = Pinned("m.gguf", "https://huggingface.co/x", _sha(b"right"), 1)

    def download(url: str, to: Path, start: int) -> None:
        to.write_bytes(b"wrong")

    with pytest.raises(ChecksumError):
        fetch(pinned, tmp_path, download=download)
    assert list(tmp_path.iterdir()) == []


def test_unpack_keeps_files_inside_the_folder(tmp_path: Path) -> None:
    z = tmp_path / "r.zip"
    with zipfile.ZipFile(z, "w") as f:
        f.writestr("llama-server.exe", b"bin")
        f.writestr("../evil.txt", b"no")
    out = unpack(z, tmp_path / "rt")
    assert (out / "llama-server.exe").read_bytes() == b"bin"
    assert not (tmp_path / "evil.txt").exists()


def test_own_models_are_the_ggufs_that_are_not_pinned(tmp_path: Path) -> None:
    (tmp_path / RECOMMENDED.name).write_bytes(b"x")
    (tmp_path / "mine.gguf").write_bytes(b"x")
    (tmp_path / "notes.txt").write_bytes(b"x")
    assert [p.name for p in own_models(tmp_path)] == ["mine.gguf"]


def test_the_model_used_is_the_chosen_one_then_the_pinned_ones(tmp_path: Path) -> None:
    assert installed_model(tmp_path, chosen=None) is None
    (tmp_path / SMALL.name).write_bytes(b"x")
    assert installed_model(tmp_path, chosen=None) == tmp_path / SMALL.name
    (tmp_path / RECOMMENDED.name).write_bytes(b"x")
    assert installed_model(tmp_path, chosen=None) == tmp_path / RECOMMENDED.name
    (tmp_path / "mine.gguf").write_bytes(b"x")
    assert installed_model(tmp_path, chosen="mine.gguf") == tmp_path / "mine.gguf"
    assert installed_model(tmp_path, chosen="gone.gguf") == tmp_path / RECOMMENDED.name


def test_small_machines_get_the_small_model() -> None:
    assert pick_model(4 * 2**30) is SMALL
    assert pick_model(16 * 2**30) is RECOMMENDED
    assert pick_model(None) is RECOMMENDED


def test_the_folders_live_in_the_data_home() -> None:
    assert llm_files.llm_dir().parent.name == "Models"
    assert llm_files.runtime_dir("cpu").parts[-4:] == ("Runtime", "llama", llm_files.BUILD, "cpu")
