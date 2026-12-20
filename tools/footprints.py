# Neptune Shader
# woldan wno91x xafterman xaeonn
# Copyright 2026. All rights reserved.
"""Draws the footprint atlas of NeptuneAudio, sixteen prints from fresh to almost gone.

python tools/footprints.py

The game multiplies the ground by twice the colour, so 128 changes nothing, darker is a dent and lighter its rim."""
import struct
import zlib
from pathlib import Path

TARGET = (Path(__file__).resolve().parent.parent
          / "NeptuneMods/NeptuneAudio/src/main/resources/assets/neptuneaudio/textures/footprints.png")
STAGES, WIDE, HIGH = 16, 16, 32

# Left foot, toes up: (middle x, middle y, half width, half height)
PARTS = ((0.47, 0.30, 0.36, 0.27), (0.52, 0.53, 0.29, 0.25), (0.53, 0.81, 0.27, 0.155))


def depth(x, y):
    """1 inside the sole, 0 outside, with a soft edge."""
    inside = 0.0
    for mx, my, w, h in PARTS:
        away = (abs((x - mx) / w) ** 2.6 + abs((y - my) / h) ** 2.6) ** (1 / 2.6)
        inside = max(inside, min(max((1.0 - away) * 5.0, 0.0), 1.0))
    return inside


def shade(column, row):
    x, y = (column + 0.5) / WIDE, (row + 0.5) / HIGH
    dent = depth(x, y)
    # Light falls in from the toes, so their wall is darker and the far rim lighter
    wall = depth(x, y + 1.6 / HIGH) - depth(x, y - 1.6 / HIGH)
    around = max(depth(x + dx / WIDE, y + dy / HIGH) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
    grain = ((column * 7 + row * 13 + column * row * 5) % 11 - 5) / 5.0
    return -42.0 * dent - 14.0 * max(wall, 0.0) + 9.0 * max(-wall, 0.0) + 15.0 * (around - dent) + 3.0 * grain * dent


def main():
    rows = bytearray()
    for row in range(HIGH):
        rows.append(0)
        for stage in range(STAGES):
            left = (1.0 - stage / STAGES) ** 1.2
            for column in range(WIDE):
                rows += bytes((max(0, min(255, round(128 + left * shade(column, row)))),) * 3) + b"\xff"

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    head = struct.pack(">IIBBBBB", STAGES * WIDE, HIGH, 8, 6, 0, 0, 0)
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head)
                       + chunk(b"tEXt", b"Author\x00woldan wno91x xafterman xaeonn")
                       + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))
    print(TARGET.name, "yazıldı")


if __name__ == "__main__":
    main()
