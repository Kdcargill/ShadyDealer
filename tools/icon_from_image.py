"""Make media/icon.tga from a picture: crop the round art inside its ring and
give it transparent corners.

Usage (needs Pillow):
  python icon_from_image.py <picture> <addon folder> [cx cy r] [preview.png]
cx, cy and r are the art circle's centre and radius as fractions of the picture's
width (defaults fit tools/icon_source.webp, the art inside its yellow ring).
"""
import os, sys
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_icon import write_tga

src, addon = sys.argv[1], sys.argv[2]
cx, cy, r = (float(v) for v in sys.argv[3:6]) if len(sys.argv) > 5 else (0.5, 0.494, 0.405)
preview = sys.argv[6] if len(sys.argv) > 6 else None

img = Image.open(src).convert("RGBA")
w, h = img.size
box = (int((cx - r) * w), int(cy * w - r * w), int((cx + r) * w), int(cy * w + r * w))
art = img.crop(box).resize((512, 512), Image.LANCZOS)
mask = Image.new("L", (512, 512), 0)
ImageDraw.Draw(mask).ellipse([4, 4, 507, 507], fill=255)
art.putalpha(mask)
icon = art.resize((64, 64), Image.LANCZOS)
write_tga(icon, os.path.join(addon, "media", "icon.tga"))
if preview:
    sheet = Image.new("RGBA", (420, 300), (40, 40, 40, 255))
    big = art.resize((256, 256), Image.LANCZOS)
    sheet.paste(big, (20, 22), big)
    small = icon.resize((32, 32), Image.LANCZOS).resize((96, 96), Image.NEAREST)
    sheet.paste(small, (300, 102), small)
    sheet.save(preview)
print("ok")
