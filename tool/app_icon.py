"""Draws the app icon and writes it for iOS, Android and the web.

    python3 tool/app_icon.py [--preview out.png]

Three fanned playing cards on a purple gradient; the front card carries a
tally mark (four strokes and a slash): keeping score at card games. Needs
Pillow. Everything is drawn at 4x and scaled down for smooth edges.
"""
import json
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SS = 4  # supersampling

TOP, BOTTOM = (124, 77, 214), (40, 20, 92)   # background gradient
BACK_LEFT, BACK_RIGHT = (255, 183, 77), (77, 208, 225)  # back cards
CARD = (250, 248, 255)
INK = (69, 39, 160)       # tally strokes
SLASH = (255, 112, 67)    # the fifth stroke


def gradient(size):
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = min(1.0, max(0.0, (x * 0.35 + y * 0.65) / size))
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM))
    return img


def card(w, h, fill, radius):
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ImageDraw.Draw(img).rounded_rectangle((0, 0, w - 1, h - 1), radius=radius, fill=fill)
    return img


def stroke(draw, x0, y0, x1, y1, width, fill):
    """A capsule from (x0, y0) to (x1, y1): a line with round caps."""
    r = width / 2
    a = math.atan2(y1 - y0, x1 - x0)
    nx, ny = -math.sin(a) * r, math.cos(a) * r
    draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=fill)
    for x, y in ((x0, y0), (x1, y1)):
        draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)


def front_card(w, h, radius):
    img = card(w, h, CARD, radius)
    d = ImageDraw.Draw(img)
    sw = round(w * 0.105)                  # stroke width
    top, bottom = h * 0.28, h * 0.72
    xs = [w * (0.24 + i * 0.173) for i in range(4)]
    for x in xs:
        stroke(d, x, top, x, bottom, sw, INK)
    stroke(d, xs[0] - w * 0.10, bottom - h * 0.06, xs[-1] + w * 0.10, top + h * 0.06, sw, SLASH)
    return img


def place(canvas, img, pivot, angle):
    """Rotates [img] by [angle] degrees around the middle of its bottom edge
    and puts that point at [pivot], with a soft shadow."""
    # Pad so the card can turn around its bottom middle, and so the shadow's
    # blur isn't cut off at the edges.
    pad = img.height
    big = Image.new("RGBA", (img.width + 2 * pad, img.height + 2 * pad), (0, 0, 0, 0))
    big.alpha_composite(img, (pad, pad))
    origin = (pad + img.width / 2, pad + img.height)
    big = big.rotate(angle, resample=Image.BICUBIC, center=origin)
    x, y = round(pivot[0] - origin[0]), round(pivot[1] - origin[1])
    sh = Image.new("RGBA", big.size, (20, 8, 50, 0))
    sh.putalpha(big.getchannel("A").point(lambda a: a * 0.45))
    sh = sh.filter(ImageFilter.GaussianBlur(canvas.width * 0.02))
    canvas.alpha_composite(sh, (x + round(canvas.width * 0.006), y + round(canvas.width * 0.018)))
    canvas.alpha_composite(big, (x, y))


def artwork(size, scale=1.0, background=True):
    """The icon at [size] px. [scale] shrinks the cards (adaptive icon safe
    zone); without [background] the cards are on transparency."""
    S = size * SS
    canvas = gradient(S).convert("RGBA") if background else Image.new("RGBA", (S, S), (0, 0, 0, 0))
    cw, ch = round(S * 0.42 * scale), round(S * 0.58 * scale)
    r = round(cw * 0.12)
    # A hand of cards fanned from a point below the middle.
    pivot = (S * 0.5, S * (0.5 + 0.30 * scale))
    place(canvas, card(cw, ch, BACK_LEFT, r), (pivot[0] - S * 0.04 * scale, pivot[1]), 22)
    place(canvas, card(cw, ch, BACK_RIGHT, r), (pivot[0] + S * 0.04 * scale, pivot[1]), -22)
    place(canvas, front_card(cw, ch, r), pivot, 0)
    return canvas.resize((size, size), Image.LANCZOS)


def write_ios(master):
    folder = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    contents = json.loads((folder / "Contents.json").read_text())
    for image in contents["images"]:
        points = float(image["size"].split("x")[0])
        px = round(points * int(image["scale"][0]))
        # iOS icons must be opaque.
        master.resize((px, px), Image.LANCZOS).convert("RGB").save(folder / image["filename"], optimize=True)


def write_android(master, foreground):
    res = ROOT / "android/app/src/main/res"
    for density, legacy, adaptive in [("mdpi", 48, 108), ("hdpi", 72, 162), ("xhdpi", 96, 216),
                                      ("xxhdpi", 144, 324), ("xxxhdpi", 192, 432)]:
        folder = res / f"mipmap-{density}"
        # Legacy launchers: a rounded square with a small margin.
        icon = Image.new("RGBA", (legacy, legacy), (0, 0, 0, 0))
        inner = round(legacy * 0.92)
        mask = Image.new("L", (inner * SS, inner * SS), 0)
        ImageDraw.Draw(mask).rounded_rectangle((0, 0, inner * SS - 1, inner * SS - 1), radius=inner * SS * 0.22, fill=255)
        tile = master.resize((inner, inner), Image.LANCZOS).convert("RGBA")
        tile.putalpha(mask.resize((inner, inner), Image.LANCZOS))
        icon.alpha_composite(tile, ((legacy - inner) // 2, (legacy - inner) // 2))
        icon.save(folder / "ic_launcher.png", optimize=True)
        foreground.resize((adaptive, adaptive), Image.LANCZOS).save(folder / "ic_launcher_foreground.png", optimize=True)
        gradient(adaptive).save(folder / "ic_launcher_background.png", optimize=True)
    anydpi = res / "mipmap-anydpi-v26"
    anydpi.mkdir(exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@mipmap/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '</adaptive-icon>\n')


def write_web(master, maskable):
    web = ROOT / "web"
    master.resize((32, 32), Image.LANCZOS).save(web / "favicon.png", optimize=True)
    for px in (192, 512):
        master.resize((px, px), Image.LANCZOS).save(web / f"icons/Icon-{px}.png", optimize=True)
        maskable.resize((px, px), Image.LANCZOS).save(web / f"icons/Icon-maskable-{px}.png", optimize=True)


def main():
    master = artwork(1024)
    if len(sys.argv) == 3 and sys.argv[1] == "--preview":
        master.save(sys.argv[2])
        return
    # Adaptive and maskable icons get cropped to a circle or squircle: keep
    # the cards inside the middle 66 %.
    foreground = artwork(1024, scale=0.62, background=False)
    maskable = artwork(1024, scale=0.82)
    write_ios(master)
    write_android(master, foreground)
    write_web(master, maskable)
    master.convert("RGB").save(ROOT / "store/app_icon_1024.png", optimize=True)


if __name__ == "__main__":
    main()
