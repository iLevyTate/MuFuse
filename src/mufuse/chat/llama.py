"""The local language model through llama.cpp's `llama-server` (015 decisions 23-27).

The engine starts the server on the first chat, on 127.0.0.1 only, and stops it with itself. It
tries the remembered backend first, then CUDA, Vulkan and the CPU, and remembers what worked.
Replies are capped at `MAX_TOKENS`, with thinking off; any thinking that slips through is cut.
The whole reply goes through the filter before it is shown (constitution II), so it is never
streamed to the window token by token.
"""

from __future__ import annotations

import json
import re
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from collections.abc import Callable, Sequence
from pathlib import Path
from typing import Any, Protocol

from mufuse.chat.models import ModelUnavailableError, Turn

MAX_TOKENS = 260  # six plain sentences (038; was 160 for four)
TEMPERATURE = 0.3
CONTEXT = 4096
START_TIMEOUT_S = 90.0
REPLY_TIMEOUT_S = 60.0
BACKENDS = ("cuda", "vulkan", "cpu")
_THINK = re.compile(r"<think>.*?</think>", re.DOTALL)


def strip_thinking(text: str) -> str:
    return _THINK.sub("", text).strip()


def _free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


def _get(url: str) -> int:  # pragma: no cover - network
    try:
        with urllib.request.urlopen(url, timeout=2.0) as r:
            return int(r.status)
    except urllib.error.HTTPError as exc:
        return int(exc.code)
    except (urllib.error.URLError, OSError):
        return 0


def _post(url: str, body: dict[str, Any]) -> dict[str, Any]:  # pragma: no cover - network
    request = urllib.request.Request(
        url, data=json.dumps(body).encode("utf-8"), headers={"Content-Type": "application/json"}
    )
    try:
        with urllib.request.urlopen(request, timeout=REPLY_TIMEOUT_S) as r:
            answer: dict[str, Any] = json.loads(r.read())
            return answer
    except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as exc:
        raise ModelUnavailableError(f"llama-server: {exc}") from exc


class Process(Protocol):
    def poll(self) -> int | None: ...
    def terminate(self) -> None: ...
    def wait(self, timeout: float | None = None) -> int: ...
    def kill(self) -> None: ...


class LlamaServer:
    """One `llama-server` process with one model, on 127.0.0.1."""

    def __init__(
        self,
        binary: Path,
        model: Path,
        *,
        gpu: bool,
        port: int | None = None,
        popen: Callable[..., Process] = subprocess.Popen,
        get: Callable[[str], int] = _get,
        clock: Callable[[], float] = time.monotonic,
        sleep: Callable[[float], None] = time.sleep,
    ) -> None:
        self._binary, self._model, self._gpu = binary, model, gpu
        self._port = port or _free_port()
        self._popen, self._get, self._clock, self._sleep = popen, get, clock, sleep
        self._process: Process | None = None

    @property
    def url(self) -> str:
        return f"http://127.0.0.1:{self._port}"

    def start(self, timeout_s: float = START_TIMEOUT_S) -> None:
        args = [
            str(self._binary),
            "-m",
            str(self._model),
            "--host",
            "127.0.0.1",
            "--port",
            str(self._port),
            "-c",
            str(CONTEXT),
            "-ngl",
            "99" if self._gpu else "0",
            "--jinja",
        ]
        flags = subprocess.CREATE_NO_WINDOW if sys.platform == "win32" else 0
        self._process = self._popen(
            args, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, creationflags=flags
        )
        until = self._clock() + timeout_s
        while self._clock() < until:
            if self._process.poll() is not None:
                self._process = None
                raise ModelUnavailableError(f"llama-server exited ({self._binary.parent.name})")
            if self._get(f"{self.url}/health") == 200:
                return
            self._sleep(0.5)
        self.stop()
        raise ModelUnavailableError(f"llama-server did not start within {timeout_s:.0f} s")

    def stop(self) -> None:
        process, self._process = self._process, None
        if process is None or process.poll() is not None:
            return
        process.terminate()
        try:
            process.wait(timeout=5.0)
        except subprocess.TimeoutExpired:  # pragma: no cover - a stuck server
            process.kill()


class Server(Protocol):
    @property
    def url(self) -> str: ...

    def start(self) -> None: ...
    def stop(self) -> None: ...


class LlamaLocal:
    """The chat's local model: started on first use, the best backend that works."""

    cloud = False

    def __init__(
        self,
        model: Path,
        *,
        backends: Sequence[str],
        server: Callable[[str], Server],
        post: Callable[[str, dict[str, Any]], dict[str, Any]] = _post,
        remember: Callable[[str], None] = lambda _: None,
    ) -> None:
        self.model = model
        self.name = f"local:{model.stem}"
        self._backends = list(backends)
        self._make = server
        self._post = post
        self._remember = remember
        self._server: Server | None = None
        self.backend: str | None = None

    def _ensure(self) -> Server:
        if self._server is not None:
            return self._server
        tried: list[str] = []
        for backend in self._backends:
            server = self._make(backend)
            try:
                server.start()
            except ModelUnavailableError as exc:
                tried.append(f"{backend}: {exc}")
                server.stop()
                continue
            self._server, self.backend = server, backend
            self._remember(backend)
            return server
        raise ModelUnavailableError("no llama.cpp backend started: " + "; ".join(tried))

    def reply(self, system: str, turns: Sequence[Turn]) -> str:
        server = self._ensure()
        body = {
            "messages": [{"role": "system", "content": system}, *turns],
            "max_tokens": MAX_TOKENS,
            "temperature": TEMPERATURE,
            "stream": False,
            "chat_template_kwargs": {"enable_thinking": False},
        }
        answer = self._post(f"{server.url}/v1/chat/completions", body)
        try:
            text = str(answer["choices"][0]["message"]["content"])
        except (KeyError, IndexError, TypeError) as exc:
            raise ModelUnavailableError(f"llama-server: unexpected answer {exc}") from exc
        text = strip_thinking(text)
        if not text:
            raise ModelUnavailableError("llama-server gave an empty answer")
        return text

    def close(self) -> None:
        if self._server is not None:
            self._server.stop()
            self._server = None
