#!/usr/bin/env python3
"""Puts a headline over raw game screens. Used by make_screenshots.sh.

    python3 Tools/frame_screenshots.py <exported attachments folder> <iphone|ipad>      needs Pillow (made with 10.4.0)
"""
import json
import pathlib
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SIZES = {"iphone": (1206, 2622), "ipad": (2064, 2752)}
HEADLINES = {
    "1 battle": "Lead the gods\ninto battle",
    "2 spell": "Turn your enemies\ninto pigs",
    "3 labours": "Face the\nTwelve Labours",
    "4 cards": "Earn 70 cards\nby playing",
    "5 deck": "Build your\nown deck",
    "6 leagues": "Climb six\nonline leagues",
    "7 guide": "Learn to play\nin four turns",
    "8 win": "Claim victory\non Olympus",
}

root = pathlib.Path(__file__).resolve().parent.parent
folder, device = pathlib.Path(sys.argv[1]), sys.argv[2]
W, H = SIZES[device]
unit = W / (1206 if device == "iphone" else 1500)
out = root / "AppStore/screenshots"
out.mkdir(parents=True, exist_ok=True)


def background():
    """The menu's sky, enlarged by a whole number so its pixels stay square."""
    sky = Image.open(root / "OLYMPUS/Assets.xcassets/menu_bg.imageset/menu_bg.png").convert("RGB")
    sky = sky.resize((160, 346), Image.NEAREST)
    k = -(-max(W / 160, H / 346) // 1)
    sky = sky.resize((round(160 * k), round(346 * k)), Image.NEAREST)
    x = (sky.width - W) // 2
    return sky.crop((x, 0, x + W, H))


found = {}
for test in json.loads((folder / "manifest.json").read_text()):
    for item in test["attachments"]:
        name = item["suggestedHumanReadableName"].split("_")[0]
        if name in HEADLINES:
            found[name] = folder / item["exportedFileName"]
assert set(found) == set(HEADLINES), f"missing: {set(HEADLINES) - set(found)}"

for name, text in HEADLINES.items():
    image, shot = background(), Image.open(found[name]).convert("RGB")
    assert shot.size == (W, H), f"{name} is {shot.size}, expected {(W, H)}"
    font = ImageFont.truetype("/System/Library/Fonts/NewYork.ttf", round(88 * unit))
    font.set_variation_by_axes([{b"Weight": 800, b"Optical Size": 60}.get(a["name"], a["default"]) for a in font.get_variation_axes()])
    draw = ImageDraw.Draw(image)
    header = round(H * 0.155)
    for offset, color in ((5 * unit, (0xB0, 0x10, 0x30)), (0, (0xFF, 0xE5, 0x8A))):
        draw.multiline_text((W / 2 + offset, header / 2 + 26 * unit + offset), text, font=font, fill=color, anchor="mm", align="center", spacing=14 * unit)

    height = H - header - round(70 * unit)
    width = round(shot.width * height / shot.height)
    shot = shot.resize((width, height), Image.LANCZOS)
    radius, line = round((96 if device == "iphone" else 44) * unit), round(7 * unit)
    x, y = (W - width) // 2, header + round(20 * unit)
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rounded_rectangle((x, y + 18 * unit, x + width, y + height + 18 * unit), radius, fill=150)
    image.paste((0x08, 0x04, 0x14), (0, 0), shadow.filter(ImageFilter.GaussianBlur(28 * unit)))
    ImageDraw.Draw(image).rounded_rectangle((x - line, y - line, x + width + line, y + height + line), radius + line, fill=(0xF0, 0xA9, 0x2E))
    mask = Image.new("L", (width * 2, height * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, width * 2 - 1, height * 2 - 1), radius * 2, fill=255)
    image.paste(shot, (x, y), mask.resize((width, height), Image.LANCZOS))
    image.save(out / f"{device}_{name.replace(' ', '_')}.png", optimize=True)
print(f"{len(HEADLINES)} {device} pictures in {out}")
