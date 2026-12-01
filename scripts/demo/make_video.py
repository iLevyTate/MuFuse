"""Make the MuFuse demo video from the demo film's frames (024, 027).

    cd app && MUFUSE_FILM=1 flutter test test/demo_film_test.dart
    uv run --with pillow python scripts/demo/make_video.py OUT.mp4

The film test writes two parts, a frame every 1/8 s, each with a script.txt saying when each
scene starts and where each tap lands: app/build/film/strip/ (the desk strip noticing a change,
asking, and the chat) and app/build/film/window/ (every view of the monitor window, live). This
puts each frame on a 1920 x 1080 card with its scene's caption, marks each tap, adds a title, a
card between the parts and an end card, and joins them into an MP4. No window, mouse or keyboard
is used.
"""

from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
from collections.abc import Callable
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FILM = ROOT / "app" / "build" / "film"
FONTS = ROOT / "app" / "assets" / "fonts"
W, H = 1920, 1080
FPS = 8
BG = (13, 15, 17)
INK = (241, 243, 246)
SOFT = (154, 163, 174)
COBALT = (91, 141, 239)
EDGE = (40, 45, 52)
TAP_FRAMES = 6
CAPTION_Y = 1012

Scene = tuple[int, str, str]
Tap = tuple[int, float, float]
Placed = tuple[Image.Image, int, int, float]


def font(name: str, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), size)


def card(title: str, line: str, small: str) -> Image.Image:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    d.text(
        (W / 2, H / 2 - 60), title, fill=INK, font=font("IBMPlexSans-SemiBold.ttf", 96), anchor="mm"
    )
    d.text(
        (W / 2, H / 2 + 40), line, fill=SOFT, font=font("IBMPlexSans-Regular.ttf", 40), anchor="mm"
    )
    d.text((W / 2, H - 90), small, fill=SOFT, font=font("IBMPlexSans-Regular.ttf", 24), anchor="mm")
    return im


def read_script(part: Path) -> tuple[list[Scene], list[Tap], int]:
    scenes: list[Scene] = []
    taps: list[Tap] = []
    end = 0
    for line in (part / "script.txt").read_text(encoding="utf-8").splitlines():
        kind, *rest = line.split("\t")
        if kind == "scene":
            scenes.append((int(rest[0]), rest[1], rest[2]))
        elif kind == "tap":
            taps.append((int(rest[0]), float(rest[1]), float(rest[2])))
        elif kind == "end":
            end = int(rest[0])
    return scenes, taps, end


def desktop() -> Image.Image:
    """A plain made-up desktop for the strip to sit on: a wallpaper, a document being written,
    a taskbar. Nothing in it is any real product's."""
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im, "RGBA")
    for y in range(H):  # a dark blue wallpaper, lighter towards the top
        u = y / H
        d.line((0, y, W, y), fill=(int(30 - 14 * u), int(38 - 18 * u), int(56 - 26 * u)))
    for cx, cy, r, a in ((380, 300, 520, 26), (1580, 820, 640, 20)):  # two soft glows
        for k in range(12, 0, -1):
            rr = r * k / 12
            d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr), fill=(*COBALT, a // 6))
    x0, y0, x1, y1 = 300, 210, 1620, 960  # the document window
    d.rounded_rectangle((x0 + 6, y0 + 10, x1 + 6, y1 + 10), radius=14, fill=(0, 0, 0, 90))
    d.rounded_rectangle((x0, y0, x1, y1), radius=14, fill=(246, 247, 249))
    d.rounded_rectangle((x0, y0, x1, y0 + 52), radius=14, fill=(229, 232, 237))
    d.rectangle((x0, y0 + 30, x1, y0 + 52), fill=(229, 232, 237))
    for j, c in enumerate(((196, 200, 207), (196, 200, 207), (196, 200, 207))):
        d.ellipse((x0 + 22 + 26 * j, y0 + 18, x0 + 38 + 26 * j, y0 + 34), fill=c)
    d.text(
        ((x0 + x1) / 2, y0 + 26),
        "Report draft",
        fill=(90, 96, 106),
        font=font("IBMPlexSans-Regular.ttf", 20),
        anchor="mm",
    )
    d.text(
        (x0 + 110, y0 + 110),
        "Quarterly report",
        fill=(30, 34, 40),
        font=font("IBMPlexSans-SemiBold.ttf", 38),
    )
    y = y0 + 190
    for w in (0.92, 0.88, 0.95, 0.6, 0, 0.9, 0.94, 0.85, 0.91, 0.4, 0, 0.93, 0.89, 0.7):
        if w:
            d.rounded_rectangle(
                (x0 + 110, y, x0 + 110 + int((x1 - x0 - 220) * w), y + 12),
                radius=6,
                fill=(214, 218, 225),
            )
        y += 34
    d.rectangle((0, H - 58, W, H), fill=(10, 12, 16, 235))  # the taskbar
    for j in range(5):
        cx = W / 2 - 120 + 60 * j
        d.rounded_rectangle(
            (cx - 18, H - 47, cx + 18, H - 11), radius=8, fill=(255, 255, 255, 40 if j != 2 else 80)
        )
    d.text(
        (W - 40, H - 29),
        "10:42",
        fill=(220, 224, 230),
        font=font("IBMPlexSans-Regular.ttf", 20),
        anchor="rm",
    )
    return im


class Composer:
    """Puts one part's frames on cards: `place` sizes a frame and says where it goes; with
    `ground`, the frames sit on that picture instead of the plain background."""

    def __init__(
        self, part: Path, place: Callable[[Image.Image], Placed], ground: Image.Image | None = None
    ):
        self.part = part
        self.place = place
        self.ground = ground
        self.scenes, self.taps, self.end = read_script(part)
        self.title_font = font("IBMPlexSans-SemiBold.ttf", 36)
        self.caption_font = font("IBMPlexSans-Regular.ttf", 32)

    def frame(self, i: int) -> Image.Image:
        shot, x, y, k = self.place(Image.open(self.part / f"{i:05d}.png").convert("RGB"))
        im = self.ground.copy() if self.ground else Image.new("RGB", (W, H), BG)
        im.paste(shot, (x, y))
        d = ImageDraw.Draw(im, "RGBA")
        d.rounded_rectangle(
            (x - 1, y - 1, x + shot.width, y + shot.height), radius=10, outline=EDGE, width=2
        )
        for f, tx, ty in self.taps:  # a ring that grows and fades where the tap landed
            age = i - f
            if 0 <= age < TAP_FRAMES:
                r = 16 + 7 * age
                a = int(230 * (1 - age / TAP_FRAMES))
                cx, cy = x + tx * k, y + ty * k
                d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(*COBALT, a), width=4)
        title, caption = next(((t, c) for f, t, c in reversed(self.scenes) if f <= i), ("", ""))
        tw = d.textlength(title + "   ", font=self.title_font)
        width = tw + d.textlength(caption, font=self.caption_font)
        left = (W - width) / 2
        if self.ground:  # a dark band so the caption reads over the desktop
            d.rounded_rectangle(
                (left - 28, CAPTION_Y - 34, left + width + 28, CAPTION_Y + 32),
                radius=16,
                fill=(8, 10, 13, 225),
            )
        d.text((left, CAPTION_Y), title, fill=COBALT, font=self.title_font, anchor="lm")
        d.text((left + tw, CAPTION_Y), caption, fill=INK, font=self.caption_font, anchor="lm")
        return im


def strip_place(shot: Image.Image) -> Placed:
    """The strip at the top of the screen, as it sits on a desk, growing down as it opens."""
    k = 1300 / shot.width
    shot = shot.resize((1300, round(shot.height * k)), Image.LANCZOS)
    return shot, (W - shot.width) // 2, 20, k


def window_place(shot: Image.Image) -> Placed:
    k = 920 / shot.height
    shot = shot.resize((round(shot.width * k), 920), Image.LANCZOS)
    return shot, (W - shot.width) // 2, 28, k


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "mufuse-demo.mp4").resolve()
    small = "Muse S Athena · simulated data, example chat replies · not a medical device"
    with tempfile.TemporaryDirectory() as tmp:
        n = 0

        def put(im: Image.Image, times: int = 1) -> None:
            nonlocal n
            first = Path(tmp) / f"{n:05d}.png"
            im.save(first)
            n += 1
            for _ in range(times - 1):
                shutil.copyfile(first, Path(tmp) / f"{n:05d}.png")
                n += 1

        put(
            card("MuFuse", "Notices when your signal changes, asks, and talks it through.", small),
            3 * FPS,
        )
        strip = Composer(FILM / "strip", strip_place, desktop())
        for i in range(strip.end):
            put(strip.frame(i))
        put(
            card("Look closer", "Every view of your signal, live, against your own usual.", small),
            2 * FPS,
        )
        window = Composer(FILM / "window", window_place)
        for i in range(window.end):
            put(window.frame(i))
        put(card("MuFuse", "Local. Private. Yours.", "github.com/iLevyTate/MuFuse"), 3 * FPS)
        total = n / FPS
        subprocess.run(
            [
                "ffmpeg",
                "-y",
                "-loglevel",
                "error",
                "-framerate",
                str(FPS),
                "-i",
                str(Path(tmp) / "%05d.png"),
                "-vf",
                f"fps=30,fade=t=in:st=0:d=0.6,fade=t=out:st={total - 0.8:.2f}:d=0.8",
                "-c:v",
                "libx264",
                "-crf",
                "18",
                "-pix_fmt",
                "yuv420p",
                str(out),
            ],
            check=True,
        )
    print(f"{out} ({total:.0f} s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
