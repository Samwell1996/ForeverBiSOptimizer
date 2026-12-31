"""Draw the addon's white shape textures (tinted in game). Needs Pillow: python3 tools/build_media.py"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "ForeverBiSPlanner" / "Media"
SCALE = 8


def save(name, mask, colors=None):
    mask = mask.resize((mask.width // SCALE, mask.height // SCALE), Image.LANCZOS)
    image = (colors.resize(mask.size, Image.LANCZOS) if colors else Image.new("RGB", mask.size, "white")).convert("RGBA")
    image.putalpha(mask)
    image.save(OUT / f"{name}.tga")


def canvas(size):
    mask = Image.new("L", (size * SCALE, size * SCALE), 0)
    return mask, ImageDraw.Draw(mask)


def rounded(name, size, radius, line=0):
    mask, draw = canvas(size)
    end = size * SCALE - 1
    draw.rounded_rectangle((0, 0, end, end), radius * SCALE, fill=255)
    if line:
        cut = line * SCALE
        draw.rounded_rectangle((cut, cut, end - cut, end - cut), (radius - line) * SCALE, fill=0)
    save(name, mask)


OUT.mkdir(exist_ok=True)
rounded("Fill18", 64, 18)
rounded("Line18", 64, 18, 1)
rounded("Fill12", 32, 12)
rounded("Line12", 32, 12, 1)
rounded("Ring12", 32, 12, 2)
rounded("Fill4", 16, 4)
rounded("Icon", 64, 15)  # stretched over an item icon
mask, draw = canvas(64)
draw.rounded_rectangle((16 * SCALE, 16 * SCALE, 48 * SCALE, 48 * SCALE), 12 * SCALE, fill=200)
save("Shadow", mask.filter(ImageFilter.GaussianBlur(6 * SCALE)))
mask, draw = canvas(128)
draw.ellipse((28 * SCALE, 28 * SCALE, 100 * SCALE, 100 * SCALE), fill=255)
save("Glow", mask.filter(ImageFilter.GaussianBlur(13 * SCALE)))
mask, draw = canvas(32)
half, wide = 16 * SCALE, 13 * SCALE
draw.polygon([(half, 0), (half + wide, half), (half, 32 * SCALE - 1), (half - wide, half)], fill=255)
colors = Image.new("RGB", mask.size, (255, 138, 31))
ImageDraw.Draw(colors).rectangle((0, 0, 32 * SCALE, half), fill=(255, 192, 122))
save("Points", mask, colors)
# The addon's own icon, for the minimap: the gem of the points, cut in facets, on a dark disc.
mask, draw = canvas(64)
draw.ellipse((0, 0, 64 * SCALE - 1, 64 * SCALE - 1), fill=255)
colors = Image.new("RGB", mask.size, (24, 20, 32))
draw = ImageDraw.Draw(colors)
glow = Image.new("L", mask.size, 0)
ImageDraw.Draw(glow).ellipse((14 * SCALE, 14 * SCALE, 50 * SCALE, 50 * SCALE), fill=150)
colors.paste((150, 62, 8), mask=glow.filter(ImageFilter.GaussianBlur(9 * SCALE)))
at = lambda *points: [(x * SCALE, y * SCALE) for x, y in points]
top, bottom, left, right, inner = (32, 6), (32, 58), (10, 27), (54, 27), ((22, 27), (42, 27))
for points, color in (
    ((top, left, inner[0]), (255, 176, 92)), ((top, inner[0], inner[1]), (255, 226, 178)), ((top, inner[1], right), (255, 158, 62)),
    ((bottom, left, inner[0]), (232, 104, 14)), ((bottom, inner[0], inner[1]), (255, 142, 36)), ((bottom, inner[1], right), (190, 74, 6)),
):
    draw.polygon(at(*points), fill=color)
save("Logo", mask, colors)
