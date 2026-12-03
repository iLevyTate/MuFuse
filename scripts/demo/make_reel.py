"""Make the MuFuse highlights reel (043) from a real recording of the app by record_reel.ps1: about
a minute, 2560 x 1440, 30 fps. Every shot is a slice of the screen recording (the real strip and
monitor window, run by the engine on the simulator), whole or slowly pushing in, with the logo,
titles, crossfades and closing card of make_trailer.py. Shots are cut from the scene times the
recording wrote to scenes.txt, so a new take needs no hand timing.

    uv run --with pillow python scripts/demo/make_reel.py RECORDING_FOLDER OUT.mp4 [PILL_FOLDER
        [CHAT_FOLDER]]

PILL_FOLDER is an optional take of record_pill.ps1 for the pill shot, CHAT_FOLDER one of
record_chat.ps1 for the two chat shots. The cut times go beside the video (OUT.cuts.txt) for
make_music.py, which scores the reel to them.
"""

from __future__ import annotations

import subprocess
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_trailer as tr  # the logo, titles, cards and timing
from make_trailer_real import Frames, frames, shot

W, H, FPS = tr.W, tr.H, tr.FPS

# Boxes in the recording's pixels (the stage as place.ps1 lays it out: the strip at the top, the
# monitor window 2480 x 1230 under it).
HEAD = (0, 330, 1300, 1061)  # the head and the sensor rows on Live
RHYTHMS = (1040, 194, 2469, 998)
CHART = (1040, 636, 2469, 1440)
SIGNALS = (60, 300, 1700, 1222)
OXYGEN = (1860, 640, 2500, 960)  # the blood oxygen card, close
STRIP = (420, 0, 2140, 967)  # the strip with its panel open
CHAT = (480, 0, 2080, 900)  # the strip's chat: the question, the answer and its card
PILL = (380, 0, 1340, 540)  # the pill, close: it is small on the screen
DAY = (200, 128, 2360, 1343)
FIT = (40, 200, 1500, 1021)
VIEWS = (90, 424, 1466, 996)  # where the sensors sit, with the view switch


def scenes(folder: Path) -> dict[str, float]:
    out: dict[str, float] = {}
    for line in (folder / "scenes.txt").read_text(encoding="utf-8-sig").splitlines():
        if "\t" in line:
            t, name = line.split("\t", 1)
            out[name.strip()] = float(t)
    return out


def main() -> int:
    folder = Path(sys.argv[1]).resolve()
    out = Path(sys.argv[2] if len(sys.argv) > 2 else "mufuse-reel.mp4").resolve()
    video = folder / "real.mp4"
    s = scenes(folder)
    pill_folder = Path(sys.argv[3]).resolve() if len(sys.argv) > 3 else None
    pill_video = pill_folder / "real.mp4" if pill_folder else video
    p = scenes(pill_folder) if pill_folder else s
    chat_folder = Path(sys.argv[4]).resolve() if len(sys.argv) > 4 else None
    chat_video = chat_folder / "real.mp4" if chat_folder else video
    c = scenes(chat_folder) if chat_folder else s

    def at(name: str, after: float, seconds: float) -> tuple[float, float]:
        return s[name] + after, s[name] + after + seconds

    # Each shot with its part of the story, which make_music.py scores: the brain's six shots make
    # seven bars of three seconds and the desk's seven shots ten, so each starts on a downbeat.
    shots: list[tuple[str, Frames]] = [
        ("intro", tr.intro(behind=frames(video, *at("signals", 1.5, 3.4)))),  # the raw signal
        # the brain first
        (
            "brain",
            shot(video, *at("map-theta", 0.4, 5.6), "See your brain.", "Live", HEAD, (1, 1.1)),
        ),
        (
            "brain",
            shot(video, *at("map-alpha", 0.2, 2.6), "Every rhythm, as it moves.", box=RHYTHMS),
        ),
        ("brain", shot(video, *at("live", 1.0, 3.0), "Against your own usual.", box=CHART)),
        (
            "brain",
            shot(
                video,
                *at("bars", 0.2, 3.0),
                "Every sensor, at a glance.",
                box=HEAD,
                zoom=(1.04, 1.12),
            ),
        ),
        ("brain", shot(video, *at("signals", 1.0, 3.4), "Raw signal. Heart.", "Signals", SIGNALS)),
        (
            "brain",
            shot(
                video,
                *at("oxygen", 0.6, 3.4),
                "Brain blood oxygen (fNIRS)",
                "Experimental",
                OXYGEN,
                zoom=(1.0, 1.08),
            ),
        ),
        # at the desk
        (
            "desk",
            shot(
                video,
                *at("strip-checkin", -3.0, 3.0),  # the strip quiet at the top, before the click
                "Right at the top of your screen.",
                "At your desk",
                zoom=(1.0, 1.03),
            ),
        ),
        # the panel open, an answer picked and noted
        ("desk", shot(video, *at("strip-checkin", 1.2, 4.6), "Check in any time.", box=STRIP)),
        # the local model's answer (the wait for it is cut), on screen long enough to read
        (
            "desk",
            shot(
                chat_video,
                c["strip-ask"],
                c["strip-ask"] + 3.6,
                "Ask what changed.",
                "Local AI · on this PC",
                CHAT,
            ),
        ),
        (
            "desk",
            shot(
                chat_video,
                c["strip-card"],
                c["strip-card"] + 4.8,
                "It answers from your own numbers.",
                box=CHAT,
                zoom=(1.03, 1.08),
            ),
        ),
        (
            "desk",
            shot(
                pill_video,
                p["pill"] - 0.6,
                p["pill"] + 3.6,
                "Shrink it. Stay in flow.",
                box=PILL,
                zoom=(1.0, 1.06),
            ),
        ),
        # the rest
        ("desk", shot(video, *at("day", 1.5, 3.4), "Your day, in context.", "Look back", DAY)),
        # the head and the band turned through each side
        (
            "desk",
            shot(video, *at("views", 0.0, 6.4), "Every sensor, from every side.", "Fit", VIEWS),
        ),
        ("statement", tr.statement("Local. Private. Yours.", frames(video, *at("live", 2.0, 3.2)))),
        ("outro", tr.outro(behind=frames(video, *at("alldata", 2.0, 5.2)))),  # All data behind
    ]
    encode = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24"]
    encode += ["-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "slow"]
    encode += ["-crf", "14", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    enc = subprocess.Popen(encode, stdin=subprocess.PIPE)
    assert enc.stdin is not None
    n = 0
    cuts: list[tuple[float, str]] = []
    last: Image.Image | None = None
    for part, each in shots:
        cuts.append((n / FPS, part))
        shown = last
        for j, im in enumerate(each):
            if last is not None and j < tr.CUT:
                im = Image.blend(last, im, (j + 1) / (tr.CUT + 1))
            enc.stdin.write(im.tobytes())
            n += 1
            shown = im
        last = shown
    if last is not None:
        for j in range(12):
            enc.stdin.write(Image.blend(last, Image.new("RGB", (W, H)), (j + 1) / 12).tobytes())
            n += 1
    enc.stdin.close()
    enc.wait()
    cuts.append((n / FPS, "end"))
    lines = "".join(f"{t:.3f}\t{part}\n" for t, part in cuts)
    out.with_suffix(".cuts.txt").write_text(lines, encoding="utf-8")
    print(f"{out} ({n / FPS:.1f} s, {W}x{H}, {FPS} fps)")
    return enc.returncode


if __name__ == "__main__":
    sys.exit(main())
