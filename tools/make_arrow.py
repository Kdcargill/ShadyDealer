"""Draw ShadyDealer's navigation arrow: a white arrow pointing up on a clear
64x64 image, saved as an uncompressed 32-bit TGA (the game tints it).

Usage: python -I make_arrow.py <out.tga>
"""
import struct, sys

SIZE, SS = 64, 4  # image size, supersampling per axis


def inside(x, y):
    # coordinates 0..1, y down. Head: triangle; tail: notched chevron body.
    tip, base = (0.5, 0.06), 0.62
    # arrow head triangle (tip, left wing, right wing) with a notch at the back
    def in_tri(px, py, a, b, c):
        def s(p1, p2, p3):
            return (p1[0] - p3[0]) * (p2[1] - p3[1]) - (p2[0] - p3[0]) * (p1[1] - p3[1])
        d1, d2, d3 = s((px, py), a, b), s((px, py), b, c), s((px, py), c, a)
        neg = d1 < 0 or d2 < 0 or d3 < 0
        pos = d1 > 0 or d2 > 0 or d3 > 0
        return not (neg and pos)
    head = in_tri(x, y, tip, (0.12, 0.94), (0.5, 0.72)) or in_tri(x, y, tip, (0.5, 0.72), (0.88, 0.94))
    return head


pixels = bytearray()
for row in range(SIZE):          # TGA rows written top to bottom (descriptor bit 5)
    for col in range(SIZE):
        hits = 0
        for sy in range(SS):
            for sx in range(SS):
                x = (col + (sx + 0.5) / SS) / SIZE
                y = (row + (sy + 0.5) / SS) / SIZE
                hits += inside(x, y)
        a = round(255 * hits / (SS * SS))
        pixels += bytes((255, 255, 255, a))  # BGRA

header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
with open(sys.argv[1], "wb") as fh:
    fh.write(header + bytes(pixels))
print("wrote", sys.argv[1])
