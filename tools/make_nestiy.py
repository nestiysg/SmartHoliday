"""Makes the app's Nestiy pictures from the official 3D renders.

    python3 tools/make_nestiy.py ../WebSite/brand/nestiy/3d

The renders (WebSite repo, brand/nestiy/3d/, see brand/NESTIY_CHARACTER.md) fill their frames
edge to edge and are not all square. Each one is centred on a square with the same small margin,
so every pose looks the same size in the app, and saved as a 768 px WebP in assets/nestiy/.
The festival looks (Explore's festival greeting, as on the website's home page) go to
assets/nestiy/festival/<look>.webp.
"""
import sys
from pathlib import Path

from PIL import Image

# App pose name -> render name. Travel uses the flying render (the brand guide's choice).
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
SIZE = 768
MARGIN = 0.05  # of the square, on each side

src = Path(sys.argv[1])
out = Path(__file__).resolve().parent.parent / 'assets' / 'nestiy'
out.mkdir(parents=True, exist_ok=True)
for old in out.glob('*.png'):
    old.unlink()  # the earlier flat renders


def make(render, dest):
    im = Image.open(src / f'nestiy-{render}.png').convert('RGBA')
    im = im.crop(im.getbbox())
    side = round(max(im.size) / (1 - 2 * MARGIN))
    square = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    square.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    square.resize((SIZE, SIZE), Image.LANCZOS).save(dest, 'WEBP', quality=88, method=6)
    print(dest.name, '<-', render)


for pose, render in POSES.items():
    make(render, out / f'{pose}.webp')
(out / 'festival').mkdir(exist_ok=True)
for look in FESTIVALS:
    make(look, out / 'festival' / f'{look}.webp')
