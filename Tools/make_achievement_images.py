#!/usr/bin/env python3
"""Makes the Game Center images (1024x1024) from the game's own art: AppStore/achievements and AppStore/leaderboard.png.

    python3 Tools/make_achievement_images.py      needs Pillow (made with 10.4.0)
"""
import re
from PIL import Image, ImageDraw
from make_art import ASSETS, ROOT, glow, gradient, rays, rgb

out = ROOT / "AppStore/achievements"
out.mkdir(parents=True, exist_ok=True)
source = (ROOT / "OLYMPUS/League.swift").read_text()
rows = re.findall(r'Achievement \(id: "(\w+)",.*?points: (\d+),\s*picture: "(\w+)"', source)
assert len(rows) == 17
for name, points, picture in rows:
    # Harder ones have a brighter sky.
    sky = ["1c0a3c", "3a0f4a", "6a1244"] if int(points) < 50 else (["2a1460", "8a2c6c", "e0603c"] if int(points) < 100 else ["8a3a1c", "e09a30", "ffe08a"])
    im = Image.new("RGB", (64, 64)); gradient(im, sky); rays(im, 32, 32, "ffe8a0", 12, .25); glow(im, 32, 32, 34, "ffd070", .4)
    im = im.resize((1024, 1024), Image.NEAREST)
    art = Image.open(ASSETS / f"{picture}.imageset/{picture}.png").convert("RGB")
    k = 720 // art.width; art = art.resize((art.width * k, art.height * k), Image.NEAREST)
    # Game Center crops the image to a circle, so everything stays well inside one.
    size = art.width; mask = Image.new("L", (size, size), 0); ImageDraw.Draw(mask).ellipse((0, 0, size - 1, size - 1), fill=255)
    d = ImageDraw.Draw(im); c = 512
    for extra, color in ((56, "180c1c"), (44, "a8650f"), (30, "ffd24a"), (10, "180c1c")): r = size // 2 + extra; d.ellipse((c - r, c - r, c + r, c + r), fill=rgb(color))
    im.paste(art, (c - size // 2, c - size // 2), mask); im.save(out / f"{name}.png", optimize=True)

im = Image.new("RGB", (64, 64)); gradient(im, ["1c1440", "43205c", "8a2c4c", "d9603c"]); rays(im, 32, 32, "ffe8a0", 14, .28); glow(im, 32, 32, 32, "ffd890", .6)
im = im.resize((1024, 1024), Image.NEAREST)
shield = Image.open(ASSETS / "league_5.imageset/league_5.png").convert("RGBA").resize((32, 32), Image.NEAREST).resize((704, 704), Image.NEAREST)
im.paste(shield, (160, 160), shield); im.save(ROOT / "AppStore/leaderboard.png", optimize=True)
print(len(rows) + 1, "images")
