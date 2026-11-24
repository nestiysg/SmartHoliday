"""Turns the raw app screens into App Store screenshots with a caption and Nestiy.

    flutter test test/store_screenshots_test.dart --update-goldens --dart-define=STORE_SHOTS=../store/raw
    python3 store/frame.py

Writes store/appstore/{iphone,iphone-large}/NN-name.png at the sizes App Store Connect asks for
(iPhone 6.3" Dynamic Island: 1206 x 2622; iPhone 6.9": 1320 x 2868). The app is iPhone-only.
Also writes the Google Play phone screenshots, store/play/phone/NN-name.png (1080 x 1920).
Nestiy is Eggi's official render (assets/nestiy, made from brand/eggi/png in the website repo).
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "store" / "raw"
OUT = ROOT / "store" / "appstore"
POSES = ROOT / "assets" / "nestiy"
FONT = ROOT / "assets" / "fonts"

# file -> (headline, subline, Nestiy pose)
SHOTS = {
    "01-explore": ("Plan a whole trip\nin one sentence", "Tell Nestiy where, when and your budget", "hello"),
    "02-trip": ("Your trip,\nplanned for you", "Likely total, budget check and tips", "travel"),
    "03-days": ("Day by day,\nevery detail", "Morning, afternoon and evening plans", "pointing"),
    "04-flights": ("Flights and\nhotels, priced", "With links to check today's live prices", "flying"),
    "05-checklist": ("A checklist\nmade for you", "Documents, money, packing and more", "idea"),
    "06-travel-bag": ("Every ticket,\nin one bag", "Passports, bookings and tickets, together", "wink"),
    "07-my-trips": ("Every trip,\neven offline", "Keep plans and documents on your phone", "talking"),
    "08-globe": ("Your travel\nglobe", "Pin every trip and share it", "celebrate"),
    "09-get-there": ("Get there,\nyour way", "Walk, public transport or taxi, with fares", "pointing"),
    "10-dark": ("Light and\ndark themes", "Easy on the eyes, day or night", "sleeping"),
}

DEVICES = {
    # canvas, screen width, top padding, corner radius, headline size, subline size, Nestiy size, status bar scale
    "iphone": dict(size=(1206, 2622), screen_w=960, pad=100, radius=88, h1=86, h2=42, nestiy=250, status=3),
    "iphone-large": dict(size=(1320, 2868), screen_w=1050, pad=110, radius=96, h1=94, h2=46, nestiy=270, status=3),
    # Google Play phone screenshots (9:16; Play refuses a side more than twice the other), from the
    # iPhone screens, with an Android-style clock
    "play": dict(size=(1080, 1920), screen_w=800, pad=80, radius=66, h1=72, h2=34, nestiy=210, status=3,
                 raw="iphone", out=ROOT / "store" / "play" / "phone", android=True),
}

INK = (17, 46, 34)
GREEN = (46, 125, 50)


def font(weight, size):
    return ImageFont.truetype(str(FONT / f"Manrope-{weight}.ttf"), size)


def gradient(size, dark=False):
    """Soft sky blue to mint, like the app icon (deep green at night for the dark shot)."""
    w, h = size
    if dark:
        top, mid, bottom = (24, 44, 38), (20, 36, 32), (14, 24, 22)
    else:
        top, mid, bottom = (214, 240, 252), (226, 245, 238), (236, 248, 232)
    col = Image.new("RGB", (1, h))
    px = col.load()
    for y in range(h):
        t = y / (h - 1)
        a, b, u = (top, mid, t * 2) if t < 0.5 else (mid, bottom, (t - 0.5) * 2)
        px[0, y] = tuple(int(a[i] + (b[i] - a[i]) * u) for i in range(3))
    return col.resize((w, h))


def status_bar(screen, scale, dark, clock="9:41"):
    """The phone's status bar (time, signal, wifi, battery)."""
    d = ImageDraw.Draw(screen)
    col = (255, 255, 255) if dark else (20, 20, 20)
    s = scale
    w = screen.width
    y = 22 * s if s == 3 else 8 * s
    d.text((52 * s if s == 3 else 24 * s, y), clock, font=font("Bold", 17 * s), fill=col)
    bx = w - (44 * s if s == 3 else 30 * s)
    d.rounded_rectangle((bx, y + 3 * s, bx + 25 * s, y + 15 * s), radius=4 * s, outline=col, width=max(2, s))
    d.rounded_rectangle((bx + 2 * s, y + 5 * s, bx + 23 * s, y + 13 * s), radius=2 * s, fill=col)
    d.rectangle((bx + 26 * s, y + 7 * s, bx + 27 * s, y + 11 * s), fill=col)
    wx, wy = bx - 18 * s, y + 15 * s
    for r in (12, 8, 4):
        d.arc((wx - r * s, wy - r * s, wx + r * s, wy + r * s), 225, 315, fill=col, width=int(2.2 * s))
    d.ellipse((wx - 1.5 * s, wy - 2.5 * s, wx + 1.5 * s, wy + 0.5 * s), fill=col)
    sx = wx - 40 * s
    for i in range(4):
        h = (4 + i * 3) * s
        d.rounded_rectangle((sx + i * 5 * s, y + 15 * s - h, sx + i * 5 * s + 3 * s, y + 15 * s), radius=s, fill=col)


def rounded(img, radius):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def frame(device, name):
    cfg = DEVICES[device]
    W, H = cfg["size"]
    headline, sub, pose = SHOTS[name]
    dark = name == "10-dark"
    canvas = gradient((W, H), dark).convert("RGBA")
    d = ImageDraw.Draw(canvas)

    # caption at the top
    margin = (W - cfg["screen_w"]) // 2
    h1 = font("Bold", cfg["h1"])
    y = cfg["pad"]
    spacing = int(cfg["h1"] * 0.14)
    d.multiline_text((margin, y), headline, font=h1, fill=(240, 248, 242) if dark else INK, spacing=spacing)
    box = d.multiline_textbbox((margin, y), headline, font=h1, spacing=spacing)
    sub_y = box[3] + int(cfg["h2"] * 0.55)
    h2 = font("SemiBold", cfg["h2"])
    d.text((margin, sub_y), sub, font=h2, fill=(124, 195, 131) if dark else GREEN)
    sub_bottom = d.textbbox((margin, sub_y), sub, font=h2)[3]

    # Nestiy beside the headline, in the room to its right
    room = (margin + cfg["screen_w"]) - box[2] - int(cfg["h1"] * 0.4)
    n = min(cfg["nestiy"], room, int((sub_y - y) * 1.15))
    pic = Image.open(POSES / f"{pose}.webp").convert("RGBA")
    pic.thumbnail((n, n), Image.LANCZOS)
    sy = sub_bottom + int(cfg["h2"] * 1.3)

    # the app screen, with a status bar, scaled down with rounded corners and a soft shadow
    screen = Image.open(RAW / cfg.get("raw", device) / f"{name}.png").convert("RGB")
    if name == "04-flights":  # scrolled: give the status bar the app's background, as iOS does
        top = 62 * 3
        ImageDraw.Draw(screen).rectangle((0, 0, screen.width, top), fill=screen.getpixel((4, screen.height // 2)))
    status_bar(screen, cfg["status"], dark=dark, clock="12:30" if cfg.get("android") else "9:41")
    sw = cfg["screen_w"]
    sh = round(screen.height * sw / screen.width)
    screen = rounded(screen.resize((sw, sh), Image.LANCZOS), cfg["radius"])
    sx = margin
    shadow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle(
        (sx, sy + 24, sx + sw, sy + sh + 24), radius=cfg["radius"], fill=(20, 70, 50, 80 if not dark else 140)
    )
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(40)))
    border = Image.new("RGBA", (sw + 16, sh + 16), (0, 0, 0, 0))
    ImageDraw.Draw(border).rounded_rectangle(
        (0, 0, sw + 15, sh + 15), radius=cfg["radius"] + 8, fill=(255, 255, 255, 255) if not dark else (58, 72, 64, 255)
    )
    canvas.alpha_composite(border, (sx - 8, sy - 8))
    canvas.alpha_composite(screen, (sx, sy))
    nx = margin + cfg["screen_w"] - pic.width
    ny = y + max(0, (sub_y - y - pic.height) // 2)
    canvas.alpha_composite(pic, (nx, ny))

    out = cfg.get("out", OUT / device) / f"{name}.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    canvas.convert("RGB").save(out, optimize=True)  # App Store wants no transparency
    return out


if __name__ == "__main__":
    for device in DEVICES:
        for name in SHOTS:
            print(frame(device, name))
