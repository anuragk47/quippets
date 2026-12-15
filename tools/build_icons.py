"""Builds every app icon from the cat sprite so they all match the Play Store icon:
the cat at 62.5% of the icon's width on #15112A, nudged slightly down.

    python3 tools/build_icons.py [store-icon-out.png]

Writes the Android launcher icons (adaptive foreground + legacy), the iOS AppIcon set,
the web app icons, and optionally the 512x512 Play Store icon. Needs Pillow.
"""
import json
import os
import sys

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BG = (21, 17, 42)        # #15112A, also ic_launcher_background
CAT_SHARE = 320 / 512    # cat width / visible icon width
DROP = 6 / 512           # cat sits this much below centre (of visible width)


def cat(cell):
    d = json.load(open(os.path.join(ROOT, 'assets/pets/core/cat.json')))
    grid, pal = d['grid'], d['palette']
    im = Image.new('RGBA', (len(grid[0]) * cell, len(grid) * cell), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch in pal:
                dr.rectangle([x * cell, y * cell, (x + 1) * cell - 1, (y + 1) * cell - 1], fill=pal[ch])
    return im.crop(im.getbbox())


CELLS = cat(1).width  # sprite width in pixels at 1x


def place(canvas, visible):
    """Draws the cat centred on canvas, sized for an icon whose visible width is `visible` px.
    Uses whole-pixel cells when they are at least 3 px so pixel art stays crisp."""
    exact = visible * CAT_SHARE / CELLS
    if exact >= 3:
        sp = cat(round(exact))
    else:
        big = cat(40)
        w = round(visible * CAT_SHARE)
        sp = big.resize((w, round(big.height * w / big.width)), Image.LANCZOS)
    x = (canvas.width - sp.width) // 2
    y = (canvas.height - sp.height) // 2 + round(visible * DROP)
    canvas.alpha_composite(sp, (x, y))
    return canvas


def full(size):
    return place(Image.new('RGBA', (size, size), BG + (255,)), size)


def main():
    res = os.path.join(ROOT, 'android/app/src/main/res')
    for name, dens in [('mdpi', 1), ('hdpi', 1.5), ('xhdpi', 2), ('xxhdpi', 3), ('xxxhdpi', 4)]:
        # Adaptive icon: 108dp canvas, launchers show the middle 72dp.
        fg = place(Image.new('RGBA', (round(108 * dens),) * 2, (0, 0, 0, 0)), 72 * dens)
        fg.save(f'{res}/mipmap-{name}/ic_launcher_foreground.png')
        # Legacy icon (unused at minSdk 26, kept in step): rounded square.
        s = round(48 * dens)
        icon = full(s)
        mask = Image.new('L', (s, s), 0)
        ImageDraw.Draw(mask).rounded_rectangle([0, 0, s - 1, s - 1], round(s * 0.2), fill=255)
        out = Image.new('RGBA', (s, s), (0, 0, 0, 0))
        out.paste(icon, (0, 0), mask)
        out.save(f'{res}/mipmap-{name}/ic_launcher.png')

    ios = os.path.join(ROOT, 'ios/Runner/Assets.xcassets/AppIcon.appiconset')
    for img in json.load(open(f'{ios}/Contents.json'))['images']:
        px = round(float(img['size'].split('x')[0]) * float(img['scale'].rstrip('x')))
        full(px).convert('RGB').save(f"{ios}/{img['filename']}")  # App Store rejects alpha

    web = os.path.join(ROOT, 'web/icons')
    for s in (192, 512):
        full(s).save(f'{web}/Icon-{s}.png')
        full(s).save(f'{web}/Icon-maskable-{s}.png')  # cat stays inside the 80% safe circle

    if len(sys.argv) > 1:
        full(512).save(sys.argv[1])  # Play Store icon: 32-bit PNG with alpha


if __name__ == '__main__':
    main()
