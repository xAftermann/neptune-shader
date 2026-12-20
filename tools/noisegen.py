# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.

# python tools/noisegen.py
# Builds the two textures in shaders/textures. Needs numpy and Pillow.
#
# noise.png       R white noise   G R moved by SHIFT   B tiling fractal noise   A blue noise
# cloudnoise.png  64 slices of 64 x 64 pixels, 8 per row, each with a border of one pixel
#                 R puffs   G puffs of the next slice   B edge detail   A edge detail of the next slice

import json
from pathlib import Path

import numpy as np
from PIL import Image

TEXTURES = Path(__file__).resolve().parent.parent / "shaders" / "textures"
SIZE = 256
SHIFT = (149, 79)  # same numbers as noiseShift in noise.glsl

DEPTH = 64   # size of the cloud volume in every direction
TILES = 8    # slices per row

random = np.random.default_rng(91)


def equalize(values):
    """Replaces every value by the share of the area below it, so a threshold is a coverage."""
    order = np.empty(values.size, np.int64)
    order[np.argsort(values, axis=None, kind="stable")] = np.arange(values.size)
    return order.reshape(values.shape) * 256 // values.size


def white():
    return random.permutation(np.arange(SIZE * SIZE) % 256).reshape(SIZE, SIZE)


def gradient(cells):
    """One octave of gradient noise that repeats after SIZE pixels."""
    angle = random.random((cells, cells)) * 2 * np.pi
    point = (np.arange(SIZE) + 0.5) * cells / SIZE
    cell = point.astype(int)
    part = point - cell
    fade = part ** 3 * (part * (part * 6 - 15) + 10)
    total = 0
    for dy in (0, 1):
        for dx in (0, 1):
            turn = angle[np.ix_((cell + dy) % cells, (cell + dx) % cells)]
            dot = np.cos(turn) * (part - dx)[None, :] + np.sin(turn) * (part - dy)[:, None]
            weight = np.abs(1 - dx - fade)[None, :] * np.abs(1 - dy - fade)[:, None]
            total = total + dot * weight
    return total


def fractal():
    return equalize(sum(gradient(4 << i) * 0.55 ** i for i in range(6)))


def blue(sigma=1.9, reach=9):
    """Void and cluster: always fills the emptiest spot, the fill order is the value."""
    line = np.arange(-reach, reach + 1)
    kernel = np.exp(-(line[:, None] ** 2 + line[None, :] ** 2) / (2 * sigma * sigma))
    energy = np.zeros((SIZE, SIZE))
    filled = np.zeros((SIZE, SIZE), bool)

    def toggle(y, x, sign):
        energy[np.ix_((y + line) % SIZE, (x + line) % SIZE)] += kernel * sign
        filled[y, x] = sign > 0

    def emptiest():
        return divmod(int(np.argmin(np.where(filled, np.inf, energy))), SIZE)

    def tightest():
        return divmod(int(np.argmax(np.where(filled, energy, -np.inf))), SIZE)

    start = SIZE * SIZE // 10
    for spot in random.choice(SIZE * SIZE, start, replace=False):
        toggle(*divmod(int(spot), SIZE), 1)
    while True:
        worst = tightest()
        toggle(*worst, -1)
        better = emptiest()
        toggle(*better, 1)
        if better == worst:
            break

    order = np.zeros((SIZE, SIZE), np.int64)
    first = energy.copy(), filled.copy()
    for rank in range(start - 1, -1, -1):
        spot = tightest()
        toggle(*spot, -1)
        order[spot] = rank
    energy[:], filled[:] = first
    for rank in range(start, SIZE * SIZE):
        spot = emptiest()
        toggle(*spot, 1)
        order[spot] = rank
    return order * 256 // order.size


def arrows(cells):
    """Random directions for gradient noise."""
    grid = random.normal(size=(3, cells, cells, cells))
    return grid / np.sqrt((grid ** 2).sum(0))


def wave(grid, points):
    """One octave of 3D gradient noise that repeats after 1, points has the shape (3, ...)."""
    cells = grid.shape[1]
    place = points * cells
    cell = np.floor(place).astype(int)
    part = place - cell
    fade = part ** 3 * (part * (part * 6 - 15) + 10)
    total = 0
    for corner in np.ndindex(2, 2, 2):
        step = np.reshape(corner, (3, 1, 1, 1))
        spot = tuple((cell + step) % cells)
        weight = np.prod(np.abs(1 - step - fade), 0)
        total = total + (grid[(slice(None), *spot)] * (part - step)).sum(0) * weight
    return total


def bubbles(cells, points):
    """Distance to the closest of cells ^ 3 random points turned around: 1 in the middle of a bubble, 0 far away."""
    seeds = random.random((3, cells, cells, cells))
    place = points * cells
    cell = np.floor(place).astype(int)
    part = place - cell
    closest = np.full(points.shape[1:], 9.0)
    for corner in np.ndindex(3, 3, 3):
        step = np.reshape(corner, (3, 1, 1, 1)) - 1
        spot = tuple((cell + step) % cells)
        away = seeds[(slice(None), *spot)] + step - part
        closest = np.minimum(closest, (away ** 2).sum(0))
    return 1 - np.minimum(np.sqrt(closest), 1)


def stretch(values, share=0.002):
    """Uses the full range of 8 bits, only the rarest values are cut off."""
    low, high = np.quantile(values, (share, 1 - share))
    return np.clip((values - low) / (high - low), 0, 1)


def curl(cells, points):
    """Flow without sources or drains, the curl of three noise fields."""
    def slope(grid, axis):
        move = np.zeros((3, 1, 1, 1))
        move[axis] = 0.5 / DEPTH
        return wave(grid, points + move) - wave(grid, points - move)

    a, b, c = (arrows(cells) for _ in range(3))
    flow = np.stack([slope(c, 1) - slope(b, 2), slope(a, 2) - slope(c, 0), slope(b, 0) - slope(a, 1)])
    return flow / np.sqrt((flow ** 2).sum(0).mean())


def clouds():
    line = (np.arange(DEPTH) + 0.5) / DEPTH
    points = np.stack(np.meshgrid(line, line, line, indexing="ij"))[::-1]  # x, y, z with z as the first axis

    # Round puffs from the bubbles, the gradient noise ties them together to larger heaps
    puffs = sum(bubbles(4 << i, points) * w for i, w in enumerate((0.6, 0.28, 0.12)))
    heaps = stretch(sum(wave(arrows(4 << i), points) * 0.5 ** i for i in range(3)))
    puffs = stretch(puffs)
    shape = stretch(puffs + heaps * (1 - puffs) * 0.75)

    # Small bubbles for the edges, dragged along by a curl flow so they look like torn wisps
    moved = points + curl(5, points) * 0.022
    detail = stretch(sum(bubbles(6 << i, moved) * w for i, w in enumerate((0.55, 0.3, 0.15))))

    pixels = np.empty((TILES * (DEPTH + 2), TILES * (DEPTH + 2), 4), np.uint8)
    channels = [shape, np.roll(shape, -1, 0), detail, np.roll(detail, -1, 0)]
    for n in range(DEPTH):
        y, x = (DEPTH + 2) * (n // TILES), (DEPTH + 2) * (n % TILES)
        tile = np.stack([c[n] for c in channels], -1)
        tile = np.pad(tile, ((1, 1), (1, 1), (0, 0)), "wrap")
        pixels[y:y + DEPTH + 2, x:x + DEPTH + 2] = np.round(tile * 255)
    return pixels


def save(name, pixels):
    Image.fromarray(pixels, "RGBA").save(TEXTURES / name, optimize=True)
    # Both loaders use hard pixels without this file
    settings = json.dumps({"texture": {"blur": True, "clamp": False}}, indent=4)
    (TEXTURES / f"{name}.mcmeta").write_text(settings + "\n", "utf-8", newline="\n")


def main():
    TEXTURES.mkdir(exist_ok=True)
    red = white()
    green = np.roll(red, (-SHIFT[1], -SHIFT[0]), (0, 1))
    save("noise.png", np.stack([red, green, fractal(), blue()], -1).astype(np.uint8))
    save("cloudnoise.png", clouds())


if __name__ == "__main__":
    main()
