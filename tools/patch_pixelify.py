"""Makes our copy of Pixelify Sans easier to read:

    python3 -m pip install fonttools
    python3 tools/patch_pixelify.py
    python3 tools/build_widget_fonts.py

- "fi" and "fl" stay two letters: joined up, they read as "A".
- The capital C opens wider: with a gap of one pixel it reads as "O".

Run it again after replacing assets/fonts/PixelifySans.ttf with a newer
release. Running it twice changes nothing.
"""
import os

from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates

FONT = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', 'assets', 'fonts', 'PixelifySans.ttf'))
PIXEL = 90

font = TTFont(FONT, recalcTimestamp=False)

for rec in font['GSUB'].table.FeatureList.FeatureRecord:
    if rec.FeatureTag in ('liga', 'dlig', 'clig'):
        rec.Feature.LookupListIndex = []
        rec.Feature.LookupCount = 0

# The ends of C's two arms, at y = 350 and 270 (regular weight). The bolder
# weights are stored as offsets from these, so they move along.
c = font['glyf']['C']
ends = [y for _, y in c.coordinates]
if ends.count(350) == 2 and ends.count(270) == 2:
    c.coordinates = GlyphCoordinates([(x, y + PIXEL if y == 350 else y - PIXEL if y == 270 else y) for x, y in c.coordinates])
    c.recalcBounds(font['glyf'])
    print('C opened')

font.save(FONT)
print(os.path.getsize(FONT))
