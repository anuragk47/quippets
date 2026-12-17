"""Exports the art for the iOS home-screen widget (ios/QuippetsWidget) as
small pixel-art PNGs, so the widget looks like the app without a third
renderer. Run after adding or changing pets (build_pets.py), then commit:

    python3 tools/export_widget_assets.py

`--check` exports nothing and fails if the committed art is out of date
(compares pixels, so a different PNG encoder doesn't count as a change).

Writes into ios/WidgetShared/WidgetArt.xcassets (used by the widget and the
Runner's debug widget gallery):
  pet_<id>_<pose>   every pet, 32x32 (a face glyph is half a cell): idle and
                    the reaction faces (happy, joy, love, bliss, excited,
                    surprised) plus dizzy for five fast taps
  scene_<habitat>_<day|dusk|night>   habitat backdrops, one pixel per art unit
  particle_<kind>_<n>                the particles that pop out on a boop
  icon_open                          the corner arrow
and ios/WidgetShared/widget_pets.json: what the widget needs to know about
each pet (name, habitat, particles, hello and sound lines).

The widget scales everything up without smoothing. Scenes follow the same
rules as lib/stage/scene.dart (via its still port, android/.../Scene.kt).
"""
import json, math, os, random, shutil, sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(__file__))
from face_sheet import render as render_face  # noqa: E402
from petfaces import FACES  # noqa: E402

ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..'))
PETS = os.path.join(ROOT, 'assets', 'pets')
OUT = os.path.join(ROOT, 'ios', 'WidgetShared')
CAT = os.path.join(OUT, 'WidgetArt.xcassets')

POSES = ['idle', 'happy', 'joy', 'love', 'bliss', 'excited', 'surprised', 'dizzy']

# ------------------------------------------------------------------ helpers

def hexrgb(s):
    s = s.lstrip('#')
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


class Canvas:
    """RGB pixels with alpha-blended rectangles, one pixel per art unit."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new('RGB', (w, h))
        self.px = self.img.load()

    def rect(self, x0, y0, x1, y1, col, a=1.0):
        x0, y0 = max(0, int(round(x0))), max(0, int(round(y0)))
        x1, y1 = min(self.w, int(round(x1))), min(self.h, int(round(y1)))
        if a <= 0:
            return
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.px[x, y] = col if a >= 1 else mix(self.px[x, y], col, a)

    def dot(self, x, y, col, a=1.0, w=1, h=1):
        self.rect(round(x), round(y), round(x) + w, round(y) + h, col, a)

    def disk(self, cx, cy, r, col, a=1.0):
        x0, y0 = round(cx), round(cy)
        for dy in range(-r, r + 1):
            hw = int(math.floor(math.sqrt(r * r - dy * dy)))
            self.rect(x0 - hw, y0 + dy, x0 + hw + 1, y0 + dy + 1, col, a)

    def mask(self, rows, x, y, col, a=1.0, s=1):
        x0, y0 = round(x), round(y)
        for ry, row in enumerate(rows):
            for rx, ch in enumerate(row):
                if ch == 'X':
                    self.rect(x0 + rx * s, y0 + ry * s, x0 + (rx + 1) * s, y0 + (ry + 1) * s, col, a)

    def poly(self, pts, col, a):
        m = Image.new('L', (self.w, self.h), 0)
        ImageDraw.Draw(m).polygon(pts, fill=round(255 * a))
        self.img.paste(Image.new('RGB', (self.w, self.h), col), (0, 0), m)
        self.px = self.img.load()


# ------------------------------------------------------------------ scenes
# Palettes: top, bottom, floor, edge, far (Scene.kt).
NIGHT = {
    'land': ('141130', '262552', '1D3A29', '2A5236', '1A2A2C'),
    'sea': ('14305A', '0C1C3A', '34312A', '4A4535', '163C48'),
    'sky': ('16143A', '2E2A62', '4E4A80', '6A6698', '3A3870'),
    'space': ('0B0819', '1C1235', '3A3456', '4F4870', '2A2442'),
    'snow': ('121734', '252D58', '5C6890', '7884AC', '18283A'),
}
DAY = {
    'land': ('3A4A8C', '6378B0', '2F5B3D', '467F50', '35574F'),
    'sea': ('2F6CA0', '1C4677', '6B6248', '8A7E5A', '245E6E'),
    'sky': ('3E58A8', '7F86CC', 'A9A6D8', 'C4C1EA', '9EA4DA'),
    'space': ('150F2C', '2A1A4A', '4F4870', '6A6290', '3A3358'),
    'snow': ('41538E', '7183B8', 'A8B6D6', 'C8D4EC', '2E4A5E'),
}
DUSK = hexrgb('E08A6A')
BLACK = (0, 0, 0)
SPARK = ['.X.', 'XXX', '.X.']
BUBBLE = ['.XX.', 'X..X', 'X..X', '.XX.']

# Phases the widget switches between, as daylight values (0 night, 1 day).
PHASES = {'night': 0.0, 'dusk': 0.5, 'day': 1.0}

# Scene size in art units. The Wide widget is about 2.1-2.3 times as wide as
# it is tall; the widget fills its frame and crops the sides a little.
SW, SH = 208, 92


class Layout:
    def __init__(self, hab):
        r = random.Random('layout-' + hab)
        rr = lambda a, b: a + r.random() * (b - a)
        self.seedA = random.Random(hab).random() * 6
        self.seedB = random.Random(hab + '7').random() * 6
        self.stars = [(r.random(), rr(.03, .62), r.random(), r.random() < .15) for _ in range(46)]
        self.tufts = [((i + rr(.1, .9)) / 9, round(rr(2, 4)), round(rr(2, 4))) for i in range(9)]
        self.flowers = [(rr(.05, .95), round(rr(3, 5)), i % 3) for i in range(4)]
        self.weeds = [(x + rr(-.03, .03), round(rr(9, 16)), r.random() * 6) for x in (.09, .23, .78, .92)]
        self.specks = [(r.random(), rr(.15, .95), r.random()) for _ in range(26)]
        self.trees = [(rr(.06, .12), round(rr(15, 19))), (rr(.2, .26), round(rr(10, 13))), (rr(.84, .92), round(rr(16, 21)))]
        self.craters = [((i + rr(.15, .85)) / 5, rr(.25, .8), round(rr(4, 8))) for i in range(5)]
        self.bumps = []
        x = -.02
        while x < 1.05:
            self.bumps.append((x, round(rr(3, 6))))
            x += rr(.07, .12)
        self.clouds = [(rr(.08, .45), rr(.004, .012), r.random(), i % 2, 0 if i < 2 else 1) for i in range(4)]


def scene(hab, d, w=SW, h=SH, sun_x=.6):
    """One habitat backdrop at daylight d, one pixel per art unit (u = 1)."""
    lay = Layout(hab)
    floor_top = round(h * .72)
    pal = [mix(hexrgb(n), hexrgb(dd), d) for n, dd in zip(NIGHT[hab], DAY[hab])]
    top, bottom, flo, edge, far = pal
    glow = 0 if hab in ('space', 'sea') else 4 * d * (1 - d)
    c = Canvas(w, h)

    bands = 12
    bh = math.ceil(floor_top / bands)
    for i in range(bands):
        f = i / (bands - 1)
        col = mix(top, bottom, f)
        if glow > 0:
            col = mix(col, DUSK, glow * .35 * f)
        c.rect(0, i * bh, w, (i + 1) * bh + 1, col)

    def sky_at(y):
        f = max(0, min(1, y / floor_top))
        col = mix(top, bottom, math.floor(f * (bands - 1)) / (bands - 1))
        if glow > 0:
            col = mix(col, DUSK, glow * .35 * f)
        return col

    star_a = 1 - .25 * d if hab == 'space' else (0 if hab == 'sea' else 1 - d)
    if star_a > .02:
        for sx, sy0, tw0, big in lay.stars:
            sy = sy0 * floor_top
            if sy > floor_top - 4:
                continue
            tw = .5 + .5 * math.sin(tw0 * 10)
            a = star_a * (.3 + .6 * tw) * .8
            if big:
                c.mask(SPARK, sx * w - 1, sy - 1, hexrgb('FFF6D8'), a)
            else:
                c.dot(sx * w, sy, hexrgb('FFF6D8'), a)

    if hab == 'space':
        neb = mix(hexrgb('5A6CFF'), hexrgb('FF6FA8'), d)
        c.disk(w * .72, floor_top * .32, round(floor_top * .22), neb, 16 / 255)
        c.disk(w * .82, floor_top * .22, round(floor_top * .14), neb, 14 / 255)
        c.disk(w * .3, floor_top * .55, round(floor_top * .16), hexrgb('8A5CFF'), 12 / 255)

    if hab == 'snow':
        a = (1 - d) * .55
        if a > .03:
            for x in range(w):
                y = floor_top * .2 + math.sin(x / w * 2 * math.pi * 1.4) * floor_top * .06 + math.sin(x * .1) * 2
                hgt = round(4 + 3 * math.sin(x / w * 9))
                c.dot(x, y, hexrgb('5BFFB0'), a * 50 / 255, h=hgt)
                c.dot(x, y + hgt, hexrgb('8F7BFF'), a * 36 / 255, h=2)

    if hab not in ('sea', 'space'):
        cx, cy = w * sun_x, floor_top * .24
        r = max(4, round(floor_top * .07))
        if d > .02:
            sy = cy + (1 - d) * floor_top * .35
            c.disk(cx, sy, r + 2, hexrgb('FFD978'), d * 26 / 255)
            c.disk(cx, sy, r, hexrgb('FFD978'), d * 150 / 255)
        if d < .98:
            my = cy + d * floor_top * .35
            c.disk(cx, my, r, hexrgb('E6E1C8'), (1 - d) * 170 / 255)
            c.disk(cx + 2, my - 1, r - 1, sky_at(my), 1 - d)

    if hab == 'sea':
        for i in range(3):
            x0 = w * (.18 + i * .3) + math.sin(i) * w * .03
            c.poly([(x0, 0), (x0 + w * .07, 0), (x0 + w * .16, floor_top), (x0 + w * .05, floor_top)], hexrgb('BFE8FF'), (14 + 26 * d) / 255)

    if hab == 'space':
        cx, cy = w * .2, floor_top * .26
        r = max(5, round(floor_top * .09))

        def ring(front):
            a = 0.0
            while a < 2 * math.pi:
                if (math.sin(a) > 0) == front:
                    c.dot(cx + math.cos(a) * r * 1.9, cy + math.sin(a) * r * .45, hexrgb('B89A5E'), 150 / 255)
                a += .06
        ring(False)
        c.disk(cx, cy, r, hexrgb('6E5A96'))
        c.disk(cx + r * .35, cy + r * .2, round(r * .7), hexrgb('5E4C84'))
        ring(True)

    if hab in ('land', 'sky'):
        c1 = ['...XXX......', '..XXXXX.XX..', '.XXXXXXXXXX.', 'XXXXXXXXXXXX']
        c2 = ['....XX....', '..XXXXXX..', 'XXXXXXXXXX']
        base = mix(hexrgb('5C5A94'), hexrgb('E3E1FA'), d) if hab == 'sky' else mix(hexrgb('3A3866'), hexrgb('C9D0F0'), d)
        for y0, _, xf, kind, big in lay.clouds:
            shape = c1 if kind == 0 else c2
            s = 1 if big == 0 else 2
            cw = len(shape[0]) * s
            a = (.35 if big == 0 else .55) * (1 if hab == 'sky' else .8)
            c.mask(shape, xf * (w + cw) - cw, y0 * floor_top, base, a, s)

    if hab == 'land':
        for x in range(w):
            f = x / w
            hh = round(floor_top * (.13 + .06 * math.sin(f * 2 * math.pi * 1.2 + lay.seedA) + .03 * math.sin(f * 2 * math.pi * 2.7 + lay.seedB)))
            c.rect(x, floor_top - hh, x + 1, floor_top, far)

    if hab == 'snow':
        for tx, th in lay.trees:
            cx = round(tx * w)
            for k in range(th):
                half = math.floor(k * .62) - (2 if k % 4 == 3 else 0)
                y = floor_top - (th + 2 - k)
                c.rect(cx - half, y, cx + half + 1, y + 1, far)
                if k % 4 == 0 and k > 0:
                    c.rect(cx - half, y, cx - half + 2, y + 1, hexrgb('DDE6F7'), 140 / 255)
                    c.rect(cx + half - 1, y, cx + half + 1, y + 1, hexrgb('DDE6F7'), 140 / 255)
            c.rect(cx - 1, floor_top - 2, cx + 2, floor_top, mix(far, BLACK, .3))

    c.rect(0, floor_top, w, h, flo)
    c.rect(0, floor_top, w, floor_top + 1, edge)
    for sx, sy0, k in lay.specks:
        sy = floor_top + 2 + sy0 * (h - floor_top - 3)
        c.dot(sx * w, sy, edge if k > .5 else mix(flo, BLACK, .25), 150 / 255, w=2 if k > .7 else 1)

    if hab in ('sky', 'snow'):
        for bx, br in lay.bumps:
            c.disk(bx * w, floor_top + 2, br, edge)
        for bx, br in lay.bumps:
            c.disk(bx * w, floor_top + 3, br, flo)

    if hab == 'space':
        for crx, cry, cw in lay.craters:
            cx = crx * w
            cy = floor_top + 2 + cry * (h - floor_top - 4)
            c.rect(cx - cw / 2, cy, cx + cw / 2, cy + 1, edge, 170 / 255)
            c.rect(cx - (cw / 2 - 1), cy + 1, cx + cw / 2 - 1, cy + 3, mix(flo, BLACK, .35))

    if hab == 'land':
        blade = mix(hexrgb('2A5236'), hexrgb('5DA060'), d)
        for i, (tx, n, hb0) in enumerate(lay.tufts):
            lean = math.sin(i * 1.7) * .7
            bx = tx * w
            for b in range(n):
                hb = hb0 + (b % 2)
                for k in range(1, hb + 1):
                    off = round(lean * (k / hb) ** 1.5)
                    c.dot(bx + (b - n / 2) * 1.5 + off, floor_top - k, blade)
        fc = [hexrgb('FF8FB1'), hexrgb('FFCF4A'), hexrgb('E8E4FF')]
        for fx0, hb, ci in lay.flowers:
            fx = fx0 * w
            for k in range(1, hb + 1):
                c.dot(fx, floor_top - k, blade)
            a = (150 + 80 * d) / 255
            c.dot(fx - 1, floor_top - (hb + 1), fc[ci], a, w=3)
            c.dot(fx, floor_top - (hb + 2), fc[ci], a, h=3)

    if hab == 'sea':
        for wx, hb, ph in lay.weeds:
            bx = wx * w
            for k in range(1, hb + 1):
                f = k / hb
                off = round(math.sin(ph + k * .45) * f * 2.2)
                c.dot(bx + off, floor_top - k, mix(hexrgb('1F5A48'), hexrgb('3E8C66'), d * (.6 + .4 * f)), w=2 if k < hb * .7 else 1)
        c.mask(['.XXX.', 'XXXXX', 'X.X.X'], w * .62, floor_top + 3, hexrgb('E0B6A0'), 170 / 255)
        c.mask(['..XXXX..', '.XXXXXXX', 'XXXXXXXX'], w * .33, floor_top - 1, mix(flo, BLACK, .35))
        br = random.Random(7)
        for _ in range(5):
            c.mask(BUBBLE, br.random() * w, floor_top * (.25 + br.random() * .55), hexrgb('BFE8FF'), .45)

    return c.img


# ------------------------------------------------------------------ particles
PARTICLES = {
    'heart': (['.X.X.', 'XXXXX', 'XXXXX', '.XXX.', '..X..'], ['FF5C8A', 'FF8FB1']),
    'note': (['..XX', '..X.', '..X.', 'XXX.', 'XX..'], ['7CD4FF', 'FFCF4A', 'C9A9FF']),
    'bubble': (['.XX.', 'X..X', 'X..X', '.XX.'], ['9BE7FF', 'D4F5FF']),
    'star': (['..X..', '.XXX.', 'XXXXX', '.XXX.', '..X..'], ['FFCF4A', 'FFF3B0', 'FF9F43']),
    'spark': (['.X.', 'XXX', '.X.'], ['FFFFFF', 'C9A9FF', '7CD4FF', 'FFCF4A']),
    'z': (['XXXX', '..X.', '.X..', 'XXXX'], ['C9A9FF']),
    'drop': (['.X.', 'XXX', '.X.'], ['7CD4FF', 'BFEAFF']),
    'snow': (['X.X', '.X.', 'X.X'], ['FFFFFF', 'DCE8FF']),
}
ICON_OPEN = ['...XXXXX', '......XX', '.....X.X', '....X..X', '...X....', '..X.....', '.X......', 'X.......']


def mask_image(rows, col, a=255):
    img = Image.new('RGBA', (max(map(len, rows)), len(rows)), (0, 0, 0, 0))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch == 'X':
                img.putpixel((x, y), hexrgb(col) + (a,))
    return img


# ------------------------------------------------------------------ catalog

CHECK = '--check' in sys.argv
STALE = []


def imageset(name, img):
    d = os.path.join(CAT, name + '.imageset')
    if CHECK:
        f = os.path.join(d, name + '.png')
        old = Image.open(f).convert('RGBA') if os.path.exists(f) else None
        if old is None or old.size != img.size or old.tobytes() != img.convert('RGBA').tobytes():
            STALE.append(name)
        return
    os.makedirs(d, exist_ok=True)
    img.save(os.path.join(d, name + '.png'))
    json.dump({
        'images': [{'filename': name + '.png', 'idiom': 'universal'}],
        'info': {'author': 'xcode', 'version': 1},
        # Pixel art: keep the original pixels; the widget scales without smoothing.
        'properties': {'preserves-vector-representation': False, 'compression-type': 'lossless'},
    }, open(os.path.join(d, 'Contents.json'), 'w'), indent=1)


def load_pets():
    index = json.load(open(os.path.join(PETS, 'index.json')))
    out = []
    for col in index['collections']:
        for f in col['pets']:
            out.append(json.load(open(os.path.join(PETS, f))))
    return out


def main():
    if not CHECK and os.path.isdir(CAT):
        shutil.rmtree(CAT)
    os.makedirs(CAT, exist_ok=True)
    if not CHECK:
        json.dump({'info': {'author': 'xcode', 'version': 1}}, open(os.path.join(CAT, 'Contents.json'), 'w'), indent=1)

    pets = load_pets()
    info = {}
    for p in pets:
        for pose in POSES:
            mood = 'neutral' if pose == 'idle' else pose
            img = render_face(p, mood, cell=2, bg=None) if p['id'] in FACES else None
            if img is None:  # a pet without a face entry: plain sprite
                img = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
                for y, r in enumerate(p['grid']):
                    for x, ch in enumerate(r):
                        if ch in p['palette']:
                            ImageDraw.Draw(img).rectangle([x * 2, y * 2, x * 2 + 1, y * 2 + 1], fill=p['palette'][ch])
            imageset(f"pet_{p['id']}_{pose}", img)
        info[p['id']] = {
            'name': p['name'],
            'habitat': p.get('habitat', 'land') if p.get('habitat', 'land') in NIGHT else 'land',
            'particles': p.get('particles', 'spark') if p.get('particles') in PARTICLES else 'spark',
            'hello': p.get('hello', ''),
            'soundLine': p.get('soundLine', '...'),
            'sounds': p.get('sounds', []),
        }

    for hab in NIGHT:
        for phase, d in PHASES.items():
            imageset(f'scene_{hab}_{phase}', scene(hab, d))

    for kind, (rows, cols) in PARTICLES.items():
        for i, col in enumerate(cols):
            imageset(f'particle_{kind}_{i}', mask_image(rows, col))
    imageset('icon_open', mask_image(ICON_OPEN, 'FFFFFF', 230))

    meta = {'pets': info, 'particleColors': {k: len(v[1]) for k, v in PARTICLES.items()}}
    meta_path = os.path.join(OUT, 'widget_pets.json')
    if CHECK:
        if not os.path.exists(meta_path) or json.load(open(meta_path)) != meta:
            STALE.append('widget_pets.json')
        names = {f'{n}.imageset' for n in os.listdir(CAT) if n.endswith('.imageset')}
        if STALE or len(names) != expected_sets(pets):
            sys.exit(f'Widget art is out of date ({", ".join(STALE[:8]) or "asset count"}). '
                     'Run python3 tools/export_widget_assets.py and commit ios/WidgetShared.')
        print('Widget art is up to date.')
        return
    json.dump(meta, open(meta_path, 'w'), ensure_ascii=False, indent=1, sort_keys=True)
    print(f'{len(pets)} pets, {len(NIGHT) * len(PHASES)} scenes -> {os.path.relpath(OUT, ROOT)}')


def expected_sets(pets):
    return len(pets) * len(POSES) + len(NIGHT) * len(PHASES) + sum(len(c) for _, c in PARTICLES.values()) + 1


if __name__ == '__main__':
    main()
