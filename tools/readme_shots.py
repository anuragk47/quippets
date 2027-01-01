"""Makes the README's screenshots from the app captures CI takes.

    git worktree add /tmp/store origin/ci/store-shots
    git worktree add /tmp/android origin/ci/android-shots
    python3 tools/readme_shots.py /tmp/store /tmp/android

Writes docs/readme/shot-*.png, with rounded corners. Needs Pillow.
"""
import os
import sys

from PIL import Image, ImageDraw

STORE, ANDROID = sys.argv[1], sys.argv[2]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'docs/readme')
WIDTH = 585  # 3x the 195 they're shown at


def save(im, name, width, radius):
    im = im.convert('RGB')
    im = im.resize((width, round(im.height * width / im.width)), Image.LANCZOS)
    mask = Image.new('L', (im.width * 4, im.height * 4))
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), radius * 4, fill=255)
    im.putalpha(mask.resize(im.size, Image.LANCZOS))
    im.save(f'{OUT}/shot-{name}.png', optimize=True)
    print(f'shot-{name}.png', im.size)


for name, src in [('cat', 'cat-b'), ('play', 'play'), ('walk', 'walk'), ('all', 'all')]:
    save(Image.open(f'{STORE}/android/{src}.png'), name, WIDTH, 48)

# The widget, cut out of the emulator's home screen.
save(Image.open(f'{ANDROID}/add-3-home.png').crop((57, 223, 1023, 809)), 'widget', 800, 60)
