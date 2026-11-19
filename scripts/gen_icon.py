#!/usr/bin/env python3
"""Generate game/icon.png (512x512) with no dependencies: parchment + island + compass star."""
import math, struct, zlib, os

N = 512
px = bytearray()
for y in range(N):
    row = bytearray()
    for x in range(N):
        u, v = x / N, y / N
        # sky gradient
        r, g, b = 0.42 + 0.25 * (1 - v), 0.60 + 0.20 * (1 - v), 0.78 + 0.15 * (1 - v)
        # sun
        d = math.hypot(u - 0.74, v - 0.24)
        if d < 0.10:
            r, g, b = 1.0, 0.95, 0.72
        elif d < 0.13:
            k = (0.13 - d) / 0.03
            r, g, b = r + (1.0 - r) * k, g + (0.95 - g) * k, b + (0.72 - b) * k
        # island (rotated ellipse)
        dx, dy = (u - 0.5) * math.cos(0.5) - (v - 0.62) * math.sin(0.5), (u - 0.5) * math.sin(0.5) + (v - 0.62) * math.cos(0.5)
        e = (dx / 0.40) ** 2 + (dy / 0.20) ** 2
        if e < 1.0:
            if e > 0.72:
                r, g, b = 0.90, 0.82, 0.60        # beach
            else:
                r, g, b = 0.30, 0.50, 0.28        # grass
            # peak
            p = math.hypot(u - 0.42, v - 0.55)
            if p < 0.075:
                r, g, b = 0.58, 0.57, 0.56
        # water band
        if v > 0.80:
            k = (v - 0.80) / 0.20
            r, g, b = r * (1 - k) + 0.10 * k, g * (1 - k) + 0.33 * k, b * (1 - k) + 0.46 * k
        row += bytes((int(max(0, min(1, r)) * 255), int(max(0, min(1, g)) * 255), int(max(0, min(1, b)) * 255)))
    px += b"\x00" + row

def chunk(tag, data):
    c = struct.pack(">I", len(data)) + tag + data
    return c + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", N, N, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(bytes(px), 9)) + chunk(b"IEND", b"")
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "icon.png")
open(out, "wb").write(png)
print("icon", len(png), "bytes")
