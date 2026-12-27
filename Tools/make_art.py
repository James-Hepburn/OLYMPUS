#!/usr/bin/env python3
"""Builds the game's artwork from the hand-drawn sprites in Tools/sprites.

Each 96x96 sprite is cut from its flat background, given an outline and shading,
enlarged by a whole number (so pixels stay square) and placed on a themed scene.
Also draws the app icon and the menu and board backdrops.

To add a card: put NAME.png in Tools/sprites, add a line to CARDS, run
    python3 Tools/make_art.py        (needs Pillow)
"""
import json, math, random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "OLYMPUS/Assets.xcassets"
SPRITES = Path(__file__).resolve().parent / "sprites"
N, BLOCK = 64, 3          # scene is 64x64 "pixels", each drawn 3x3 -> 192x192
SIZE = N * BLOCK

def rgb(h): return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))
def mix(a, b, t): return tuple(round(x + (y - x) * t) for x, y in zip(a, b))

BAYER = [[0,8,2,10],[12,4,14,6],[3,11,1,9],[15,7,13,5]]

# ---------------------------------------------------------------- scene parts

def gradient(im, colors, y0=0, y1=None):
    """Vertical bands of colour with ordered dithering between them."""
    w, h = im.size; y1 = y1 or h; px = im.load(); cs = [rgb(c) for c in colors]
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1) * (len(cs) - 1)
        for x in range(w):
            k = int(t); f = t - k
            px[x, y] = cs[min(len(cs)-1, k + (f > (BAYER[y%4][x%4] + .5) / 16))]

def glow(im, cx, cy, r, color, strength=.8):
    px = im.load(); c = rgb(color); w, h = im.size
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy) / r
            if d < 1:
                t = round((1 - d) * 4 + BAYER[y%4][x%4] / 16 - .5) / 4
                px[x, y] = mix(px[x, y], c, max(0, min(1, t)) * strength)

def rays(im, cx, cy, color, n=12, strength=.22):
    px = im.load(); c = rgb(color); w, h = im.size
    for y in range(h):
        for x in range(w):
            if math.sin(math.atan2(y - cy, x - cx) * n) > .25: px[x, y] = mix(px[x, y], c, strength)

def swirl(im, cx, cy, color, strength=.35, arms=3):
    px = im.load(); c = rgb(color); w, h = im.size
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy)
            if math.sin(math.atan2(y - cy, x - cx) * arms + d * .28) > .45: px[x, y] = mix(px[x, y], c, strength)

def stars(im, n, rnd, y1, color="fff4d0"):
    px = im.load()
    for _ in range(n):
        x, y = rnd.randrange(im.width), rnd.randrange(y1)
        px[x, y] = mix(px[x, y], rgb(color), rnd.choice([.4, .7, 1]))

def ridge(im, base, amp, color, rnd, step=9, top=None):
    """Jagged mountains, with a lit left edge."""
    px = im.load(); w, h = im.size; pts = []; x = -step
    while x < w + step * 2: pts.append((x, base - rnd.random() * amp)); x += step
    c, t = rgb(color), rgb(top) if top else None
    for x in range(w):
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            if ax <= x < bx:
                y0 = round(ay + (by - ay) * (x - ax) / (bx - ax))
                for y in range(max(0, y0), h): px[x, y] = t if t and y - y0 < 2 else c

def ground(im, y0, color, rnd, flecks=60):
    d = ImageDraw.Draw(im); w, h = im.size; c = rgb(color)
    d.rectangle([0, y0, w, h], fill=c); d.line([0, y0, w, y0], fill=mix(c, (255,255,255), .22))
    for _ in range(flecks):
        x, y = rnd.randrange(w), rnd.randrange(y0 + 1, h)
        d.line([x, y, x + rnd.randrange(1, 4), y], fill=mix(c, rnd.choice([(0,0,0), (255,255,255)]), .16))

def cloud(im, x, y, w, color):
    d = ImageDraw.Draw(im); c = rgb(color)
    d.rectangle([x, y, x + w, y + 2], fill=c)
    d.rectangle([x + w//5, y - 2, x + w*3//5, y], fill=c); d.rectangle([x + w//3, y - 4, x + w//2, y], fill=c)
    d.line([x, y + 3, x + w, y + 3], fill=mix(c, (0,0,40), .25))

def column(im, x, y0, y1, color, w=8, broken=False):
    d = ImageDraw.Draw(im); c = rgb(color); hi, lo = mix(c, (255,255,255), .25), mix(c, (0,0,0), .35)
    d.rectangle([x, y0, x + w - 1, y1], fill=c)
    for i in range(1, w, 3): d.line([x + i, y0, x + i, y1], fill=lo)
    d.line([x, y0, x, y1], fill=hi)
    if broken:
        for i in range(w): d.line([x + i, y0 - (i * 5) % 4, x + i, y0], fill=c)
    else: d.rectangle([x - 2, y0 - 3, x + w + 1, y0 - 1], fill=hi)
    d.rectangle([x - 2, y1 - 2, x + w + 1, y1], fill=hi)

def waves(im, y0, colors, foam="d8f4ff"):
    px = im.load(); w, h = im.size
    for k, c in enumerate(colors):
        for x in range(w):
            y = y0 + k * 7 + round(2 * math.sin(x / 5 + k * 2))
            for yy in range(y, h): px[x, yy] = rgb(c)
            if (x + k * 5) % 11 < 6 and y < h: px[x, y] = mix(rgb(c), rgb(foam), .8)

def flames(im, y0, colors, rnd, height=16):
    px = im.load(); w, h = im.size
    for k, c in enumerate(colors):
        phase = rnd.random() * 9
        for x in range(w):
            t = abs(math.sin(x / 4.3 + phase)) * .65 + abs(math.sin(x / 2.1 + phase * 2)) * .35
            for y in range(max(0, round(y0 + k * 5 - t * (height - k * 3))), h): px[x, y] = rgb(c)

def bricks(im, color, y1):
    d = ImageDraw.Draw(im); lo = mix(rgb(color), (0,0,0), .4)
    d.rectangle([0, 0, im.width, y1], fill=rgb(color))
    for r, y in enumerate(range(0, y1, 7)):
        d.line([0, y, im.width, y], fill=lo)
        for x in range(-6 + (r % 2) * 7, im.width, 14): d.line([x, y, x, y + 6], fill=lo)

# ---------------------------------------------------------------- scenes

def sky(im, r):        gradient(im, ["2f6fc4","6aaee8","bfe3f7","fbe9c0"]); cloud(im,2,16,22,"ffffff"); cloud(im,42,25,20,"ffffff"); cloud(im,-6,50,34,"f4f0ff"); cloud(im,36,56,36,"f4f0ff")
def storm(im, r):
    gradient(im, ["141b3a","26356b","4a5fa0","7f8fc4"]); glow(im,32,26,34,"cfe0ff",.6); cloud(im,-4,14,30,"39477c"); cloud(im,38,10,34,"39477c")
    d = ImageDraw.Draw(im); d.line([(54,14),(49,25),(54,27),(47,42)], fill=(255,240,150))
def sunrise(im, r):    gradient(im, ["3b5fb0","e58a4e","ffc861","fff0b0"]); rays(im,32,34,"fff6c8",10,.35); glow(im,32,34,24,"fffbe0",.8); ground(im,54,"6d8a3a",r)
def temple(im, r):     gradient(im, ["5a4a9c","a56fb5","f0a98c","ffdca0"]); [column(im,x,10,54,"d9cdbd") for x in (2,54)]; ground(im,54,"9c8a78",r)
def sea(im, r):        gradient(im, ["1d3f7a","3f86bf","9fd8e6"],0,40); waves(im,34,["2c7cb8","205f9c","17467c","10305c"])
def nightsea(im, r):   gradient(im, ["0e1236","2a2a66","6a4a8c"],0,42); stars(im,40,r,34); glow(im,50,11,11,"fff2c4",1); waves(im,40,["23407c","1a2f62","111f48"])
def underworld(im, r): gradient(im, ["12060f","2e0a22","6b1230","b02a2a"]); ridge(im,40,16,"1d0a18",r,7,"4a1530"); flames(im,60,["7a1a2c","d0452a","f59a3a"],r,14)
def graveyard(im, r):
    gradient(im, ["0b1a1f","17343a","2f5f52"]); glow(im,14,12,9,"d8f0c8",1); ground(im,50,"1f2a20",r)
    d = ImageDraw.Draw(im)
    for x, h in ((3,14),(52,17)): d.rectangle([x,50-h,x+8,50],fill=(86,98,96)); d.rectangle([x+1,49-h,x+7,50-h],fill=(86,98,96)); d.line([x,50-h,x,50],fill=(130,145,140))
def battlefield(im, r):gradient(im, ["3a0f1c","8a2424","d9642e","f7b25a"]); glow(im,32,38,26,"ffe0a0",.6); ridge(im,48,12,"4c1a20",r,8); ground(im,52,"5e3524",r)
def aegean(im, r):     gradient(im, ["2b6fb0","7fc0dc","f6e3b0"]); ridge(im,44,10,"7a86a8",r,10,"a9b4cc"); ground(im,50,"c69a5c",r)
def cave(im, r):       gradient(im, ["17121f","2b2136","4a3850"]); glow(im,32,34,30,"e08a3c",.5); ridge(im,60,8,"1a1420",r,6,"3a2c40"); [ImageDraw.Draw(im).polygon([(x,0),(x+6,0),(x+3,r.randrange(8,18))],fill=(18,13,24)) for x in range(0,64,8)]
def labyrinth(im, r):  bricks(im,"6d4a34",52); glow(im,32,28,30,"ffb050",.45); ground(im,52,"3c281e",r)
def ruins(im, r):      gradient(im, ["1c2b3a","3a5560","8aa07a","d8c888"]); glow(im,32,34,34,"f4e8a8",.75); column(im,3,20,56,"9aa090",9,True); column(im,52,30,56,"9aa090",9,True); ground(im,55,"4c5a3c",r)
def swamp(im, r):      gradient(im, ["10231f","1f4a3c","5a8a4a","b8c060"]); ridge(im,44,14,"173026",r,6); waves(im,46,["2c5a44","1f4436","152f28"],"a8d890")
def witchcraft(im, r): gradient(im, ["1a0a2e","3a1460","7a2a8c"]); swirl(im,32,32,"d65cff",.3); glow(im,32,34,24,"8cffb0",.45); stars(im,24,r,64,"d8ffd8")
def oracle(im, r):     gradient(im, ["0c1038","2a1c6a","5a34a0"]); swirl(im,32,30,"7fb8ff",.3,4); glow(im,32,30,28,"bfe0ff",.6); stars(im,40,r,64)
def curse(im, r):      gradient(im, ["2a0820","5e1240","a02a58"]); swirl(im,32,32,"ff7ab0",.28,5); glow(im,32,32,26,"ffc0dc",.4)
def firelight(im, r):  gradient(im, ["1a0a14","4a1420","a83a1c","f08a2c"]); glow(im,22,18,26,"ffd060",.75); flames(im,62,["8c2418","e0641e","ffc040"],r,14)
def holy(im, r):       gradient(im, ["6a4a1c","c8923a","ffe08a","fff6d0"]); rays(im,32,22,"ffffff",12,.35); glow(im,32,22,20,"ffffff",.8)
def bolt(im, r):       gradient(im, ["0c1030","1f2a6a","3f4fb0"]); rays(im,32,32,"8fa8ff",9,.25); glow(im,32,32,30,"dfe8ff",.75)
def sparta(im, r):     gradient(im, ["3c0a10","7a141a","b02a24"]); rays(im,32,32,"f0a040",8,.22); glow(im,32,32,30,"ffb850",.5)
def mountain(im, r):   gradient(im, ["2a3560","7a6a9c","e8a878","ffdca0"]); ridge(im,42,22,"5a5278",r,14,"8a80a8"); ground(im,54,"6e4a34",r)
def troy(im, r):
    gradient(im, ["101634","2a2c5c","6a4470","d07a5a"]); stars(im,30,r,30); d = ImageDraw.Draw(im); c=(58,40,58)
    d.rectangle([0,34,64,54],fill=c); [d.rectangle([x,30,x+4,34],fill=c) for x in range(0,64,8)]
    for x in (1,53): d.rectangle([x,22,x+9,54],fill=(74,50,68)); d.rectangle([x+3,30,x+5,34],fill=(255,190,90))
    ground(im,54,"54382c",r)
def farm(im, r):       gradient(im, ["5aa0d8","a8d8f0","f4f0c8"]); ridge(im,42,6,"7ab05a",r,12,"98c870"); ground(im,50,"8a5a3a",r); cloud(im,38,12,18,"ffffff")

def snow(im, r):       gradient(im, ["4a6a9c","9cc0e0","e8f4ff"]); ridge(im,42,20,"7a92b8",r,12,"ffffff"); ground(im,50,"dfeaf6",r); stars(im,50,r,50,"ffffff")

CARDS = {
    "zeus": storm, "poseidon": sea, "ares": battlefield, "athena": temple, "hades": underworld, "apollo": sunrise,
    "achilles": aegean, "odysseus": nightsea, "heracles": temple, "perseus": ruins, "leonidas": battlefield, "medea": witchcraft,
    "minotaur": labyrinth, "cerberus": underworld, "medusa": ruins, "hydra": swamp, "hydra_head": swamp, "cyclops": cave, "harpy": storm,
    "soldier": troy, "pig": farm,
    "spell_bolt": bolt, "spell_tide": nightsea, "spell_trojan": troy, "spell_oracle": oracle, "spell_fire": firelight,
    "spell_shield": sparta, "spell_circe": curse, "spell_sisyphus": mountain, "spell_necromancy": graveyard, "spell_blessing": holy,
    # Drawn by draw_sprites.py
    "hermes": sky, "artemis": nightsea, "hephaestus": firelight, "dionysus": farm, "hera": temple, "aphrodite": sea,
    "atalanta": mountain, "theseus": labyrinth, "orpheus": underworld, "jason": aegean, "hector": troy, "ajax": battlefield,
    "pegasus": sky, "centaur": farm, "griffin": mountain, "sphinx": sunrise, "chimera": firelight, "echidna": cave,
    "shade": graveyard, "charon": underworld, "spell_styx": witchcraft, "fury": storm, "persephone": ruins, "thanatos": graveyard,
    "siren": nightsea, "triton": sea, "spell_whirlpool": storm, "scylla": nightsea, "charybdis": storm, "cetus": sea,
    "nemean_lion": cave, "spell_lair": swamp, "hind": sunrise, "boar": snow, "spell_alpheus": sky, "birds": swamp,
    "bull": aegean, "mares": battlefield, "hippolyta": temple, "geryon": sparta, "spell_apple": holy, "spell_leash": underworld, "spell_filth": farm,
}

# These stand on the ground and get a shadow.
GROUNDED = {"ares", "athena", "hades", "apollo", "heracles", "minotaur", "cerberus", "cyclops", "soldier", "pig", "spell_trojan",
            "artemis", "hephaestus", "dionysus", "hera", "atalanta", "theseus", "orpheus", "jason", "hector", "ajax", "centaur", "griffin",
            "chimera", "persephone", "nemean_lion", "hind", "boar", "bull", "mares", "hippolyta", "geryon"}

# ---------------------------------------------------------------- sprites

def cut_out(im):
    im = im.convert("RGBA"); bg = im.getpixel((0, 0)); px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y] == bg: px[x, y] = (0, 0, 0, 0)
    return im

# The harpy was only a pair of wings. This is the rest of her.
HARPY = """
....hhhhhh....
...hhhhhhhh...
..hhhhsshhhh..
..hhsssssshh..
..hhsesseshh..
..hhsssssshh..
..hhhssss.hh..
..hh..ss..hh..
...ssssssss...
..ssffffffss..
..s.ffFFff.s..
....fFffFf....
....ffFFff....
...ffFffFff...
...fFffffFf...
....ffFFff....
....ff..ff....
.....y..y.....
.....y..y.....
....yyyyyy....
...y.y..y.y...
"""
def harpy(im):
    key = {"h":"5a2438","s":"f2b890","e":"30101c","f":"9c5a3c","F":"c88a54","y":"f0b030"}
    rows = HARPY.strip("\n").split("\n"); px = im.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".": px[48 - 7 + x, 34 + y] = rgb(key[ch]) + (255,)
    return im

def recolor(im, tint, lift=1.0):
    """Turns greys into shades of `tint`; leaves real colours alone."""
    px = im.load(); t = rgb(tint)
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a and max(r, g, b) - min(r, g, b) < 24 and max(r, g, b) > 40:
                k = r / 160 * lift; px[x, y] = tuple(min(255, round(c * k)) for c in t) + (a,)
    return im

FIX = {"harpy": harpy, "hydra": lambda im: recolor(im, "4fae5a"), "hydra_head": lambda im: recolor(im, "4fae5a")}

def shade(im):
    """Light from the top left: a lit edge, a shaded edge, and a dark outline."""
    w, h = im.size; src = im.load(); out = Image.new("RGBA", (w, h)); dst = out.load()
    solid = lambda x, y: 0 <= x < w and 0 <= y < h and src[x, y][3] > 0
    dark = lambda x, y: solid(x, y) and max(src[x, y][:3]) < 45
    inner = lambda x, y: solid(x, y) and not dark(x, y)
    for y in range(h):
        for x in range(w):
            if inner(x, y):
                c = src[x, y][:3]
                if not inner(x+1, y) or not inner(x, y+1): c = mix(c, (30, 8, 50), .28)
                elif not inner(x+2, y) or not inner(x, y+2): c = mix(c, (30, 8, 50), .13)
                elif not inner(x-1, y) or not inner(x, y-1): c = mix(c, (255, 250, 225), .30)
                dst[x, y] = c + (255,)
            elif solid(x, y): dst[x, y] = (24, 12, 28, 255)
            elif any(inner(x+a, y+b) for a, b in ((1,0),(-1,0),(0,1),(0,-1))): dst[x, y] = (24, 12, 28, 255)
    return out

def save_set(name, im):
    d = ASSETS / f"{name}.imageset"; d.mkdir(exist_ok=True); im.save(d / f"{name}.png", optimize=True)
    (d / "Contents.json").write_text(json.dumps({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
        "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

def card(name, scene):
    im = Image.new("RGB", (N, N)); scene(im, random.Random(name))
    im = im.resize((SIZE, SIZE), 0).convert("RGBA")
    raw = cut_out(Image.open(SPRITES / f"{name}.png"))
    sp = shade(FIX.get(name, lambda i: i)(raw)); cut = sp.getbbox(); sp = sp.crop(cut)
    # Cards crop the art to 4:3, so keep the figure inside roughly the middle 144 rows.
    k = max(1, int(min(146 / sp.height, 176 / sp.width)))
    if name == "zeus": k = 2                                  # he runs off the bottom edge
    sp = sp.resize((sp.width * k, sp.height * k), 0)
    x, y = (SIZE - sp.width) // 2, (SIZE - sp.height) // 2
    if name == "zeus": y = SIZE - sp.height
    elif name in GROUNDED:
        lay = Image.new("RGBA", im.size); fy, r = y + sp.height, sp.width * 2 // 5
        ImageDraw.Draw(lay).ellipse([SIZE//2 - r, fy - 7, SIZE//2 + r, fy + 5], fill=(10, 4, 16, 95))
        im.alpha_composite(lay)
    im.alpha_composite(sp, (x, y)); save_set(name, im.convert("RGB"))

# ---------------------------------------------------------------- backdrops and icon

def temple_front(im, cx, base, w, color, lit):
    d = ImageDraw.Draw(im); c, l = rgb(color), rgb(lit); h = w * 2 // 5
    d.rectangle([cx - w//2 - 2, base - 2, cx + w//2 + 2, base], fill=c)
    d.rectangle([cx - w//2, base - h, cx + w//2, base - 2], fill=mix(l, (90,30,20), .35))
    for i in range(6):
        x = cx - w//2 + round(i * (w - 3) / 5); d.rectangle([x, base - h, x + 2, base - 2], fill=c); d.line([x, base-h, x, base-2], fill=l)
    d.rectangle([cx - w//2 - 1, base - h - 2, cx + w//2 + 1, base - h], fill=c)
    d.polygon([(cx - w//2 - 1, base - h - 3), (cx + w//2 + 1, base - h - 3), (cx, base - h - 3 - w//5)], fill=c)
    d.line([(cx - w//2 - 1, base - h - 3), (cx, base - h - 3 - w//5)], fill=l)

def menu():
    r = random.Random(7); im = Image.new("RGB", (160, 346))
    gradient(im, ["0b0a22","1c1440","43205c","8a2c4c","d9603c","f8b060"], 0, 250); stars(im, 130, r, 150)
    glow(im, 80, 205, 80, "ffd890", .55)
    ridge(im, 236, 26, "5a2a54", r, 16, "8a4668")
    d = ImageDraw.Draw(im); m = [(6,290),(40,238),(52,226),(60,212),(100,212),(110,228),(122,240),(158,290)]
    d.polygon(m, fill=rgb("3a1c46")); d.line(m[:4], fill=rgb("a05a6c"), width=2)
    temple_front(im, 80, 212, 38, "d8b48c", "fff0c0")
    for x, y, w in ((-10,246,60),(98,252,70),(30,262,64),(-20,272,80),(90,278,90)): cloud(im, x, y, w, "7a3c62")
    gradient(im, ["2a1238","160a22","0c0614"], 280, 346)
    ridge(im, 296, 14, "160a22", r, 11)
    save_set("menu_bg", im.resize((640, 1384), 0))

def board():
    r = random.Random(3); im = Image.new("RGB", (160, 346))
    gradient(im, ["1a0a1c","3a1226","5c1c2c"], 0, 120); stars(im, 30, r, 40)
    ridge(im, 118, 18, "260c1e", r, 13); gradient(im, ["2c1a2c","221830","161226"], 120, 346)
    px = im.load(); d = ImageDraw.Draw(im)                    # marble floor in perspective
    y, step = 120, 4.0
    while y < 346: d.line([0, round(y), 160, round(y)], fill=rgb("3c2a44")); y += step; step *= 1.32
    for k in range(-14, 15): d.line([80 + k * 9, 120, 80 + k * 34, 346], fill=rgb("3c2a44"))
    for x in (4, 142): column(im, x, 24, 150, "4c3448", 13)
    save_set("board_bg", im.resize((640, 1384), 0))

def floor(im, y0, color, line):
    """A tiled floor in perspective."""
    d = ImageDraw.Draw(im); gradient(im, color, y0, 346); y, step = y0, 4.0
    while y < 346: d.line([0, round(y), 160, round(y)], fill=rgb(line)); y += step; step *= 1.32
    for k in range(-14, 15): d.line([80 + k * 9, y0, 80 + k * 34, 346], fill=rgb(line))

def marble():
    """Marble Hall: moonlit colonnade over a pale blue floor."""
    r = random.Random(5); im = Image.new("RGB", (160, 346)); gradient(im, ["0e1a30","1c3450","34566e"], 0, 124); stars(im, 40, r, 60)
    glow(im, 80, 40, 34, "cfe4ff", .55); ridge(im, 122, 14, "14283c", r, 11, "2a4a62")
    floor(im, 120, ["38505f","2a3e50","1a2838"], "4c6878")
    for x, y0, y1, w in ((34, 52, 128, 8), (118, 52, 128, 8), (2, 14, 160, 16), (142, 14, 160, 16)): column(im, x, y0, y1, "7c93a4", w)
    save_set("board_marble", im.resize((640, 1384), 0))

def summit():
    """Summit of Olympus: a golden temple above a sea of clouds."""
    r = random.Random(9); im = Image.new("RGB", (160, 346)); gradient(im, ["1a1240","4a2464","8c3c5c","c8703c"], 0, 130); stars(im, 60, r, 60)
    rays(im, 80, 104, "ffd890", 14, .16); glow(im, 80, 104, 60, "ffd080", .5); temple_front(im, 80, 122, 64, "8a5428", "f4c468")
    gradient(im, ["5c3050","3c2248","20143a"], 122, 346)
    for i in range(46):
        y = 122 + int((i / 46) ** 1.3 * 220); w = 26 + i; c = mix(rgb("a86a6a"), rgb("2c1c48"), min(1, i / 34))
        cloud(im, r.randrange(-20, 160), y, w, "%02x%02x%02x" % c)
    save_set("board_summit", im.resize((640, 1384), 0))

def garden():
    """Golden Garden: the Hesperides' orchard at dusk."""
    r = random.Random(12); im = Image.new("RGB", (160, 346)); gradient(im, ["0c1a34","1c3a54","3a6a64","a89a5a"], 0, 126); stars(im, 50, r, 60)
    ridge(im, 124, 16, "143428", r, 9, "2a5a40"); gradient(im, ["1e4630","16342a","0e2020"], 124, 346); d = ImageDraw.Draw(im)
    for _ in range(420):
        x, y = r.randrange(160), r.randrange(126, 346); d.line([x, y, x, y - 2], fill=rgb(r.choice(["28583a","1a3c2c","32683e"])))
    for cx, base, s in ((14, 176, 1.25), (146, 176, 1.25), (46, 136, .6), (116, 136, .6)):
        w = 26 * s; d.rectangle([cx - 3*s, base - 60*s, cx + 3*s, base], fill=rgb("3c2618")); top = base - 78 * s
        for dx, dy, q in ((-.5,.3,.8),(.5,.3,.8),(0,-.2,1),(0,.4,.9)): d.ellipse([cx+dx*w-q*w*.7, top+dy*w-q*w*.6, cx+dx*w+q*w*.7, top+dy*w+q*w*.6], fill=rgb("1e4a30"))
        for _ in range(int(40 * s)):
            x, y = cx + r.uniform(-w, w), top + r.uniform(-w*.6, w*.9)
            if 0 <= x < 160 and im.getpixel((int(x), int(y))) == rgb("1e4a30"): d.rectangle([x, y, x + 1, y + 1], fill=rgb(r.choice(["2e6a40","ffd24a","2e6a40"])))
    save_set("board_garden", im.resize((640, 1384), 0))

def labours_map():
    """The road through the Labours: hills, swamp, snow, plains, sea, war, the garden at night, the underworld."""
    r = random.Random(21); W, H = 160, 640; im = Image.new("RGB", (W, H))
    lands = [("3c6a3a","2e5434","tree"),("1f4a3c","173a30","reed"),("4c7a40","3a6236","tree"),("8ea6c4","6c86aa","snow"),("8a7434","6e5a2c","wheat"),("24503e","1a3c32","reed"),
             ("2a6a9c","1f5484","wave"),("7a4428","5a2e20","rock"),("6a5a30","4e4426","rock"),("7a3a2c","5a2630","rock"),("1c3a4c","142a40","tree"),("3a1024","1a0a18","fire")]
    step = H / 12; gradient(im, [c for a, b, _ in lands for c in (a, b)], 0, H); d = ImageDraw.Draw(im)
    for i, (a, b, kind) in enumerate(lands):
        y0, y1 = int(i * step), int((i + 1) * step)
        if i: ridge(im, y0 + 5, 9, mix_hex(a, "000000", .18), r, 9, mix_hex(a, "ffffff", .18)); gradient(im, [a, b], y0 + 5, y1)
        for _ in range(34):
            x, y = r.randrange(2, W - 6), r.randrange(y0 + 10, y1); lo, hi = mix_hex(b, "000000", .25), mix_hex(a, "ffffff", .25)
            if kind == "tree": d.polygon([(x, y), (x + 6, y), (x + 3, y - 8)], fill=rgb(lo)); d.line([x + 3, y - 8, x + 1, y - 2], fill=rgb(hi))
            elif kind == "snow": d.polygon([(x, y), (x + 6, y), (x + 3, y - 8)], fill=rgb("3c5878")); d.line([x + 3, y - 8, x + 1, y - 3], fill=rgb("ffffff"))
            elif kind in ("reed", "wheat"): [d.line([x + k * 2, y, x + k * 2, y - 3 - k % 2], fill=rgb(hi)) for k in range(3)]
            elif kind == "wave": d.line([x, y, x + 3, y - 1, x + 6, y], fill=rgb(hi))
            elif kind == "rock": d.polygon([(x, y), (x + 2, y - 4), (x + 5, y - 3), (x + 7, y)], fill=rgb(lo)); d.line([x + 2, y - 4, x + 5, y - 3], fill=rgb(hi))
            else: d.polygon([(x, y), (x + 4, y), (x + 2, y - 7)], fill=rgb(r.choice(["b02a2a","d0452a","f59a3a"])))
    save_set("labours_map", im.resize((640, 2560), 0))

def underworld_board():
    """Underworld: the Styx under a violet glow."""
    r = random.Random(31); im = Image.new("RGB", (160, 346)); gradient(im, ["08040f","1a0a2c","38124a"], 0, 126); glow(im, 80, 112, 62, "a040d8", .5)
    d = ImageDraw.Draw(im)
    for x in range(-6, 160, 11):
        w, h = r.randrange(8, 14), r.randrange(14, 52); d.polygon([(x, 0), (x + w, 0), (x + w // 2, h)], fill=rgb("0c0616")); d.line([x, 0, x + w // 2, h], fill=rgb("2c1440"))
    ridge(im, 126, 16, "0e0618", r, 9, "3c1858"); gradient(im, ["180c28","120820","0a0514"], 126, 346)
    d.polygon([(74, 126), (86, 126), (120, 190), (60, 260), (110, 346), (10, 346), (28, 262), (92, 190)], fill=rgb("2a7a6a"))
    for _ in range(90):
        x, y = r.randrange(160), r.randrange(130, 346)
        if im.getpixel((x, y)) == rgb("2a7a6a"): d.line([x, y, x + r.randrange(3, 8), y], fill=rgb(r.choice(["48b89a","1e5c52"])))
    for x, y in ((14, 150), (140, 164), (128, 232), (150, 300)): d.rectangle([x, y - 12, x + 1, y], fill=rgb("3c2a4c")); glow(im, x, y - 14, 9, "c060ff", .9)
    save_set("board_underworld", im.resize((640, 1384), 0))

def sea_board():
    """Sunken Temple: ruins on the sea floor, lit from above."""
    r = random.Random(32); im = Image.new("RGB", (160, 346)); gradient(im, ["2c8ca8","1c6488","123f68"], 0, 130); rays(im, 80, -30, "b8f4ff", 16, .16)
    temple_front(im, 80, 130, 56, "2c6a80", "68b4bc"); ridge(im, 132, 10, "123a54", r, 8, "2a6478"); gradient(im, ["1c5468","143c54","0c2438"], 132, 346)
    d = ImageDraw.Draw(im)
    for x, y0, y1, broken in ((8, 60, 176, True), (138, 34, 176, False)): column(im, x, y0, y1, "4c8c98", 13, broken)
    for _ in range(26):
        x, y, h = r.randrange(160), r.randrange(180, 346), r.randrange(8, 20)
        for k in range(h): d.point([x + round(math.sin(k * .7)), y - k], fill=rgb("2c7a64"))
    for _ in range(40): x, y = r.randrange(158), r.randrange(330); d.rectangle([x, y, x + r.randrange(2), y + 1], fill=rgb("7cc8d8"))
    save_set("board_sea", im.resize((640, 1384), 0))

def golden_board():
    """Golden Age: a city of gold at sunrise."""
    r = random.Random(33); im = Image.new("RGB", (160, 346)); gradient(im, ["5a2c2c","a85c2c","e8a840","ffe08a"], 0, 126); rays(im, 80, 120, "fff0b0", 14, .2); glow(im, 80, 120, 50, "fff4c0", .6)
    for cx, w in ((30, 34), (130, 34), (80, 52)): temple_front(im, cx, 126, w, "9c5a20", "f8d060")
    floor(im, 126, ["6e4424","4e2e1c","2e1a14"], "8c5c30")
    for x in (2, 144): column(im, x, 14, 164, "b07c34", 14)
    save_set("board_golden", im.resize((640, 1384), 0))

def leagues():
    """Six shields, 32x32 pixels."""
    looks = [("a8683c","6c3c20","e0a070"),("a8b4c4","64708a","eef4ff"),("f0b830","a86c14","fff0a0"),("c0342c","701820","ffd24a"),("7a3cb8","421c70","e0b0ff"),("fff4d8","d8a030","ffffff")]
    for i, (face, dark, light) in enumerate(looks):
        im = Image.new("RGBA", (32, 32)); d = ImageDraw.Draw(im); shape = [(4, 4), (27, 4), (27, 16), (23, 23), (16, 29), (15, 29), (8, 23), (4, 16)]
        if i >= 4:
            for s in (-1, 1): d.polygon([(15.5 + s * 11, 8), (15.5 + s * 15, 5), (15.5 + s * 15, 14), (15.5 + s * 11, 20)], fill=rgb("ffd24a") + (255,), outline=rgb("180c1c") + (255,))
        d.polygon(shape, fill=rgb(dark) + (255,), outline=rgb("180c1c") + (255,)); d.polygon([(7, 7), (24, 7), (24, 15), (21, 21), (16, 25), (15, 25), (10, 21), (7, 15)], fill=rgb(face) + (255,)); d.line([7, 7, 24, 7], fill=rgb(light) + (255,)); d.line([7, 7, 7, 15], fill=rgb(light) + (255,))
        ink = rgb("d87c10" if i == 5 else light) + (255,)
        if i < 3:
            for k in range(i + 1): y = 11 + k * 4 + (2 - i) * 2; d.line([(11, y + 2), (15, y), (16, y), (20, y + 2)], fill=ink, width=2)
        else: d.polygon([(18, 9), (11, 17), (15, 17), (13, 23), (20, 14), (16, 14), (19, 9)], fill=ink)
        save_set(f"league_{i}", im.resize((320, 320), 0))

def boat_emblem(d, c): d.polygon([(10, 26), (23, 26), (21, 30), (12, 30)], fill=c); d.line([16, 17, 16, 26], fill=c); d.rectangle([13, 18, 16, 22], fill=rgb("48b89a"))
def trident_emblem(d, c): d.line([16, 18, 16, 33], fill=c); d.line([12, 18, 12, 22], fill=c); d.line([20, 18, 20, 22], fill=c); d.line([12, 23, 20, 23], fill=c); d.line([15, 18, 17, 18], fill=c)
def sun_emblem(d, c):
    d.ellipse([12, 21, 21, 30], fill=c)
    for k in range(8): a = k * math.pi / 4; d.line([16.5 + math.cos(a) * 6, 25.5 + math.sin(a) * 6, 16.5 + math.cos(a) * 8, 25.5 + math.sin(a) * 8], fill=c)

def mix_hex(a, b, t): return "%02x%02x%02x" % mix(rgb(a), rgb(b), t)

def back(name, base, dark, trim, emblem):
    """A card back, 34x51 pixels."""
    im = Image.new("RGB", (34, 51), rgb(base)); d = ImageDraw.Draw(im)
    for y in range(51):
        for x in range(34):
            if (x + y) % 6 == 0 or (x - y) % 6 == 0: im.putpixel((x, y), rgb(dark))
    d.rectangle([0, 0, 33, 50], outline=rgb(dark)); d.rectangle([1, 1, 32, 49], outline=rgb(trim)); d.rectangle([3, 3, 30, 47], outline=mix(rgb(trim), rgb(base), .5))
    for x, y in ((3, 3), (30, 3), (3, 47), (30, 47)): d.rectangle([x - 1, y - 1, x + 1, y + 1], fill=rgb(trim))
    d.ellipse([7, 15, 26, 35], fill=rgb(dark), outline=rgb(trim)); emblem(d, rgb(trim)); save_set(name, im.resize((340, 510), 0))

def bolt_emblem(d, c): d.polygon([(18, 18), (12, 26), (16, 26), (14, 32), (21, 23), (17, 23), (20, 18)], fill=c)
def lion_emblem(d, c):
    d.ellipse([10, 18, 23, 32], fill=rgb("a8551c")); d.ellipse([12, 20, 21, 30], fill=c)
    d.point([(14, 24), (19, 24)], fill=rgb("2c0e0e")); d.rectangle([16, 27, 17, 27], fill=rgb("2c0e0e")); d.line([15, 29, 18, 29], fill=rgb("a8551c"))
    d.point([(11, 18), (22, 18), (12, 18), (21, 18)], fill=c)

def laurel_emblem(d, c):
    """Two leafy branches, open at the top."""
    for s in (-1, 1):
        for deg in range(12, 150, 8):
            a = math.radians(deg); d.point((round(16.5 + s * math.sin(a) * 6), round(25 + math.cos(a) * 6)), fill=c)
        for deg in (30, 62, 94, 126):
            a = math.radians(deg)
            for rad in (4.6, 7.4):
                x, y = round(16.5 + s * math.sin(a + .12) * rad), round(25 + math.cos(a + .12) * rad)
                d.line([x, y, x, y - 1], fill=c)

def icon():
    """A gold laurel around Zeus's bolt. 64x64 pixels, drawn at 16x."""
    def art(bg):
        im = Image.new("RGBA", (N, N))
        if bg:
            b = Image.new("RGB", (N, N)); gradient(b, ["1c0a3c","3a0f4a","6a1244","8c1a38"]); rays(b, 32, 31, "d8406a", 10, .2); glow(b, 32, 31, 21, "ff9a5a", .55)
            im = b.convert("RGBA")
        lay = Image.new("RGBA", (N, N)); d = ImageDraw.Draw(lay)
        for side in (-1, 1):
            for i in range(8):
                a = math.radians(105 + i * 18.5); cx, cy = 32 + side * -math.cos(a) * 24, 31 + math.sin(a) * 23
                t = a + math.pi / 2
                for lean, col in ((-.75, "ffd24a"), (.75, "e09a20")):
                    ex, ey = math.cos(t + lean), math.sin(t + lean)
                    for s in range(6):
                        w = [1, 2, 2, 2, 1, 0][s]; x, y = cx + side * -ex * s, cy + ey * s
                        d.rectangle([round(x) - w//2, round(y) - w//2, round(x) - w//2 + w, round(y) - w//2 + w], fill=rgb(col) + (255,))
        d.polygon([(35,16),(23,33),(30,33),(27,46),(42,28),(35,28),(40,16)], fill=rgb("fff3a0") + (255,))
        d.polygon([(37,28),(42,28),(27,46),(30,38)], fill=rgb("ffc530") + (255,))
        px, out = lay.load(), Image.new("RGBA", (N, N)); o = out.load()
        for y in range(N):
            for x in range(N):
                if px[x, y][3]: o[x, y] = px[x, y]
                elif any(0 <= x+a < N and 0 <= y+b < N and px[x+a, y+b][3] for a in (-1,0,1) for b in (-1,0,1)): o[x, y] = (44, 10, 40, 255)
        im.alpha_composite(out); return im.resize((1024, 1024), 0)
    d = ASSETS / "AppIcon.appiconset"
    art(True).convert("RGB").save(d / "AppIcon.png", optimize=True)
    art(False).save(d / "AppIcon-Dark.png", optimize=True)
    g = art(False); a = g.getchannel("A"); l = g.convert("L"); Image.merge("RGBA", (l, l, l, a)).save(d / "AppIcon-Tinted.png", optimize=True)
    def entry(f, look=None):
        e = {"filename": f, "idiom": "universal", "platform": "ios", "size": "1024x1024"}
        if look: e["appearances"] = [{"appearance": "luminosity", "value": look}]
        return e
    (d / "Contents.json").write_text(json.dumps({"images": [entry("AppIcon.png"), entry("AppIcon-Dark.png", "dark"), entry("AppIcon-Tinted.png", "tinted")],
        "info": {"author": "xcode", "version": 1}}, indent=2) + "\n")

if __name__ == "__main__":
    for name, scene in CARDS.items(): card(name, scene)
    menu(); board(); marble(); summit(); garden(); labours_map(); icon()
    back("back_classic", "4a1a5c", "2c0e3c", "d8a040", bolt_emblem); back("back_laurel", "1c5a44", "0e3428", "ffd24a", laurel_emblem); back("back_nemea", "8a3a1c", "4c1c10", "f0c060", lion_emblem)
    underworld_board(); sea_board(); golden_board(); leagues()
    back("back_underworld", "2a1040", "12061e", "c060ff", boat_emblem); back("back_sea", "14607c", "0a3450", "8cf0e4", trident_emblem); back("back_golden", "c8963c", "8a5a1c", "fff4d0", sun_emblem)
