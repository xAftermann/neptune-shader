# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.
"""Builds the water sounds of NeptuneAudio from sine waves and noise, no recordings. Needs numpy and ffmpeg."""
import subprocess
from pathlib import Path
import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / 'NeptuneMods/NeptuneAudio/src/main/resources/assets/neptuneaudio/sounds/water'


def band(noise, low, high):
    """Keeps a band of the noise with soft edges."""
    f = np.fft.rfftfreq(len(noise), 1 / RATE) + 1e-6
    keep = 1 / (1 + (low / f) ** 4) / (1 + (f / high) ** 4)
    out = np.fft.irfft(np.fft.rfft(noise) * keep, len(noise))
    return out / np.abs(out).max()


def bubble(out, at, freq, loud, rise=0.1):
    """A closed air bubble rings at a pitch set by its radius and climbs as it nears the surface."""
    damp = 0.045 * freq + 0.0025 * freq ** 1.5
    t = np.arange(int(min(0.6, 7 / damp) * RATE)) / RATE
    wave = np.sin(2 * np.pi * freq * (t + rise * damp * t * t / 2)) * np.exp(-damp * t) * np.minimum(t * freq * 1.5, 1)
    i = int(at * RATE)
    n = min(len(wave), len(out) - i)
    if n > 0:
        out[i:i + n] += loud * wave[:n]


def decay(n, attack, fall):
    t = np.arange(n) / RATE
    return np.minimum(t / attack, 1) * np.exp(-t / fall)


def plop(rng, freq, thump, length):
    n = int(length * RATE)
    out = np.zeros(n)
    noise = rng.standard_normal(n)
    out += 0.16 * band(noise, freq * 1.5, min(freq * 9, 9000)) * decay(n, 0.0015, 0.018)
    if thump:
        t = np.arange(n) / RATE
        out += thump * np.sin(2 * np.pi * (70 * t + 2.2 * (1 - np.exp(-t / 0.03)))) * decay(n, 0.004, 0.075)
        out += 0.22 * band(noise, 120, 900) * decay(n, 0.004, 0.06)
    # The cavity closes a moment after the contact and gives the main tone
    close = rng.uniform(0.028, 0.045) * (500 / freq) ** 0.3
    bubble(out, close, freq, 1.0, 0.16)
    bubble(out, close + 0.012, freq * rng.uniform(1.5, 1.9), 0.3, 0.14)
    for _ in range(rng.integers(5, 9)):
        bubble(out, close + rng.exponential(0.07), freq * rng.uniform(1.8, 4.5), rng.uniform(0.05, 0.2))
    return out


def splash(rng):
    n = int(1.1 * RATE)
    noise = rng.standard_normal(n)
    out = band(noise, 250, 1600) * decay(n, 0.006, 0.09) + 0.6 * band(noise[::-1], 1400, 7500) * decay(n, 0.012, 0.17)
    out *= 1 + 0.35 * band(rng.standard_normal(n), 8, 45)
    for _ in range(60):
        bubble(out, 0.04 + rng.exponential(0.2), np.exp(rng.uniform(np.log(700), np.log(4200))), rng.uniform(0.03, 0.16))
    return out


def bubbles(rng):
    n = int(1.3 * RATE)
    out = np.zeros(n)
    at = 0.0
    while at < 1.0:
        bubble(out, at, np.exp(rng.normal(np.log(620), 0.4)), rng.uniform(0.3, 1) * np.exp(-1.7 * at), 0.12)
        at += rng.exponential(0.022 + 0.09 * at)
    return out


def save(name, wave, peak):
    fade = int(0.02 * RATE)
    wave = wave - wave.mean()
    wave[-fade:] *= np.linspace(1, 0, fade)
    wave[:32] *= np.linspace(0, 1, 32)
    pcm = np.round(wave / np.abs(wave).max() * peak * 32767).astype('<i2').tobytes()
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 's16le', '-ar', str(RATE), '-ac', '1', '-i', '-', '-c:a', 'libvorbis',
                    '-q:a', '5', '-metadata', 'artist=woldan wno91x xafterman xaeonn', str(OUT / f'{name}.ogg')], input=pcm, check=True)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(91)
    for i in range(1, 5):
        save(f'light{i}', plop(rng, rng.uniform(850, 1250), 0, 0.45), 0.6)
        save(f'medium{i}', plop(rng, rng.uniform(420, 600), 0.25, 0.6), 0.75)
        save(f'heavy{i}', plop(rng, rng.uniform(190, 290), 0.8, 0.8), 0.9)
        save(f'splash{i}', splash(rng), 0.85)
        save(f'bubbles{i}', bubbles(rng), 0.5)
    print(len(list(OUT.glob('*.ogg'))), 'ses yazıldı')


if __name__ == '__main__':
    main()
