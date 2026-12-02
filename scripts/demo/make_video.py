"""Make the MuFuse demo video from the demo film's frames (024, 027, 028).

    cd app && MUFUSE_FILM=1 flutter test test/demo_film_test.dart
    uv run --with pillow python scripts/demo/make_video.py OUT.mp4

The film test writes three parts at 30 frames a second, each with a script.txt saying when each
scene starts and where each tap lands: app/build/film/strip/ (the desk strip noticing a change,
asking, and the chat), window1/ and window2/ (every view of the monitor window, live). This puts
each frame on a made-up desktop at 2560 x 1440: rounded windows with a shadow, a pointer that
glides to each tap, the scene's caption; adds a title, a card between the parts and an end card,
crossfades between them, and streams it all into an MP4. No window, mouse or keyboard is used.
"""

from __future__ import annotations

import subprocess
import sys
from collections.abc import Callable, Iterator
from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FILM = ROOT / "app" / "build" / "film"
FONTS = ROOT / "app" / "assets" / "fonts"
W, H = 2560, 1440
U = W / 1920  # the layout below is in 1920 x 1080 units
FPS = 30
BG = (13, 15, 17)
INK = (241, 243, 246)
SOFT = (154, 163, 174)
COBALT = (91, 141, 239)
GLIDE = int(0.65 * FPS)  # frames the pointer takes to reach a button
FADE = int(0.4 * FPS)  # frames of crossfade between parts
CAPTION_Y = 990

Scene = tuple[int, str, str]
Tap = tuple[int, float, float]
SANS = "IBMPlexSans-Regular.ttf"
SEMI = "IBMPlexSans-SemiBold.ttf"


def u(x: float) -> int:
    return round(x * U)


def font(name: str, size: float) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FONTS / name), u(size))


def card(title: str, line: str, small: str) -> Image.Image:
    im = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(im)
    d.text((W / 2, H / 2 - u(60)), title, fill=INK, font=font(SEMI, 96), anchor="mm")
    d.text((W / 2, H / 2 + u(40)), line, fill=SOFT, font=font(SANS, 40), anchor="mm")
    d.text((W / 2, H - u(90)), small, fill=SOFT, font=font(SANS, 24), anchor="mm")
    return im


# The desktop -------------------------------------------------------------------------------------

DOC = (
    "Revenue grew 12% over the quarter, led by the new subscription plans. Most of the gain came "
    "in the second month, after the pricing page was simplified and the trial was extended to "
    "thirty days. Churn held steady at 3.1%. "
    "Support tickets fell by a fifth once the setup guide was rewritten. The team plans to apply "
    "the same approach to billing questions next quarter, starting with the invoice emails."
)


def wallpaper() -> Image.Image:
    small = Image.new("RGB", (192, 108))
    d = ImageDraw.Draw(small)
    for y in range(108):
        t = y / 108
        d.line((0, y, 192, y), fill=(int(24 - 10 * t), int(30 - 12 * t), int(52 - 22 * t)))
    for cx, cy, r, c in (
        (40, 30, 60, (70, 110, 220)),
        (160, 85, 70, (40, 140, 160)),
        (120, 10, 40, (120, 80, 190)),
    ):
        blob = Image.new("L", (192, 108))
        ImageDraw.Draw(blob).ellipse((cx - r, cy - r, cx + r, cy + r), fill=70)
        small.paste(
            Image.new("RGB", (192, 108), c), (0, 0), blob.filter(ImageFilter.GaussianBlur(28))
        )
    return small.resize((W, H), Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(u(6)))


def shadowed(
    im: Image.Image, box: tuple[int, int, int, int], radius: int, spread: int = 28, alpha: int = 120
) -> None:
    """A soft shadow under the rounded rectangle `box` on `im`."""
    x0, y0, x1, y1 = box
    pad = spread * 2
    shade = Image.new("L", (x1 - x0 + 2 * pad, y1 - y0 + 2 * pad))
    drop = spread // 3
    ImageDraw.Draw(shade).rounded_rectangle(
        (pad, pad + drop, x1 - x0 + pad, y1 - y0 + pad + drop), radius=radius, fill=alpha
    )
    shade = shade.filter(ImageFilter.GaussianBlur(spread / 2))
    im.paste(Image.new("RGB", shade.size, (0, 0, 0)), (x0 - pad, y0 - pad), shade)


def app_window(
    im: Image.Image, box: tuple[int, int, int, int], title: str, *, dim: bool = False
) -> None:
    """A plain light app window with a title bar (no real system's look)."""
    x0, y0, x1, _ = box
    shadowed(im, box, u(12))
    d = ImageDraw.Draw(im)
    body, bar = ((236, 238, 241), (220, 223, 228)) if dim else ((248, 249, 251), (232, 235, 239))
    d.rounded_rectangle(box, radius=u(12), fill=body)
    d.rounded_rectangle((x0, y0, x1, y0 + u(44)), radius=u(12), fill=bar)
    d.rectangle((x0, y0 + u(30), x1, y0 + u(44)), fill=bar)
    d.text(
        ((x0 + x1) / 2, y0 + u(22)), title, fill=(96, 102, 112), font=font(SANS, 17), anchor="mm"
    )
    for j in range(3):  # plain marks on the right of the title bar
        cx = x1 - u(28) - u(34) * j
        d.line((cx - u(6), y0 + u(22), cx + u(6), y0 + u(22)), fill=(140, 146, 156), width=u(2))


def desktop() -> tuple[Image.Image, Callable[[Image.Image, int], None]]:
    """The made-up desktop, and a function that draws the document's typing on a frame."""
    im = wallpaper()
    d = ImageDraw.Draw(im)
    app_window(im, (u(120), u(250), u(980), u(900)), "Inbox", dim=True)  # mail, behind
    for j in range(9):
        y = u(320) + j * u(62)
        d.ellipse((u(150), y, u(186), y + u(36)), fill=(205, 210, 220))
        d.rounded_rectangle(
            (u(204), y + u(4), u(204) + u(180 + 37 * (j % 4)), y + u(14)),
            radius=u(5),
            fill=(196, 201, 210),
        )
        d.rounded_rectangle(
            (u(204), y + u(22), u(620) - u(29 * (j % 3)), y + u(30)),
            radius=u(4),
            fill=(214, 218, 225),
        )
    box = (u(420), u(170), u(1720), u(940))  # the document being written
    app_window(im, box, "Report draft")
    x0, y0, x1, y1 = box
    d.rectangle((x0 + 1, y0 + u(44), x1 - 1, y0 + u(92)), fill=(242, 244, 247))  # the toolbar
    for j, (glyph, f) in enumerate(
        (("B", font(SEMI, 17)), ("I", font(SANS, 17)), ("U", font(SANS, 17)))
    ):
        d.text((x0 + u(40) + u(38) * j, y0 + u(68)), glyph, fill=(70, 76, 86), font=f, anchor="mm")
    for j in range(3):
        bx = x0 + u(170) + u(40) * j
        for k in range(3):
            w = u(18) if k != 1 or j == 1 else u(12)
            d.line(
                (bx, y0 + u(58) + u(8) * k, bx + w, y0 + u(58) + u(8) * k),
                fill=(110, 116, 126),
                width=u(2),
            )
    d.rounded_rectangle(
        (x0 + u(330), y0 + u(56), x0 + u(470), y0 + u(80)),
        radius=u(6),
        outline=(200, 205, 212),
        width=u(1),
    )
    d.text(
        (x0 + u(342), y0 + u(68)),
        "IBM Plex Sans",
        fill=(90, 96, 106),
        font=font(SANS, 14),
        anchor="lm",
    )
    d.line((x0 + u(260), y0 + u(92), x0 + u(260), y1 - u(12)), fill=(228, 231, 236), width=u(1))
    d.text((x0 + u(32), y0 + u(124)), "OUTLINE", fill=(140, 146, 156), font=font(SEMI, 13))
    for j, item in enumerate(("Summary", "Revenue", "Customers", "Support", "Next quarter")):
        y = y0 + u(160) + j * u(36)
        if j == 1:
            d.rounded_rectangle(
                (x0 + u(20), y - u(8), x0 + u(240), y + u(24)), radius=u(6), fill=(225, 232, 248)
            )
        d.text(
            (x0 + u(32), y),
            item,
            fill=(50, 56, 66) if j == 1 else (110, 116, 126),
            font=font(SANS, 16),
        )
    d.text((x0 + u(310), y0 + u(130)), "Quarterly report", fill=(26, 30, 36), font=font(SEMI, 36))
    d.text((x0 + u(310), y0 + u(186)), "Revenue", fill=(40, 46, 56), font=font(SEMI, 22))
    d.rectangle((0, H - u(56), W, H), fill=(14, 16, 21))  # the taskbar
    for j, c in enumerate(
        ((91, 141, 239), (232, 160, 72), (96, 186, 140), (200, 108, 150), (150, 160, 175))
    ):
        cx = W / 2 - u(150) + u(60) * j
        d.rounded_rectangle((cx - u(18), H - u(46), cx + u(18), H - u(10)), radius=u(9), fill=c)
        if j == 1:  # the document app, open
            d.line((cx - u(8), H - u(5), cx + u(8), H - u(5)), fill=INK, width=u(3))
    d.text((W - u(28), H - u(38)), "10:42", fill=(226, 230, 236), font=font(SANS, 16), anchor="rm")
    d.text(
        (W - u(28), H - u(18)), "Tue 14 Nov", fill=(150, 158, 170), font=font(SANS, 13), anchor="rm"
    )
    for j in range(3):  # signal arcs
        r = u(5 + 5 * j)
        cx, cy = W - u(150), H - u(18)
        d.arc((cx - r, cy - r, cx + r, cy + r), 225, 315, fill=(200, 206, 214), width=u(2))
    body = font(SANS, 18)
    left, top, right = x0 + u(310), y0 + u(228), x1 - u(70)

    def typing(frame_im: Image.Image, shown: int) -> None:
        """The first `shown` letters of the paragraph, wrapped, with the caret after them."""
        dd = ImageDraw.Draw(frame_im)
        lines, line = [], ""
        for wd in DOC[:shown].split(" "):
            trial = f"{line} {wd}".strip()
            if line and dd.textlength(trial, font=body) > right - left:
                lines.append(line)
                line = wd
            else:
                line = trial
        lines.append(line)
        y = top
        for ln in lines:
            dd.text((left, y), ln, fill=(52, 58, 68), font=body)
            y += u(34)
        cx = left + dd.textlength(lines[-1], font=body) + u(2)
        dd.line((cx, y - u(32), cx, y - u(10)), fill=(40, 90, 210), width=u(2))

    return im, typing


# The pointer -------------------------------------------------------------------------------------


def pointer() -> Image.Image:
    """A plain arrow, white with a dark edge and a soft shadow."""
    s = U * 1.6
    pts = [(0, 0), (0, 17), (4.2, 13), (7, 19.5), (9.6, 18.4), (6.9, 12.2), (12.2, 12.2)]
    size = (u(40), u(48))
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    shade = Image.new("L", size)
    ImageDraw.Draw(shade).polygon([(u(6) + x * s, u(8) + y * s) for x, y in pts], fill=110)
    im.paste((0, 0, 0, 255), (0, 0), shade.filter(ImageFilter.GaussianBlur(u(3))))
    edge = (20, 22, 26, 255)
    ImageDraw.Draw(im).polygon(
        [(u(4) + x * s, u(4) + y * s) for x, y in pts],
        fill=(255, 255, 255, 255),
        outline=edge,
        width=u(2),
    )
    return im


def ease(t: float) -> float:
    return t * t * (3 - 2 * t)


def pointer_at(taps: list[Tap], i: int, rest: tuple[float, float]) -> tuple[float, float]:
    """Where the pointer is at frame `i`: gliding to each tap just before it, then still."""
    at = rest
    for f, x, y in taps:
        if i >= f:
            at = (x, y)
            continue
        start = f - GLIDE
        if i <= start:
            return at
        t = ease((i - start) / GLIDE)
        return (at[0] + (x - at[0]) * t, at[1] + (y - at[1]) * t)
    return at


# Parts -------------------------------------------------------------------------------------------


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


@dataclass
class Place:
    width: int | None = None  # scale each frame to this width, or
    height: int | None = None  # to this height
    top: int = 0
    radius: int = u(14)


class Part:
    """One part of the film on the desktop: each frame scaled, rounded and shadowed, with the
    pointer, a ring at each tap and the scene's caption."""

    def __init__(
        self,
        folder: Path,
        place: Place,
        ground: Image.Image,
        typing: Callable[[Image.Image, int], None] | None = None,
        typed: Callable[[int], int] = lambda i: 0,
    ):
        self.folder, self.place, self.ground, self.typing, self.typed = (
            folder,
            place,
            ground,
            typing,
            typed,
        )
        self.scenes, raw_taps, self.end = read_script(folder)
        first = Image.open(folder / "00000.png")
        self.k = place.width / first.width if place.width else (place.height or H) / first.height
        self.x = (W - round(first.width * self.k)) // 2
        self.taps = [(f, self.x + x * self.k, place.top + y * self.k) for f, x, y in raw_taps]
        self.rest = (W * 0.78, H * 0.80)
        self.arrow = pointer()
        self.pressed = self.arrow.resize(
            (round(self.arrow.width * 0.9), round(self.arrow.height * 0.9))
        )
        self.title_font = font(SEMI, 32)
        self.caption_font = font(SANS, 29)
        self.captions = True  # the trailer draws its own titles instead

    def frame(self, i: int) -> Image.Image:
        shot = Image.open(self.folder / f"{i:05d}.png").convert("RGB")
        shot = shot.resize(
            (round(shot.width * self.k), round(shot.height * self.k)), Image.Resampling.LANCZOS
        )
        im = self.ground.copy()
        if self.typing:
            self.typing(im, self.typed(i))
        y = self.place.top
        box = (self.x, y, self.x + shot.width, y + shot.height)
        shadowed(im, box, self.place.radius, spread=u(30), alpha=150)
        mask = Image.new("L", shot.size)
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, shot.width - 1, shot.height - 1), radius=self.place.radius, fill=255
        )
        im.paste(shot, (self.x, y), mask)
        d = ImageDraw.Draw(im, "RGBA")
        d.rounded_rectangle(box, radius=self.place.radius, outline=(255, 255, 255, 28), width=u(1))
        for f, tx, ty in self.taps:  # a ring where the tap landed
            age = i - f
            if 0 <= age < 18:
                r = u(14) + U * 2.2 * age
                d.ellipse(
                    (tx - r, ty - r, tx + r, ty + r),
                    outline=(*COBALT, int(230 * (1 - age / 18))),
                    width=u(4),
                )
        px, py = pointer_at(self.taps, i, self.rest)
        arrow = self.pressed if any(0 <= i - f < 4 for f, _, _ in self.taps) else self.arrow
        im.paste(arrow, (round(px - u(4)), round(py - u(4))), arrow)
        if not self.captions:
            return im
        title, caption = next(((t, c) for f, t, c in reversed(self.scenes) if f <= i), ("", ""))
        tw = d.textlength(title + "   ", font=self.title_font)
        width = tw + d.textlength(caption, font=self.caption_font)
        left = (W - width) / 2
        cy = u(CAPTION_Y)
        d.rounded_rectangle(
            (left - u(26), cy - u(30), left + width + u(26), cy + u(28)),
            radius=u(16),
            fill=(8, 10, 13, 230),
        )
        d.text((left, cy), title, fill=COBALT, font=self.title_font, anchor="lm")
        d.text((left + tw, cy), caption, fill=INK, font=self.caption_font, anchor="lm")
        return im

    def frames(self) -> Iterator[Image.Image]:
        for i in range(self.end):
            yield self.frame(i)


def held(im: Image.Image, seconds: float) -> Iterator[Image.Image]:
    for _ in range(int(seconds * FPS)):
        yield im


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "mufuse-demo.mp4").resolve()
    small = "Muse S Athena · simulated data, example chat replies · not a medical device"
    ground, typing = desktop()
    written = ground.copy()
    typing(written, len(DOC))  # behind the window: the document as written
    strip = Part(
        FILM / "strip",
        Place(width=u(1300), top=u(22)),
        ground,
        typing,
        lambda i: min(len(DOC), int(i * 34 / FPS)),
    )
    windows = [
        Part(FILM / p, Place(height=u(920), top=u(30)), written) for p in ("window1", "window2")
    ]
    segments: list[Iterator[Image.Image]] = [
        held(
            card("MuFuse", "Notices when your signal changes, asks, and talks it through.", small),
            3,
        ),
        strip.frames(),
        held(
            card("Look closer", "Every view of your signal, live, against your own usual.", small),
            2,
        ),
        windows[0].frames(),
        windows[1].frames(),
        held(card("MuFuse", "Local. Private. Yours.", "github.com/iLevyTate/MuFuse"), 3),
    ]
    encode = [
        "ffmpeg",
        "-y",
        "-loglevel",
        "error",
        "-f",
        "rawvideo",
        "-pix_fmt",
        "rgb24",
        "-s",
        f"{W}x{H}",
    ]
    encode += ["-r", str(FPS), "-i", "-", "-c:v", "libx264", "-preset", "slow", "-crf", "14"]
    encode += ["-pix_fmt", "yuv420p", "-movflags", "+faststart", str(out)]
    enc = subprocess.Popen(encode, stdin=subprocess.PIPE)
    assert enc.stdin is not None
    black = Image.new("RGB", (W, H))
    n = 0
    last: Image.Image | None = None
    for seg in segments:
        shown = last
        for j, im in enumerate(seg):
            if last is not None and j < FADE:  # a short crossfade into each part
                im = Image.blend(last, im, (j + 1) / (FADE + 1))
            if n < FADE:  # in from black
                im = Image.blend(black, im, (n + 1) / (FADE + 1))
            enc.stdin.write(im.tobytes())
            n += 1
            shown = im
        last = shown
    if last is not None:
        for j in range(FADE):  # out to black
            enc.stdin.write(Image.blend(last, black, (j + 1) / FADE).tobytes())
            n += 1
    enc.stdin.close()
    enc.wait()
    print(f"{out} ({n / FPS:.0f} s, {W}x{H}, {FPS} fps)")
    return enc.returncode


if __name__ == "__main__":
    sys.exit(main())
