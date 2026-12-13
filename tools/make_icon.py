"""Draw ShadyDealer's icon: a close-up dagger silhouette on a dark round disc.
The broad blade flares out past the lower-left edge, a long thin crossguard
curves across it, and the grip and pommel run off to the upper right.

Usage (needs Pillow):  python make_icon.py <addon folder> [preview folder]
Writes media/icon.tga (64x64, 32-bit, round with transparent corners).
With a preview folder it also writes color variants as PNGs.
"""
import math, os, struct, sys
from PIL import Image, ImageDraw

S = 1024
DISC = (18, 15, 12)          # EllesmereUI panel color
RIM = (52, 42, 32)
COLORS = {"green": (110, 214, 84), "bronze": (220, 167, 127), "steel": (226, 230, 224)}


def bez(p0, p1, p2, p3, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        pts.append((u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0],
                    u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]))
    return pts


def P(pts):
    return [(x * S, y * S) for x, y in pts]


def dagger(d, color):
    # blade: slightly concave edges flaring from the guard out past the lower-left edge
    top = bez((0.62, 0.385), (0.50, 0.47), (0.36, 0.56), (0.10, 0.74))
    bot = bez((0.37, 1.0), (0.47, 0.80), (0.60, 0.65), (0.765, 0.545))
    d.polygon(P(top + [(0.0, 0.80), (0.0, 1.0)] + bot), fill=color)
    # crossguard: an S-curved bar, curling left at the top and hooking right to a point at the bottom
    spine = (bez((0.50, 0.085), (0.58, 0.08), (0.62, 0.16), (0.665, 0.29), 40)[:-1]
             + bez((0.665, 0.29), (0.71, 0.42), (0.76, 0.53), (0.86, 0.59), 50))
    n = len(spine) - 1
    for i, (x, y) in enumerate(spine):
        t = i / n
        r = 0.008 + 0.032 * (math.sin(math.pi * t) ** 0.45)
        d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=color)
    # collar block on the hilt side of the guard
    d.polygon(P([(0.715, 0.29), (0.77, 0.25), (0.845, 0.36), (0.79, 0.40)]), fill=color)
    # grip and round pommel running off to the upper right
    d.polygon(P([(0.765, 0.27), (0.865, 0.16), (0.915, 0.215), (0.815, 0.33)]), fill=color)
    cx, cy, r = 0.905, 0.155, 0.065
    d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=color)


def icon(color, size):
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = S * 0.02
    d.ellipse([m, m, S - m, S - m], fill=RIM + (255,))
    m2 = S * 0.05
    d.ellipse([m2, m2, S - m2, S - m2], fill=DISC + (255,))
    # keep the silhouette inside the disc
    art = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dagger(ImageDraw.Draw(art), color + (255,))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).ellipse([m2 + S * 0.015, m2 + S * 0.015, S - m2 - S * 0.015, S - m2 - S * 0.015], fill=255)
    img.paste(art, (0, 0), Image.composite(art.getchannel("A"), Image.new("L", (S, S), 0), mask))
    return img.resize((size, size), Image.LANCZOS)


def write_tga(img, path):
    """Uncompressed 32-bit TGA, top-left origin (what WoW reads)."""
    w, h = img.size
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28)
    px = bytearray()
    for r, g, b, a in (img.get_flattened_data() if hasattr(img, 'get_flattened_data') else img.getdata()):
        px += bytes((b, g, r, a))
    with open(path, "wb") as f:
        f.write(header + bytes(px))


if __name__ == "__main__":
    addon = sys.argv[1]
    write_tga(icon(COLORS["green"], 64), os.path.join(addon, "media", "icon.tga"))
    if len(sys.argv) > 2:
        out = sys.argv[2]
        os.makedirs(out, exist_ok=True)
        sheet = Image.new("RGBA", (900, 400), (40, 40, 40, 255))
        for i, name in enumerate(COLORS):
            big = icon(COLORS[name], 280)
            sheet.paste(big, (i * 300 + 10, 10), big)
            small = icon(COLORS[name], 32).resize((96, 96), Image.NEAREST)
            sheet.paste(small, (i * 300 + 102, 302), small)
        sheet.save(os.path.join(out, "silhouette.png"))
    print("ok")
