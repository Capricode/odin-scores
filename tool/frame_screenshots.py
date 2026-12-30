#!/usr/bin/env python3
"""Puts a caption above each App Store screenshot.

  python3 tool/frame_screenshots.py <screenshots dir> <out dir> <font.ttf>

<screenshots dir> holds one folder per device (from app_store_screenshots.sh);
the framed images keep each device's pixel size. Needs Pillow.
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

# Order in the store, caption, background colour (top, bottom).
PURPLE = ((103, 58, 183), (24, 14, 46))
GREEN = ((46, 125, 50), (10, 32, 14))
SHOTS = [
    ("01_odin_round", "Keep score\nin seconds", PURPLE),
    ("04_forest_results", "Forest Shuffle,\ncounted for you", GREEN),
    ("06_forest_editor", "Snap a photo,\nthe cards are found", GREEN),
    ("05_forest_breakdown", "Every card,\nevery point", GREEN),
    ("03_odin_game_over", "Winners, awards\nand close calls", PURPLE),
    ("07_odin_stats", "Streaks, records\nand your nemesis", PURPLE),
    ("02_odin_score_entry", "One tap\nper score", PURPLE),
]


def gradient(size, top, bottom):
    w, h = size
    col = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / (h - 1)
        col.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return col.resize((w, h))


def frame(shot: Image.Image, caption: str, colors, font_path: str) -> Image.Image:
    w, h = shot.size
    out = gradient((w, h), *colors)
    draw = ImageDraw.Draw(out)
    font = ImageFont.truetype(font_path, round(w * 0.085))
    try:
        font.set_variation_by_name("Bold")
    except (OSError, ValueError):
        pass
    top = round(h * 0.06)
    draw.multiline_text((w / 2, top), caption, font=font, fill="white", anchor="ma",
                        align="center", spacing=round(w * 0.02))
    caption_bottom = draw.multiline_textbbox((w / 2, top), caption, font=font, anchor="ma",
                                             spacing=round(w * 0.02))[3]
    # The screen, scaled down, with rounded corners; it runs off the bottom.
    scale = 0.84
    sw, sh = round(w * scale), round(h * scale)
    screen = shot.convert("RGB").resize((sw, sh), Image.LANCZOS)
    # iPads have flatter screen corners than iPhones.
    radius = round(sw * (0.07 if h / w > 1.6 else 0.03))
    mask = Image.new("L", (sw, sh), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw - 1, sh - 1), radius=radius, fill=255)
    x, y = (w - sw) // 2, caption_bottom + round(h * 0.045)
    border = max(4, round(w * 0.006))
    ImageDraw.Draw(out).rounded_rectangle(
        (x - border, y - border, x + sw + border, y + sh + border),
        radius=radius + border, fill=(20, 20, 20))
    out.paste(screen, (x, y), mask)
    return out


def main():
    src, dst, font_path = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3]
    for device in sorted(p for p in src.iterdir() if p.is_dir()):
        for i, (name, caption, colors) in enumerate(SHOTS, 1):
            f = device / f"{name}.png"
            if not f.exists():
                continue
            out = dst / device.name / f"{i:02d}_{name[3:]}.png"
            out.parent.mkdir(parents=True, exist_ok=True)
            frame(Image.open(f), caption, colors, font_path).save(out)
            print(out)


if __name__ == "__main__":
    main()
