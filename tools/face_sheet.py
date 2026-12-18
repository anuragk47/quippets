"""Renders every pet in every mood to a contact sheet (PNG) for checking
faces: python3 tools/face_sheet.py [out.png] [pet ...]"""
import json, os, sys
from PIL import Image, ImageDraw
sys.path.insert(0, os.path.dirname(__file__))
from petfaces import FACES, MOODS, table

ROOT = os.path.join(os.path.dirname(__file__), '..', 'assets', 'pets')
FIXED = {'h': '#ffffff', 'W': '#ffffff', 'r': '#ff3b5c', 'y': '#ffd23f', 'b': '#5ec8ff', 'm': '#7a1f2b', 't': '#ff7a9a'}
BLUSH = '#ff7a9a'
T = table()

def load(slug):
    for c in ('core', 'christmas'):
        f = f'{ROOT}/{c}/{slug}.json'
        if os.path.exists(f):
            return json.load(open(f))

def col(pal, k):
    return k if k.startswith('#') else pal[k]

def glyph_for(face, eye, name):
    return T['eyes'][eye['cls']][name]

def stamp(d, g, cx, cy, s, colors, mirror):
    gh, gw = len(g), len(g[0])
    x0, y0 = round(cx - gw / 2), round(cy - gh / 2)
    for y, r in enumerate(g):
        if mirror: r = r[::-1]
        for x, ch in enumerate(r):
            col = colors.get(ch)
            if col: d.rectangle([(x0 + x) * s, (y0 + y) * s, (x0 + x + 1) * s - 1, (y0 + y + 1) * s - 1], fill=col)

def render(pet, mood, cell=12, bg='#3a3350'):
    face = FACES[pet['id']]
    pal = pet['palette']
    img = Image.new('RGBA' if bg is None else 'RGB', (16 * cell, 16 * cell), (0, 0, 0, 0) if bg is None else bg)
    d = ImageDraw.Draw(img)
    for y, r in enumerate(pet['grid']):
        for x, ch in enumerate(r):
            if ch in pal: d.rectangle([x * cell, y * cell, (x + 1) * cell - 1, (y + 1) * cell - 1], fill=pal[ch])
    m = MOODS.get(mood)
    if m is None and not face.get('always'):
        return img
    m = m or {}
    s = cell // 2
    ink = col(pal, face.get('ink', 'K'))
    eyes = face['eyes']
    names = m.get('eyes', 'open')
    for i, e in enumerate(eyes):
        n = names if isinstance(names, str) else names[min(i, len(names) - 1)]
        if len(eyes) == 1 and not isinstance(names, str): n = names[-1]
        skin = pal[e.get('skin', face['skin'])]
        lid = pal[face.get('lid', e.get('skin', face['skin']))]
        for cx, cy in e['erase']:
            d.rectangle([cx * cell, cy * cell, (cx + 1) * cell - 1, (cy + 1) * cell - 1], fill=skin)
        colors = dict(FIXED); colors['K'] = ink; colors['l'] = lid
        if ink.lower() in ('#ffffff', '#fff'): colors['h'] = pal[face['skin']]
        mirror = (i > 0 and e['at'][0] > eyes[0]['at'][0]) or (len(eyes) == 1 and face.get('mirror'))
        if n.startswith('look'): mirror = False
        stamp(d, glyph_for(face, e, n), e['at'][0] * 2, e['at'][1] * 2, s, colors, mirror)
    mo = face.get('mouth')
    mn = m.get('mouth')
    if mo and mn:
        if mo['kind'] == 'beak':
            if mn in ('grin', 'o', 'small_o', 'tongue'):
                g = ['KKKK', 'mmmm'][:2]
                colors = dict(FIXED); colors['K'] = '#000'
                stamp(d, ['mmmm'], mo['at'][0] * 2, mo['at'][1] * 2, s, colors, False)
        else:
            skin = pal[mo.get('skin', face['skin'])]
            for cx, cy in mo['erase']:
                d.rectangle([cx * cell, cy * cell, (cx + 1) * cell - 1, (cy + 1) * cell - 1], fill=skin)
            colors = dict(FIXED); colors['K'] = col(pal, mo.get('ink', face.get('ink', 'K')))
            stamp(d, T['mouths'][str(mo['w'])][mn], mo['at'][0] * 2, mo['at'][1] * 2, s, colors, False)
    if m.get('blush'):
        for cx, cy in face.get('cheeks', []):
            d.rectangle([cx * cell, cy * cell + s, (cx + 1) * cell - 1, (cy + 1) * cell - 1], fill=BLUSH)
    return img

def main():
    out = sys.argv[1] if len(sys.argv) > 1 else '/tmp/faces.png'
    pets = sys.argv[2:] or list(FACES)
    moods = ['neutral'] + list(MOODS)
    cell = 10
    W, H = 16 * cell + 6, 16 * cell + 6
    sheet = Image.new('RGB', (W * len(moods) + 90, H * len(pets) + 20), '#1b1726')
    d = ImageDraw.Draw(sheet)
    for j, mname in enumerate(moods):
        d.text((90 + j * W + 4, 4), mname, fill='#fff')
    for i, slug in enumerate(pets):
        pet = load(slug)
        d.text((4, 20 + i * H + H // 2), slug[:12], fill='#fff')
        for j, mname in enumerate(moods):
            sheet.paste(render(pet, mname, cell), (90 + j * W, 20 + i * H))
    sheet.save(out)
    print(out, sheet.size)

if __name__ == '__main__':
    main()
