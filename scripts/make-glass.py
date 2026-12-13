"""Art/glass.tga: a pane of frosted glass, laid over a unit frame's health bar
while its member has a debuff you can remove (Modules/UnitFrames/Auras.lua,
A.GLASS).

White, 64 by 64, stretched over the bar. A milky haze over the whole pane, a
little thicker toward the top-left, with one broad soft band of light across
it and a fine grain. The game cannot blur what is behind a texture, so the
haze stands in for the blur. The pane's thin bright rim is drawn by the addon
as lines, so it stays one pixel wide on any bar.

    py -I scripts/make-glass.py
"""
import math
import os
import random
import struct

SIZE = 64
HAZE = 0.07      # the milk, everywhere
LEAN = 0.03      # more of it toward the top-left
BAND = 0.12      # the broad band of light
GRAIN = 0.035    # the frost's grain, either way

random.seed(12)
rows = bytearray()
for y in range(SIZE):
    for x in range(SIZE):
        u, v = x / (SIZE - 1.0), y / (SIZE - 1.0)
        a = HAZE + LEAN * (1.0 - (u + v) / 2.0)
        # a band from the lower left to the upper right, soft at both sides
        t = (u + (1.0 - v)) / 2.0
        a += BAND * math.exp(-((t - 0.62) / 0.16) ** 2)
        a += random.uniform(-GRAIN, GRAIN)
        rows += bytes((255, 255, 255, int(round(max(0.0, min(1.0, a)) * 255))))

# an uncompressed 32-bit TGA, its first row at the top
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Art", "glass.tga")
with open(out, "wb") as f:
    f.write(header + bytes(rows))
print("wrote", os.path.normpath(out), len(header) + len(rows), "bytes")
