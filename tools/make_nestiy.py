"""Makes the app's Nestiy pictures from the official 3D renders.

    python3 tools/make_nestiy.py ../WebSite/brand/nestiy/3d

The renders (WebSite repo, brand/nestiy/3d/, see brand/NESTIY_CHARACTER.md) fill their frames
edge to edge and are not all square. Each one is centred on a square with the same small margin,
so every pose looks the same size in the app, and saved as a 768 px WebP in assets/nestiy/.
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
SIZE = 768
MARGIN = 0.05  # of the square, on each side

src = Path(sys.argv[1])
out = Path(__file__).resolve().parent.parent / 'assets' / 'nestiy'
out.mkdir(parents=True, exist_ok=True)
for old in out.glob('*.png'):
    old.unlink()  # the earlier flat renders
for pose, render in POSES.items():
    im = Image.open(src / f'nestiy-{render}.png').convert('RGBA')
    im = im.crop(im.getbbox())
    side = round(max(im.size) / (1 - 2 * MARGIN))
    square = Image.new('RGBA', (side, side), (0, 0, 0, 0))
    square.paste(im, ((side - im.width) // 2, (side - im.height) // 2), im)
    square.resize((SIZE, SIZE), Image.LANCZOS).save(out / f'{pose}.webp', 'WEBP', quality=88, method=6)
    print(pose, '<-', render)
