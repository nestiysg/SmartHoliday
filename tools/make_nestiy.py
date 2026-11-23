"""Makes the app's character pictures from the official renders.

    python3 tools/make_nestiy.py ../WebSite/brand/eggi/png eggi      # Eggi (the app's character, Nov 2026)
    python3 tools/make_nestiy.py ../WebSite/brand/nestiy/3d nestiy   # Fairy, the earlier Nestiy

The renders (WebSite repo, brand/<character>/, see its README) are not all framed the same. Each one
is centred on a square with the same small margin, so every pose looks the same size in the app,
and saved as a 768 px WebP in assets/nestiy/<pose>.webp (the app's pose names stay the same whatever
the character). The festival looks (Explore's festival greeting, as on the website's home page) go
to assets/nestiy/festival/<look>.webp.
"""
import sys
from pathlib import Path

from PIL import Image

# App pose name -> render name. Travel uses the flying render (the brand guide's choice).
# Where a character has no render for a pose, OVERRIDES names the one it uses instead.
POSES = {
    'front': 'front',
    'hello': 'hello',
    'talking': 'talking',
    'thinking': 'thinking',
    'idea': 'idea',
    'pointing': 'pointing',
    'wink': 'wink',
    'flying': 'flying',
    'travel': 'flying',
    'celebrate': 'celebrate',
    'party': 'party',
    'oops': 'oops',
    'sleeping': 'sleeping',
    'rest': 'rest',
}
# Festival looks, as in the website's assets/js/nestiy-seasons.js (lib/festival/festival.dart).
FESTIVALS = ['christmas', 'chinese-new-year', 'hari-raya', 'deepavali', 'vesak', 'mid-autumn',
             'good-friday', 'easter', 'holi', 'thanksgiving', 'fireworks', 'flag']
OVERRIDES = {
    'eggi': {'party': 'celebrate', 'rest': 'sleeping', 'fireworks': 'new-year'},
}
SIZE = 768
MARGIN = 0.05  # of the square, on each side

src = Path(sys.argv[1])
character = sys.argv[2] if len(sys.argv) > 2 else 'nestiy'
swap = OVERRIDES.get(character, {})
out = Path(__file__).resolve().parent.parent / 'assets' / 'nestiy'
out.mkdir(parents=True, exist_ok=True)
for old in out.glob('*.png'):
    old.unlink()  # the earlier flat renders


def make(render, dest):
    render = swap.get(render, render)
    im = Image.open(src / f'{character}-{render}.png').convert('RGBA')
    im = im.crop(im.getbbox())
    side = round(max(im.size) / (1 - 2 * MARGIN))
    square = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    square.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    square.resize((SIZE, SIZE), Image.LANCZOS).save(dest, 'WEBP', quality=88, method=6)
    print(dest.name, '<-', render)


for pose, render in POSES.items():
    make(swap.get(pose, render), out / f'{pose}.webp')
(out / 'festival').mkdir(exist_ok=True)
for look in FESTIVALS:
    make(look, out / 'festival' / f'{look}.webp')
