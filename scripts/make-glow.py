"""Art/glow.tga: one corner of a soft glow, for the aggro glow round a unit
frame (Modules/UnitFrames/Unit.lua, F.ThreatGlow).

White, 32 by 32. It is strongest at the top-left corner and gone at the far
side. A frame's corner wears the whole picture; an edge wears its first
row or column, stretched along the edge, so edge and corner fall off alike.

The strength is level for the first fourteenth, the part that sits inside the
frame's edge, then drops at once and trails off. A curve that stayed strong near the edge read as a border.

    py -I scripts/make-glow.py
"""
import math
import os
import struct

SIZE = 32
DROP = 4.5
# level for this much of the way out, at this strength, before it drops
FLAT = 1.0 / 14
PEAK = 0.85

rows = bytearray()
for y in range(SIZE):
    for x in range(SIZE):
        d = math.hypot(x, y) / (SIZE - 1)
        d = max(0.0, d - FLAT) / (1.0 - FLAT)
        a = PEAK * math.exp(-DROP * d) * math.sqrt(max(0.0, 1.0 - d))
        rows += bytes((255, 255, 255, int(round(a * 255))))

# an uncompressed 32-bit TGA, its first row at the top
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Art", "glow.tga")
with open(out, "wb") as f:
    f.write(header + bytes(rows))
print("wrote", os.path.normpath(out), len(header) + len(rows), "bytes")
