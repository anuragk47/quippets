"""Faces for every pet: where the eyes and mouth are, and how each feeling
looks. build_pets.py copies each pet's face into its JSON file and writes
the shared glyph table to assets/pets/faces.json. Preview everything with
tools/face_sheet.py.

Coordinates are grid cells (16x16). Glyphs are drawn at half a cell
("subpixels"), so tiny 1-pixel eyes can still squint, sparkle and cry.

A face:
  eyes:   list of eyes. Each: at=(x, y) centre in cells, cls=glyph class,
          erase=cells repainted with `skin` before a glyph is drawn.
  mouth:  at, w (width in subpixels), erase, skin; kind 'line' (drawn
          mouth), 'beak' (only opens), or missing (no mouth).
  skin:   palette key the face is painted on (eye/mouth can override).
  ink:    palette key for eyes and mouth lines (default K).
  cheeks: cells for blush.
  head:   (x0, y0, x1, y1) inclusive cells that move with the face, or
          missing for the whole sprite. neck: 'down' | 'left' | 'right'
          side the head is attached on (the gap is stretched like a neck).
  behind: head drawn behind the body (turtle, snail can hide).
  always: draw the face even when neutral (pets whose icon has no face).
"""

# ---------------------------------------------------------------- glyphs
# Chars: K ink · h highlight · l lid (repaint with skin) · W sclera white
#        r heart red · y star yellow · b tear blue · . leave as is
# Every glyph is centred on the eye's centre. Left-eye versions; the right
# eye is mirrored unless the name starts with 'look'.

DOT = {  # 1x1-cell eyes (2x2 subpixels in a 4x4 box)
    'open':    ['....', '.KK.', '.KK.', '....'],
    'blink':   ['....', '.ll.', 'KKKK', '....'],
    'happy':   ['....', '.KK.', 'K..K', '....'],
    'sleep':   ['....', 'K..K', '.KK.', '....'],
    'wide':    ['.KK.', 'KhKK', 'KKKK', '.KK.'],
    'sparkle': ['.KK.', 'KhKK', 'KKhK', '.KK.'],
    'heart':   ['.....', 'rr.rr', 'rrrrr', '.rrr.', '..r..'],
    'sad':     ['...K', '..K.', '.KK.', '.KK.'],
    'half':    ['....', 'KKKK', '.KK.', '....'],
    'smug':    ['....', 'KKKK', '..KK', '....'],
    'dizzy':   ['K..K', '.KK.', '.KK.', 'K..K'],
    'grumpy':  ['K...', '.K..', '.KK.', '.KK.'],
    'look_l':  ['....', 'KK..', 'KK..', '....'],
    'look_r':  ['....', '..KK', '..KK', '....'],
    'look_u':  ['.KK.', '.KK.', '....', '....'],
}

TALL = {  # 1x2-cell eyes (2x4 subpixels in a 4x6 box)
    'open':    ['....', '.KK.', '.KK.', '.KK.', '.KK.', '....'],
    'blink':   ['....', '.ll.', '.ll.', 'KKKK', '.ll.', '....'],
    'happy':   ['....', '.ll.', '.KK.', 'K..K', '.ll.', '....'],
    'sleep':   ['....', '.ll.', 'K..K', '.KK.', '.ll.', '....'],
    'wide':    ['.KK.', 'KhKK', 'KKKK', 'KKKK', 'KKKK', '.KK.'],
    'sparkle': ['.KK.', 'KhKK', 'KKKK', 'KKhK', 'KKKK', '.KK.'],
    'heart':   ['.....', '.....', 'rr.rr', 'rrrrr', '.rrr.', '..r..'],
    'sad':     ['...K', '..K.', '.KK.', '.KK.', '.KK.', '....'],
    'half':    ['....', '.ll.', 'KKKK', '.KK.', '.KK.', '....'],
    'smug':    ['....', '.ll.', 'KKKK', '..KK', '..KK', '....'],
    'dizzy':   ['....', 'K..K', '.KK.', '.KK.', 'K..K', '....'],
    'grumpy':  ['K...', '.K..', '.KK.', '.KK.', '.KK.', '....'],
    'look_l':  ['....', 'Kl..', 'KK..', 'KK..', 'Kl..', '....'],
    'look_r':  ['....', '..lK', '..KK', '..KK', '..lK', '....'],
    'look_u':  ['.KK.', '.KK.', '.KK.', '.ll.', '.ll.', '....'],
}

SQ = {  # 2x2-cell eyes with a highlight (4x4 subpixels in a 6x6 box)
    'open':    ['......', '.hhKK.', '.hhKK.', '.KKKK.', '.KKKK.', '......'],
    'blink':   ['......', '.llll.', '.llll.', 'KKKKKK', '.llll.', '......'],
    'happy':   ['......', '.llll.', '..KK..', '.K..K.', 'K.ll.K', '......'],
    'sleep':   ['......', '.llll.', 'K.ll.K', '.K..K.', '..KK..', '......'],
    'wide':    ['.KKKK.', 'KhhKKK', 'KhhKKK', 'KKKKKK', 'KKKKKK', '.KKKK.'],
    'sparkle': ['.KKKK.', 'KhhKKK', 'KhhKKK', 'KKKKhK', 'KKKKKK', '.KKKK.'],
    'heart':   ['.rr.rr.', 'rrrrrrr', 'rrrrrrr', '.rrrrr.', '..rrr..', '...r...'],
    'sad':     ['....KK', '..KK..', '.llKK.', '.KKKK.', '.KKKK.', '......'],
    'half':    ['......', '.llll.', 'KKKKKK', '.hKKK.', '.KKKK.', '......'],
    'smug':    ['......', '.llll.', 'KKKKKK', '.lhKK.', '.lKKK.', '......'],
    'dizzy':   ['K....K', '.K..K.', '..KK..', '..KK..', '.K..K.', 'K....K'],
    'grumpy':  ['KK....', '..KK..', '.KKll.', '.KKKK.', '.KKKK.', '......'],
    'look_l':  ['......', 'hhKKl.', 'hhKKl.', 'KKKKl.', 'KKKKl.', '......'],
    'look_r':  ['......', '.lhhKK', '.lhhKK', '.lKKKK', '.lKKKK', '......'],
    'look_u':  ['.hhKK.', '.hhKK.', '.KKKK.', '.KKKK.', '.llll.', '......'],
}

ALIEN = {  # the alien's big slanted eyes (8x6 subpixels)
    'open':    ['........', 'KKKKKKKl', 'KhhKKKKK', 'lhhKKKKK', 'lKKKKKKK', 'llKKKKKl'],
    'blink':   ['llllllll', 'llllllll', 'llllllll', 'KKKKKKKK', 'llllllll', 'llllllll'],
    'happy':   ['llllllll', 'llllllll', 'lllKKlll', 'llKllKll', 'lKllllKl', 'Kllllllk'.replace('k', 'l')],
    'sleep':   ['llllllll', 'llllllll', 'KlllllK.', 'lKllllKl', 'llKKKKll', 'llllllll'],
    'wide':    ['.KKKKKK.', 'KhhKKKKK', 'KhhKKKKK', 'KKKKKKKK', 'KKKKKKKK', '.KKKKKK.'],
    'sparkle': ['.KKKKKK.', 'KhhKKKKK', 'KhhKKKKK', 'KKKKKhKK', 'KKKKKKKK', '.KKKKKK.'],
    'heart':   ['.rrr.rrr.', 'rrrrrrrrr', 'rrrrrrrrr', '.rrrrrrr.', '..rrrrr..', '...rrr...', '....r....'],
    'sad':     ['lllllKKl', 'llllKKKK', 'lllKKKKK', 'llhKKKKK', 'lKKKKKKK', 'llKKKKKl'],
    'half':    ['llllllll', 'llllllll', 'KKKKKKKK', 'lhhKKKKK', 'lKKKKKKK', 'llKKKKKl'],
    'smug':    ['llllllll', 'llllllll', 'KKKKKKKK', 'lllhhKKK', 'llKKKKKK', 'llKKKKKl'],
    'dizzy':   ['lKllllKl', 'llKllKll', 'lllKKlll', 'lllKKlll', 'llKllKll', 'lKllllKl'],
    'grumpy':  ['llllllll', 'KKKKllll', 'lhhKKKKK', 'lhhKKKKK', 'lKKKKKKK', 'llKKKKKl'],
    'look_l':  ['........', 'KKKKKKll', 'hhKKKKKl', 'hhKKKKKl', 'KKKKKKKl', 'KKKKKKll'],
    'look_r':  ['........', 'lKKKKKKK', 'lKKKKKhh', 'lKKKKKhh', 'lKKKKKKK', 'llKKKKKK'],
    'look_u':  ['KhhKKKKK', 'KhhKKKKK', 'KKKKKKKK', 'lKKKKKKK', 'llllllll', 'llllllll'],
}


def sclera(w, h):
    """White eyes with a pupil (penguin, owl, frog): w x h subpixels."""
    pw = 2  # pupil size
    def eye(px, py):
        rows = []
        for y in range(h):
            r = ''
            for x in range(w):
                r += 'K' if (px <= x < px + pw and py <= y < py + pw) else 'W'
            rows.append(r)
        return rows
    cx, cy = (w - pw) // 2, (h - pw) // 2
    lid = 'l' * w
    mid = h // 2
    def lines(fn):
        return [''.join(fn(x, y) for x in range(w)) for y in range(h)]
    def arc(x):
        # 0 in the middle of the eye, 1 at its edges
        return abs(x - (w - 1) / 2) / ((w - 1) / 2)
    out = {
        'open': eye(cx + 1 if w > 4 else cx, cy),
        'blink': [lid] * mid + ['K' * w] + [lid] * (h - mid - 1),
        'happy': lines(lambda x, y: 'K' if y == round(1 + arc(x) * (h - 3)) else 'l'),
        'sleep': lines(lambda x, y: 'K' if y == round(h - 2 - arc(x) * (h - 3)) else 'l'),
        'wide': eye(cx, cy),
        'sparkle': [''.join('y' if (x in (cx, cx + 1) and y in (cy, cy + 1)) else 'W' for x in range(w)) for y in range(h)],
        'half': [lid] * (h // 2) + ['K' * w] + eye(cx, cy + 1)[h // 2 + 1:],
        'smug': [lid] * (h // 2) + ['K' * w] + eye(w - pw, cy + 1)[h // 2 + 1:],
        'dizzy': lines(lambda x, y: 'K' if (x * h // w == y or (w - 1 - x) * h // w == y) else 'W'),
        'look_l': eye(0, cy),
        'look_r': eye(w - pw, cy),
        'look_u': eye(cx, 0),
    }
    # Grumpy: a lid slanting down towards the middle.
    g = []
    for y in range(h):
        r = ''
        for x in range(w):
            lidy = round((x / max(1, w - 1)) * (h / 2))
            if y < lidy:
                r += 'l'
            elif y == lidy:
                r += 'K'
            elif cx <= x < cx + pw and cy + 1 <= y < cy + 1 + pw:
                r += 'K'
            else:
                r += 'W'
        g.append(r)
    out['grumpy'] = g
    # Sad: lid slanting down to the outside (left side for the left eye).
    s = []
    for y in range(h):
        r = ''
        for x in range(w):
            lidy = round(((w - 1 - x) / max(1, w - 1)) * (h / 2))
            if y < lidy:
                r += 'l'
            elif y == lidy:
                r += 'K'
            elif cx <= x < cx + pw and cy + 1 <= y < cy + 1 + pw:
                r += 'K'
            else:
                r += 'W'
        s.append(r)
    out['sad'] = s
    # Hearts sized to the eye.
    out['heart'] = heart(w, h)
    return out


def heart(w, h):
    big = ['.rr.rr.', 'rrrrrrr', 'rrrrrrr', '.rrrrr.', '..rrr..', '...r...']
    small = ['rr.rr', 'rrrrr', '.rrr.', '..r..']
    g = big if w >= 6 else small
    # pad to at least the eye box so the white is covered with lid
    gw, gh = len(g[0]), len(g)
    W, H = max(w, gw), max(h, gh)
    out = []
    for y in range(H):
        r = ''
        for x in range(W):
            gx, gy = x - (W - gw) // 2, y - (H - gh) // 2
            c = g[gy][gx] if 0 <= gx < gw and 0 <= gy < gh else '.'
            if c == '.' and x < w and y < h:
                c = 'l'
            r += c
        out.append(r)
    return out


def mouths(w):
    """Mouth glyphs for a mouth w subpixels wide (procedural)."""
    w = max(2, w)
    inner = max(0, w - 2)
    m = {
        'smile':  ['K' + '.' * inner + 'K', '.' + 'K' * inner + '.'] if w > 2 else ['K.', '.K'][:1] + ['KK'],
        'grin':   ['K' * w, 'K' + 'm' * inner + 'K', '.' + 'K' * inner + '.'] if w >= 4 else ['KK', 'mm', 'KK'],
        'frown':  ['.' + 'K' * inner + '.', 'K' + '.' * inner + 'K'] if w > 2 else ['KK', 'K.'],
        'flat':   ['K' * w],
        'smirk':  ['.' * (w - 1) + 'K', 'K' * (w - 1) + '.'],
        'o':      ['.KK.', 'KmmK', 'KmmK', '.KK.'],
        'small_o': ['KK', 'KK'],
        'tongue': ['K' + '.' * inner + 'K', '.' + 'K' * inner + '.', '.' * (w // 2 - 1) + 'tt' + '.' * (w - w // 2 - 1)],
    }
    wav = ''.join('K' if i % 2 == 0 else '.' for i in range(w))
    wav2 = ''.join('.' if i % 2 == 0 else 'K' for i in range(w))
    m['wavy'] = [wav, wav2]
    return m


GLYPHS = {'dot': DOT, 'tall': TALL, 'sq': SQ, 'alien': ALIEN}

# ---------------------------------------------------------------- faces
def E(x, y, cls='dot', erase=None, skin=None):
    e = {'at': [x, y], 'cls': cls, 'erase': erase if erase is not None else []}
    if skin:
        e['skin'] = skin
    return e


def dots(cells, skin=None):
    """1x1 eyes at these cells."""
    return [E(x + .5, y + .5, 'dot', [[x, y]], skin) for x, y in cells]


def talls(cells, skin=None):
    return [E(x + .5, y + 1, 'tall', [[x, y], [x, y + 1]], skin) for x, y in cells]


def M(x, y, w, erase=(), skin=None, kind='line', ink=None):
    m = {'at': [x, y], 'w': w, 'erase': [list(c) for c in erase], 'kind': kind}
    if skin:
        m['skin'] = skin
    if ink:
        m['ink'] = ink
    return m


def row(y, x0, x1):
    return [(x, y) for x in range(x0, x1 + 1)]


FACES = {
    # ---- core
    'alien': dict(skin='g', eyes=[
        E(4, 7, 'alien', [[2, 6], [3, 6], [4, 6], [5, 6], [2, 7], [3, 7], [4, 7], [5, 7], [6, 7], [3, 8], [4, 8], [5, 8], [6, 8]]),
        E(12, 7, 'alien', [[10, 6], [11, 6], [12, 6], [13, 6], [9, 7], [10, 7], [11, 7], [12, 7], [13, 7], [9, 8], [10, 8], [11, 8], [12, 8]])],
        mouth=M(8, 12.5, 4, row(12, 7, 8)), cheeks=[[3, 10], [12, 10]]),
    'bear': dict(skin='b', eyes=talls([(5, 6), (10, 6)]), mouth=M(8, 12, 6, skin='c'), cheeks=[[3, 9], [12, 9]]),
    'bee': dict(skin='y', eyes=dots([(12, 8)]), mouth=M(12.5, 10, 2), cheeks=[[13, 9]]),
    'bird': dict(skin='b', eyes=dots([(9, 6)]), mouth=None, cheeks=[[8, 7]]),
    'butterfly': dict(skin='K', ink='#ffffff', always=True, eyes=[E(7, 5.5, 'dot'), E(9, 5.5, 'dot')], mouth=None, cheeks=[]),
    'cat': dict(skin='o', eyes=[E(4, 8, 'sq', [[3, 7], [4, 7], [3, 8], [4, 8]]), E(12, 8, 'sq', [[11, 7], [12, 7], [11, 8], [12, 8]])],
                mouth=M(8, 12, 8, [(6, 11), (9, 11), (7, 12), (8, 12)], skin='w'), cheeks=[[2, 10], [13, 10]]),
    'cow': dict(skin='w', eyes=dots([(5, 7), (10, 7)]), mouth=M(8, 12.5, 6, skin='p'), cheeks=[[4, 8], [11, 8]]),
    'crab': dict(skin='r', eyes=dots([(5, 8), (10, 8)]), mouth=M(8, 11, 8, [(6, 10), (9, 10), (7, 11), (8, 11)]), cheeks=[[3, 9], [12, 9]]),
    'deer': dict(skin='b', eyes=dots([(5, 7), (10, 7)]), mouth=M(8, 11.5, 4, skin='c'), cheeks=[[4, 8], [11, 8]]),
    'dog': dict(skin='t', eyes=talls([(5, 5), (10, 5)]), mouth=M(8, 11, 8, [(6, 10), (9, 10), (7, 11), (8, 11)], skin='w'), cheeks=[[4, 8], [11, 8]]),
    'duck': dict(skin='w', mirror=True, eyes=dots([(5, 3)]), mouth=None, cheeks=[[6, 4]], head=[1, 1, 8, 6], neck='down'),
    'fish': dict(skin='o', mirror=True, always=True, eyes=[E(3, 7.5, 'dot', [[2, 7], [3, 7]])], mouth=None, cheeks=[[4, 9]]),
    'fox': dict(skin='o', eyes=talls([(3, 6), (12, 6)]), mouth=M(8, 11.5, 4, skin='w'), cheeks=[[4, 8], [11, 8]]),
    'frog': dict(skin='g', eyes=[E(4, 3, 'sclera8x4', [[2, 2], [3, 2], [4, 2], [5, 2], [2, 3], [3, 3], [4, 3], [5, 3]], 'w'),
                                 E(12, 3, 'sclera8x4', [[10, 2], [11, 2], [12, 2], [13, 2], [10, 3], [11, 3], [12, 3], [13, 3]], 'w')],
                 lid='g', mouth=M(8, 7.5, 20, row(7, 3, 12)), cheeks=[[3, 8], [12, 8]]),
    'giraffe': dict(skin='y', mirror=True, eyes=dots([(6, 4)]), mouth=M(3, 6.5, 4, skin='c'), cheeks=[[7, 5]], head=[0, 0, 15, 8], neck='down'),
    'hippo': dict(skin='p', eyes=dots([(4, 6), (11, 6)]), mouth=M(8, 11.5, 12, row(11, 5, 10), skin='s'), cheeks=[[3, 7], [12, 7]]),
    'jellyfish': dict(skin='p', always=True, eyes=dots([(5, 4), (10, 4)]), mouth=M(7.5, 5.25, 4), cheeks=[[3, 5], [11, 5]]),
    'koala': dict(skin='g', eyes=dots([(4, 8), (11, 8)]), mouth=M(8, 12.5, 4), cheeks=[[3, 10], [12, 10]]),
    'ladybug': dict(skin='K', ink='w', eyes=dots([(6, 2), (9, 2)]), mouth=None, cheeks=[]),
    'lobster': dict(skin='r', eyes=dots([(6, 8), (9, 8)]), mouth=M(8, 9.5, 4), cheeks=[[5, 9], [10, 9]]),
    'owl': dict(skin='w', lid='b', eyes=[E(5.5, 4.5, 'sclera6x6', [[x, y] for x in (4, 5, 6) for y in (3, 4, 5)]),
                                        E(10.5, 4.5, 'sclera6x6', [[x, y] for x in (9, 10, 11) for y in (3, 4, 5)])],
                mouth=M(8, 6, 4, kind='beak'), cheeks=[[3, 6], [12, 6]]),
    'penguin': dict(skin='w', lid='d', eyes=[E(6, 4, 'sclera4x4', [[5, 3], [6, 3], [5, 4], [6, 4]]),
                                            E(10, 4, 'sclera4x4', [[9, 3], [10, 3], [9, 4], [10, 4]])],
                    mouth=M(8, 5.5, 4, kind='beak'), cheeks=[[4, 6], [11, 6]], head=[3, 0, 13, 5], neck='down'),
    'pig': dict(skin='p', eyes=talls([(3, 6), (12, 6)]), mouth=M(8, 13.5, 4), cheeks=[[2, 9], [13, 9]]),
    'seahorse': dict(skin='o', mirror=True, eyes=dots([(7, 2)]), mouth=None, cheeks=[[8, 3]], head=[3, 0, 10, 4], neck='down'),
    'snail': dict(skin='e', eyes=dots([(14, 4)]), mouth=M(13.5, 7, 2), cheeks=[[13, 6]], head=[11, 3, 15, 10], neck='left', behind=True),
    'snake': dict(skin='g', eyes=dots([(11, 2)]), mouth=None, cheeks=[[12, 2]], head=[9, 0, 15, 3], neck='left'),
    'squirrel': dict(skin='o', mirror=True, eyes=dots([(2, 5)]), mouth=M(2.5, 6.5, 2, skin='c'), cheeks=[[4, 6]], head=[0, 2, 7, 9], neck='right'),
    'starfish': dict(skin='o', always=True, eyes=dots([(6, 7), (9, 7)]), mouth=M(8, 9, 4), cheeks=[[4, 8], [11, 8]]),
    'turtle': dict(skin='l', eyes=dots([(13, 7)]), mouth=None, cheeks=[[14, 8]], head=[12, 5, 15, 8], neck='left', behind=True),
    'whale': dict(skin='b', mirror=True, eyes=dots([(3, 9)]), mouth=M(4.5, 10.5, 4), cheeks=[[5, 10]]),
    # ---- christmas
    'elf': dict(skin='h', eyes=dots([(5, 8), (10, 8)]), mouth=M(8, 11.5, 4, row(11, 7, 8)), cheeks=[[4, 9], [11, 9]], head=[1, 0, 14, 12], neck='down'),
    'gingerbread-man': dict(skin='b', eyes=dots([(6, 2), (9, 2)]), mouth=M(8, 4, 8, [(6, 3), (9, 3), (7, 4), (8, 4)], ink='w'), cheeks=[[5, 3], [10, 3]], head=[4, 0, 11, 5], neck='down'),
    'polar-bear': dict(skin='w', eyes=dots([(5, 4), (10, 4)]), mouth=M(8, 8, 4, skin='m'), cheeks=[[3, 6], [12, 6]], head=[1, 0, 14, 9], neck='down'),
    'reindeer': dict(skin='f', eyes=dots([(5, 8), (10, 8)]), mouth=M(8, 13.5, 4, skin='m'), cheeks=[[4, 9], [11, 9]]),
    'snowman': dict(skin='w', always=True, eyes=[E(6, 3, 'dot', [[6, 3]]), E(9, 3, 'dot', [[8, 3]])], mouth=M(7.5, 5.5, 4), cheeks=[[5, 4], [10, 4]], head=[4, 1, 11, 6], neck='down'),
}

# Sclera classes used above.
for name, (w, h) in {'sclera8x4': (8, 4), 'sclera6x6': (6, 6), 'sclera4x4': (4, 4)}.items():
    GLYPHS[name] = sclera(w, h)

MOUTH_WIDTHS = sorted({f['mouth']['w'] for f in FACES.values() if f.get('mouth')})
MOUTHS = {str(w): mouths(w) for w in MOUTH_WIDTHS}


def face_for(slug):
    f = dict(FACES[slug])
    f = {k: v for k, v in f.items() if v is not None}
    return f




# How each feeling is drawn: eyes (one glyph for both, or [left, right]),
# mouth glyph, blush. Missing mouth = keep the pet's own mouth.
MOODS = {
    'blink':     {'eyes': 'blink'},
    'happy':     {'eyes': 'happy', 'mouth': 'smile'},
    'joy':       {'eyes': 'happy', 'mouth': 'grin'},
    'love':      {'eyes': 'heart', 'mouth': 'smile', 'blush': True},
    'bliss':     {'eyes': 'happy', 'mouth': 'smile', 'blush': True},
    'excited':   {'eyes': 'sparkle', 'mouth': 'grin'},
    'surprised': {'eyes': 'wide', 'mouth': 'o'},
    'scared':    {'eyes': 'wide', 'mouth': 'wavy'},
    'sad':       {'eyes': 'sad', 'mouth': 'frown'},
    'bored':     {'eyes': 'half', 'mouth': 'flat'},
    'sleepy':    {'eyes': 'half', 'mouth': 'small_o'},
    'asleep':    {'eyes': 'sleep', 'mouth': 'small_o'},
    'dizzy':     {'eyes': 'dizzy', 'mouth': 'wavy'},
    'smug':      {'eyes': 'smug', 'mouth': 'smirk'},
    'grumpy':    {'eyes': 'grumpy', 'mouth': 'frown'},
    'curious':   {'eyes': ['open', 'wide'], 'mouth': 'small_o'},
    'wink':      {'eyes': ['open', 'happy'], 'mouth': 'tongue'},
    'look_l':    {'eyes': 'look_l'},
    'look_r':    {'eyes': 'look_r'},
    'look_u':    {'eyes': 'look_u'},
    # Added 21 Dec 2026, for reactions to lines (no new glyphs).
    'laugh':     {'eyes': 'happy', 'mouth': 'o', 'blush': True},
    'cool':      {'eyes': 'half', 'mouth': 'smirk'},
    'mischief':  {'eyes': 'grumpy', 'mouth': 'grin'},
    'sassy':     {'eyes': 'smug', 'mouth': 'tongue'},
    'cheeky':    {'eyes': ['open', 'happy'], 'mouth': 'grin'},
    'shy':       {'eyes': 'half', 'mouth': 'smile', 'blush': True},
    'nervous':   {'eyes': 'wide', 'mouth': 'flat'},
    'idea':      {'eyes': 'sparkle', 'mouth': 'o'},
}


def table():
    return {'eyes': GLYPHS, 'mouths': MOUTHS, 'moods': MOODS}
