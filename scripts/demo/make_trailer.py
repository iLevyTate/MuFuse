"""Make the MuFuse trailer (031): about 45 seconds of highlights at 2560 x 1440, 30 fps.

    cd app
    MUFUSE_FILM=1 flutter test test/demo_film_test.dart --plain-name "strip"
    MUFUSE_TRAILER=1 flutter test test/demo_trailer_test.dart --plain-name "part 1"
    MUFUSE_TRAILER=1 flutter test test/demo_trailer_test.dart --plain-name "part 2"
    cd .. && uv run --with pillow python scripts/demo/make_trailer.py OUT.mp4

The logo draws itself; then the brain states first, as close-ups that slowly push in (the map,
the rhythms, the last two minutes, a blink, the raw signal); then the strip noticing, asking and
the chat, on the made-up desktop; the day, the fit, "Local. Private. Yours."; the logo again. A few
bold words on each shot, for a voiceover to carry the rest (scripts/demo/trailer-voiceover.md).
"""

from __future__ import annotations

import itertools
import math
import subprocess
import sys
from collections.abc import Iterator
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_video as mv  # the desktop, the pointer and the fonts are shared

W, H, FPS, U = mv.W, mv.H, mv.FPS, mv.U
u = mv.u
TRAILER = mv.ROOT / "app" / "build" / "trailer"
SCALE = 2.5  # the close-ups' pixels per window point (demo_trailer_test.dart)
WINDOW = (1280, 830)
CUT = 6  # frames of blend between shots
INK, SOFT, COBALT, BG = mv.INK, mv.SOFT, mv.COBALT, mv.BG
MUTED = (120, 128, 140)

Frames = Iterator[Image.Image]


# The logo ---------------------------------------------------------------------------------------


def _bezier(p0, p1, p2, p3=None, n=24):
    out = []
    for k in range(n + 1):
        t = k / n
        if p3 is None:
            x = (1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0]
            y = (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]
        else:
            x = (
                (1 - t) ** 3 * p0[0]
                + 3 * (1 - t) ** 2 * t * p1[0]
                + 3 * (1 - t) * t * t * p2[0]
                + t**3 * p3[0]
            )
            y = (
                (1 - t) ** 3 * p0[1]
                + 3 * (1 - t) ** 2 * t * p1[1]
                + 3 * (1 - t) * t * t * p2[1]
                + t**3 * p3[1]
            )
        out.append((x, y))
    return out


IMPULSE = [
    (3, 36),
    (11, 36),
    (14.5, 30),
    (18, 36),
    (23, 8),
    (30, 56),
    (34, 32),
    (36.5, 36),
    (40, 36),
]
BASELINE = [(52, 30), (52, 32), *_bezier((52, 32), (52, 36), (56, 36))[1:], (62, 36)]
MU = [
    [(42, 24), (42, 50)],
    [
        (42, 29),
        *_bezier((42, 29), (42, 33.5), (44.5, 36), (47, 36))[1:],
        *_bezier((47, 36), (49.5, 36), (52, 33.5), (52, 29))[1:],
    ],
    [(52, 24), (52, 32)],
]


def _partial(points: list[tuple[float, float]], f: float) -> list[tuple[float, float]]:
    """The first `f` (0 to 1) of a polyline, by length."""
    if f >= 1:
        return points
    lengths = [math.dist(a, b) for a, b in itertools.pairwise(points)]
    want = sum(lengths) * max(0.0, f)
    out = [points[0]]
    for (a, b), ln in zip(itertools.pairwise(points), lengths, strict=False):
        if want <= ln:
            t = want / ln if ln else 0
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            return out
        out.append(b)
        want -= ln
    return out


def _stroke(
    d: ImageDraw.ImageDraw, pts, k: float, ox: float, oy: float, width: float, colour
) -> None:
    xy = [(ox + x * k, oy + y * k) for x, y in pts]
    if len(xy) > 1:
        d.line(xy, fill=colour, width=round(width * k), joint="curve")
    r = width * k / 2
    for x, y in (xy[0], xy[-1]):
        d.ellipse((x - r, y - r, x + r, y + r), fill=colour)


def logo(size: int, drawn: float, mu: float) -> Image.Image:
    """The mark at `size` px: the cobalt impulse drawn up to `drawn`, the white mu at `mu` opacity,
    with a soft cobalt glow."""
    k = size / 64
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    line = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    _stroke(ImageDraw.Draw(line), _partial(IMPULSE, drawn), k, 0, 0, 4.5, (*COBALT, 255))
    glow = line.filter(ImageFilter.GaussianBlur(size / 40))
    im.alpha_composite(glow)
    im.alpha_composite(glow)
    im.alpha_composite(line)
    if mu > 0:
        white = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        dw = ImageDraw.Draw(white)
        _stroke(dw, BASELINE, k, 0, 0, 4.5, (238, 242, 246, 255))
        for part in MU:
            _stroke(dw, part, k, 0, 0, 6, (238, 242, 246, 255))
        white.putalpha(white.getchannel("A").point(lambda a: int(a * mu)))
        im.alpha_composite(white)
    return im


def ease(t: float) -> float:
    t = min(1.0, max(0.0, t))
    return t * t * (3 - 2 * t)


def soft(im: Image.Image, dark: float = 0.5, zoom: float = 1.0) -> Image.Image:
    """A frame of the app, blurred and dimmed, to move behind a card (032: no still cards); `zoom`
    pushes slowly in, so the card moves in every frame even when the app holds still."""
    w, h = im.width / zoom, im.height / zoom
    im = im.crop(
        (
            round((im.width - w) / 2),
            round((im.height - h) / 2),
            round((im.width + w) / 2),
            round((im.height + h) / 2),
        )
    )
    small = im.resize((W // 4, H // 4), Image.Resampling.BILINEAR).filter(
        ImageFilter.GaussianBlur(3)
    )
    return Image.blend(
        small.resize((W, H), Image.Resampling.BICUBIC), Image.new("RGB", (W, H), BG), dark
    )


def _ground(behind: Iterator[Image.Image] | None, i: int = 0, n: int = 1) -> Image.Image:
    frame = next(behind, None) if behind is not None else None
    zoom = 1.0 + 0.12 * i / max(1, n - 1)
    return soft(frame, zoom=zoom) if frame is not None else Image.new("RGB", (W, H), BG)


def intro(seconds: float = 3.2, behind: Iterator[Image.Image] | None = None) -> Frames:
    n = int(seconds * FPS)
    word = mv.font(mv.SEMI, 64)
    for i in range(n):
        t = i / FPS
        im = _ground(behind, i, n)
        mark = logo(u(300), ease(t / 1.1), ease((t - 0.9) / 0.6))
        im.paste(mark, ((W - mark.width) // 2, H // 2 - mark.height // 2 - u(70)), mark)
        a = ease((t - 1.3) / 0.6)
        if a > 0:
            d = ImageDraw.Draw(im, "RGBA")
            d.text(
                (W / 2, H / 2 + u(150) + (1 - a) * u(14)),
                "MuFuse",
                fill=(*INK, int(255 * a)),
                font=word,
                anchor="mm",
            )
        yield im


def outro(seconds: float = 5.0, behind: Iterator[Image.Image] | None = None) -> Frames:
    n = int(seconds * FPS)
    word, line, small = mv.font(mv.SEMI, 72), mv.font(mv.SANS, 30), mv.font(mv.SANS, 19)
    for i in range(n):
        t = i / FPS
        im = _ground(behind, i, n)
        mark = logo(u(220), ease(t / 0.8), ease((t - 0.5) / 0.5))
        im.paste(mark, ((W - mark.width) // 2, H // 2 - mark.height // 2 - u(150)), mark)
        d = ImageDraw.Draw(im, "RGBA")
        a = ease((t - 0.7) / 0.6)
        d.text((W / 2, H / 2 + u(20)), "MuFuse", fill=(*INK, int(255 * a)), font=word, anchor="mm")
        b = ease((t - 1.2) / 0.6)
        d.text(
            (W / 2, H / 2 + u(95)),
            "Free for Windows  ·  for the Muse S Athena",
            fill=(*SOFT, int(255 * b)),
            font=line,
            anchor="mm",
        )
        d.text(
            (W / 2, H / 2 + u(140)),
            "github.com/iLevyTate/MuFuse",
            fill=(*COBALT, int(255 * b)),
            font=line,
            anchor="mm",
        )
        c = ease((t - 1.6) / 0.6)
        d.text(
            (W / 2, H - u(60)),
            "Not a medical device. Not an official Muse application; "
            "Muse is a trademark of InteraXon Inc.",
            fill=(*MUTED, int(255 * c)),
            font=small,
            anchor="mm",
        )
        yield im


# Shots ------------------------------------------------------------------------------------------


def _vignette() -> Image.Image:
    small = Image.new("L", (160, 90))
    d = ImageDraw.Draw(small)
    for y in range(90):
        for x in range(160):
            r = math.hypot((x - 80) / 80, (y - 45) / 45)
            d.point((x, y), int(min(255, max(0, (r - 0.55) * 260))))
    return small.resize((W, H), Image.Resampling.BICUBIC).filter(ImageFilter.GaussianBlur(u(20)))


VIGNETTE = _vignette()
SHADE = Image.new("L", (1, H))
for _y in range(H):
    SHADE.putpixel((0, _y), int(245 * min(1.0, max(0.0, (_y / H - 0.45) / 0.4)) ** 1.1))
SHADE = SHADE.resize((W, H))


def titled(im: Image.Image, title: str, age: int, kicker: str = "") -> Image.Image:
    """A bold title in the lower left, rising in over a third of a second, over a dark fade."""
    if not title:
        return im
    im = im.copy()
    im.paste((0, 0, 0), (0, 0), SHADE)
    a = ease(age / 10)
    d = ImageDraw.Draw(im, "RGBA")
    x, y = u(96), H - u(150) + (1 - a) * u(18)
    if kicker:
        d.text(
            (x, y - u(92)), kicker.upper(), fill=(*COBALT, int(255 * a)), font=mv.font(mv.SEMI, 26)
        )
    d.text((x, y), title, fill=(*INK, int(255 * a)), font=mv.font(mv.SEMI, 60), anchor="ls")
    return im


def close_up(
    folder: str,
    start: int,
    end: int,
    box: tuple[float, float, float, float],
    title: str,
    kicker: str = "",
    zoom: tuple[float, float] = (1.0, 1.08),
) -> Frames:
    """Frames `start`..`end` of a close-up film, cropped to `box` (window points, widened to
    16:9), slowly pushing in, with a title."""
    x0, y0, x1, y1 = box
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    w, h = x1 - x0, y1 - y0
    if w / h < 16 / 9:
        w = h * 16 / 9
    else:
        h = w * 9 / 16
    for j, i in enumerate(range(start, end)):
        z = zoom[0] + (zoom[1] - zoom[0]) * ease(j / max(1, end - start - 1))
        ww, hh = w / z, h / z
        left = min(max(0.0, cx - ww / 2), WINDOW[0] - ww)
        top = min(max(0.0, cy - hh / 2), WINDOW[1] - hh)
        src = Image.open(TRAILER / folder / f"{i:05d}.png").convert("RGB")
        rect = tuple(round(v * SCALE) for v in (left, top, left + ww, top + hh))
        im = src.crop(rect).resize((W, H), Image.Resampling.LANCZOS)
        im.paste((0, 0, 0), (0, 0), VIGNETTE)
        yield titled(im, title, j, kicker)


def strip_shot(part: mv.Part, start: int, end: int, title: str, kicker: str = "") -> Frames:
    for j, i in enumerate(range(start, end)):
        yield titled(part.frame(i), title, j, kicker)


def statement(
    text: str, behind: Image.Image | Iterator[Image.Image], seconds: float = 3.0
) -> Frames:
    """Big words over the app, blurred and dimmed: moving when `behind` is a run of frames."""
    still = soft(behind, 0.72) if isinstance(behind, Image.Image) else None
    f = mv.font(mv.SEMI, 92)
    for j in range(int(seconds * FPS)):
        if still is not None:
            im = still.copy()
        else:
            frame = next(behind, None)  # type: ignore[arg-type]
            zoom = 1.0 + 0.12 * j / max(1, int(seconds * FPS) - 1)
            im = soft(frame, 0.62, zoom) if frame is not None else Image.new("RGB", (W, H), BG)
        a = ease(j / 12)
        d = ImageDraw.Draw(im, "RGBA")
        d.text(
            (W / 2, H / 2 + (1 - a) * u(16)), text, fill=(*INK, int(255 * a)), font=f, anchor="mm"
        )
        yield im


def main() -> int:
    out = Path(sys.argv[1] if len(sys.argv) > 1 else "mufuse-trailer.mp4").resolve()
    ground, typing = mv.desktop()
    strip = mv.Part(
        mv.FILM / "strip",
        mv.Place(width=u(1300), top=u(22)),
        ground,
        typing,
        lambda i: min(len(mv.DOC), int(i * 34 / FPS)),
    )
    strip.captions = False
    behind = Image.open(TRAILER / "live" / "00300.png").convert("RGB").resize((W, H))
    shots: list[Frames] = [
        intro(),
        # the brain first
        close_up(
            "live", 240, 345, (40, 215, 500, 600), "See your brain.", "Live", zoom=(1.02, 1.14)
        ),
        close_up("live", 20, 110, (518, 190, 1248, 600), "Every rhythm, as it happens."),
        close_up("live", 100, 190, (518, 442, 1248, 805), "Against your own usual."),
        close_up(
            "live", 105, 180, (60, 250, 480, 560), "Every sensor. Every blink.", zoom=(1.05, 1.15)
        ),
        close_up(
            "more", 10, 115, (32, 150, 860, 616), "Raw signal. Heart. Blood oxygen.", "Signals"
        ),
        # at the desk
        strip_shot(strip, 95, 245, "It notices.", "At your desk"),
        strip_shot(strip, 245, 320, "It asks. You answer."),
        strip_shot(strip, 395, 560, "Talk it through.", "On your own computer"),
        # the rest
        close_up(
            "more",
            270,
            360,
            (32, 197, 1248, 744),
            "Your day, in context.",
            "Look back",
            zoom=(1.0, 1.06),
        ),
        close_up("more", 130, 250, (32, 190, 731, 583), "A good fit, sensor by sensor.", "Fit"),
        statement("Local. Private. Yours.", behind),
        outro(),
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
    n = 0
    last: Image.Image | None = None
    for shot in shots:
        shown = last
        for j, im in enumerate(shot):
            if last is not None and j < CUT:
                im = Image.blend(last, im, (j + 1) / (CUT + 1))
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
