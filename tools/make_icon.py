"""Builds the launcher icon files from the owner's artwork.

    python3 tools/make_icon.py

assets/icon/source/app_icon_original.jpg is a rounded square with a soft shadow on white.
app_icon.png is that square cropped to fill the whole icon, with the rounded corners filled
from the nearby background (the phones round the corners themselves). The rounded square is found
by its shape, so white parts of the artwork are kept. Android's adaptive icon
uses the artwork, smaller, on the same gradient (inside the safe zone) as its background and
an empty foreground.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / 'assets/icon/source/app_icon_original.jpg'
OUT = ROOT / 'assets/icon'


def _box(x: np.ndarray, r: int) -> np.ndarray:
    """A box blur of radius [r] along both axes (three passes look like a Gaussian)."""
    for axis in (0, 1):
        pad = [(0, 0)] * x.ndim
        pad[axis] = (r + 1, r)
        c = np.cumsum(np.pad(x, pad, mode='edge'), axis=axis)
        n = x.shape[axis]
        x = (np.take(c, range(2 * r + 1, 2 * r + 1 + n), axis=axis) - np.take(c, range(0, n), axis=axis)) / (2 * r + 1)
    return x


def _blur(x: np.ndarray, r: int) -> np.ndarray:
    for _ in range(3):
        x = _box(x, max(1, r // 2))
    return x


def fill_from_neighbours(img: Image.Image, mask: np.ndarray) -> Image.Image:
    """Colours the pixels outside [mask] from the blurred artwork nearby."""
    a = np.asarray(img, dtype=np.float32)
    m = mask.astype(np.float32)
    out = a.copy()
    known = m.copy()
    for radius in (6, 14, 30, 60, 120):
        num = np.stack([_blur(a[..., c] * m, radius) for c in range(3)], -1)
        den = _blur(m, radius)[..., None]
        fill = num / np.maximum(den, 1e-6)
        todo = (known < 0.5) & (den[..., 0] > 0.02)
        out[todo] = fill[todo]
        known[todo] = 1
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8))


def main() -> None:
    src = Image.open(SRC).convert('RGB')
    a = np.asarray(src, dtype=np.int16)
    # The artwork: anything clearly not the white page (the soft shadow is left out).
    art = (255 - a).max(axis=-1) > 28
    ys, xs = np.where(art)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    side = min(x1 - x0, y1 - y0)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    box = (cx - side // 2, cy - side // 2, cx - side // 2 + side, cy - side // 2 + side)
    crop = src.crop(box)
    # The rounded square by its shape, not its colours: white parts of the artwork (a plane,
    # clouds) must stay. The corner radius comes from where the artwork starts on the diagonal
    # (a rounded corner of radius r starts r * (1 - 1/sqrt 2) in from the corner).
    sub = art[box[1]:box[3], box[0]:box[2]]
    steps = [next(i for i in range(side // 2) if sub[i, i]), next(i for i in range(side // 2) if sub[i, side - 1 - i]),
             next(i for i in range(side // 2) if sub[side - 1 - i, i]), next(i for i in range(side // 2) if sub[side - 1 - i, side - 1 - i])]
    radius = round(np.median(steps) / (1 - 2 ** -0.5))
    # Inset a little so the light rim of the rounded corners is replaced too.
    rim = 12
    shape = Image.new('L', (side, side), 0)
    from PIL import ImageDraw
    ImageDraw.Draw(shape).rounded_rectangle((rim, rim, side - 1 - rim, side - 1 - rim), radius=max(0, radius - rim), fill=255)
    inside = np.asarray(shape) > 0
    full = fill_from_neighbours(crop, inside).resize((1024, 1024), Image.LANCZOS)
    full.save(OUT / 'app_icon.png')

    # Android adaptive icon: the gradient as the background, the artwork inside the 66% safe zone.
    bg = full.filter(ImageFilter.GaussianBlur(90))
    small = full.resize((700, 700), Image.LANCZOS)
    rmask = Image.new('L', (700, 700), 0)
    from PIL import ImageDraw
    ImageDraw.Draw(rmask).rounded_rectangle((0, 0, 699, 699), radius=150, fill=255)
    rmask = rmask.filter(ImageFilter.GaussianBlur(2))
    bg.paste(small, (162, 162), rmask)
    bg.save(OUT / 'app_icon_background.png')
    Image.new('RGBA', (1024, 1024), (0, 0, 0, 0)).save(OUT / 'app_icon_foreground.png')
    print('box', box, 'corner radius', radius, '-> assets/icon/app_icon.png, app_icon_background.png, app_icon_foreground.png')


if __name__ == '__main__':
    main()
