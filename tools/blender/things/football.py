"""Paints the leather of the football: 12 dark five-corners, 20 white six-corners, seams and a little grass and dust.

Usage: python tools/blender/things/football.py assets/things/football.png     (any Python with numpy)
The picture lies on a ball like that of Godot: along x around y, along y from the top to the bottom.
"""
import struct
import sys
import zlib

import numpy as np

WIDE, HIGH = 1024, 512
g = (1 + 5 ** 0.5) / 2
five = np.array([(0, a, b * g) for a in (1, -1) for b in (1, -1)] + [(a, b * g, 0) for a in (1, -1) for b in (1, -1)] + [(b * g, 0, a) for a in (1, -1) for b in (1, -1)], float)
six = np.array([(a, b, c) for a in (1, -1) for b in (1, -1) for c in (1, -1)] + [(a / g, 0, b * g) for a in (1, -1) for b in (1, -1)]
               + [(0, b * g, a / g) for a in (1, -1) for b in (1, -1)] + [(b * g, a / g, 0) for a in (1, -1) for b in (1, -1)], float)
faces = np.concatenate([five / np.linalg.norm(five, axis=1)[:, None], six / np.linalg.norm(six, axis=1)[:, None]])
far = np.array([2.32744] * 12 + [2.26728] * 20)
u, v = np.meshgrid((np.arange(WIDE) + 0.5) / WIDE * 2 * np.pi, (np.arange(HIGH) + 0.5) / HIGH * np.pi)
p = np.stack([np.sin(u) * np.sin(v), np.cos(v), np.cos(u) * np.sin(v)], -1)
# A small turn, so that no seam runs through the poles.
c, s = np.cos(0.4), np.sin(0.4)
q = p @ np.array([[c, s, 0], [-s, c, 0], [0, 0, 1]]) @ np.array([[1, 0, 0], [0, c, s], [0, -s, c]])
near = q @ faces.T / far
order = np.sort(near, -1)
face = near.argmax(-1)
gap = (order[..., -1] - order[..., -2]) * 2.3
random = np.random.default_rng(5)


def cloud(scale):
    """Soft noise on the ball, without a seam."""
    ways = random.normal(size=(14, 3)) * scale
    return np.sin(q @ ways.T + random.uniform(0, 6.3, 14)).mean(-1) * 1.6


dirt = np.clip(cloud(3) + 0.6 * cloud(9) + 0.35 * cloud(26) - 0.1, 0, 1)
grain = 1 + 0.035 * cloud(60)
seam = np.clip(gap / 0.030, 0, 1)
puff = np.clip(gap / 0.16, 0, 1) ** 0.5
white, black = np.array([0.90, 0.90, 0.87]), np.array([0.045, 0.048, 0.060])
color = np.where((face < 12)[..., None], black, white) * (0.80 + 0.20 * puff)[..., None] * grain[..., None]
color = color * (1 - 0.42 * dirt[..., None]) + np.array([0.30, 0.27, 0.13]) * 0.42 * dirt[..., None]
color = color * seam[..., None] + np.array([0.10, 0.10, 0.10]) * (1 - seam[..., None])
rows = (np.clip(color, 0, 1) ** (1 / 1.25) * 255).astype(np.uint8)
raw = b"".join(b"\0" + row.tobytes() for row in rows)
chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
with open(sys.argv[1], "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", WIDE, HIGH, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))
