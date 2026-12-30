"""Makes the header images from the App Store screenshots.

    python3 tool/header_images.py <screenshots dir> <out dir> <font.ttf>

<screenshots dir> holds the iPhone screenshots (store/screenshots/
iPhone_17_Pro_Max). Needs Pillow; the font is SF Pro (SFNS.ttf from macOS,
a variable font) or any bold TTF. Writes:
  feature_graphic_1024x500.png  Google Play feature graphic
  social_1200x630.png           link preview (Open Graph / Twitter card)
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

TOP, BOTTOM = (59, 33, 112), (14, 9, 28)
SCREENS = ["01_odin_round.png", "04_forest_results.png"]
TAGLINE = "Score keeper for card games"


def font(path, size, weight):
    f = ImageFont.truetype(path, size)
    try:
        f.set_variation_by_name(weight)
    except (OSError, ValueError):
        pass
    return f


def background(w, h):
    """Diagonal gradient, purple at the top left to near-black."""
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = min(1.0, (x / w * 0.6 + y / h * 0.4) * 1.1)
            px[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM))
    return img


def rounded(img, radius):
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, img.width - 1, img.height - 1), radius=radius, fill=255)
    out = img.convert("RGBA")
    out.putalpha(mask)
    return out


def phone(shot, height):
    """The screenshot at [height] with rounded corners and a thin bezel."""
    w = round(shot.width * height / shot.height)
    screen = rounded(shot.resize((w, height), Image.LANCZOS), round(w * 0.11))
    pad = max(3, round(w * 0.025))
    body = Image.new("RGBA", (w + 2 * pad, height + 2 * pad), (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle(
        (0, 0, body.width - 1, body.height - 1), radius=round(w * 0.11) + pad, fill=(28, 28, 32, 255),
        outline=(90, 90, 100, 255), width=1)
    body.alpha_composite(screen, (pad, pad))
    return body


def paste_with_shadow(canvas, img, xy, angle):
    img = img.rotate(angle, resample=Image.BICUBIC, expand=True)
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    shadow.putalpha(img.getchannel("A").point(lambda a: a * 0.55))
    shadow = shadow.filter(ImageFilter.GaussianBlur(18))
    canvas.alpha_composite(shadow, (xy[0] + 10, xy[1] + 18))
    canvas.alpha_composite(img, xy)


def header(w, h, shots, font_path):
    canvas = background(w, h).convert("RGBA")
    s = h / 500  # layout is designed at 500 px high

    # Phones on the right, running off the bottom edge.
    ph = round(h * 1.02)
    back, front = phone(shots[1], ph), phone(shots[0], ph)
    paste_with_shadow(canvas, back, (w - round(330 * s) - round(30 * s), round(70 * s)), -8)
    paste_with_shadow(canvas, front, (w - round(330 * s) - round(200 * s), round(110 * s)), 6)

    # Name and tagline on the left. (The app still has Flutter's default
    # icon; add it here once it has its own.)
    left = round(56 * s)
    d = ImageDraw.Draw(canvas)
    d.text((left, round(h / 2 - 120 * s)), "Open Game\nScores", font=font(font_path, round(64 * s), "Bold"),
           fill="white", spacing=round(2 * s))
    d.text((left, round(h / 2 + 46 * s)), TAGLINE, font=font(font_path, round(25 * s), "Regular"),
           fill=(205, 196, 230))
    d.text((left, round(h / 2 + 90 * s)), "Odin · Forest Shuffle · Sen · your own games",
           font=font(font_path, round(18 * s), "Regular"), fill=(150, 140, 180))
    return canvas.convert("RGB")


def main():
    shots_dir, out_dir, font_path = map(Path, sys.argv[1:4])
    out_dir.mkdir(parents=True, exist_ok=True)
    shots = [Image.open(shots_dir / n).convert("RGB") for n in SCREENS]
    for (w, h), name in [((1024, 500), "feature_graphic_1024x500.png"), ((1200, 630), "social_1200x630.png")]:
        header(w, h, shots, str(font_path)).save(out_dir / name, optimize=True)
        print(out_dir / name)


if __name__ == "__main__":
    main()
