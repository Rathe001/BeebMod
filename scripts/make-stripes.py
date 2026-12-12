"""Art/Patterns/stripes.tga: the stripes of a shield on a unit frame
(Modules/UnitFrames/Unit.lua, F.SHIELD_PATTERN).

White, 32 by 32, and it tiles. Slanted bands eight pixels apart: three pixels
strong, the rest faint, so the health's colour shows between them.

    py -I scripts/make-stripes.py
"""
import os
import struct

SIZE = 32
PERIOD = 8
BAND = 3
STRONG, FAINT = 0.62, 0.14

rows = bytearray()
for y in range(SIZE):
    for x in range(SIZE):
        a = STRONG if (x + y) % PERIOD < BAND else FAINT
        rows += bytes((255, 255, 255, int(round(a * 255))))

# an uncompressed 32-bit TGA, its first row at the top
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Art", "Patterns", "stripes.tga")
with open(out, "wb") as f:
    f.write(header + bytes(rows))
print("wrote", os.path.normpath(out), len(header) + len(rows), "bytes")
