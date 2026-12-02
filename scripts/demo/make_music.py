"""An original score for the highlights reel (043), made from code so it carries no licence: a warm
pad, a plucked arpeggio, a heartbeat pulse, a bass and a shaker, the chords changing on the reel's
cuts and a soft bell on each title. 75 beats a minute, so every 0.2 s of the edit falls on a
sixteenth. make_reel.py writes the cut times beside the video (OUT.cuts.txt); this reads them,
writes the score next to the output and lays it under the picture.

    uv run python scripts/demo/make_music.py REEL.mp4 OUT.mp4
"""

from __future__ import annotations

import subprocess
import sys
import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, sosfilt

SR = 48_000
STEP = 0.2  # a sixteenth at 75 beats a minute
BEAT = 4 * STEP
BAR = 4 * BEAT
rng = np.random.default_rng(43)

# One line per shot of make_reel.py, in order: its chord (MIDI notes, low to high) and which
# layers play. intro, the brain (5 shots), at the desk (7 shots), the statement, the outro.
D, B, G, A, Fs, E = 50, 47, 43, 45, 42, 40
PLAN = [
    # chord                               layers
    ([D, D + 7, D + 14], "intro"),
    ([D, D + 4, D + 7, D + 11, D + 14], "brain"),  # Dmaj9
    ([B, B + 3, B + 7, B + 10, B + 14], "brain"),  # Bm9
    ([G, G + 4, G + 7, G + 11, G + 14], "brain"),  # Gmaj9
    ([A, A + 7, A + 14, A + 16], "brain"),  # Aadd9
    ([Fs, Fs + 3, Fs + 7, Fs + 10], "brain"),  # F#m7
    ([D, D + 4, D + 7, D + 11, D + 14], "desk"),
    ([B, B + 3, B + 7, B + 10, B + 14], "desk"),
    ([G, G + 4, G + 7, G + 11, G + 14], "desk"),
    ([A, A + 7, A + 14, A + 16], "desk"),
    ([D, D + 4, D + 7, D + 11, D + 14], "desk"),
    ([Fs, Fs + 3, Fs + 7, Fs + 10], "desk"),
    ([G, G + 4, G + 7, G + 11, G + 14], "desk"),
    ([E, E + 3, E + 7, E + 10, E + 14], "statement"),  # Em9, the room goes quiet
    ([D - 12, D, D + 7, D + 12, D + 16, D + 19, D + 26], "outro"),  # D, wide
]
BRIGHT = {"intro": 2.4, "brain": 1.9, "desk": 1.55, "statement": 2.3, "outro": 1.45}


def hz(midi: float) -> float:
    return 440.0 * 2 ** ((midi - 69) / 12)


def tt(seconds: float) -> np.ndarray:
    return np.arange(int(seconds * SR)) / SR


def add(track: np.ndarray, at: float, sound: np.ndarray, pan: float = 0.0, gain: float = 1.0):
    """Mix a mono sound into a stereo track at `at` seconds, panned -1 (left) to 1 (right)."""
    i = round(at * SR)
    if i >= track.shape[1] or i + sound.size <= 0:
        return
    s = sound[max(0, -i) : track.shape[1] - i] * gain
    i = max(0, i)
    track[0, i : i + s.size] += s * np.cos((pan + 1) * np.pi / 4)
    track[1, i : i + s.size] += s * np.sin((pan + 1) * np.pi / 4)


def lowpass(x: np.ndarray, hz_: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, hz_, "low", fs=SR, output="sos"), x, axis=-1)


def highpass(x: np.ndarray, hz_: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, hz_, "high", fs=SR, output="sos"), x, axis=-1)


# Sounds ------------------------------------------------------------------------------------------


def pad_note(f: float, seconds: float, bright: float, attack: float, release: float) -> np.ndarray:
    """Four detuned voices of a soft additive saw, both channels, swelling in and out."""
    t = tt(seconds)
    out = np.zeros((2, t.size))
    for k, cents in enumerate((-8.0, -2.5, 2.5, 8.0)):
        fv = f * 2 ** (cents / 1200)
        voice = np.zeros(t.size)
        for h in range(1, 11):
            if fv * h > 9000:
                break
            voice += np.sin(2 * np.pi * fv * h * t + rng.uniform(0, 2 * np.pi)) / h**bright
        out[k % 2] += voice
    drift = 1 + 0.12 * np.sin(2 * np.pi * rng.uniform(0.1, 0.25) * t + rng.uniform(0, 6))
    env = np.minimum(1, t / attack) * np.minimum(1, (seconds - t) / release).clip(0)
    return out * drift * env**1.5


def pluck(f: float, seconds: float = 1.1) -> np.ndarray:
    t = tt(seconds)
    x = sum(np.sin(2 * np.pi * f * h * t) * np.exp(-t * (3 + 4 * h)) / h for h in range(1, 6))
    return x * np.minimum(1, t / 0.004)


def bell(f: float, seconds: float = 3.0) -> np.ndarray:
    t = tt(seconds)
    parts = ((1.0, 1.0, 1.4), (2.76, 0.35, 3.0), (5.4, 0.18, 5.0), (0.5, 0.25, 1.0))
    x = sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * d) for m, a, d in parts)
    return x * np.minimum(1, t / 0.003)


def kick(seconds: float = 0.5) -> np.ndarray:
    t = tt(seconds)
    f = 44 + 70 * np.exp(-t * 28)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 7.5)


def shaker(seconds: float = 0.09) -> np.ndarray:
    t = tt(seconds)
    return highpass(rng.standard_normal(t.size), 6500, 4) * np.exp(-t * 45)


def riser(seconds: float) -> np.ndarray:
    """Noise and a rising tone that swell into a cut."""
    t = tt(seconds)
    x = t / seconds
    noise = highpass(rng.standard_normal(t.size), 2500) * 0.25
    tone = np.sin(2 * np.pi * np.cumsum(220 * 2 ** (2 * x)) / SR) * 0.15
    return (noise + tone) * x**3


def impact(seconds: float = 4.0) -> np.ndarray:
    t = tt(seconds)
    boom = np.sin(2 * np.pi * np.cumsum(32 + 30 * np.exp(-t * 6)) / SR) * np.exp(-t * 1.3)
    air = lowpass(rng.standard_normal(t.size), 1800) * np.exp(-t * 2.5) * 0.25
    return boom + air


def reverb(seconds: float = 3.0, rt60: float = 2.6) -> np.ndarray:
    t = tt(seconds)
    ir = rng.standard_normal((2, t.size)) * np.exp(-6.9 * t / rt60)
    ir = lowpass(ir, 6500)
    ir[:, : int(0.02 * SR)] = 0  # pre-delay
    return ir / np.sqrt((ir**2).sum(axis=1, keepdims=True))


def wet(x: np.ndarray, ir: np.ndarray) -> np.ndarray:
    """The room. No lows go in: a noise reverb would smear them and set the sides unequal."""
    x = highpass(x, 220)
    return np.stack([fftconvolve(x[c], ir[c])[: x.shape[1]] for c in range(2)])


def ping_pong(x: np.ndarray, delay: float, feedback: float, repeats: int = 5) -> np.ndarray:
    """Echoes that bounce right, left, right..."""
    out, mono, d = x.copy(), x.mean(axis=0), int(delay * SR)
    for k in range(1, repeats + 1):
        out[k % 2, k * d :] += mono[: -k * d] * feedback**k
    return out


# The score ----------------------------------------------------------------------------------------


def score(cuts: list[float]) -> np.ndarray:
    end = cuts[-1]
    n = int((end + 0.1) * SR)
    pad, arp, bells, drums, bass, fx = (np.zeros((2, n)) for _ in range(6))
    shots = list(zip(cuts[:-1], cuts[1:], PLAN, strict=False))

    for i, (t0, t1, (chord, part)) in enumerate(shots):
        # the pad: overlapping each neighbour so the chords melt into each other
        attack = 2.8 if part == "intro" else 0.5
        start, length = t0 - (0 if i == 0 else 0.35), (t1 - t0) + 1.6
        level = {"intro": 0.9, "statement": 0.75, "outro": 1.15}.get(part, 1.0)
        for note in chord:
            x = pad_note(hz(note), length, BRIGHT[part], attack, 1.5) * level / len(chord) ** 0.5
            j = int(start * SR)
            m = min(x.shape[1], n - j)
            pad[:, j : j + m] += x[:, :m]

        tones = [m for m in chord if m >= 45]
        high = sorted({m + 12 * k for m in tones for k in (1, 2) if 62 <= m + 12 * k <= 86})
        if part in ("brain", "desk"):
            # the arpeggio, on the sixteenths of the grid that the cuts also sit on
            order = [0, 2, 1, 3, 2, 4, 3, 1]
            k0 = int(np.ceil(t0 / STEP - 1e-6))
            for k in range(k0, int(t1 / STEP + 1e-6)):
                if part == "brain" and k % 2:
                    continue  # eighths while it builds
                note = high[order[k % len(order)] % len(high)]
                accent = 1.0 if k % 4 == 0 else 0.6
                add(arp, k * STEP, pluck(hz(note)), pan=0.5 * np.sin(k * 1.3), gain=accent)
            # a heartbeat, lub-dub, on beats one and three
            for b in np.arange(np.ceil(t0 / BEAT - 1e-6) * BEAT, t1 - 1e-6, BEAT):
                beat = round(float(b) / BEAT) % 4
                if beat in (0, 2):
                    add(drums, b, kick(), gain=0.9 if part == "desk" else 0.6)
                    add(drums, b + STEP, kick(), gain=0.45 if part == "desk" else 0.3)
                if part == "desk":
                    add(drums, b + 2 * STEP, shaker(), pan=0.3, gain=0.22)
                    add(drums, b + 3 * STEP, shaker(), pan=-0.3, gain=0.1)
            if part == "desk":
                root = hz(chord[0] - 12 if chord[0] > 40 else chord[0])
                t = tt(t1 - t0 + 0.25)
                x = np.sin(2 * np.pi * root * t) + 0.25 * np.sin(4 * np.pi * root * t)
                x = np.tanh(1.5 * x) * np.minimum(1, t / 0.03) * np.minimum(1, (t[-1] - t) / 0.2)
                add(bass, t0, x, gain=0.55)
        if part == "outro":
            for k, note in enumerate(high[:4]):  # a slow arpeggio as it settles
                add(arp, t0 + 0.6 + k * BEAT, pluck(hz(note), 2.0), pan=(-0.4, 0.4)[k % 2])
            root = hz(chord[0])
            t = tt(end - t0)
            add(bass, t0, np.sin(2 * np.pi * root * t) * np.exp(-t * 0.25), gain=0.6)

        # a bell on each title, on the cut
        if part in ("brain", "desk"):
            add(bells, t0, bell(hz(high[-1])), pan=0.25 * (-1) ** i, gain=0.32)

    # into the brain, into the desk, a breath before the statement, the outro landing
    first, desk, statement, outro = cuts[1], cuts[6], cuts[13], cuts[14]
    add(fx, first - 2.4, riser(2.4), gain=0.55)
    add(fx, desk - 1.6, riser(1.6), gain=0.45)
    add(fx, outro - 3.0, riser(3.0), gain=0.8)
    add(fx, outro, impact(), gain=0.9)
    add(fx, statement, impact(2.5), gain=0.35)
    add(bells, outro, bell(hz(D + 24), 5.0), gain=0.5)

    # the drums push the pad and the bass down a little on each hit
    pump = lowpass(np.abs(drums).sum(axis=0), 8, 1)
    duck = 1 - 0.45 * np.clip(pump / (pump.max() + 1e-9), 0, 1)
    pad *= duck
    bass *= duck

    pad = highpass(pad, 110)  # the bass has the bottom
    ir = reverb()
    mix = 0.55 * pad + 0.33 * wet(pad, ir)
    mix += 0.32 * arp + 0.3 * wet(ping_pong(arp, 3 * STEP, 0.35), ir)
    mix += 0.4 * bells + 0.45 * wet(bells, ir)
    mix += 0.6 * drums + 0.06 * wet(drums, ir)
    mix += 0.5 * lowpass(bass, 400)
    mix += 0.6 * fx + 0.35 * wet(fx, ir)
    mix = highpass(mix, 28)

    # the arc: quiet under the logo, rising through the brain, full at the desk, a breath for
    # the statement (dropping on its cut), full again for the outro
    t = np.arange(n) / SR
    arc = [(0, -7), (first, -4), (desk - 0.4, -4), (desk, 0), (statement - 0.05, 0)]
    arc += [(statement, -6), (outro - 0.05, -4), (outro, -1), (end, -1)]
    mix *= 10 ** (np.interp(t, *zip(*arc, strict=True)) / 20)
    fade = np.clip((end - t) / 2.2, 0, 1)  # out with the picture's fade
    mix *= np.sin(fade * np.pi / 2) * np.minimum(1, t / 0.05)
    mix = np.tanh(1.1 * mix / np.abs(mix).max()) / np.tanh(1.1)
    return mix * 10 ** (-1 / 20)


def write_wav(path: Path, x: np.ndarray) -> None:
    pcm = (np.clip(x.T, -1, 1) * 32767).astype("<i2")
    with wave.open(str(path), "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def main() -> int:
    video = Path(sys.argv[1]).resolve()
    out = Path(sys.argv[2] if len(sys.argv) > 2 else video.with_name(video.stem + "-music.mp4"))
    cuts = [float(x) for x in video.with_suffix(".cuts.txt").read_text().split()]
    music = out.with_suffix(".wav")
    write_wav(music, score(cuts))
    # one gain to -16 LUFS and a limiter for the peaks: loudnorm alone would flatten the arc
    probe = ["ffmpeg", "-hide_banner", "-nostats", "-i", str(music), "-af", "ebur128", "-f", "null"]
    report = subprocess.run([*probe, "-"], capture_output=True, text=True).stderr
    measured = float(report.rsplit("I:", 1)[1].split("LUFS")[0])
    level = f"volume={-16 - measured:.2f}dB,alimiter=limit=0.84:level=false"
    cmd = ["ffmpeg", "-y", "-loglevel", "error", "-i", str(video), "-i", str(music)]
    cmd += ["-map", "0:v", "-map", "1:a", "-c:v", "copy", "-af", level]
    cmd += ["-c:a", "aac", "-b:a", "256k", "-ar", "48000", "-shortest", "-movflags", "+faststart"]
    subprocess.run([*cmd, str(out)], check=True)
    print(f"{out} (score: {music.name}, {cuts[-1]:.1f} s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
