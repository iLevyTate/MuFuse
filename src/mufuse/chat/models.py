"""Who words the answer (007 decision 5): Ollama on this computer by default, the Claude API only
when the person switches cloud on, and templates when neither answers.

A model gets the system rules, the summary and the conversation, never raw signal. Any failure
is `ModelUnavailableError`, and the caller falls back to the next choice.
"""

from __future__ import annotations

import json
import os
import urllib.error
import urllib.request
from collections.abc import Sequence
from typing import Any, Protocol

OLLAMA_URL = "http://127.0.0.1:11434/api/chat"
OLLAMA_MODEL = "llama3.2"
CLAUDE_MODEL = "claude-opus-5-5"
TIMEOUT_S = 30.0

Turn = dict[str, str]  # {"role": "user" | "assistant", "content": ...}


class ModelUnavailableError(Exception):
    pass


class Model(Protocol):
    name: str
    cloud: bool

    def reply(self, system: str, turns: Sequence[Turn]) -> str: ...


class Ollama:
    """A model served by Ollama on this computer."""

    cloud = False

    def __init__(self, model: str | None = None, url: str = OLLAMA_URL) -> None:
        self.model = model or os.environ.get("MUFUSE_OLLAMA_MODEL", OLLAMA_MODEL)
        self.url = url
        self.name = f"ollama:{self.model}"

    def reply(self, system: str, turns: Sequence[Turn]) -> str:
        body = {
            "model": self.model,
            "stream": False,
            "messages": [{"role": "system", "content": system}, *turns],
        }
        request = urllib.request.Request(
            self.url,
            data=json.dumps(body).encode("utf-8"),
            headers={"Content-Type": "application/json"},
        )
        try:
            with urllib.request.urlopen(request, timeout=TIMEOUT_S) as response:
                answer: dict[str, Any] = json.loads(response.read())
        except (urllib.error.URLError, TimeoutError, OSError, json.JSONDecodeError) as exc:
            raise ModelUnavailableError(f"Ollama: {exc}") from exc
        text = str(answer.get("message", {}).get("content", "")).strip()
        if not text:
            raise ModelUnavailableError("Ollama gave an empty answer")
        return text


class Claude:
    """The Claude API, opt-in (`mufuse[cloud]`). It receives the summary and the conversation."""

    cloud = True

    def __init__(self, model: str | None = None, client: Any = None) -> None:
        self.model = model or os.environ.get("MUFUSE_CLAUDE_MODEL", CLAUDE_MODEL)
        self.name = f"claude:{self.model}"
        self._client = client

    def _get_client(self) -> Any:
        if self._client is None:
            try:
                import anthropic
            except ImportError as exc:
                raise ModelUnavailableError(
                    "install the cloud extra: uv sync --extra cloud"
                ) from exc
            self._client = anthropic.Anthropic(max_retries=2, timeout=TIMEOUT_S)
        return self._client

    def reply(self, system: str, turns: Sequence[Turn]) -> str:
        client = self._get_client()
        try:
            response = client.beta.messages.create(
                model=self.model,
                max_tokens=2048,
                system=system,
                messages=list(turns),
                output_config={"effort": "low"},  # a short chat reply
                betas=["server-side-fallback-2026-07-01"],
                fallbacks="default",
            )
        except Exception as exc:  # anthropic.APIError, no credentials, network: the chat falls back
            raise ModelUnavailableError(f"Claude API: {exc}") from exc
        if response.stop_reason == "refusal":
            raise ModelUnavailableError("Claude API declined")
        text = "".join(b.text for b in response.content if b.type == "text").strip()
        if not text:
            raise ModelUnavailableError("Claude API gave an empty answer")
        return text


class DemoModel:
    """A stand-in for the demo film on the simulator (032), where the real model may not fit in
    memory: it words the summary the engine hands every model, the same facts in plain
    sentences, then asks back. Its reply goes through the filter like any model's. `mufuse serve`
    uses it only with `--source sim` and MUFUSE_DEMO_CHAT=1."""

    name = "demo"
    cloud = False

    def reply(self, system: str, turns: Sequence[Turn]) -> str:
        facts: dict[str, str] = {}
        shift = ""
        for line in system.splitlines():
            key, _, value = line.partition(": ")
            if key in ("Signal", "Against the wearer's baseline"):
                facts[key] = value.strip()
            elif key == "Observation" and not shift:
                shift = value.strip()
        signal = facts.get("Signal", "")
        if signal.startswith("0 of 2"):
            return (
                "I can't read anything clearly right now: "
                "the forehead sensors need a better fit first."
            )
        said = facts.get("Against the wearer's baseline", "").replace(" · ", ", ")
        parts: list[str] = []
        moved = _moved_since_start(system)  # 043: with the measures (038), the numbers lead
        if moved:
            good = signal.startswith("2 of 2")
            return " ".join(
                [
                    *moved,
                    "Both forehead sensors read well, so this is a fair reading."
                    if good
                    else "One forehead sensor is reading well, so take it lightly.",
                    "Does that match how the last few minutes went?",
                ]
            )
        if shift:
            what, _, length = shift.rpartition(" for about ")
            parts.append(f"For about {length}, {what[0].lower()}{what[1:]}.")
        if said:
            parts.append(f"Against your own baseline right now: {said}.")
        good = signal.startswith("2 of 2")
        parts.append(
            "Both forehead sensors read well, so this is a fair reading."
            if good
            else "One forehead sensor is reading well, so take it lightly."
        )
        parts.append("Does that fit anything you noticed just then?")
        return " ".join(parts)


def _moved_since_start(system: str) -> list[str]:
    """The demo stand-in's sentences from the measure lines (043): each measure that has a value
    now and in the session's first minutes, how it moved, and where it sits in the usual range;
    the session's length first. Two measures at most, the way a short answer would."""
    minutes = ""
    said: list[str] = []
    for line in system.splitlines():
        if line.startswith("Session so far: "):
            minutes = line.removeprefix("Session so far: ").strip()
        if not line.startswith("- ") or len(said) >= 2:
            continue
        name, _, rest = line[2:].partition(": ")
        parts = [p.strip() for p in rest.split(",")]
        now = next((p.removesuffix(" now") for p in parts if p.endswith(" now")), None)
        first = next(
            (
                p.removesuffix(" in the session's first minutes")
                for p in parts
                if p.endswith("first minutes")
            ),
            None,
        )
        if now is None or first is None or now == first:
            continue
        way = "up" if _number(now) > _number(first) else "down"
        sentence = (
            f"{name[0].upper()}{name[1:]} is {now} now, {way} from {first} in your first minutes"
        )
        usual = next((p for p in parts if "usual range" in p), None)
        if usual is not None:
            sentence += f", {usual.split(' the wearer')[0]} your usual range"
        said.append(sentence + ".")
    if said and minutes:
        said.insert(0, f"Over these {minutes}:")
    return said


def _number(text: str) -> float:
    digits = "".join(c for c in text if c.isdigit() or c == ".")
    return float(digits) if digits else 0.0
