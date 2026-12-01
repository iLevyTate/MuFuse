"""Make the MuFuse demo video from the demo film's frames (024).

    cd app && MUFUSE_FILM=1 flutter test test/demo_film_test.dart
    uv run --with pillow python scripts/demo/make_video.py OUT.mp4

The film test plays a simulated stream into the real monitor window and writes a frame every
1/8 s to app/build/film/, with script.txt saying when each scene starts and where each tap
lands. This puts each frame on a 1920 x 1080 card with the scene's caption, marks each tap,
adds a title and an end card, and joins them into an MP4. No window, mouse or keyboard is used.
"""

from __future__ import annotations

import shutil
import subprocess
import sys
import tempfile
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
FRAME_H = 920  # the window's height on the card
TAP_FRAMES = 6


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


def read_script() -> tuple[list[tuple[int, str, str]], list[tuple[int, float, float]], int]:
    scenes, taps, end = [], [], 0
    for line in (FILM / "script.txt").read_text(encoding="utf-8").splitlines():
        kind, *rest = line.split("\t")
        if kind == "scene":
            scenes.append((int(rest[0]), rest[1], rest[2]))
        elif kind == "tap":
            taps.append((int(rest[0]), float(rest[1]), float(rest[2])))
        elif kind == "end":
            end = int(rest[0])
    return scenes, taps, end


def compose(i: int, scenes, taps, fonts) -> Image.Image:
    shot = Image.open(FILM / f"{i:05d}.png").convert("RGB")
    k = FRAME_H / shot.height
    shot = shot.resize((round(shot.width * k), FRAME_H), Image.LANCZOS)
    x, y = (W - shot.width) // 2, 28
    im = Image.new("RGB", (W, H), BG)
    im.paste(shot, (x, y))
    d = ImageDraw.Draw(im, "RGBA")
    d.rounded_rectangle(
        (x - 1, y - 1, x + shot.width, y + shot.height), radius=10, outline=(40, 45, 52), width=2
    )
    for f, tx, ty in taps:  # a ring that grows and fades where the tap landed
        age = i - f
        if 0 <= age < TAP_FRAMES:
            r = 16 + 7 * age
            a = int(230 * (1 - age / TAP_FRAMES))
            cx, cy = x + tx * k, y + ty * k
            d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(*COBALT, a), width=4)
    title, caption = next(((t, c) for f, t, c in reversed(scenes) if f <= i), ("", ""))
    t_font, c_font = fonts
    tw = d.textlength(title + "   ", font=t_font)
    left = (W - tw - d.textlength(caption, font=c_font)) / 2
    cy = y + FRAME_H + (H - y - FRAME_H) / 2
    d.text((left, cy), title, fill=COBALT, font=t_font, anchor="lm")
    d.text((left + tw, cy), caption, fill=INK, font=c_font, anchor="lm")
    return im


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "mufuse-demo.mp4").resolve()
    scenes, taps, end = read_script()
    fonts = (font("IBMPlexSans-SemiBold.ttf", 36), font("IBMPlexSans-Regular.ttf", 32))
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
            card(
                "MuFuse",
                "See your own brain and body signals, live, in plain words.",
                "Muse S Athena · simulated data in this video · not a medical device",
            ),
            3 * FPS,
        )
        for i in range(end):
            put(compose(i, scenes, taps, fonts))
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
