"""Builds the two fonts the iOS widget uses, from the app's own fonts:

    python3 -m pip install fonttools
    python3 tools/build_widget_fonts.py

Widgets are drawn by iOS, not by our code, so their fonts must be plain files
listed under UIAppFonts: fonts registered in code, variable weights and
fallback lists only work in the simulator. Each file here is Pixelify Sans at
one weight with the Quippets Digits numbers already inside, and without the
"fi" and "fl" joined letters (they read as "A").
"""
import os

from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

FONTS = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', 'assets', 'fonts'))


def build(weight, style):
    font = instantiateVariableFont(TTFont(os.path.join(FONTS, 'PixelifySans.ttf'), recalcTimestamp=False), {'wght': weight})
    digits = TTFont(os.path.join(FONTS, 'QuippetsDigits-Bold.ttf'))
    k = font['head'].unitsPerEm / digits['head'].unitsPerEm
    cmap, src, glyphs = font.getBestCmap(), digits.getBestCmap(), digits.getGlyphSet()
    for ch in '0123456789':
        name = src[ord(ch)]
        pen = TTGlyphPen(None)
        glyphs[name].draw(TransformPen(Cu2QuPen(pen, 1), (k, 0, 0, k, 0, 0)))
        to = cmap[ord(ch)]
        glyph = pen.glyph()
        glyph.recalcBounds(font['glyf'])
        font['glyf'][to] = glyph
        font['hmtx'][to] = (round(digits['hmtx'][name][0] * k), glyph.xMin)
    if 'GSUB' in font:
        for rec in font['GSUB'].table.FeatureList.FeatureRecord:
            if rec.FeatureTag in ('liga', 'dlig', 'clig'):
                rec.Feature.LookupListIndex = []
                rec.Feature.LookupCount = 0
    ps = f'QuippetsWidget-{style}'
    names = {1: f'Quippets Widget {style}', 2: 'Regular', 3: ps, 4: f'Quippets Widget {style}', 6: ps}
    table = font['name']
    table.names = [n for n in table.names if n.nameID not in (1, 2, 3, 4, 6, 16, 17, 25)]
    for i, v in names.items():
        table.setName(v, i, 3, 1, 0x409)
        table.setName(v, i, 1, 0, 0)
    font['OS/2'].usWeightClass = weight
    if 'STAT' in font:
        del font['STAT']
    out = os.path.join(FONTS, ps + '.ttf')
    font.save(out)
    print(os.path.relpath(out), os.path.getsize(out))


build(600, 'SemiBold')
build(700, 'Bold')
