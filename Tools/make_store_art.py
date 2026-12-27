#!/usr/bin/env python3
"""Makes the App Store header and search images in AppStore/art from the game's own sprites.

    python3 Tools/make_store_art.py      needs Pillow (made with 10.4.0)

There is no text in the picture, because the App Store puts the app's name and icon over it.
"""
import random
from PIL import Image, ImageDraw
from make_art import (FIX, ROOT, SPRITES, cloud, column, cut_out, glow, gradient, ground, rays, ridge, shade, stars, temple_front)

# name: (width, height, size of one pixel, first row of the scene shown)
SIZES = {"header_5244x2950": (5244, 2950, 16, 14), "header_3840x1646": (3840, 1646, 12, 48), "search_3840x2560": (3840, 2560, 12, 0)}
W, H, FLOOR = 336, 216, 158


def figure(name):
    art = shade(FIX.get(name, lambda i: i)(cut_out(Image.open(SPRITES / f"{name}.png"))))
    return art.crop(art.getbbox())


def scene():
    r = random.Random(12)
    im = Image.new("RGB", (W, H))
    gradient(im, ["0b0a22", "1c1440", "43205c", "8a2c4c", "d9603c", "f8b060"], 0, FLOOR)
    stars(im, 150, r, 80)
    rays(im, W // 2, 92, "ffd890", 11, .10)
    glow(im, W // 2, 96, 84, "ffd890", .6)
    ridge(im, 146, 26, "5a2a54", r, 18, "8a4668")
    draw = ImageDraw.Draw(im)
    draw.polygon([(104, FLOOR), (136, 116), (146, 104), (190, 104), (200, 116), (232, FLOOR)], fill=(58, 28, 70))
    draw.line([(104, FLOOR), (136, 116), (146, 104)], fill=(160, 90, 108), width=2)
    temple_front(im, W // 2, 104, 40, "d8b48c", "fff0c0")
    for x, y, w in ((96, 130, 60), (176, 136, 66), (120, 146, 90)):
        cloud(im, x, y, w, "7a3c62")
    for x in (2, W - 15):
        column(im, x, 40, FLOOR + 6, "6a4a60", 13)
    ground(im, FLOOR, "3a2038", r, 260)
    im = im.convert("RGBA")

    def put(name, center, feet):
        art = figure(name)
        shadow = Image.new("RGBA", im.size)
        half = art.width * 2 // 5
        ImageDraw.Draw(shadow).ellipse((center - half, feet - 3, center + half, feet + 3), fill=(10, 4, 16, 120))
        im.alpha_composite(shadow)
        im.alpha_composite(art, (center - art.width // 2, feet - art.height))

    # Back row first, so the front row stands in front of it.
    put("cyclops", 256, 168)
    put("ares", 77, 168)
    put("medusa", 289, 176)
    put("zeus", 40, 178)
    put("heracles", 109, 176)
    put("hydra", 223, 176)
    put("athena", 137, 178)
    put("minotaur", 191, 178)
    return im.convert("RGB")


picture = scene()
out = ROOT / "AppStore/art"
out.mkdir(parents=True, exist_ok=True)
for name, (width, height, pixel, top) in SIZES.items():
    big = picture.resize((W * pixel, H * pixel), Image.NEAREST)
    left = (big.width - width) // 2
    top *= pixel
    assert top + height <= big.height
    big.crop((left, top, left + width, top + height)).save(out / f"{name}.png", optimize=True)
    print(name, (width, height))
