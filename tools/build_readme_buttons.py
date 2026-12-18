"""Builds the pixel-style buttons at the top of README.md.

    python3 tools/build_readme_buttons.py

Writes docs/readme/btn-web.svg, btn-android.svg and btn-ios.svg. The button
body is drawn pixel by pixel and the text is Pixelify Sans turned into
outlines, so the buttons stay crisp at any size and need no fonts on GitHub.
Needs fonttools (pip install fonttools).

When the Play Store or App Store listing goes live, change that button's
'sub' text below (e.g. to 'Get it on') and rerun, then update its link in
README.md.
"""
import os
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONT = os.path.join(ROOT, 'assets/fonts/PixelifySans.ttf')
OUT = os.path.join(ROOT, 'docs/readme')

UNIT = 3  # screen px per pixel

# Colours from lib/core/tokens.dart
OUTLINE = '#15112A'  # C.bg
BUTTONS = [
    # file, sub, label, icon, fill, shade, light, ink
    ('btn-web.svg', 'Play now on', 'Web', 'globe', '#FFCF4A', '#D9A21F', '#FFE79A', '#2A1A00'),
    ('btn-android.svg', 'Join the beta on', 'Android', 'download', '#7CD4FF', '#4AA3D6', '#BDEBFF', '#06263A'),
    ('btn-ios.svg', 'Coming soon', 'iOS', 'download', '#F4EFFC', '#C9BFE0', '#FFFFFF', '#1A1430'),
]

# Same masks as PxIcon in lib/ui/kit.dart
ICONS = {
    'globe': ['..XXXX..', '.XX..XX.', 'X.X..X.X', 'XXXXXXXX', 'X.X..X.X', 'XXXXXXXX', '.XX..XX.', '..XXXX..'],
    'download': ['...XX...', '...XX...', '...XX...', '.XXXXXX.', '..XXXX..', '...XX...', 'X......X', 'XXXXXXXX'],
}


_fonts = {}


def font(weight):
    if weight not in _fonts:
        _fonts[weight] = instantiateVariableFont(TTFont(FONT), {'wght': weight})
    return _fonts[weight]


SUB = (7, 400)    # size in pixels, weight
LABEL = (11, 700)


def text_width(text, style):
    size, weight = style
    f = font(weight)
    cmap, hmtx = f.getBestCmap(), f['hmtx']
    upm = f['head'].unitsPerEm
    return sum(hmtx[cmap[ord(c)]][0] for c in text) * size / upm


def text_path(text, style, x, baseline):
    """SVG path data for text with its left edge at x and baseline at baseline."""
    size, weight = style
    f = font(weight)
    cmap, hmtx, gs = f.getBestCmap(), f['hmtx'], f.getGlyphSet()
    k = size / f['head'].unitsPerEm
    pen = SVGPathPen(gs, ntos=lambda v: f'{v:.2f}'.rstrip('0').rstrip('.'))
    for c in text:
        g = cmap[ord(c)]
        gs[g].draw(TransformPen(pen, (k, 0, 0, -k, x, baseline)))
        x += hmtx[g][0] * k
    return pen.getCommands()


def measure(sub, label):
    return max(text_width(sub, SUB), text_width(label, LABEL))


ICON_SCALE = 2
PAD_X = 7
GAP = 6
H = 28  # button height in pixels (including outline and shade)
SHADE = 2

# Equal width for every button so they line up in a row.
content = round(max(measure(b[1], b[2]) for b in BUTTONS))
W = 1 + PAD_X + 8 * ICON_SCALE + GAP + content + PAD_X + 1


def button(sub, label, icon, fill, shade, light, ink):
    grid = {}  # (x, y) -> colour

    def inside(x, y):
        # Stepped corners: a 2-pixel staircase on each corner.
        cut = {0: 2, 1: 1}
        for edge_y in (y, H - 1 - y):
            if edge_y in cut and (x < cut[edge_y] or x > W - 1 - cut[edge_y]):
                return False
        return 0 <= x < W and 0 <= y < H

    for y in range(H):
        for x in range(W):
            if not inside(x, y):
                continue
            edge = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
            if edge:
                grid[(x, y)] = OUTLINE
            elif y >= H - 1 - SHADE:
                grid[(x, y)] = shade
            elif y == 1 or (y == 2 and (x == 1 or x == W - 2)):
                grid[(x, y)] = light
            else:
                grid[(x, y)] = fill
    # Shine in the top-left corner.
    for p in [(2, 2), (3, 2), (2, 3)]:
        grid[p] = '#FFFFFF'

    face_h = H - 2 - SHADE  # rows between top outline and shade
    sub_cap, label_cap = SUB[0] * 0.7, LABEL[0] * 0.7  # Pixelify cap height is 700/1000
    block = sub_cap + 3 + label_cap
    top = 1 + (face_h - block) / 2

    # Icon
    ix = 1 + PAD_X
    iy = 1 + (face_h - 8 * ICON_SCALE) // 2
    for r, row in enumerate(ICONS[icon]):
        for c, ch in enumerate(row):
            if ch == 'X':
                for dy in range(ICON_SCALE):
                    for dx in range(ICON_SCALE):
                        grid[(ix + c * ICON_SCALE + dx, iy + r * ICON_SCALE + dy)] = ink

    tx = ix + 8 * ICON_SCALE + GAP
    text = (
        f'<path fill="{ink}" fill-opacity="0.7" d="{text_path(sub, SUB, tx, top + sub_cap)}"/>\n'
        f'  <path fill="{ink}" d="{text_path(label, LABEL, tx, top + sub_cap + 3 + label_cap)}"/>'
    )

    # Merge horizontal runs of the same colour into one rect each.
    rects = []
    for y in range(H):
        x = 0
        while x < W:
            col = grid.get((x, y))
            if col is None:
                x += 1
                continue
            start = x
            while x < W and grid.get((x, y)) == col:
                x += 1
            rects.append((start, y, x - start, col))

    by_col = {}
    for x, y, w, col in rects:
        by_col.setdefault(col, []).append(f'M{x} {y}h{w}v1h-{w}z')
    paths = '\n  '.join(f'<path fill="{c}" d="{"".join(d)}"/>' for c, d in by_col.items())
    title = f'{sub} {label}'
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W * UNIT}" height="{H * UNIT}" '
        f'viewBox="0 0 {W} {H}" role="img" aria-label="{title}">\n'
        f'  <title>{title}</title>\n  <g shape-rendering="crispEdges">\n  {paths}\n  </g>\n  {text}\n</svg>\n'
    )


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name, *rest in BUTTONS:
        with open(os.path.join(OUT, name), 'w') as f:
            f.write(button(*rest))
        print('wrote', os.path.join('docs/readme', name), f'{W * UNIT}x{H * UNIT}')
