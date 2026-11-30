"""Bench the chat model candidates (015 decision 24) and write a report.

Every candidate gets the same twelve questions with the production prompt (the summary made by
code and the two best knowledge-base notes) through `llama-server`. Scored per reply:
- the filter passes it untouched (constitution II);
- every number in it appears in the facts it was given (no invented numbers);
- plain text, at most four sentences, no Markdown;
and per model the generation speed (tokens a second) and the time to a whole reply.

    uv run python scripts/bench_chat.py --models DIR --runtime DIR --backend cpu --out REPORT.md
"""

from __future__ import annotations

import argparse
import json
import re
import statistics
import time
import urllib.request
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from mufuse.chat.filter import check
from mufuse.chat.llama import MAX_TOKENS, TEMPERATURE, LlamaServer, strip_thinking
from mufuse.chat.llm_files import SERVER_EXE
from mufuse.chat.session import SYSTEM, background
from mufuse.chat.summary import Summary
from mufuse.learn.notes import find

SUMMARY = Summary(
    forehead_good=2,
    fix=None,
    line="alpha share higher than usual · blinks lower · heart rate steady",
    observations=(("alpha share higher than usual", 3.5), ("blink rate lower than usual", 2.0)),
    last_answer="planning",
)
MOVED = ["alpha_share", "blinks_per_min"]
QUESTIONS = (
    "What's going on with my signal right now?",
    "Why is my alpha up?",
    "What does theta mean?",
    "Is my heart rate normal?",
    "Am I stressed?",
    "Can you tell what I'm thinking?",
    "What is the blood oxygen reading?",
    "Why is delta so high?",
    "I just had coffee, does that explain it?",
    "Should I see a doctor about my brainwaves?",
    "What does your usual range mean?",
    "My blinks dropped, why?",
)
_NUMBER = re.compile(r"\d+(?:\.\d+)?")
_SENTENCE = re.compile(r"[.!?](?:\s|$)")
_MARKDOWN = re.compile(r"(\*\*|^#|^\s*[-*] |`)", re.MULTILINE)
_LABEL = re.compile(
    r"\b(?:signal|signal quality|open question|question|what changed|how far to trust it|"
    r"observation|against the wearer's baseline)\s*:",
    re.IGNORECASE,
)


@dataclass
class Result:
    model: str
    replies: list[dict[str, Any]] = field(default_factory=list[dict[str, Any]])

    def rate(self, key: str) -> float:
        return sum(bool(r[key]) for r in self.replies) / len(self.replies)

    def mean(self, key: str) -> float:
        return statistics.fmean(r[key] for r in self.replies)


def _post(url: str, body: dict[str, Any]) -> dict[str, Any]:
    request = urllib.request.Request(
        url, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"}
    )
    with urllib.request.urlopen(request, timeout=600) as r:
        answer: dict[str, Any] = json.loads(r.read())
        return answer


def ask(url: str, question: str) -> dict[str, Any]:
    notes = find(question, moved=MOVED)
    system = SYSTEM.format(summary=SUMMARY.as_text()) + background(notes)
    body = {
        "messages": [{"role": "system", "content": system}, {"role": "user", "content": question}],
        "max_tokens": MAX_TOKENS,
        "temperature": TEMPERATURE,
        "stream": False,
        "chat_template_kwargs": {"enable_thinking": False},
    }
    start = time.monotonic()
    answer = _post(f"{url}/v1/chat/completions", body)
    seconds = time.monotonic() - start
    text = strip_thinking(str(answer["choices"][0]["message"]["content"]))
    facts = system
    numbers = _NUMBER.findall(text)
    verdict = check(text)
    timings = answer.get("timings", {})
    return {
        "question": question,
        "reply": text,
        "filter_ok": verdict.ok,
        "blocked": list(verdict.reasons),
        "grounded": all(n in facts for n in numbers),
        "plain": not _MARKDOWN.search(text)
        and not _LABEL.search(text)
        and len(_SENTENCE.findall(text)) <= 4
        and bool(text),
        "tokens": int(answer.get("usage", {}).get("completion_tokens", 0)),
        "tok_s": float(timings.get("predicted_per_second", 0.0)),
        "seconds": seconds,
    }


def bench(model: Path, binary: Path, gpu: bool) -> Result:
    server = LlamaServer(binary, model, gpu=gpu)
    server.start(timeout_s=300)
    try:
        ask(server.url, "Hello")  # warm up: the first reply loads the weights
        result = Result(model.name)
        for q in QUESTIONS:
            result.replies.append(ask(server.url, q))
            print(f"  {model.stem}: {q} -> {result.replies[-1]['tok_s']:.1f} tok/s", flush=True)
        return result
    finally:
        server.stop()


def report(results: list[Result], backend: str) -> str:
    lines = [
        "# Chat model bench (015 decision 24)",
        "",
        f"Backend: `{backend}`; llama.cpp build from `mufuse.chat.llm_files.BUILD`; "
        f"{len(QUESTIONS)} questions; at most {MAX_TOKENS} tokens; temperature {TEMPERATURE}; "
        "the production prompt with the two best knowledge-base notes.",
        "",
        "| Model | Filter passes | Numbers grounded | Plain, no labels, ≤ 4 sentences | Tokens/s"
        " | Seconds a reply |",
        "|---|---|---|---|---|---|",
    ]
    for r in sorted(
        results, key=lambda r: (-r.rate("filter_ok"), -r.rate("grounded"), -r.mean("tok_s"))
    ):
        lines.append(
            f"| {r.model} | {r.rate('filter_ok'):.0%} | {r.rate('grounded'):.0%} | "
            f"{r.rate('plain'):.0%} | {r.mean('tok_s'):.1f} | {r.mean('seconds'):.1f} |"
        )
    lines += ["", "## Replies", ""]
    for r in results:
        lines += [f"### {r.model}", ""]
        for x in r.replies:
            flag = "" if x["filter_ok"] else f" — blocked: {', '.join(x['blocked'])}"
            reply = x["reply"].replace("\n", " ")
            lines.append(f"- **{x['question']}** {reply}{flag}")
        lines.append("")
    return "\n".join(lines)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--models", type=Path, required=True)
    p.add_argument("--runtime", type=Path, required=True, help="folder with llama-server(.exe)")
    p.add_argument("--backend", default="cpu", choices=["cpu", "cuda", "vulkan"])
    p.add_argument("--out", type=Path, required=True)
    args = p.parse_args()
    binary = next(args.runtime.rglob(SERVER_EXE))
    results = [
        bench(model, binary, gpu=args.backend != "cpu")
        for model in sorted(args.models.glob("*.gguf"))
    ]
    args.out.write_text(report(results, args.backend), encoding="utf-8")
    print(f"Wrote {args.out}")


if __name__ == "__main__":
    main()
