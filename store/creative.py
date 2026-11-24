"""The App Store product page artwork (App Store Connect → Product Page Information), as Smart
Office does it.

    python3 store/creative.py   (after the screenshots: needs store/raw/iphone/)

Writes store/appstore/creative/header.png (21:9, 3840 x 1646) and
store/appstore/creative/search-results.png (3:2, 3840 x 2560), and for Google Play
store/play/feature-graphic.png (1024 x 500) and store/play/icon-512.png.
Nestiy (Eggi, My Holiday's character), the main subject, stays in the middle, where every device
shows it. Eggi comes from its official 1254 px renders (WebSite repo brand/eggi/png, next to this
repo) when they're there, else from the app's own copies in assets/nestiy.
"""

import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

from frame import GREEN, INK, OUT, POSES, RAW, font, rounded, status_bar

DEST = OUT / "creative"
ROOT = Path(__file__).resolve().parent.parent
MASTERS = [ROOT.parent / "WebSite" / "brand" / "eggi" / "png", ROOT.parent / "website" / "brand" / "eggi" / "png"]


def sky(size, top=(214, 240, 252), mid=(226, 245, 238), bottom=(240, 249, 232)):
    """Sky blue to mint, like the app icon and the screenshots."""
    w, h = size
    col = Image.new("RGB", (1, 256))
    for y in range(256):
        t = y / 255
        a, b, u = (top, mid, t * 2) if t < 0.5 else (mid, bottom, (t - 0.5) * 2)
        col.putpixel((0, y), tuple(int(a[i] + (b[i] - a[i]) * u) for i in range(3)))
    return col.resize((w, h), Image.BICUBIC).convert("RGBA")


def glow(canvas, center, radius, color=(255, 255, 255), alpha=210):
    layer = Image.new("RGBA", canvas.size, (*color, 0))
    x, y = center
    ImageDraw.Draw(layer).ellipse((x - radius, y - radius, x + radius, y + radius), fill=(*color, alpha))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(radius * 0.45)))


def clouds(canvas, n, seed, avoid=None):
    """Soft white clouds and sparkles: a holiday sky."""
    rnd = random.Random(seed)
    w, h = canvas.size
    layer = Image.new("RGBA", canvas.size, (255, 255, 255, 0))  # white, so the soft edges stay white
    d = ImageDraw.Draw(layer)
    for _ in range(n // 6):
        x, y, r = rnd.uniform(0, w), rnd.uniform(0, h * 0.7), rnd.uniform(70, 160)
        if avoid and avoid[0] < x < avoid[2] and avoid[1] < y < avoid[3]:
            continue
        for dx, dy, k in [(-1.1, 0.25, 0.75), (0, 0, 1), (1.1, 0.25, 0.8), (0.5, -0.4, 0.7)]:
            rr = r * k
            d.ellipse((x + dx * r - rr, y + dy * r - rr, x + dx * r + rr, y + dy * r + rr), fill=(255, 255, 255, 150))
    canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(18)))
    d = ImageDraw.Draw(canvas)
    for _ in range(n):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        if avoid and avoid[0] < x < avoid[2] and avoid[1] < y < avoid[3]:
            continue
        r = rnd.uniform(5, 15)
        c = (255, 255, 255, int(rnd.uniform(140, 230)))
        d.polygon([(x, y - r * 2), (x + r * 0.35, y - r * 0.35), (x + r * 2, y), (x + r * 0.35, y + r * 0.35),
                   (x, y + r * 2), (x - r * 0.35, y + r * 0.35), (x - r * 2, y), (x - r * 0.35, y - r * 0.35)], fill=c)


def phone(name, width, dark=False):
    """An app screen in a white phone frame, with a status bar."""
    screen = Image.open(RAW / "iphone" / f"{name}.png").convert("RGB")
    status_bar(screen, 3, dark=dark)
    h = round(screen.height * width / screen.width)
    r = round(width * 0.09)
    screen = rounded(screen.resize((width, h), Image.LANCZOS), r)
    b = round(width * 0.025)
    out = Image.new("RGBA", (width + 2 * b, h + 2 * b), (0, 0, 0, 0))
    ImageDraw.Draw(out).rounded_rectangle((0, 0, out.width - 1, out.height - 1), radius=r + b, fill=(255, 255, 255, 255))
    out.alpha_composite(screen, (b, b))
    return out


def place(canvas, img, center, angle=0.0, shadow=True):
    """Pastes [img] centred on [center], turned by [angle] degrees, with a soft shadow."""
    if angle:
        img = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    x, y = round(center[0] - img.width / 2), round(center[1] - img.height / 2)
    if shadow:
        sh = Image.new("RGBA", img.size, (20, 50, 70, 0))
        sh.putalpha(img.getchannel("A").point(lambda v: v * 0.28))
        layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
        layer.paste(sh, (x, y + 40), sh)
        canvas.alpha_composite(layer.filter(ImageFilter.GaussianBlur(45)))
    canvas.paste(img, (x, y), img)


def nestiy(pose, size):
    src = next((m / f"eggi-{pose}.png" for m in MASTERS if (m / f"eggi-{pose}.png").is_file()), POSES / f"{pose}.webp")
    pic = Image.open(src).convert("RGBA")
    pic = pic.crop(pic.getbbox())
    scale = size / max(pic.size)
    return pic.resize((round(pic.width * scale), round(pic.height * scale)), Image.LANCZOS)


def header():
    """21:9. The App Store crops the sides on iPhone and puts the app name over the bottom,
    so Nestiy sits in the middle, a little above centre, with the app's screens fanned out
    around it as decoration."""
    W, H = 3840, 1646
    c = sky((W, H))
    clouds(c, 140, seed=7, avoid=(1500, 150, 2340, 1300))
    for name, x, y, a, w in [
        ("08-globe", 420, 1080, 9, 760),
        ("06-travel-bag", 3420, 1080, -9, 760),
        ("03-days", 1130, 1010, 4, 800),
        ("07-my-trips", 2710, 1010, -4, 800),
    ]:
        place(c, phone(name, w), (x, y), angle=a)
    glow(c, (W // 2, 700), 600)
    place(c, nestiy("flying", 980), (W // 2, 700), shadow=False)
    return c.convert("RGB")


def search_results():
    """3:2. Shows the app itself: three screens, a short phrase and Nestiy."""
    W, H = 3840, 2560
    c = sky((W, H))
    clouds(c, 110, seed=3, avoid=(300, 100, 3540, 560))
    d = ImageDraw.Draw(c)
    h1 = font("ExtraBold", 200)
    title = "Your whole trip, planned"
    d.text(((W - d.textlength(title, font=h1)) / 2, 150), title, font=h1, fill=INK)
    sub = "Days, flights, checklist and tickets, with Nestiy"
    f2 = font("Bold", 110)
    d.text(((W - d.textlength(sub, font=f2)) / 2, 400), sub, font=f2, fill=GREEN)
    for name, x, y, w in [
        ("02-trip", 1020, 1880, 900),
        ("05-checklist", 2820, 1880, 900),
        ("01-explore", 1920, 1820, 980),
    ]:
        place(c, phone(name, w), (x, y))
    glow(c, (3360, 900), 260, alpha=170)
    place(c, nestiy("hello", 600), (3360, 900), shadow=False)
    return c.convert("RGB")


def feature_graphic():
    """Google Play's feature graphic, 1024 x 500 (shown at the top of the listing; Play may put a
    play button or the app name over the middle and bottom). Drawn at 2x, then scaled down."""
    W, H = 2048, 1000
    c = sky((W, H))
    clouds(c, 60, seed=11, avoid=(1250, 120, 1900, 900))
    d = ImageDraw.Draw(c)
    h1 = font("ExtraBold", 132)
    d.multiline_text((120, 250), "My Holiday", font=h1, fill=INK)
    f2 = font("Bold", 64)
    d.multiline_text((124, 430), "Your whole trip,\nplanned in one sentence", font=f2, fill=GREEN, spacing=14)
    place(c, phone("01-explore", 420), (1150, 900), angle=-6)
    glow(c, (1640, 470), 330)
    place(c, nestiy("flying", 620), (1640, 470), shadow=False)
    return c.convert("RGB").resize((1024, 500), Image.LANCZOS)


def play_icon():
    """Google Play's 512 x 512 icon: the app icon (the owner's artwork)."""
    return Image.open(ROOT / "assets" / "icon" / "app_icon.png").convert("RGB").resize((512, 512), Image.LANCZOS)


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    for name, make in [("header", header), ("search-results", search_results)]:
        path = DEST / f"{name}.png"
        make().save(path, optimize=True)
        print(path, Image.open(path).size, Image.open(path).mode)
    play = ROOT / "store" / "play"
    play.mkdir(parents=True, exist_ok=True)
    for name, make in [("feature-graphic", feature_graphic), ("icon-512", play_icon)]:
        path = play / f"{name}.png"
        make().save(path, optimize=True)
        print(path, Image.open(path).size)
