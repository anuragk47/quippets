"""Builds web/og.png, the preview picture chat apps show for a Quippets link.

    python3 tools/build_og_image.py

Needs Pillow and fonttools (pip install pillow fonttools).
"""
import json
import os

from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 1200, 630
BG, ACCENT, SHADOW, INK, MUTE = '#15112A', '#FFCF4A', '#5B2A86', '#F4EFFC', '#A79FC4'
PETS = ['cat', 'frog', 'whale', 'penguin', 'fox']


def font(size, weight):
    path = f'/tmp/pixelify-{weight}.ttf'
    if not os.path.exists(path):
        instantiateVariableFont(TTFont(os.path.join(ROOT, 'assets/fonts/PixelifySans.ttf')), {'wght': weight}).save(path)
    return ImageFont.truetype(path, size)


def sprite(pet_id, cell):
    d = json.load(open(os.path.join(ROOT, f'assets/pets/core/{pet_id}.json')))
    grid, pal = d['grid'], d['palette']
    im = Image.new('RGBA', (len(grid[0]) * cell, len(grid) * cell), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch in pal:
                dr.rectangle([x * cell, y * cell, (x + 1) * cell - 1, (y + 1) * cell - 1], fill=pal[ch])
    return im.crop(im.getbbox())


img = Image.new('RGB', (W, H), BG)
d = ImageDraw.Draw(img)

# A row of pets standing on a floor line, with soft shadows.
cell, gap = 9, 44
sprites = [sprite(p, cell) for p in PETS]
total = sum(s.width for s in sprites) + gap * (len(sprites) - 1)
x, floor = (W - total) // 2, 300
for i, s in enumerate(sprites):
    lift = 26 if i % 2 else 0  # every other pet mid-hop
    d.ellipse([x + s.width * .2, floor + 6, x + s.width * .8, floor + 18], fill='#0B0918')
    img.paste(s, (x, floor - s.height - lift), s)
    x += s.width + gap

title = font(118, 700)
tw = d.textlength('Quippets', font=title)
tx, ty = (W - tw) / 2, 350
d.text((tx + 7, ty + 7), 'Quippets', font=title, fill=SHADOW)
d.text((tx, ty), 'Quippets', font=title, fill=ACCENT)

sub = font(38, 400)
line = 'Pixel pets that say the funniest things'
d.text(((W - d.textlength(line, font=sub)) / 2, 500), line, font=sub, fill=INK)
url = font(30, 400)
u = 'anuragk47.github.io/quippets'
d.text(((W - d.textlength(u, font=url)) / 2, 560), u, font=url, fill=MUTE)

out = os.path.join(ROOT, 'web/og.png')
img.save(out)
print('wrote', out)
