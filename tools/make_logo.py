"""Draw ShadyDealer's project logo (CurseForge, GitHub): a hooded dealer in the dark,
green eyes under the hood, holding out a glowing green poison vial.
Drawn from shapes only, so the picture is entirely the addon's own.

Usage (needs Pillow):  python make_logo.py <out.png> [size]
Writes a square PNG (default 400x400, CurseForge's logo size).
"""
import math, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

S = 1600
BG_IN, BG_OUT = (58, 45, 34), (9, 7, 6)        # EllesmereUI panel browns
BRONZE = (220, 167, 127)                          # the addon's default accent
HOOD, HOOD_LIT = (17, 14, 12), (58, 46, 36)
GREEN, GREEN_HI = (110, 214, 84), (205, 255, 170)


def bez(p0, p1, p2, p3, n=48):
    out = []
    for i in range(n + 1):
        t = i / n; u = 1 - t
        out.append((u**3*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t**3*p3[0],
                    u**3*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t**3*p3[1]))
    return out


def path(*segs):
    pts = []
    for s in segs:
        pts += [(x * S, y * S) for x, y in bez(*s)]
    return pts


def mask(draw_fn):
    m = Image.new("L", (S, S), 0)
    draw_fn(ImageDraw.Draw(m))
    return m


def glow(img, m, color, radius, strength=1.0):
    g = m.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: int(min(255, v * strength)))
    img.paste(Image.new("RGB", (S, S), color), (0, 0), g)


def main(out, size=400):
    # background: warm dark radial gradient
    img = Image.new("RGB", (S, S), BG_OUT)
    grad = Image.radial_gradient("L").resize((S * 2, S * 2))
    grad = grad.crop((S // 2, int(S * 0.62), S // 2 + S, int(S * 0.62) + S))
    img = Image.composite(Image.new("RGB", (S, S), BG_OUT), Image.new("RGB", (S, S), BG_IN), grad)

    # the hood and shoulders
    hood = path(((0.50, 0.07), (0.66, 0.12), (0.80, 0.30), (0.79, 0.50)),
                ((0.79, 0.50), (0.80, 0.62), (0.92, 0.70), (1.02, 0.80)),
                ((1.02, 0.80), (1.05, 0.90), (1.05, 1.05), (1.05, 1.05)),
                ((1.05, 1.05), (0.70, 1.05), (0.30, 1.05), (-0.05, 1.05)),
                ((-0.05, 1.05), (-0.05, 0.90), (-0.02, 0.80), (-0.02, 0.80)),
                ((-0.02, 0.80), (0.08, 0.70), (0.20, 0.62), (0.21, 0.50)),
                ((0.21, 0.50), (0.20, 0.30), (0.34, 0.12), (0.50, 0.07)))
    hm = mask(lambda d: d.polygon(hood, fill=255))
    # bronze rim light around the hood
    rim = ImageChops.subtract(hm.filter(ImageFilter.MaxFilter(25)), hm)
    glow(img, rim, BRONZE, 18, 0.9)
    img.paste(Image.new("RGB", (S, S), HOOD), (0, 0), hm)
    # soft light on the hood's top from above
    top = mask(lambda d: d.ellipse((0.28 * S, 0.06 * S, 0.72 * S, 0.40 * S), fill=255))
    top = ImageChops.multiply(top.filter(ImageFilter.GaussianBlur(90)), hm).point(lambda v: v * 0.55)
    img.paste(Image.new("RGB", (S, S), HOOD_LIT), (0, 0), top)
    # a fold line down each side of the hood
    for side in (-1, 1):
        fold = path(((0.50 + side * 0.17, 0.20), (0.50 + side * 0.23, 0.32), (0.50 + side * 0.24, 0.46), (0.50 + side * 0.22, 0.58)))
        fm = mask(lambda d: d.line(fold, fill=255, width=10))
        img.paste(Image.new("RGB", (S, S), (14, 12, 10)), (0, 0), fm.filter(ImageFilter.GaussianBlur(6)))

    # the face opening: pure shadow
    face = path(((0.50, 0.21), (0.58, 0.26), (0.66, 0.34), (0.65, 0.47)),
                ((0.65, 0.47), (0.63, 0.57), (0.56, 0.62), (0.50, 0.63)),
                ((0.50, 0.63), (0.44, 0.62), (0.37, 0.57), (0.35, 0.47)),
                ((0.35, 0.47), (0.34, 0.34), (0.42, 0.26), (0.50, 0.21)))
    fmk = mask(lambda d: d.polygon(face, fill=255))
    img.paste(Image.new("RGB", (S, S), (5, 4, 3)), (0, 0), fmk.filter(ImageFilter.GaussianBlur(10)))

    # glowing eyes: small almonds slanting down toward the nose
    for side in (-1, 1):
        cx, cy = 0.50 + side * 0.068, 0.425
        inner, outer = (cx - side * 0.035, cy + 0.010), (cx + side * 0.035, cy - 0.012)
        eye = path((inner, (cx - side * 0.012, cy - 0.016), (cx + side * 0.020, cy - 0.020), outer),
                   (outer, (cx + side * 0.020, cy + 0.006), (cx - side * 0.012, cy + 0.014), inner))
        em = mask(lambda d: d.polygon(eye, fill=255))
        glow(img, em, GREEN, 45, 2.0)
        img.paste(Image.new("RGB", (S, S), GREEN), (0, 0), em)
        img.paste(Image.new("RGB", (S, S), GREEN_HI), (0, 0), em.filter(ImageFilter.MinFilter(7)))

    # the vial held out in front: round flask, neck, cork
    vx, vy, vr = 0.50, 0.835, 0.115
    body = mask(lambda d: (d.ellipse(((vx - vr) * S, (vy - vr) * S, (vx + vr) * S, (vy + vr) * S), fill=255),
                           d.rectangle(((vx - 0.035) * S, (vy - vr - 0.085) * S, (vx + 0.035) * S, (vy - vr + 0.02) * S), fill=255)))
    up = ImageChops.multiply(mask(lambda d: d.ellipse(((vx - 0.36) * S, (vy - 0.30) * S, (vx + 0.36) * S, (vy + 0.30) * S), fill=255)).filter(ImageFilter.GaussianBlur(110)), hm)
    img.paste(Image.new("RGB", (S, S), (40, 70, 34)), (0, 0), up.point(lambda v: int(v * 0.7)))
    glow(img, body, GREEN, 70, 1.3)
    img.paste(Image.new("RGB", (S, S), (34, 52, 30)), (0, 0), body)       # glass
    liquid = mask(lambda d: d.ellipse(((vx - vr + 0.018) * S, (vy - vr + 0.018) * S, (vx + vr - 0.018) * S, (vy + vr - 0.018) * S), fill=255))
    cut = mask(lambda d: d.rectangle((0, 0, S, (vy - 0.03) * S), fill=255))
    liquid = ImageChops.subtract(liquid, cut)
    img.paste(Image.new("RGB", (S, S), GREEN), (0, 0), liquid)
    # liquid surface and shine
    surf = mask(lambda d: d.ellipse(((vx - 0.092) * S, (vy - 0.048) * S, (vx + 0.092) * S, (vy - 0.012) * S), fill=255))
    img.paste(Image.new("RGB", (S, S), GREEN_HI), (0, 0), ImageChops.multiply(surf, mask(lambda d: d.ellipse(((vx - vr + 0.018) * S, (vy - vr + 0.018) * S, (vx + vr - 0.018) * S, (vy + vr - 0.018) * S), fill=255))))
    shine = mask(lambda d: d.arc(((vx - vr + 0.03) * S, (vy - vr + 0.03) * S, (vx + vr - 0.03) * S, (vy + vr - 0.03) * S), 200, 250, fill=255, width=16))
    img.paste(Image.new("RGB", (S, S), (235, 255, 225)), (0, 0), shine.filter(ImageFilter.GaussianBlur(3)))
    # bubbles
    for bx, by, br in ((0.47, 0.86, 0.012), (0.535, 0.89, 0.008), (0.515, 0.82, 0.007)):
        bm = mask(lambda d: d.ellipse(((bx - br) * S, (by - br) * S, (bx + br) * S, (by + br) * S), outline=255, width=6))
        img.paste(Image.new("RGB", (S, S), GREEN_HI), (0, 0), bm)
    # glass outline and cork
    outline = ImageChops.subtract(body.filter(ImageFilter.MaxFilter(13)), body)
    img.paste(Image.new("RGB", (S, S), BRONZE), (0, 0), outline)
    cork = mask(lambda d: d.rounded_rectangle(((vx - 0.045) * S, (vy - vr - 0.125) * S, (vx + 0.045) * S, (vy - vr - 0.075) * S), radius=18, fill=255))
    img.paste(Image.new("RGB", (S, S), (150, 108, 72)), (0, 0), cork)

    img.resize((size, size), Image.LANCZOS).save(out, optimize=True)


if __name__ == "__main__":
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 400)
