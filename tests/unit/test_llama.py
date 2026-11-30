import json
from pathlib import Path
from typing import Any

import pytest

from mufuse.chat.llama import MAX_TOKENS, LlamaLocal, LlamaServer, strip_thinking
from mufuse.chat.models import ModelUnavailableError


class FakeProcess:
    def __init__(self, args: list[str], **_: Any) -> None:
        self.args = args
        self.exited: int | None = None
        self.killed = False

    def poll(self) -> int | None:
        return self.exited

    def terminate(self) -> None:
        self.exited = 0

    def wait(self, timeout: float | None = None) -> int:
        return 0

    def kill(self) -> None:
        self.killed = True


class Clock:
    def __init__(self) -> None:
        self.t = 0.0

    def __call__(self) -> float:
        return self.t

    def sleep(self, s: float) -> None:
        self.t += s


def _server(
    tmp_path: Path, health: list[int], gpu: bool = True
) -> tuple[LlamaServer, list[FakeProcess], Clock]:
    started: list[FakeProcess] = []
    clock = Clock()

    def popen(args: list[str], **kw: Any) -> FakeProcess:
        p = FakeProcess(args, **kw)
        started.append(p)
        return p

    answers = iter(health)

    def get(url: str) -> int:
        return next(answers, 503)

    s = LlamaServer(
        tmp_path / "llama-server.exe",
        tmp_path / "m.gguf",
        gpu=gpu,
        port=5555,
        popen=popen,
        get=get,
        clock=clock,
        sleep=clock.sleep,
    )
    return s, started, clock


def test_the_server_starts_on_this_computer_only_and_waits_for_health(tmp_path: Path) -> None:
    s, started, _ = _server(tmp_path, [503, 503, 200])
    s.start()
    (p,) = started
    assert p.args[p.args.index("--host") + 1] == "127.0.0.1"
    assert p.args[p.args.index("--port") + 1] == "5555"
    assert p.args[p.args.index("-ngl") + 1] == "99"
    assert s.url == "http://127.0.0.1:5555"
    s.stop()
    assert p.exited == 0


def test_a_cpu_server_puts_nothing_on_the_gpu(tmp_path: Path) -> None:
    s, started, _ = _server(tmp_path, [200], gpu=False)
    s.start()
    assert started[0].args[started[0].args.index("-ngl") + 1] == "0"


def test_a_server_that_never_gets_healthy_is_stopped(tmp_path: Path) -> None:
    s, started, _ = _server(tmp_path, [])
    with pytest.raises(ModelUnavailableError, match="did not start"):
        s.start(timeout_s=5.0)
    assert started[0].exited == 0


def test_a_server_that_exits_is_reported(tmp_path: Path) -> None:
    s, started, _ = _server(tmp_path, [503] * 100)

    def popen_then_exit(args: list[str], **kw: Any) -> FakeProcess:
        p = FakeProcess(args)
        p.exited = 1
        started.append(p)
        return p

    s._popen = popen_then_exit  # pyright: ignore[reportPrivateUsage]
    with pytest.raises(ModelUnavailableError, match="exited"):
        s.start(timeout_s=5.0)


def test_thinking_is_never_shown() -> None:
    assert strip_thinking("<think>hmm</think>\nAlpha share rose.") == "Alpha share rose."
    assert strip_thinking("Alpha share rose.") == "Alpha share rose."


class FakeServer:
    def __init__(self, ok_backends: set[str]) -> None:
        self.ok = ok_backends
        self.started: list[str] = []
        self.stopped = 0

    def make(self, backend: str):
        outer = self

        class S:
            url = "http://127.0.0.1:1"

            def start(self) -> None:
                outer.started.append(backend)
                if backend not in outer.ok:
                    raise ModelUnavailableError(f"{backend} failed")

            def stop(self) -> None:
                outer.stopped += 1

        return S()


def test_backends_are_tried_cuda_then_vulkan_then_cpu_and_the_winner_remembered(
    tmp_path: Path,
) -> None:
    fake = FakeServer({"cpu"})
    remembered: list[str] = []
    sent: list[dict[str, Any]] = []

    def post(url: str, body: dict[str, Any]) -> dict[str, Any]:
        sent.append(body)
        return {"choices": [{"message": {"content": "<think>x</think>Alpha share rose."}}]}

    local = LlamaLocal(
        tmp_path / "Qwen.gguf",
        backends=["cuda", "vulkan", "cpu"],
        server=fake.make,
        post=post,
        remember=remembered.append,
    )
    assert local.reply("system", [{"role": "user", "content": "why?"}]) == "Alpha share rose."
    assert fake.started == ["cuda", "vulkan", "cpu"]
    assert remembered == ["cpu"]
    body = sent[0]
    assert body["max_tokens"] == MAX_TOKENS
    assert body["messages"][0] == {"role": "system", "content": "system"}
    assert body["chat_template_kwargs"] == {"enable_thinking": False}
    assert local.name == "local:Qwen"
    local.reply("system", [{"role": "user", "content": "again"}])
    assert fake.started == ["cuda", "vulkan", "cpu"]  # started once
    local.close()
    assert fake.stopped == 3


def test_no_backend_means_unavailable(tmp_path: Path) -> None:
    local = LlamaLocal(tmp_path / "m.gguf", backends=["cpu"], server=FakeServer(set()).make)
    with pytest.raises(ModelUnavailableError):
        local.reply("s", [])


def test_an_empty_or_broken_answer_is_unavailable(tmp_path: Path) -> None:
    def post(url: str, body: dict[str, Any]) -> dict[str, Any]:
        return json.loads('{"choices": [{"message": {"content": "  "}}]}')

    local = LlamaLocal(
        tmp_path / "m.gguf", backends=["cpu"], server=FakeServer({"cpu"}).make, post=post
    )
    with pytest.raises(ModelUnavailableError, match="empty"):
        local.reply("s", [])
