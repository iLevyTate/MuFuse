"""Make the MuFuse trailer from a real recording of the app (032): about 47 seconds, 2560 x 1440,
30 fps, every shot a slice of the screen recording made by record.ps1 (the real strip and monitor
window, run by the engine on the simulator), whole or slowly pushing in, with the logo, titles
and pacing of make_trailer.py.

    uv run --with pillow python scripts/demo/make_trailer_real.py RECORDING.mp4 OUT.mp4

Shot times follow the scenes in the recording's scenes.txt; boxes are in the recording's pixels.
"""

from __future__ import annotations

import subprocess
import sys
from collections.abc import Iterator
from pathlib import Path

from PIL import Image, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_trailer as tr  # the logo, titles, cards and timing are shared

W, H, FPS = tr.W, tr.H, tr.FPS
SRC = (2560, 1440)  # the recording's size
Frames = Iterator[Image.Image]


def frames(video: Path, t0: float, t1: float) -> Frames:
    """The recording's frames from t0 to t1 seconds."""
    cmd = [
        "ffmpeg",
        "-loglevel",
        "error",
        "-ss",
        f"{t0:.3f}",
        "-t",
        f"{t1 - t0:.3f}",
        "-i",
        str(video),
    ]
    cmd += ["-f", "rawvideo", "-pix_fmt", "rgb24", "-"]
    p = subprocess.Popen(cmd, stdout=subprocess.PIPE)
    assert p.stdout is not None
    size = SRC[0] * SRC[1] * 3
    while chunk := p.stdout.read(size):
        if len(chunk) < size:
            break
        yield Image.frombytes("RGB", SRC, chunk)
    p.wait()


def shot(
    video: Path,
    t0: float,
    t1: float,
    title: str,
    kicker: str = "",
    box: tuple[int, int, int, int] = (0, 0, *SRC),
    zoom: tuple[float, float] = (1.0, 1.05),
) -> Frames:
    """A slice of the recording, cropped to `box` (widened to 16:9), slowly pushing in, titled."""
    x0, y0, x1, y1 = box
    cx, cy, w, h = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0
    if w / h < 16 / 9:
        w = h * 16 / 9
    else:
        h = w * 9 / 16
    n = max(1, round((t1 - t0) * FPS) - 1)
    for j, im in enumerate(frames(video, t0, t1)):
        z = zoom[0] + (zoom[1] - zoom[0]) * tr.ease(j / n)
        ww, hh = w / z, h / z
        left = min(max(0.0, cx - ww / 2), SRC[0] - ww)
        top = min(max(0.0, cy - hh / 2), SRC[1] - hh)
        im = im.crop((round(left), round(top), round(left + ww), round(top + hh)))
        im = im.resize((W, H), Image.Resampling.LANCZOS)
        if ww < W * 0.9:  # pushed in past the recording's own pixels: a little crisper
            im = im.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))
        im.paste((0, 0, 0), (0, 0), tr.VIGNETTE)
        yield tr.titled(im, title, j, kicker)


def main() -> int:
    video = Path(sys.argv[1]).resolve()
    out = Path(sys.argv[2] if len(sys.argv) > 2 else "mufuse-trailer-real.mp4").resolve()
    head = (0, 330, 1300, 1061)  # the head on Live, in the recording's pixels
    rhythms = (1040, 194, 2469, 998)
    chart = (1040, 636, 2469, 1440)
    stripped = (420, 0, 2140, 967)  # the strip with its panel open
    chat = (500, 300, 2050, 1172)  # closer on the chat, its reply above the title
    shots: list[Frames] = [
        tr.intro(behind=frames(video, 27.0, 30.4)),  # the raw signal runs behind the logo
        # the brain first
        shot(
            video, 10.4, 15.4, "See your brain.", "Live", head, (1.0, 1.1)
        ),  # alpha, then theta, beta
        shot(video, 2.0, 5.0, "Every rhythm, as it happens.", box=rhythms),
        shot(video, 4.4, 7.4, "Against your own usual.", box=chart),
        shot(video, 1.4, 3.9, "Every sensor, live.", box=head, zoom=(1.04, 1.12)),
        shot(
            video, 27.5, 31.0, "Raw signal. Heart. Blood oxygen.", "Signals", (60, 300, 1700, 1222)
        ),
        # at the desk
        shot(
            video, 40.0, 43.0, "Right at the top of your screen.", "At your desk", zoom=(1.0, 1.03)
        ),
        shot(video, 43.8, 47.3, "Check in any time.", box=stripped),
        shot(video, 53.0, 60.4, "Talk it through.", "On your own computer", chat, (1.0, 1.04)),
        # the rest
        shot(video, 83.5, 86.7, "Your day, in context.", "Look back", (200, 128, 2360, 1343)),
        shot(video, 73.9, 77.4, "A good fit, sensor by sensor.", "Fit", (40, 200, 1500, 1021)),
        tr.statement("Local. Private. Yours.", frames(video, 3.2, 6.4)),  # the rhythms move behind
        tr.outro(behind=frames(video, 34.0, 39.2)),  # All data scrolls behind the last card
    ]
    encode = ["ffmpeg", "-y", "-loglevel", "error", "-f", "rawvideo", "-pix_fmt", "rgb24"]
    encode += ["-s", f"{W}x{H}", "-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "slow"]
    encode += ["-crf", "14", "-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    enc = subprocess.Popen(encode, stdin=subprocess.PIPE)
    assert enc.stdin is not None
    n = 0
    last: Image.Image | None = None
    for s in shots:
        shown = last
        for j, im in enumerate(s):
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
    print(f"{out} ({n / FPS:.1f} s, {W}x{H}, {FPS} fps)")
    return enc.returncode


if __name__ == "__main__":
    sys.exit(main())
