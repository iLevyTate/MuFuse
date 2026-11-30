"""015 stage 4 wiring: which backends are there, installing one, choosing a model, and the engine
asking the local model first."""

import hashlib
import io
import zipfile
from pathlib import Path

import pytest
from typer.testing import CliRunner

from mufuse import paths
from mufuse.chat import llm_files
from mufuse.chat.llama import LlamaLocal
from mufuse.cli import app


@pytest.fixture
def home(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> Path:
    data = tmp_path / "mufuse"
    monkeypatch.setattr(paths, "data_home", lambda: data)
    monkeypatch.setattr(paths, "models_home", lambda: data / "Models")
    monkeypatch.setattr("mufuse.companion.store.default_path", lambda: data / "mufuse.db")
    return data


def _put_binary(backend: str) -> None:
    b = llm_files.server_binary(backend)
    b.parent.mkdir(parents=True, exist_ok=True)
    b.write_bytes(b"exe")


def test_available_backends_put_the_remembered_one_first(home: Path) -> None:
    assert llm_files.available_backends(None) == []
    _put_binary("cpu")
    _put_binary("vulkan")
    assert llm_files.available_backends(None) == ["vulkan", "cpu"]
    assert llm_files.available_backends("cpu") == ["cpu", "vulkan"]
    assert llm_files.available_backends("cuda") == ["vulkan", "cpu"]


def _zip(name: str) -> bytes:
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as z:
        z.writestr(name, b"bin")
    return buf.getvalue()


def test_install_runtime_fetches_checks_and_unpacks(
    home: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    payload = {"cpu": _zip(llm_files.SERVER_EXE)}
    pinned = llm_files.Pinned(
        "cpu.zip", "https://github.com/ggml-org/x", hashlib.sha256(payload["cpu"]).hexdigest(), 1
    )
    monkeypatch.setitem(llm_files.BUILDS, "cpu", pinned)

    def download(url: str, to: Path, start: int) -> None:
        to.write_bytes(payload["cpu"])

    folder = llm_files.install_runtime("cpu", download=download)
    assert (folder / llm_files.SERVER_EXE).exists()
    assert llm_files.install_runtime("cpu", download=download) == folder  # already there


runner = CliRunner()


def test_model_list_and_use(home: Path) -> None:
    folder = llm_files.llm_dir()
    folder.mkdir(parents=True)
    (folder / llm_files.RECOMMENDED.name).write_bytes(b"x")
    (folder / "mine.gguf").write_bytes(b"x")
    listed = runner.invoke(app, ["model", "list"])
    assert listed.exit_code == 0, listed.output
    assert "your own model: mine.gguf" in listed.output
    assert runner.invoke(app, ["model", "use", "gone.gguf"]).exit_code != 0
    used = runner.invoke(app, ["model", "use", "mine.gguf"])
    assert used.exit_code == 0, used.output
    from mufuse.companion.store import Store

    s = Store()
    assert s.setting("llm_model") == "mine.gguf"
    s.close()


def test_the_engine_asks_the_local_model_first(home: Path, tmp_path: Path) -> None:
    from tests.integration.test_companion_serve import _engine

    engine, _, _ = _engine(tmp_path, record=False)
    engine.models = None
    names = [m.name for m in engine._chat_models()]  # pyright: ignore[reportPrivateUsage]
    assert names[-1].startswith("ollama")
    assert not any(n.startswith("local:") for n in names)  # nothing installed yet
    folder = llm_files.llm_dir()
    folder.mkdir(parents=True)
    (folder / llm_files.RECOMMENDED.name).write_bytes(b"x")
    _put_binary("cpu")
    models = engine._chat_models()  # pyright: ignore[reportPrivateUsage]
    assert isinstance(models[0], LlamaLocal)
    assert models[0].name == f"local:{Path(llm_files.RECOMMENDED.name).stem}"
    engine.store.set_setting("cloud", "on")
    assert [m.name.split(":")[0] for m in engine._chat_models()] == ["claude", "local", "ollama"]  # pyright: ignore[reportPrivateUsage]
    engine.stop()


def test_the_installers_build_is_used_when_none_was_downloaded(
    home: Path, tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    install = tmp_path / "install"
    exe = install / "engine" / "mufuse-engine.exe"
    exe.parent.mkdir(parents=True)
    bundled = install / "runtime" / "vulkan" / llm_files.SERVER_EXE
    bundled.parent.mkdir(parents=True)
    bundled.write_bytes(b"exe")
    monkeypatch.setattr("sys.frozen", True, raising=False)
    monkeypatch.setattr("sys.executable", str(exe))
    assert llm_files.server_binary("vulkan") == bundled.resolve()
    assert llm_files.available_backends(None) == ["vulkan"]
    downloaded = llm_files.runtime_dir("vulkan") / llm_files.SERVER_EXE
    downloaded.parent.mkdir(parents=True)
    downloaded.write_bytes(b"exe")  # a downloaded build wins
    assert (
        llm_files.server_binary("vulkan") == llm_files.runtime_dir("vulkan") / llm_files.SERVER_EXE
    )


def test_outside_the_installer_there_is_no_bundled_build() -> None:
    assert llm_files.bundled_runtime_dir("cpu") is None
