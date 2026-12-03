"""An original score for the highlights reel (043), made from code so it carries no licence.

v3 (043c) is a dance track at about 125 beats a minute, its bars fitted to the edit part by part
(the brain and the desk each a whole number of bars), so the build and the drop land on their
cuts. Under the brain a filtered pad and plucked strings build, the kick comes in, the hook is
teased, a roll and a riser lead to the drop at the desk: four on the floor, claps on two and four,
open hats and a bass on the offbeats, and a hook that keeps one rhythm over D A Bm G. The statement
is a breath; the outro plays the hook's first bar once more. A soft swoosh marks each title.
make_reel.py writes each cut's time and part beside the video (OUT.cuts.txt); this reads them,
writes the score next to the output and lays it under the picture.

    uv run python scripts/demo/make_music.py REEL.mp4 OUT.mp4
"""

from __future__ import annotations

import subprocess
import sys
import wave
from functools import cache
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, lfilter, sosfilt

SR = 48_000
TARGET_BAR = 1.92  # about 125 beats a minute; fitted to each part of the edit in score()
rng = np.random.default_rng(43)

# Chords (MIDI notes, low to high). D major; the bass plays each chord's first note an octave down,
# and an octave above that on the offbeats.
D, B, G, A, E = 50, 47, 43, 45, 40


def maj9(r: int) -> list[int]:
    return [r, r + 4, r + 7, r + 11, r + 14]


def min9(r: int) -> list[int]:
    return [r, r + 3, r + 7, r + 10, r + 14]


def add9(r: int) -> list[int]:
    return [r, r + 7, r + 14, r + 16]


def sus4(r: int) -> list[int]:
    return [r, r + 5, r + 7, r + 12, r + 14]


INTRO = [D, D + 7, D + 14]
BRAIN = [min9(B), maj9(G), add9(D), add9(A)]  # vi IV I V, then the build bar
DESK = [add9(D), add9(A), min9(B), maj9(G)]  # I V vi IV: the hook's four bars
BUILD = sus4(A)
STATEMENT = min9(E)  # Em9, the room goes quiet
OUTRO = [D - 12, D, D + 7, D + 12, D + 16, D + 19, D + 26]  # D, wide

# The hook, in sixteenths of a bar: (start, MIDI note, length). One rhythm in every bar (hits on
# 1, the "a" of 1, the "and" of 2, 3 and 4: 3 + 3 + 4 + 2 + 4), so it sticks; over DESK.
HOOK = [
    [(0, 78, 3), (3, 81, 3), (6, 78, 4), (10, 76, 2), (12, 74, 4)],  # F# A F# E D
    [(0, 76, 3), (3, 76, 3), (6, 73, 4), (10, 76, 2), (12, 69, 4)],  # E E C# E A
    [(0, 74, 3), (3, 78, 3), (6, 74, 4), (10, 73, 2), (12, 71, 4)],  # D F# D C# B
    [(0, 71, 3), (3, 74, 3), (6, 79, 4), (10, 78, 2), (12, 76, 4)],  # B D G F# E
]
HOOK_LAST = [(0, 71, 3), (3, 74, 3), (6, 76, 4), (10, 78, 2), (12, 81, 4)]  # ... up to A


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


def bandpass(x: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, (lo, hi), "band", fs=SR, output="sos"), x, axis=-1)


def sweep(x: np.ndarray, points: list[tuple[float, float]]) -> np.ndarray:
    """A low-pass whose cutoff glides through (seconds, Hz) points, on a log scale."""
    n = x.shape[1]
    times, cutoffs = zip(*points, strict=True)
    cut = np.exp(np.interp(np.arange(0, n, 256) / SR, times, np.log(cutoffs)))
    out, zi = np.empty_like(x), np.zeros((1, x.shape[0], 2))
    for k, s in enumerate(range(0, n, 256)):
        sos = butter(2, cut[k], "low", fs=SR, output="sos")
        out[:, s : s + 256], zi = sosfilt(sos, x[:, s : s + 256], axis=-1, zi=zi)
    return out


# Sounds ------------------------------------------------------------------------------------------


def pad_note(
    f: float, seconds: float, attack: float, release: float, width: float = 0.5
) -> np.ndarray:
    """Four detuned voices of a soft saw, both channels, swelling in and out. Bright on purpose:
    sweep() darkens it."""
    t = tt(seconds)
    out = np.zeros((2, t.size))
    for k, cents in enumerate((-9.0, -3.0, 3.0, 9.0)):
        # a little detune of its own: octaves in a chord share partials, and at one exact pitch
        # their random phases would set one side louder for the whole chord
        fv = f * 2 ** ((cents + rng.uniform(-2.5, 2.5)) / 1200)
        voice = np.zeros(t.size)
        for h in range(1, 16):
            if fv * h > 12000:
                break
            voice += np.sin(2 * np.pi * fv * h * t + rng.uniform(0, 2 * np.pi)) / h**1.15
        pan = width * (-1) ** k  # half out to each side: wide, still focused
        out += np.outer((np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)), voice)
    drift = 1 + 0.1 * np.sin(2 * np.pi * rng.uniform(0.1, 0.25) * t + rng.uniform(0, 6))
    env = np.minimum(1, t / attack) * np.minimum(1, (seconds - t) / release).clip(0)
    return out * drift * env**1.5


@cache
def pluck(midi: int, seconds: float = 1.6) -> np.ndarray:
    """A plucked string (Karplus-Strong), computed a period at a time and tuned by resampling."""
    f = hz(midi)
    period = max(2, int(SR / f))
    n = int(seconds * SR) + period
    y = np.zeros(n)
    noise = np.random.default_rng(midi).uniform(-1, 1, period)
    y[:period] = np.convolve(noise, np.ones(3) / 3, "same")  # a softer pick
    for s in range(period, n, period):
        prev = y[s - period : s]
        before = np.concatenate(([y[s - period - 1]] if s > period else [0.0], prev[:-1]))
        m = min(period, n - s)
        y[s : s + m] = (0.996 * 0.5 * (prev + before))[:m]
    made = SR / (period + 0.5)  # the loop's own pitch; stretch it to f
    t = tt(seconds)
    x = np.interp(t * f / made * SR, np.arange(n), y)
    x = x * np.minimum(1, (seconds - t) / 0.05)
    return x / (np.abs(x).max() + 1e-9)


@cache
def keys(midi: int, seconds: float) -> np.ndarray:
    """A soft electric piano: two-operator FM with a bell-like tine on the attack."""
    f = hz(midi)
    t = tt(seconds + 0.6)
    index = 1.6 * np.exp(-t * 3.0) + 0.25
    x = np.sin(2 * np.pi * f * t + index * np.sin(2 * np.pi * f * t))
    if 14 * f < 16000:
        x += 0.1 * np.sin(2 * np.pi * 14 * f * t) * np.exp(-t * 40)
    x *= 1 + 0.05 * np.sin(2 * np.pi * 5.2 * t)  # a gentle tremolo
    held = np.where(t < seconds, 1.0, np.exp(-(t - seconds) * 9))  # let go
    return x * np.minimum(1, t / 0.004) * (0.35 + 0.65 * np.exp(-t * 1.2)) * held


@cache
def lead(midi: int, seconds: float) -> np.ndarray:
    """A bright synth pluck: three detuned saws whose upper harmonics die first, like a closing
    filter."""
    f = hz(midi)
    t = tt(seconds + 0.25)
    x = np.zeros(t.size)
    for cents in (-8.0, 0.0, 8.0):
        fv = f * 2 ** (cents / 1200)
        for h in range(1, 24):
            if fv * h > 14000:
                break
            x += np.sin(2 * np.pi * fv * h * t + h) / h * np.exp(-t * (2.5 + 1.6 * h))
    held = np.where(t < seconds, 1.0, np.exp(-(t - seconds) * 18))
    return x / 3 * np.minimum(1, t / 0.002) * held


def bell(f: float, seconds: float = 4.0) -> np.ndarray:
    t = tt(seconds)
    parts = ((1.0, 1.0, 1.2), (2.76, 0.3, 2.6), (5.4, 0.15, 4.5), (0.5, 0.25, 0.9))
    x = sum(a * np.sin(2 * np.pi * f * m * t) * np.exp(-t * d) for m, a, d in parts)
    return x * np.minimum(1, t / 0.003)


def sub(midi: int, seconds: float) -> np.ndarray:
    f = hz(midi)
    t = tt(seconds)
    # harmonics so a laptop's small speakers can follow the line, not just a subwoofer
    x = (
        np.sin(2 * np.pi * f * t)
        + 0.45 * np.sin(4 * np.pi * f * t)
        + 0.2 * np.sin(6 * np.pi * f * t)
    )
    return np.tanh(1.4 * x) * np.minimum(1, t / 0.01) * np.minimum(1, (seconds - t) / 0.06).clip(0)


def kick(seconds: float = 0.4) -> np.ndarray:
    t = tt(seconds)
    f = 50 + 110 * np.exp(-t * 38)
    body = np.tanh(1.6 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * np.exp(-t * 9)
    click = highpass(rng.standard_normal(t.size), 3000) * np.exp(-t * 300) * 0.2
    return body + click


def clap(seconds: float = 0.5) -> np.ndarray:
    t = tt(seconds)
    noise = bandpass(rng.standard_normal(t.size), 900, 3200)
    hands = sum((t >= d) * np.exp(-np.clip(t - d, 0, None) * 90) for d in (0, 0.011, 0.023))
    return noise * (hands + 0.6 * np.exp(-t * 18)) * 0.5  # three hands, a few ms apart, a tail


def hat(seconds: float = 0.06) -> np.ndarray:
    t = tt(seconds)
    return highpass(rng.standard_normal(t.size), 7500, 4) * np.exp(-t * 70)


def open_hat(seconds: float = 0.22) -> np.ndarray:
    t = tt(seconds)
    return highpass(rng.standard_normal(t.size), 6500, 4) * np.exp(-t * 16)


def riser(seconds: float) -> np.ndarray:
    """Noise and a rising tone that swell into a cut."""
    t = tt(seconds)
    x = t / seconds
    noise = highpass(rng.standard_normal(t.size), 2500) * 0.25
    tone = np.sin(2 * np.pi * np.cumsum(220 * 2 ** (2 * x)) / SR) * 0.12
    return (noise + tone) * x**3


def swoosh(seconds: float = 0.5) -> np.ndarray:
    """Air swelling into a title's cut, darker to brighter."""
    t = tt(seconds)
    x = t / seconds
    noise = rng.standard_normal(t.size)
    return (bandpass(noise, 1500, 6000) * 0.6 + lowpass(noise, 1500) * 0.4) * x**2.5


def impact(seconds: float = 4.0) -> np.ndarray:
    t = tt(seconds)
    boom = np.sin(2 * np.pi * np.cumsum(32 + 30 * np.exp(-t * 6)) / SR) * np.exp(-t * 1.3)
    air = lowpass(rng.standard_normal(t.size), 1800) * np.exp(-t * 2.5) * 0.25
    return boom + air


def reverb(seconds: float = 3.4, rt60: float = 2.8) -> np.ndarray:
    """A noise room. The right side is the left through all-pass filters: two noise rooms would
    each lift and cut their own random frequencies, and held chords in one key would then sit
    louder on one side for the whole reel; all-passes change only the timing."""
    t = tt(seconds)
    left = lowpass(rng.standard_normal(t.size) * np.exp(-6.9 * t / rt60), 6000)
    right = left
    for ms in (7.1, 11.3, 17.9, 23.3):
        m = int(ms * SR / 1000)
        b, a = np.zeros(m + 1), np.zeros(m + 1)
        b[0], b[m], a[0], a[m] = -0.6, 1.0, 1.0, -0.6
        right = lfilter(b, a, right)
    ir = np.stack([left, right])
    ir[:, : int(0.025 * SR)] = 0  # pre-delay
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


def score(cuts: list[tuple[float, str]]) -> np.ndarray:
    def start(part: str) -> float:
        return next(t for t, p in cuts if p == part)

    first, desk, statement, outro = (
        start("brain"),
        start("desk"),
        start("statement"),
        start("outro"),
    )
    end = cuts[-1][0]
    titles = [t for t, p in cuts if p in ("brain", "desk") and t not in (first, desk)]
    # each part a whole number of bars, so its first downbeat is on its cut (tempos a few % apart)
    brain_bars = max(2, round((desk - first) / TARGET_BAR))
    desk_bars = max(2, round((statement - desk) / TARGET_BAR))
    brain_bar = (desk - first) / brain_bars
    bar = (statement - desk) / desk_bars
    step = bar / 16

    def cycle(chords: list[list[int]], count: int) -> list[list[int]]:
        return [chords[k % len(chords)] for k in range(count - 1)] + [BUILD]

    bars = [
        (first + k * brain_bar, brain_bar, c, "brain", k)
        for k, c in enumerate(cycle(BRAIN, brain_bars))
    ]
    bars += [
        (desk + k * bar, bar, DESK[k % 4] if k < desk_bars - 1 else BUILD, "desk", k)
        for k in range(desk_bars)
    ]

    n = int((end + 0.1) * SR)
    pad, arp, hook, drums, kicks, bass, fx = (np.zeros((2, n)) for _ in range(7))

    def pad_chord(
        chord: list[int], start: float, seconds: float, attack: float, level: float, width=0.5
    ):
        chord = sorted({m + 12 if m < 50 else m for m in chord})  # the low mids stay clear
        for note in chord:
            x = pad_note(hz(note), seconds, attack, 0.6, width) * level / len(chord) ** 0.5
            j = int(start * SR)
            m = min(x.shape[1], n - j)
            pad[:, j : j + m] += x[:, :m]

    pad_chord(INTRO, 0.0, first + 0.6, 2.8, 0.9, width=0.1)  # one held chord: near the middle
    for t0, length, chord, _, _ in bars:
        pad_chord(chord, t0 - 0.05, length + 0.6, 0.12, 1.0)
    pad_chord(STATEMENT, statement - 0.1, outro - statement + 1.0, 0.25, 0.8)
    pad_chord(OUTRO, outro, end - outro, 0.05, 1.15)

    for t0, length, chord, part, k in bars:
        st = length / 16
        count = brain_bars if part == "brain" else desk_bars
        build = k == count - 1
        high = sorted({m + 12 * o for m in chord for o in (1, 2) if 62 <= m + 12 * o <= 86})
        root = chord[0] - 12

        # plucked strings on the chord: eighths, sixteenths from halfway through the brain
        order = [0, 2, 1, 3, 2, 4, 3, 1]
        sixteenths = part == "desk" or k >= count // 2
        for s in range(16):
            if (not sixteenths and s % 2) or (build and part == "desk" and s >= 8):
                continue
            note = high[order[(s // (1 if sixteenths else 2)) % len(order)] % len(high)]
            gain = (1.0 if s % 4 == 0 else 0.55) * (0.4 if part == "desk" else 0.75)
            add(arp, t0 + s * st, pluck(note), pan=0.55 * np.sin(s * 1.3 + k), gain=gain)

        # the beat: four on the floor; under the brain from its fourth bar, softer
        drive = 1.0 if part == "desk" else min(1.0, 0.45 + 0.08 * k)
        if part == "desk" or k >= 3:
            for beat in range(4):
                if build and beat >= (2 if part == "desk" else 3):
                    break  # the floor drops out under the roll
                add(kicks, t0 + 4 * beat * st, kick(), gain=0.95 * drive)
        if (part == "desk" or k >= 5) and not build:
            for beat in range(4):  # open hats on the offbeats
                add(drums, t0 + (4 * beat + 2) * st, open_hat(), pan=0.25, gain=0.2 * drive)
        if (part == "desk" and not build) or (part == "brain" and 7 <= k < count - 1):
            for beat in (1, 3):
                add(drums, t0 + 4 * beat * st, clap(), gain=0.55 * drive)
        if part == "desk" and k >= 4 and not build:
            for s in range(16):  # closed sixteenths, the second half of the desk
                add(drums, t0 + s * st, hat(), pan=-0.3, gain=0.1 if s % 2 else 0.05)
        if build:  # a roll of claps and hats, eighths then sixteenths, swelling into the next part
            for s in range(0 if part == "brain" else 8, 16):
                if s < 8 and s % 2:
                    continue
                add(drums, t0 + s * st, clap(), gain=0.12 + 0.4 * s / 15)
                add(drums, t0 + s * st, hat(), pan=0.2 * (-1) ** s, gain=0.05 + 0.2 * s / 15)

        # the bass: a short note on each offbeat (the bounce) over a soft root on the one
        if (part == "desk" and not build) or (part == "brain" and 7 <= k < count - 1):
            add(bass, t0, sub(root, 2 * st), gain=0.5 * drive)
            for beat in range(4):
                add(bass, t0 + (4 * beat + 2) * st, sub(root + 12, 1.6 * st), gain=0.75 * drive)
        elif part == "desk":
            add(bass, t0, sub(root, 8 * st), gain=0.6)

        # the hook: teased on the strings under the brain's last bars, on the lead at the desk
        if part == "brain" and count - 4 <= k < count - 1:
            for s, note, _ in HOOK[(k - count) % 4]:
                add(arp, t0 + s * st, pluck(note + 12), pan=0.0, gain=0.5)
        if part == "desk" and not build:
            phrase = HOOK_LAST if k % 4 == 3 and k >= desk_bars - 2 else HOOK[k % 4]
            for s, note, ln in phrase:
                add(hook, t0 + s * st, lead(note, ln * st * 0.9), pan=0.05, gain=0.8)
                if k >= 4:  # an octave above, quieter, from the second time round
                    add(hook, t0 + s * st, lead(note + 12, ln * st * 0.9), pan=-0.3, gain=0.25)
                if k >= 8:
                    add(hook, t0 + s * st, keys(note - 12, ln * st), pan=0.3, gain=0.45)

    # the outro: a held root, the hook's first bar once more, slower to settle
    add(bass, outro, sub(D - 12, end - outro) * np.exp(-tt(end - outro) * 0.3), gain=0.65)
    for s, note, ln in HOOK[0]:
        add(hook, outro + 0.15 + s * step * 1.25, lead(note, ln * step * 1.25), 0.05, 0.8)
        add(hook, outro + 0.15 + s * step * 1.25, keys(note - 12, ln * step * 1.25), 0.3, 0.4)

    # titles, risers and landings
    for c in titles:
        add(fx, c - 0.5, swoosh(0.5), pan=0.3 * np.sin(c), gain=0.22)
    add(fx, first - 2.4, riser(2.4), gain=0.5)
    add(fx, desk - brain_bar, riser(brain_bar), gain=0.55)
    add(fx, outro - 2.8, riser(2.8), gain=0.7)
    add(fx, desk, impact(3.0), gain=0.35)
    add(fx, statement, impact(2.5), gain=0.3)
    add(fx, outro, impact(), gain=0.85)
    add(fx, first, bell(hz(D + 24), 4.0), gain=0.25)
    add(fx, outro, bell(hz(D + 24), 5.0), gain=0.45)

    # the kick pushes the pad, the strings and the bass down a little on each beat
    pump = lowpass(np.abs(kicks).sum(axis=0), 7, 1)
    duck = 1 - 0.65 * np.clip(pump / (pump.max() + 1e-9), 0, 1)  # the pump is part of the groove
    pad *= duck
    arp *= 0.4 + 0.6 * duck
    hook *= 0.75 + 0.25 * duck

    # the pad opens through the brain, stays open at the desk, closes for the breath
    pad = sweep(
        pad,
        [
            (0.0, 420),
            (first, 700),
            (desk - 0.05, 3600),
            (desk, 3000),
            (statement - 0.05, 4200),
            (statement, 650),
            (outro - 0.3, 1200),
            (outro, 3800),
            (end, 2400),
        ],
    )
    pad = highpass(pad, 180)  # the bass has the bottom
    arp = highpass(arp, 250)

    ir = reverb()
    mix = 0.5 * pad + 0.32 * wet(pad, ir)
    mix += 0.3 * arp + 0.26 * wet(ping_pong(arp, 3 * step, 0.3), ir)
    mix += 0.36 * hook + 0.2 * wet(ping_pong(hook, 3 * step, 0.3, 3), ir)
    mix += 0.75 * kicks + 0.45 * drums + 0.08 * wet(drums, ir)
    mix += 0.5 * lowpass(bass, 600)
    mix += 0.55 * fx + 0.35 * wet(fx, ir)
    mix = highpass(mix, 28)

    # the arc: quiet under the logo, rising through the brain, full at the desk, a breath for
    # the statement (dropping on its cut), full again for the outro
    t = np.arange(n) / SR
    arc = [(0, -7), (first, -5), (desk - 0.4, -3), (desk, 0), (statement - 0.05, 0)]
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
    lines = video.with_suffix(".cuts.txt").read_text(encoding="utf-8").splitlines()
    cuts = [(float(t), part) for t, part in (line.split("	") for line in lines if line.strip())]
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
    print(f"{out} (score: {music.name}, {cuts[-1][0]:.1f} s)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
