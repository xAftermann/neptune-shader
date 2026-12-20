# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.
"""Builds the fire, sea, portal, dive and damage sounds of NeptuneAudio from sine waves and noise, no recordings.

python tools/generate_neptune_sounds.py [--wav FOLDER] [name ...]

Needs nothing but Python. ffmpeg turns the waves into ogg, the only format the game reads; --wav writes plain wav
files without it. Names such as hurt/lava build only these sounds. The older splashes come from watersounds.py."""
import argparse
import json
import math
import random
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

RATE = 44100
ASSETS = Path(__file__).resolve().parent.parent / "NeptuneMods/NeptuneAudio/src/main/resources/assets/neptuneaudio"
TAU = 2 * math.pi


# ---------- building blocks ----------

def silence(seconds):
    return [0.0] * int(seconds * RATE)


def noise(rng, n):
    return [rng.uniform(-1, 1) for _ in range(n)]


def lowpass(data, freq, ring=False):
    """Two poles. ring runs the filter twice around a loop, so that its end fits its start."""
    k = 1 - math.exp(-TAU * freq / RATE)
    a = b = 0.0
    for _ in range(2 if ring else 1):
        out = []
        for x in data:
            a += k * (x - a)
            b += k * (a - b)
            out.append(b)
    return out


def highpass(data, freq, ring=False):
    return [x - y for x, y in zip(data, lowpass(data, freq, ring))]


def level(data, peak=1.0):
    top = max(map(abs, data)) or 1.0
    return [x * peak / top for x in data]


def band(data, low, high, ring=False):
    return level(highpass(lowpass(data, high, ring), low, ring))


def sweep(data, curve, narrow=0.25):
    """Band pass whose middle follows curve(t)."""
    low = mid = 0.0
    out = []
    for i, x in enumerate(data):
        if i % 32 == 0:
            f = 2 * math.sin(math.pi * min(curve(i / RATE), RATE / 7) / RATE)
        low += f * mid
        mid += f * (x - low - narrow * mid)
        out.append(mid)
    return level(out)


def fall(t, attack, decay):
    return min(t / attack, 1.0) * math.exp(-t / decay)


def swell(t, start, top, end):
    """0 at start, 1 at top, 0 at end, soft everywhere."""
    if t <= start or t >= end:
        return 0.0
    x = (t - start) / (top - start) if t < top else (end - t) / (end - top)
    return x * x * (3 - 2 * x)


def shape(data, envelope):
    return [x * envelope(i / RATE) for i, x in enumerate(data)]


def add(out, part, at=0.0, loud=1.0, ring=False):
    i = int(at * RATE)
    n = len(out)
    for k, x in enumerate(part):
        j = i + k
        if j >= n:
            if not ring:
                break
            j %= n
        out[j] += loud * x
    return out


def tone(seconds, curve, envelope, bend=0.0):
    """A sine whose pitch follows curve(t), bend folds it into overtones."""
    out = []
    phase = 0.0
    for i in range(int(seconds * RATE)):
        t = i / RATE
        phase += curve(t) / RATE
        x = math.sin(TAU * phase)
        out.append((math.sin(x * (1 + bend)) if bend else x) * envelope(t))
    return out


def bubble(freq, rise=0.12):
    """A closed air bubble rings at a pitch set by its size and climbs as it nears the surface."""
    damp = 0.045 * freq + 0.0025 * freq ** 1.5
    return [math.sin(TAU * freq * (t + rise * damp * t * t / 2)) * math.exp(-damp * t) * min(t * freq * 1.5, 1.0)
            for t in (i / RATE for i in range(int(min(0.5, 7 / damp) * RATE)))]


def bubbles(out, rng, count, start, spread, low, high, loud):
    for _ in range(count):
        freq = math.exp(rng.uniform(math.log(low), math.log(high)))
        add(out, bubble(freq), start + rng.expovariate(1 / spread), loud * rng.uniform(0.3, 1.0))


def click(rng, freq, seconds):
    """Very short burst, a crack of wood or ice."""
    n = int(seconds * RATE) + 60
    return level(shape(highpass(lowpass(noise(rng, n), freq * 1.6), freq * 0.6), lambda t: fall(t, 0.0002, seconds / 5)))


def ping(freq, decay, parts):
    """Struck metal or ice, parts are (ratio, loudness)."""
    out = silence(decay * 6)
    for ratio, loud in parts:
        f = freq * ratio
        d = decay / ratio ** 0.6
        for i in range(len(out)):
            t = i / RATE
            out[i] += loud * math.sin(TAU * f * t) * math.exp(-t / d)
    return out


def room(data, seconds, share, tail=0.0):
    """Small reverb from four echoes that feed themselves."""
    data = data + silence(tail)
    wet = [0.0] * len(data)
    for delay in (0.0297, 0.0371, 0.0411, 0.0437):
        n = int(delay * RATE)
        back = 10 ** (-3 * delay / seconds)
        line = [0.0] * n
        soft = 0.0
        for i, x in enumerate(data):
            y = line[i % n]
            soft += 0.4 * (y - soft)
            line[i % n] = x + back * soft
            wet[i] += y
    return [x + share * y for x, y in zip(data, wet)]


def drive(data, amount):
    return [math.tanh(amount * x) for x in data]


# ---------- water ----------

def plunge(rng):
    """An anvil tears the surface open: slap, deep hollow, the hollow closes, air rises."""
    n = int(1.7 * RATE)
    out = silence(1.7)
    raw = noise(rng, n)
    add(out, shape(band(raw, 300, 2600), lambda t: fall(t, 0.002, 0.07)), 0, 0.75)
    add(out, shape(band(raw[::-1], 1800, 7000), lambda t: fall(t, 0.02, 0.22)), 0, 0.28)
    base = rng.uniform(44, 52)
    add(out, tone(1.0, lambda t: base + 75 * math.exp(-t / 0.05), lambda t: fall(t, 0.004, 0.24), 0.5), 0, 1.0)
    add(out, shape(band(raw, 70, 420), lambda t: fall(t, 0.02, 0.2)), 0, 0.6)
    close = rng.uniform(0.15, 0.2)
    add(out, bubble(rng.uniform(95, 125), 0.25), close, 0.95)
    add(out, bubble(rng.uniform(170, 220), 0.2), close + 0.03, 0.5)
    bubbles(out, rng, 45, close + 0.08, 0.34, 180, 1400, 0.2)
    return out


def grain(rng):
    """Sand or gravel: a soft splash, then thousands of grains that fizz on the way down."""
    n = int(1.2 * RATE)
    out = silence(1.2)
    add(out, shape(band(noise(rng, n), 250, 1500), lambda t: fall(t, 0.012, 0.09)), 0, 0.8)
    add(out, tone(0.4, lambda t: 70 + 60 * math.exp(-t / 0.04), lambda t: fall(t, 0.008, 0.08)), 0, 0.4)
    for _ in range(420):
        at = 0.01 + rng.expovariate(1 / 0.2)
        add(out, click(rng, rng.uniform(1800, 5200), rng.uniform(0.002, 0.006)), at, rng.uniform(0.02, 0.1))
    bubbles(out, rng, 34, 0.06, 0.2, 600, 2600, 0.14)
    return out


def bottom(rng):
    """Iron reaches the ground below the water, dull and with a long echo."""
    out = silence(0.7)
    add(out, tone(0.7, lambda t: 52 + 48 * math.exp(-t / 0.03), lambda t: fall(t, 0.003, 0.12), 0.4), 0, 1.0)
    add(out, ping(rng.uniform(205, 240), 0.11, ((1, 0.35), (1.52, 0.22), (2.31, 0.14), (3.7, 0.06))), 0.002)
    add(out, shape(band(noise(rng, len(out)), 60, 350), lambda t: fall(t, 0.006, 0.1)), 0, 0.4)
    return lowpass(room(out, 1.5, 0.22, 1.0), 900)


def dive(rng):
    """A body that hits the water from high above."""
    n = int(1.9 * RATE)
    out = silence(1.9)
    raw = noise(rng, n)
    add(out, shape(band(raw, 500, 4200), lambda t: fall(t, 0.0015, 0.05)), 0, 0.95)
    add(out, shape(band(raw[::-1], 200, 1500), lambda t: fall(t, 0.008, 0.16)), 0, 0.75)
    add(out, tone(1.1, lambda t: 38 + 72 * math.exp(-t / 0.07), lambda t: fall(t, 0.005, 0.28), 0.6), 0, 1.0)
    # The water that went up comes back down
    add(out, shape(band(noise(rng, n), 1300, 6500), lambda t: swell(t, 0.12, 0.42, 1.6)), 0, 0.3)
    for _ in range(70):
        at = 0.3 + rng.expovariate(1 / 0.28)
        add(out, bubble(rng.uniform(900, 3600)), at, rng.uniform(0.02, 0.09))
    bubbles(out, rng, 36, 0.2, 0.3, 140, 900, 0.22)
    return out


def rush(rng):
    """Pressure on the ears right after the head goes under."""
    n = int(3.0 * RATE)
    out = silence(3.0)
    add(out, tone(3.0, lambda t: 46 - 8 * min(t, 2), lambda t: swell(t, 0, 0.12, 2.8), 0.3), 0, 0.75)
    add(out, shape(band(noise(rng, n), 50, 260), lambda t: swell(t, 0, 0.2, 3.0)), 0, 0.8)
    add(out, shape(sweep(noise(rng, n), lambda t: 180 + 900 * math.exp(-t / 0.5), 0.5), lambda t: fall(t, 0.03, 0.6)), 0, 0.5)
    bubbles(out, rng, 60, 0.05, 0.55, 220, 1300, 0.2)
    return lowpass(out, 1500)


# ---------- sea, stereo loops ----------

SEA = 26.0


def breaker(rng, size):
    """One wave: it rolls in, breaks and the foam runs back over the sand."""
    long = 6.5 + 2.5 * size
    n = int(long * RATE)
    top = rng.uniform(1.7, 2.3)
    roll = shape(band(noise(rng, n), 60, 380), lambda t: swell(t, 0, top, top + 2.6))
    crash = shape(band(noise(rng, n), 350, 2400), lambda t: swell(t, top - 1.0, top + 0.15, top + 2.4) ** 1.4)
    foam = shape(band(noise(rng, n), 2200, 8500), lambda t: swell(t, top - 0.2, top + 1.0, long) ** 1.5)
    fizz = level(lowpass([abs(x) for x in noise(rng, n)], 18))
    return [0.7 * a + 0.62 * b + 0.26 * c * (0.5 + 0.5 * d) for a, b, c, d in zip(roll, crash, foam, fizz)]


def breeze(rng, low, high, gusts):
    n = int(SEA * RATE)
    air = band(noise(rng, n), low, high, True)
    turn = rng.uniform(0, TAU)
    return [x * (0.55 + 0.3 * math.sin(TAU * gusts * i / n + turn) + 0.15 * math.sin(TAU * (2 * gusts + 1) * i / n))
            for i, x in enumerate(air)]


def stereo(events, length):
    """events are (at, left, right, sound); everything past the end goes on at the start."""
    sides = ([0.0] * int(length * RATE), [0.0] * int(length * RATE))
    for at, left, right, sound in events:
        add(sides[0], sound, at, left, True)
        # A few milliseconds between the ears make it wide
        add(sides[1], sound, at + 0.011, right, True)
    return sides


def surf(rng, count, size, wind):
    events = []
    for i in range(count):
        pan = rng.uniform(0.25, 0.75)
        big = size * rng.uniform(0.6, 1.0)
        events.append((SEA * (i + rng.uniform(-0.2, 0.2)) / count % SEA, big * (1.25 - pan), big * (0.25 + pan), breaker(rng, big)))
    sides = stereo(events, SEA)
    for side in sides:
        add(side, breeze(rng, 180, 900, 2), 0, wind)
        add(side, breeze(rng, 60, 260, 1), 0, 0.16)
    return sides


def seaopen(rng):
    return surf(rng, 4, 0.8, 0.07)


def seamuffled(rng):
    return tuple(lowpass(side, 330, True) for side in surf(rng, 4, 0.8, 0.07))


def seastorm(rng):
    sides = surf(rng, 7, 1.0, 0.34)
    for side in sides:
        n = len(side)
        howl = sweep(noise(rng, n), lambda t: 420 + 130 * math.sin(TAU * 3 * t / SEA) + 60 * math.sin(TAU * 7 * t / SEA), 0.12)
        fade = int(1.5 * RATE)
        # The howl cannot run in a circle, its two ends fade instead
        add(side, [x * min(i / fade, (n - i) / fade, 1.0) for i, x in enumerate(howl)], 0, 0.16)
    return sides


def seadeep(rng):
    sides = []
    for turn in (0.0, 1.9):
        n = int(SEA * RATE)
        body = band(noise(rng, n), 35, 150, True)
        far = band(noise(rng, n), 150, 480, True)
        out = []
        for i in range(n):
            p = TAU * i / n
            x = body[i] * (0.65 + 0.25 * math.sin(2 * p + turn) + 0.1 * math.sin(5 * p))
            x += 0.16 * far[i] * (0.5 + 0.5 * math.sin(3 * p + turn))
            x += 0.16 * math.sin(round(41 * SEA) * p) * (0.6 + 0.4 * math.sin(p + turn))
            x += 0.09 * math.sin(round(61.5 * SEA) * p + turn) * (0.5 + 0.5 * math.sin(2 * p))
            out.append(x)
        for _ in range(9):
            add(out, bubble(rng.uniform(240, 700)), rng.uniform(0, SEA), rng.uniform(0.01, 0.05), True)
        sides.append(out)
    return tuple(sides)


# ---------- fire ----------

def strike(rng):
    """Steel scrapes over flint and throws sparks."""
    out = silence(0.5)
    n = len(out)
    start = 0.004
    rough = noise(rng, n)
    scrape = shape(band(rough, 2600, 9500), lambda t: swell(t, start, 0.028, 0.095))
    teeth = rng.uniform(330, 430)
    add(out, [x * (0.4 + 0.6 * abs(math.sin(math.pi * teeth * i / RATE))) for i, x in enumerate(scrape)], 0, 0.9)
    add(out, click(rng, 3600, 0.012), 0.001, 0.9)
    add(out, ping(rng.uniform(2500, 2900), 0.045, ((1, 0.3), (1.47, 0.25), (2.09, 0.2), (2.83, 0.1))), 0.012)
    for _ in range(26):
        add(out, click(rng, rng.uniform(3500, 8000), rng.uniform(0.002, 0.006)), 0.05 + rng.expovariate(1 / 0.07), rng.uniform(0.04, 0.22))
    return out


def whoosh(rng):
    """The flame catches."""
    n = int(0.95 * RATE)
    out = silence(0.95)
    add(out, shape(sweep(noise(rng, n), lambda t: 160 + 900 * swell(t, 0, 0.16, 0.8), 0.9), lambda t: swell(t, 0, 0.13, 0.9)), 0, 0.9)
    add(out, tone(0.6, lambda t: 62 + 30 * swell(t, 0, 0.12, 0.5), lambda t: swell(t, 0, 0.1, 0.55)), 0, 0.22)
    add(out, shape(band(noise(rng, n), 1800, 6000), lambda t: swell(t, 0.02, 0.14, 0.7)), 0, 0.22)
    for _ in range(9):
        add(out, click(rng, rng.uniform(1200, 3500), rng.uniform(0.004, 0.012)), 0.12 + rng.expovariate(1 / 0.2), rng.uniform(0.06, 0.2))
    return out


def crackle(rng):
    """Burning wood, a loop."""
    long = 14.0
    n = int(long * RATE)
    roar = band(noise(rng, n), 55, 260, True)
    lick = band(noise(rng, n), 350, 1500, True)
    move = level(lowpass(noise(rng, n), 5, True))
    out = [0.42 * a * (0.6 + 0.4 * m) + 0.10 * b * (0.5 + 0.5 * m) for a, b, m in zip(roar, lick, move)]
    for _ in range(95):
        at = rng.uniform(0, long)
        loud = 0.08 + 0.55 * rng.random() ** 3
        for _ in range(rng.choice((1, 1, 2, 3, 5))):
            add(out, click(rng, rng.uniform(900, 4200), rng.uniform(0.004, 0.02)), at, loud, True)
            at += rng.uniform(0.008, 0.05)
            loud *= rng.uniform(0.5, 0.9)
    for _ in range(8):
        pop = tone(0.07, lambda t: 260 - 1500 * t, lambda t: fall(t, 0.001, 0.015))
        at = rng.uniform(0, long)
        add(out, pop, at, 0.5, True)
        add(out, click(rng, 1500, 0.02), at, 0.5, True)
    return out


def roar(rng):
    """The depth of a flame, only heard right next to it, a loop."""
    long = 9.0
    n = int(long * RATE)
    body = band(noise(rng, n), 60, 320, True)
    air = band(noise(rng, n), 280, 900, True)
    lick = level(lowpass(noise(rng, n), 9, True))
    return [0.8 * a * (0.6 + 0.4 * m) + 0.4 * b * max(m, 0.0) for a, b, m in zip(body, air, lick)]


# ---------- portal ----------

DRONE = 16.0


def partials(rng, freqs, loud):
    """Sines that all close after DRONE seconds, each one breathes at its own pace."""
    n = int(DRONE * RATE)
    out = [0.0] * n
    for k, freq in enumerate(freqs):
        turns = round(freq * DRONE)
        pace = rng.choice((1, 2, 3, 5))
        p, q = rng.uniform(0, TAU), rng.uniform(0, TAU)
        gain = loud / (1 + 0.5 * k)
        for i in range(n):
            x = TAU * i / n
            out[i] += gain * math.sin(turns * x + p + 0.8 * math.sin(pace * x)) * (0.6 + 0.4 * math.sin(pace * x + q))
    return out


def portalfar(rng):
    """The crack between two worlds as heard from afar."""
    out = partials(rng, (110, 110.4, 164.8, 220.5, 293.7, 329.9, 440.6), 0.5)
    air = band(noise(rng, len(out)), 700, 2600, True)
    n = len(out)
    return [x + 0.10 * a * (0.5 + 0.5 * math.sin(TAU * 4 * i / n)) ** 2 for i, (x, a) in enumerate(zip(out, air))]


def portalnear(rng):
    """The bass right in front of it."""
    n = int(DRONE * RATE)
    out = partials(rng, (55, 55.4, 73.4, 110.2, 36.7), 0.7)
    depth = band(noise(rng, n), 40, 190, True)
    glide = band(noise(rng, n), 200, 700, True)
    for i in range(n):
        p = TAU * i / n
        beat = 0.5 + 0.5 * math.sin(16 * p)
        out[i] += 0.8 * depth[i] * (0.4 + 0.6 * beat) + 0.22 * glide[i] * (0.5 + 0.5 * math.sin(6 * p + 1)) ** 2
    return drive(level(out), 1.4)


def portalenter(rng):
    """Space bends while the portal charges."""
    long = 4.6
    n = int(long * RATE)
    out = silence(long)
    add(out, shape(sweep(noise(rng, n), lambda t: 110 * 2 ** (1.05 * t), 0.16), lambda t: swell(t, 0, 3.7, long)), 0, 0.5)
    add(out, tone(long, lambda t: 46 + 9 * t, lambda t: swell(t, 0, 3.4, long), 0.9), 0, 0.5)
    for ratio in (1, 1.006, 1.498, 2.01):
        wobble = rng.uniform(3, 5)
        add(out, tone(long, lambda t: 98 * ratio * 2 ** (0.28 * t) * (1 + 0.012 * math.sin(wobble * t * (1 + t))),
                      lambda t: swell(t, 0.3, 3.8, long)), 0, 0.24 / ratio)
    return room(out, 2.2, 0.16, 0.8)


def portaltravel(rng):
    """The step into the other dimension."""
    long = 3.4
    n = int(long * RATE)
    out = silence(long)
    add(out, shape(sweep(noise(rng, n), lambda t: 120 + 2600 * math.exp(-t / 0.55), 0.35), lambda t: fall(t, 0.05, 0.9)), 0, 0.8)
    add(out, tone(long, lambda t: 30 + 90 * math.exp(-t / 0.35), lambda t: fall(t, 0.02, 1.0), 0.7), 0, 1.0)
    for freq in (110, 164.8, 220.9, 331):
        add(out, tone(long, lambda t: freq * (1 + 0.5 * math.exp(-t / 0.4)), lambda t: swell(t, 0.1, 0.9, long)), 0, 0.10)
    return room(out, 3.0, 0.2, 1.6)


# ---------- damage ----------

def thump(rng, freq, seconds, loud):
    """The body behind every blow, so that each sound still reads as damage."""
    return tone(seconds, lambda t: freq * (1 + 1.2 * math.exp(-t / 0.018)), lambda t: loud * fall(t, 0.002, seconds / 5), 0.3)


def hurtfire(rng):
    out = silence(0.75)
    n = len(out)
    add(out, shape(band(noise(rng, n), 3000, 10000), lambda t: fall(t, 0.006, 0.17)), 0, 0.5)
    add(out, shape(sweep(noise(rng, n), lambda t: 300 + 700 * swell(t, 0, 0.1, 0.5), 0.9), lambda t: swell(t, 0, 0.07, 0.6)), 0, 0.65)
    for _ in range(32):
        add(out, click(rng, rng.uniform(1800, 6000), rng.uniform(0.003, 0.01)), rng.expovariate(1 / 0.16), rng.uniform(0.08, 0.35))
    return add(out, thump(rng, 95, 0.3, 0.6))


def hurtlava(rng):
    out = silence(1.15)
    n = len(out)
    add(out, shape(band(noise(rng, n), 1500, 7500), lambda t: fall(t, 0.01, 0.34)), 0, 0.55)
    add(out, shape(band(noise(rng, n), 70, 420), lambda t: swell(t, 0, 0.12, 1.1)), 0, 0.7)
    for _ in range(15):
        size = rng.uniform(75, 190)
        blob = tone(0.16, lambda t: size * (1 + 5 * t), lambda t: fall(t, 0.012, 0.035), 0.6)
        add(out, blob, rng.uniform(0.02, 0.85), rng.uniform(0.25, 0.6))
    for _ in range(40):
        add(out, click(rng, rng.uniform(1200, 4500), rng.uniform(0.004, 0.014)), rng.expovariate(1 / 0.25), rng.uniform(0.05, 0.25))
    return drive(level(add(out, thump(rng, 62, 0.5, 0.9))), 1.5)


def hurtthorn(rng):
    out = silence(0.3)
    n = len(out)
    for k in range(rng.randint(2, 3)):
        add(out, click(rng, rng.uniform(3200, 5200), 0.012), 0.012 * k + rng.uniform(0, 0.006), 0.9 - 0.2 * k)
    add(out, shape(band(noise(rng, n), 2200, 7000), lambda t: swell(t, 0.01, 0.035, 0.14)), 0, 0.45)
    add(out, tone(0.09, lambda t: 900 - 4500 * t, lambda t: fall(t, 0.001, 0.016)), 0.004, 0.4)
    return add(out, thump(rng, 170, 0.14, 0.45))


def hurtfall(rng):
    out = silence(0.6)
    n = len(out)
    add(out, thump(rng, 64, 0.45, 0.8))
    add(out, shape(band(noise(rng, n), 110, 900), lambda t: fall(t, 0.002, 0.07)), 0, 1.3)
    add(out, click(rng, rng.uniform(700, 1000), 0.03), 0.006, 0.5)
    for _ in range(14):
        add(out, click(rng, rng.uniform(900, 2800), rng.uniform(0.004, 0.012)), 0.04 + rng.expovariate(1 / 0.07), rng.uniform(0.04, 0.16))
    return drive(level(out), 1.6)


def hurtdrown(rng):
    out = silence(0.95)
    n = len(out)
    for k in range(3):
        freq = rng.uniform(170, 240) * (1 + 0.22 * k)
        add(out, tone(0.17, lambda t: freq * (1 + 3.2 * t), lambda t: swell(t, 0, 0.05, 0.16), 0.5), 0.02 + 0.17 * k, 0.8 - 0.15 * k)
    bubbles(out, rng, 26, 0.12, 0.25, 260, 1000, 0.4)
    add(out, shape(band(noise(rng, n), 80, 420), lambda t: swell(t, 0, 0.1, 0.8)), 0, 0.4)
    return lowpass(out, 1300)


def hurtfreeze(rng):
    out = silence(0.85)
    n = len(out)
    for _ in range(13):
        at = rng.expovariate(1 / 0.12)
        add(out, click(rng, rng.uniform(3800, 8200), rng.uniform(0.003, 0.009)), at, rng.uniform(0.2, 0.7))
        add(out, ping(rng.uniform(2300, 5200), 0.03, ((1, 0.5), (1.71, 0.3))), at, rng.uniform(0.15, 0.5))
    shiver = shape(band(noise(rng, n), 1400, 5200), lambda t: swell(t, 0.02, 0.2, 0.8) * (0.5 + 0.5 * math.sin(TAU * 17 * t)))
    add(out, shiver, 0, 0.28)
    return add(out, thump(rng, 130, 0.2, 0.3))


def hurtarrow(rng):
    out = silence(0.38)
    n = len(out)
    add(out, click(rng, 2400, 0.014), 0.0, 1.0)
    add(out, shape(band(noise(rng, n), 400, 1800), lambda t: fall(t, 0.001, 0.02)), 0, 0.8)
    add(out, thump(rng, 120, 0.22, 0.9))
    # The shaft keeps swinging
    shaft = rng.uniform(150, 185)
    return add(out, tone(0.3, lambda t: shaft, lambda t: fall(t, 0.004, 0.06) * (0.6 + 0.4 * math.sin(TAU * 34 * t)), 0.8), 0.008, 0.35)


def hurtlightning(rng):
    out = silence(0.95)
    n = len(out)
    add(out, shape(band(noise(rng, n), 1800, 11000), lambda t: fall(t, 0.0004, 0.03)), 0, 1.0)
    buzz = [math.copysign(1.0, math.sin(TAU * 98 * i / RATE)) * x for i, x in enumerate(band(noise(rng, n), 900, 5500))]
    gate = level(lowpass(noise(rng, n), 40))
    add(out, [x * max(g, 0.0) * fall(i / RATE, 0.002, 0.2) for i, (x, g) in enumerate(zip(buzz, gate))], 0, 1.0)
    return add(out, thump(rng, 72, 0.5, 0.45))


def hurtblast(rng):
    out = silence(1.2)
    n = len(out)
    add(out, shape(band(noise(rng, n), 80, 1400), lambda t: fall(t, 0.001, 0.16)), 0, 1.4)
    add(out, thump(rng, 58, 0.7, 0.75))
    # Ears ring for a moment
    add(out, tone(1.2, lambda t: 3150, lambda t: swell(t, 0.03, 0.2, 1.2)), 0, 0.05)
    return drive(level(out), 1.9)


def hurtpoison(rng):
    out = silence(0.6)
    n = len(out)
    for _ in range(9):
        freq = rng.uniform(260, 640)
        add(out, tone(0.1, lambda t: freq * (1 + 4 * t), lambda t: fall(t, 0.008, 0.022), 0.9), rng.uniform(0, 0.34), rng.uniform(0.3, 0.7))
    add(out, shape(band(noise(rng, n), 2500, 6500), lambda t: swell(t, 0, 0.09, 0.5)), 0, 0.18)
    return add(out, thump(rng, 105, 0.25, 0.5))


def hurtwither(rng):
    out = silence(0.95)
    n = len(out)
    for ratio in (1, 1.06, 1.41, 2.13):
        add(out, tone(0.95, lambda t: 82 * ratio * (1 - 0.22 * t), lambda t: swell(t, 0, 0.06, 0.9), 0.8), 0, 0.35 / ratio)
    add(out, shape(sweep(noise(rng, n), lambda t: 900 - 600 * t, 0.4), lambda t: swell(t, 0, 0.12, 0.9)), 0, 0.35)
    for _ in range(7):
        add(out, click(rng, rng.uniform(600, 1500), 0.014), rng.uniform(0, 0.3), rng.uniform(0.2, 0.5))
    return add(out, thump(rng, 58, 0.4, 0.7))


def hurtmagic(rng):
    out = silence(0.8)
    n = len(out)
    base = rng.uniform(560, 640)
    for ratio in (1, 1.335, 1.89, 2.52):
        add(out, tone(0.8, lambda t: base * ratio * (1 - 0.35 * t + 0.02 * math.sin(60 * t)), lambda t: fall(t, 0.004, 0.14)), 0, 0.35 / ratio)
    add(out, shape(band(noise(rng, n), 3500, 9000), lambda t: fall(t, 0.01, 0.12)), 0, 0.25)
    return room(add(out, thump(rng, 115, 0.25, 0.6)), 0.7, 0.12, 0.2)


# ---------- list ----------

# name: (builder, how many, peak, range in blocks, kind)
SOUNDS = {
    "water/plunge": (plunge, 3, 0.95, 40, ""),
    "water/grain": (grain, 3, 0.8, 24, ""),
    "water/bottom": (bottom, 2, 0.85, 24, ""),
    "water/dive": (dive, 3, 0.95, 40, ""),
    "water/rush": (rush, 2, 0.85, 16, ""),
    "sea/open": (seaopen, 1, 0.75, 16, "loop"),
    "sea/muffled": (seamuffled, 1, 0.6, 16, "loop"),
    "sea/storm": (seastorm, 1, 0.8, 16, "loop"),
    "sea/deep": (seadeep, 1, 0.6, 16, "loop"),
    "fire/strike": (strike, 3, 0.85, 16, ""),
    "fire/whoosh": (whoosh, 3, 0.8, 16, ""),
    "fire/crackle": (crackle, 1, 0.8, 14, "loop"),
    "fire/roar": (roar, 1, 0.8, 7, "loop"),
    "portal/far": (portalfar, 1, 0.6, 24, "loop"),
    "portal/near": (portalnear, 1, 0.8, 14, "loop"),
    "portal/enter": (portalenter, 1, 0.85, 16, ""),
    "portal/travel": (portaltravel, 1, 0.9, 16, ""),
    "hurt/fire": (hurtfire, 3, 0.8, 16, ""),
    "hurt/lava": (hurtlava, 3, 0.9, 16, ""),
    "hurt/thorn": (hurtthorn, 3, 0.8, 16, ""),
    "hurt/fall": (hurtfall, 3, 0.95, 16, ""),
    "hurt/drown": (hurtdrown, 3, 0.8, 16, ""),
    "hurt/freeze": (hurtfreeze, 3, 0.75, 16, ""),
    "hurt/arrow": (hurtarrow, 3, 0.9, 16, ""),
    "hurt/lightning": (hurtlightning, 2, 0.9, 16, ""),
    "hurt/blast": (hurtblast, 2, 0.88, 16, ""),
    "hurt/poison": (hurtpoison, 2, 0.8, 16, ""),
    "hurt/wither": (hurtwither, 2, 0.85, 16, ""),
    "hurt/magic": (hurtmagic, 2, 0.8, 16, ""),
}


def files(name):
    count, kind = SOUNDS[name][1], SOUNDS[name][4]
    return [name] if kind == "loop" or count == 1 else [f"{name}{i}" for i in range(1, count + 1)]


def write(path, sides, peak, loop):
    """sides is one list or a pair of lists."""
    sides = sides if isinstance(sides, tuple) else (sides,)
    means = [sum(s) / len(s) for s in sides]
    top = max(max(abs(x - m) for x in s) for s, m in zip(sides, means))
    n = len(sides[0])
    fade = int(0.03 * RATE)
    frames = bytearray()
    for i in range(n):
        edge = 1.0 if loop else min(1.0, i / 16, (n - 1 - i) / fade)
        for s, m in zip(sides, means):
            frames += struct.pack("<h", round((s[i] - m) * edge / top * peak * 32767))
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as out:
        out.setnchannels(len(sides))
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(bytes(frames))


def register():
    """Adds the sounds to sounds.json, entries of other tools stay as they are."""
    path = ASSETS / "sounds.json"
    table = json.loads(path.read_text("utf-8")) if path.is_file() else {}
    for name, (_, _, _, far, kind) in SOUNDS.items():
        event = name.replace("/", ".")
        table[event] = {"sounds": [{"name": f"neptuneaudio:{f}", "attenuation_distance": far} for f in files(name)]}
        if kind != "loop":
            table[event] = {"subtitle": f"subtitles.neptuneaudio.{event}", **table[event]}
    path.write_text(json.dumps(table, indent=2) + "\n", "utf-8", newline="\n")
    missing = [s["name"] for e in table.values() for s in e["sounds"]
               if not (ASSETS / "sounds" / (s["name"].split(":")[1] + ".ogg")).is_file()]
    if missing:
        sys.exit("Dosyası olmayan sesler: " + ", ".join(missing))


def main():
    parser = argparse.ArgumentParser(description="NeptuneAudio seslerini sıfırdan üretir")
    parser.add_argument("--wav", type=Path, help="ogg yerine bu klasöre wav yazar, ffmpeg istemez")
    parser.add_argument("names", nargs="*", help="yalnızca bu sesler, örnek hurt/lava")
    args = parser.parse_args()
    unknown = [n for n in args.names if n not in SOUNDS]
    if unknown:
        sys.exit("Böyle bir ses yok: " + ", ".join(unknown))
    count = 0
    with tempfile.TemporaryDirectory() as folder:
        for name in args.names or SOUNDS:
            build, _, peak, _, kind = SOUNDS[name]
            for file in files(name):
                # Every file has its own seed, one sound can change without touching the others
                sides = build(random.Random("neptune " + file))
                target = (args.wav or Path(folder)) / (file + ".wav")
                write(target, sides, peak, kind == "loop")
                if not args.wav:
                    ogg = ASSETS / "sounds" / (file + ".ogg")
                    ogg.parent.mkdir(parents=True, exist_ok=True)
                    try:
                        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(target), "-c:a", "libvorbis", "-q:a", "4",
                                        "-metadata", "artist=woldan wno91x xafterman xaeonn", str(ogg)], check=True)
                    except FileNotFoundError:
                        sys.exit("ffmpeg bulunamadı. Kur: winget install Gyan.FFmpeg, ya da --wav ile yalnızca wav üret")
                count += 1
                print(file, flush=True)
    if not args.wav:
        register()
    print(count, "ses yazıldı")


if __name__ == "__main__":
    main()
