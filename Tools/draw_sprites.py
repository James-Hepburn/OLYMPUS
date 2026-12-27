#!/usr/bin/env python3
"""Draws the sprites for the cards added in 4.0 into Tools/sprites.

Each figure is built from parts. Every part gets its own black outline, like the
hand-drawn originals. make_art.py then adds shading and scenery.

    python3 Tools/draw_sprites.py && python3 Tools/make_art.py      needs Pillow (made with 10.4.0)
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent / "sprites"
SKIN, TAN, DARK, INK = "ffcdbb", "d99a6c", "8d5a3c", "000000"
GOLD, AMBER, WHITE, CLOTH = "ffd83d", "e89c0c", "ffffff", "eeeae8"
RED, WINE, STEEL, IRON = "d92b00", "960e10", "b9bec6", "6d7480"
WOOD, LEAF, SEA, NAVY = "6b4028", "5b8c3a", "2f8fd8", "1f4f9c"


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


class Art:
    def __init__(self):
        self.im = Image.new("RGBA", (96, 96))

    def part(self, *shapes, line=True):
        """Draws shapes as one piece with a single outline around them."""
        lay = Image.new("RGBA", (96, 96))
        d = ImageDraw.Draw(lay)
        for kind, color, pts, *more in shapes:
            c = rgb(color)
            if kind == "e": d.ellipse(pts, fill=c)
            elif kind == "r": d.rectangle(pts, fill=c)
            elif kind == "p": d.polygon(pts, fill=c)
            elif kind == "l": d.line(pts, fill=c, width=more[0] if more else 1)
            elif kind == "a": d.arc(pts, more[0], more[1], fill=c, width=more[2] if len(more) > 2 else 1)
        if line:
            src = lay.load(); edge = Image.new("RGBA", (96, 96)); dst = edge.load()
            for y in range(96):
                for x in range(96):
                    if not src[x, y][3] and any(0 <= x + a < 96 and 0 <= y + b < 96 and src[x + a, y + b][3] for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                        dst[x, y] = rgb(INK)
            self.im.alpha_composite(edge)
        self.im.alpha_composite(lay)
        return self

    def dots(self, color, *pts):
        for x, y in pts:
            self.im.putpixel((x, y), rgb(color))
        return self

    def mirrored(self, fn):
        """Draws with fn, then again flipped left to right."""
        one = Art(); fn(one)
        self.im.alpha_composite(one.im)
        # Column 48 is the middle.
        flip = Image.new("RGBA", (96, 96)); flip.paste(one.im.transpose(Image.FLIP_LEFT_RIGHT), (1, 0))
        self.im.alpha_composite(flip)
        return self

    def save(self, name):
        flat = Image.new("RGBA", (96, 96), (255, 0, 255, 255))   # the flat color make_art.py cuts away
        flat.alpha_composite(self.im)
        flat.save(OUT / f"{name}.png")


# ------------------------------------------------------------------ people

def person(a, robe=CLOTH, trim=GOLD, skin=SKIN, hair="6b4028", style="short", beard=None, eye="2b1a10", legs=True, bare=False,
           left="down", right="out", dress=False, sash=None, mouth="c05a50"):
    """A stout little figure, 47 pixels tall, standing on row 72. `right` is the viewer's right."""
    if style == "long":
        a.part(("e", hair, (36, 22, 60, 44)), ("r", hair, (36, 34, 60, 50)))
    if style == "tail":
        a.part(("e", hair, (53, 24, 62, 34)), ("p", hair, [(57, 28), (64, 34), (62, 48), (58, 40)]))
    if legs and not dress:
        for x in (41, 51):
            a.part(("r", skin, (x, 62, x + 5, 70)), ("r", trim, (x, 66, x + 5, 67)), ("r", WOOD, (x - 1, 71, x + 5, 72)))
    if left == "down": a.part(("r", skin, (34, 43, 38, 55)), ("r", trim, (34, 51, 38, 52)))
    if left == "out":  a.part(("r", skin, (28, 44, 40, 48)), ("r", trim, (31, 44, 32, 48)))
    if left == "up":   a.part(("p", skin, [(40, 47), (32, 38), (32, 33), (36, 33), (41, 42)]))
    if dress:
        a.part(("p", robe, [(41, 41), (55, 41), (56, 55), (61, 71), (35, 71), (40, 55)]), ("p", trim, [(36, 69), (60, 69), (61, 71), (35, 71)]))
    else:
        a.part(("p", robe, [(41, 41), (55, 41), (56, 62), (40, 62)]))
        if bare: a.part(("p", skin, [(48, 41), (55, 41), (55, 53)]), line=False)
    a.part(("r", trim, (40, 54, 56, 56)), line=False)
    if sash: a.part(("l", sash, [(41, 42), (55, 54)], 3), line=False)
    if right == "down": a.part(("r", skin, (58, 43, 62, 55)), ("r", trim, (58, 51, 62, 52)))
    if right == "out":  a.part(("r", skin, (56, 44, 68, 48)), ("r", trim, (63, 44, 64, 48)))
    if right == "up":   a.part(("p", skin, [(56, 47), (64, 38), (64, 33), (60, 33), (55, 42)]))
    # Head
    a.part(("e", skin, (39, 24, 57, 41)), ("r", skin, (39, 30, 57, 36)))
    if style != "bald":
        a.part(("p", hair, [(39, 32), (39, 26), (43, 22), (53, 22), (57, 26), (57, 32), (54, 28), (48, 27), (42, 28)]))
    if style in ("long", "tail"):
        a.part(("r", hair, (38, 28, 40, 42 if style == "long" else 34)), ("r", hair, (56, 28, 58, 42 if style == "long" else 34)), line=False)
    if beard:
        a.part(("p", beard, [(39, 34), (43, 37), (53, 37), (57, 34), (57, 40), (52, 46), (48, 48), (44, 46), (39, 40)]))
        a.part(("r", mouth, (46, 39, 50, 39)), line=False)
    else:
        a.part(("r", mouth, (46, 38, 50, 38)), line=False)
    a.part(("r", WHITE, (43, 31, 44, 33)), ("r", WHITE, (52, 31, 53, 33)), ("r", eye, (44, 31, 44, 33)), ("r", eye, (52, 31, 52, 33)), line=False)


def crown(a, color=GOLD, gem=RED, y=22):
    a.part(("p", color, [(40, y + 3), (39, y - 4), (43, y), (48, y - 6), (53, y), (57, y - 4), (56, y + 3)]))
    a.dots(gem, (48, y), (48, y + 1), (43, y + 2), (53, y + 2))


def laurel(a, color=LEAF):
    for x, y in ((38, 28), (40, 24), (44, 21), (52, 21), (56, 24), (58, 28)):
        a.part(("e", color, (x - 2, y - 1, x + 2, y + 2)), line=False)


def helmet(a, metal=GOLD, plume=RED, wings=False):
    a.part(("p", plume, [(44, 24), (40, 16), (46, 11), (56, 11), (62, 17), (63, 27), (58, 25), (54, 18)]))
    a.part(("p", metal, [(38, 42), (38, 27), (42, 21), (54, 21), (58, 27), (58, 42), (52, 42), (52, 35), (49, 35), (49, 38), (47, 38), (47, 35), (44, 35), (44, 42)]))
    a.part(("r", INK, (42, 30, 46, 33)), ("r", INK, (50, 30, 54, 33)), line=False)
    if wings: wing(a, 39, 26, -1, 11); wing(a, 57, 26, 1, 11)


def wing(a, x, y, side, size, color=WHITE, tip="d8dce6"):
    """A feathered wing growing out from (x, y)."""
    s = side
    a.part(("p", color, [(x, y), (x + s * size * 0.4, y - size * 0.7), (x + s * size, y - size), (x + s * size * 1.05, y - size * 0.3), (x + s * size * 0.8, y + size * 0.1), (x + s * size * 0.5, y + size * 0.3), (x, y + size * 0.3)]))
    for k in (0.35, 0.6, 0.85):
        a.part(("l", tip, [(x + s * size * k, y - size * k * 0.8), (x + s * size * (k * 0.95), y + size * (0.25 - k * 0.25))]), line=False)


def batwing(a, side, color, bone, x=48, y=46):
    s = side
    a.part(("p", color, [(x + s * 6, y), (x + s * 18, y - 22), (x + s * 36, y - 20), (x + s * 38, y + 4), (x + s * 31, y - 3), (x + s * 27, y + 8), (x + s * 20, y), (x + s * 14, y + 9)]))
    for q in ((38, 4), (27, 8), (14, 9)):
        a.part(("l", bone, [(x + s * 18, y - 21), (x + s * q[0], y + q[1] - 2)]), line=False)


def stick(a, x, y0, y1, color=WOOD):
    a.part(("r", color, (x, y0, x + 1, y1)))


def shield(a, cx, cy, r, color, rim, sign=None):
    a.part(("e", rim, (cx - r, cy - r, cx + r, cy + r)), ("e", color, (cx - r + 3, cy - r + 3, cx + r - 3, cy + r - 3)))
    if sign: a.part(("e", sign, (cx - 3, cy - 3, cx + 3, cy + 3)), line=False)


def sword(a, x, y, up=22, blade=STEEL):
    a.part(("p", blade, [(x - 1, y), (x - 1, y - up), (x + 1, y - up - 3), (x + 2, y - up), (x + 2, y)]), ("r", AMBER, (x - 4, y, x + 5, y + 1)), ("r", WOOD, (x, y + 2, x + 1, y + 6)))


def tail_fin(a, color, light, fin):
    """A fish tail instead of legs."""
    a.part(("p", color, [(40, 54), (56, 54), (58, 62), (54, 69), (46, 74), (36, 74), (34, 70), (44, 67), (46, 62)]))
    a.part(("p", fin, [(38, 72), (28, 66), (24, 72), (30, 74), (25, 81), (34, 80)]))
    a.dots(light, (46, 58), (50, 58), (54, 58), (48, 61), (52, 61), (51, 65), (47, 68), (42, 71))


def snake(a, points, color, head, eye=RED, w=4):
    a.part(("l", color, points, w), ("e", color, (head[0] - 3, head[1] - 3, head[0] + 3, head[1] + 2)))
    a.dots(eye, (head[0] - 1, head[1] - 1))


# ------------------------------------------------------------------ four legs

def beast(a, coat, belly=None, hoof=INK, legs=4, x=48, y=52, w=17, h=9, leg=12, stout=4, tail=None):
    """The body of a four-legged animal facing left."""
    dark = tuple(max(0, int(coat[i:i + 2], 16) - 45) for i in (0, 2, 4)); shade = "%02x%02x%02x" % dark
    if tail: a.part(("l", tail, [(x + w - 2, y - 3), (x + w + 7, y), (x + w + 8, y + 9)], 3))
    base = y + h - 2
    for lx, c in ((x - w + 7, shade), (x + w - 9, shade)):
        a.part(("r", c, (lx, base - 2, lx + stout - 1, base + leg)), ("r", hoof, (lx, base + leg - 1, lx + stout - 1, base + leg)))
    a.part(("e", coat, (x - w, y - h, x + w, y + h)))
    if belly: a.part(("e", belly, (x - w + 5, y + 1, x + w - 5, y + h - 1)), line=False)
    for lx in (x - w + 2, x + w - 5):
        a.part(("r", coat, (lx, base - 2, lx + stout, base + leg + 2)), ("r", hoof, (lx, base + leg + 1, lx + stout, base + leg + 2)))
        a.part(("r", coat, (lx, base - 6, lx + stout, base - 1)), line=False)


def eye(a, x, y, color=RED):
    a.part(("r", INK, (x - 1, y - 1, x + 1, y)), line=False); a.dots(color, (x, y))


def horse(a, coat, mane, ex=RED, dx=0, dy=0):
    """Neck and head, facing left."""
    m = lambda pts: [(px + dx, py + dy) for px, py in pts]
    a.part(("p", mane, m([(36, 24), (44, 28), (50, 46), (42, 48), (38, 36)])))
    a.part(("p", coat, m([(33, 26), (36, 21), (38, 26), (43, 34), (46, 50), (34, 52), (34, 40), (29, 43), (22, 42), (21, 37), (28, 32)])))
    a.dots(INK, *m([(23, 38), (23, 41), (24, 41), (25, 41)])); eye(a, 31 + dx, 32 + dy, ex)


# ------------------------------------------------------------------ the cards

def hermes(a):
    wing(a, 41, 71, -1, 8); wing(a, 56, 71, 1, 8)
    person(a, robe="f3efe6", trim="3fa7d6", hair="b5742e", right="out", bare=True)
    a.part(("e", GOLD, (38, 18, 58, 28)), ("r", GOLD, (35, 25, 61, 27))); wing(a, 40, 22, -1, 12); wing(a, 56, 22, 1, 12)
    stick(a, 68, 26, 62, GOLD); wing(a, 68, 28, -1, 7); wing(a, 69, 28, 1, 7)
    a.part(("a", "3f9b4f", (64, 32, 73, 42), 270, 90, 2), ("a", "3f9b4f", (64, 42, 73, 52), 90, 270, 2), line=False)

def artemis(a):
    a.part(("e", "f4f0c8", (58, 12, 76, 30))); a.part(("e", "ff00ff", (63, 10, 80, 27)), line=False)
    px = a.im.load()
    for y in range(96):
        for x in range(96):
            if px[x, y] == rgb("ff00ff"): px[x, y] = (0, 0, 0, 0)
    person(a, robe="4f9a5a", trim="d9c04a", hair="5a2f1a", style="tail", right="out")
    a.part(("a", WOOD, (58, 30, 76, 62), 270, 90, 3)); a.part(("l", WHITE, [(67, 31), (67, 61)]), ("l", STEEL, [(56, 46), (80, 46)]), ("p", STEEL, [(80, 43), (84, 46), (80, 49)]), line=False)

def hephaestus(a):
    a.part(("r", IRON, (24, 64, 38, 67)), ("r", IRON, (28, 68, 34, 72)))
    person(a, robe="8a5230", trim="3a2418", skin=TAN, style="bald", beard="9c3a1c", right="up", left="down")
    a.part(("e", "9c3a1c", (38, 26, 42, 34)), ("e", "9c3a1c", (54, 26, 58, 34)), line=False)
    stick(a, 62, 18, 40); a.part(("r", STEEL, (55, 11, 70, 19)), ("r", IRON, (55, 17, 70, 19)))
    a.part(("p", "ff8a1c", [(26, 63), (29, 56), (31, 60), (34, 54), (37, 63)]), ("p", GOLD, [(29, 63), (32, 58), (34, 63)]), line=False)

def dionysus(a):
    person(a, robe="8a3fa8", trim=GOLD, hair="4a2a18", right="out", bare=True, sash="b56cd0", mouth="a02848")
    laurel(a)
    for x, y in ((37, 31), (39, 34), (36, 35), (59, 31), (57, 34), (60, 35)): a.part(("e", "7a2f9c", (x - 1, y - 1, x + 2, y + 2)))
    a.part(("p", GOLD, [(63, 32), (75, 32), (73, 40), (70, 42), (70, 46), (73, 48), (65, 48), (68, 46), (68, 42), (65, 40)]), ("r", "8c1238", (64, 32, 74, 33)))

def hera(a):
    for k in range(-3, 4):
        ang = math.radians(-90 + k * 22); x, y = 48 + math.cos(ang) * 32, 38 + math.sin(ang) * 30
        a.part(("l", "2f8a6a", [(48, 42), (x, y)], 3), ("e", "2fa37a", (x - 5, y - 5, x + 5, y + 5)))
        a.part(("e", GOLD, (x - 3, y - 3, x + 3, y + 3)), ("e", NAVY, (x - 1, y - 1, x + 1, y + 1)), line=False)
    person(a, robe="5b3aa0", trim=GOLD, hair="3a2018", style="long", dress=True, right="out", sash="e8dcff")
    crown(a, gem="37c0a0"); stick(a, 68, 32, 70, GOLD); a.part(("e", "37c0a0", (65, 26, 72, 33)))

def aphrodite(a):
    for k in range(-4, 5):
        ang = math.radians(-90 + k * 20)
        a.part(("p", "ffd9e2" if k % 2 else "ffb3c6", [(48, 74), (48 + math.cos(ang - .17) * 40, 66 + math.sin(ang - .17) * 40), (48 + math.cos(ang + .17) * 40, 66 + math.sin(ang + .17) * 40)]))
    person(a, robe="ff8fb0", trim=WHITE, hair="ffc93a", style="long", dress=True, right="up", eye="2a7fd0", mouth="d92b5a")
    a.part(("e", "e0244e", (57, 20, 62, 26)), ("e", "e0244e", (62, 20, 67, 26)), ("p", "e0244e", [(57, 24), (67, 24), (62, 31)]))

def atalanta(a):
    person(a, robe="e07a2c", trim="7a3a14", hair="8a3a18", style="tail", right="out", left="out", skin="f0b48e")
    stick(a, 26, 22, 70); a.part(("p", STEEL, [(23, 24), (26, 14), (30, 24)]))
    a.part(("e", GOLD, (66, 38, 74, 46)), ("l", LEAF, [(70, 38), (72, 35)], 2))

def theseus(a):
    person(a, robe="3f78c8", trim=GOLD, hair="2f1c12", right="out", left="out", sash="e8eef8")
    a.part(("r", GOLD, (39, 26, 57, 27)), line=False); sword(a, 68, 43)
    a.part(("e", RED, (22, 48, 33, 59))); a.part(("a", "ff8a70", (24, 50, 31, 57), 20, 200), ("a", "ff8a70", (23, 51, 32, 60), 200, 330), ("l", RED, [(30, 58), (28, 66), (34, 70), (30, 74)]), line=False)

def orpheus(a):
    person(a, robe="cfe0f0", trim="4a6fb0", hair="1f1a2a", style="long", right="out", left="down", eye="3a5fb0")
    laurel(a, GOLD)
    a.part(("a", GOLD, (60, 28, 80, 54), 20, 160, 3), ("l", GOLD, [(61, 44), (60, 30), (63, 27)], 3), ("l", GOLD, [(79, 44), (80, 30), (77, 27)], 3), ("l", AMBER, [(61, 32), (79, 32)], 2))
    for x in (66, 70, 74): a.part(("l", WHITE, [(x, 33), (x, 52)]), line=False)
    a.part(("e", INK, (22, 34, 26, 38)), ("l", INK, [(26, 36), (26, 25), (30, 27)]), ("e", INK, (28, 20, 31, 23)), line=False)

def jason(a):
    a.part(("p", GOLD, [(36, 42), (60, 42), (66, 68), (58, 72), (52, 68), (44, 72), (38, 68), (30, 70)]))
    for x, y in ((35, 58), (34, 64), (62, 58), (61, 64), (37, 50), (59, 50)): a.part(("a", AMBER, (x - 2, y - 2, x + 2, y + 2), 0, 250), line=False)
    person(a, robe="b03030", trim="f0e0b0", hair="8a5a24", beard="8a5a24", right="out", left="down")
    a.part(("e", GOLD, (34, 40, 43, 47)), ("e", GOLD, (53, 40, 62, 47))); sword(a, 68, 43)

def hector(a):
    person(a, robe="2f5fa8", trim=GOLD, skin=TAN, right="out", left="down")
    helmet(a, STEEL, "3f7fe0"); stick(a, 70, 14, 72); a.part(("p", STEEL, [(67, 16), (70, 6), (74, 16)]))
    shield(a, 34, 54, 12, "3f7fe0", GOLD, WHITE)

def ajax(a):
    person(a, robe="7a5a3a", trim=IRON, skin=TAN, hair="2a1a12", beard="2a1a12", right="up", left="down")
    helmet(a, "c98a3a", "5a3a24")
    a.part(("p", "c98a3a", [(24, 38), (30, 33), (46, 33), (52, 38), (52, 68), (46, 73), (30, 73), (24, 68)]), ("p", "8a4a24", [(27, 40), (32, 36), (44, 36), (49, 40), (49, 66), (44, 70), (32, 70), (27, 66)]))
    a.part(("r", "c98a3a", (37, 36, 39, 70)), ("r", "c98a3a", (27, 51, 49, 53)), ("e", GOLD, (33, 47, 43, 57)), line=False)
    stick(a, 62, 14, 40); a.part(("p", STEEL, [(59, 16), (62, 7), (66, 16)]))

def triton(a):
    tail_fin(a, "2fa58a", "8fe8c8", "1f7a6a")
    person(a, robe=SKIN, trim="1f7a6a", hair="2f7a4a", legs=False, right="up", left="out", beard="2f7a4a")
    crown(a, "ff9a6a", WHITE)
    a.part(("p", "ffe6c8", [(60, 32), (66, 22), (78, 14), (82, 24), (76, 33), (66, 36)]), ("a", "e0a070", (68, 16, 80, 32), 90, 270, 2), ("a", "e0a070", (72, 19, 79, 29), 90, 270, 2))
    stick(a, 28, 26, 66, GOLD); a.part(("l", GOLD, [(23, 20), (23, 27), (34, 27), (34, 20)], 2), ("r", GOLD, (28, 18, 29, 27)))

def hippolyta(a):
    person(a, robe="a02a3a", trim=GOLD, hair="1f1410", style="tail", skin=TAN, right="out", left="down")
    a.part(("r", GOLD, (39, 53, 57, 58))); a.part(("e", "37c0e0", (45, 53, 51, 58)), line=False)
    a.part(("r", GOLD, (39, 26, 57, 28)), ("e", RED, (46, 25, 50, 29)), line=False)
    stick(a, 69, 24, 70); a.part(("p", STEEL, [(69, 26), (61, 20), (58, 29), (61, 38), (69, 32)]), ("p", STEEL, [(70, 26), (78, 20), (81, 29), (78, 38), (70, 32)]))
    a.part(("a", IRON, (58, 20, 68, 38), 120, 240), ("a", IRON, (71, 20, 81, 38), 300, 60), line=False)

def perseus(a):
    wing(a, 41, 71, -1, 8); wing(a, 56, 71, 1, 8)
    person(a, robe="e8e2d4", trim="3a78c0", hair="c98a2c", right="out", left="out", sash="3a78c0")
    a.part(("e", STEEL, (38, 19, 58, 30)), ("r", STEEL, (37, 27, 59, 29))); wing(a, 40, 24, -1, 11); wing(a, 56, 24, 1, 11)
    sword(a, 68, 43, 20)
    # Medusa's head
    for x, y in ((18, 48), (20, 43), (26, 41), (32, 43), (34, 48)): a.part(("l", "4f8a3a", [(26, 53), (x, y)], 2), ("r", "4f8a3a", (x - 1, y - 1, x + 1, y)))
    a.part(("e", "7fb35a", (20, 48, 32, 61))); a.dots(RED, (23, 54), (24, 54), (28, 54), (29, 54)); a.dots(INK, (25, 58), (26, 58), (27, 58))

def centaur(a):
    beast(a, "8a5230", hoof="2a1810", x=54, y=56, w=18, h=9, leg=12, tail="3a2014")
    a.part(("p", TAN, [(33, 36), (47, 36), (48, 56), (36, 58)])); a.part(("l", WOOD, [(33, 38), (47, 52)], 2), line=False)
    a.part(("e", TAN, (32, 18, 48, 35))); a.part(("p", "3a2014", [(32, 26), (33, 18), (40, 15), (48, 18), (50, 34), (46, 28), (40, 22), (34, 24)])); a.part(("p", "3a2014", [(33, 30), (38, 32), (44, 30), (43, 36), (38, 39), (34, 36)]))
    eye(a, 36, 27, WHITE); a.dots(WHITE, (42, 27)); a.dots(INK, (43, 27), (42, 26))
    a.part(("r", TAN, (20, 40, 34, 44))); a.part(("a", WOOD, (13, 24, 31, 60), 90, 270, 3)); a.part(("l", WHITE, [(22, 25), (22, 59)]), ("l", STEEL, [(8, 42), (34, 42)]), ("p", STEEL, [(9, 39), (4, 42), (9, 45)]), line=False)

def griffin(a):
    beast(a, "d99a3c", hoof="8a5a1c", x=54, y=54, w=17, h=9, leg=12, tail="d99a3c"); a.part(("e", WOOD, (76, 60, 82, 67)))
    wing(a, 50, 48, 1, 30, "f3e6c8", "c9a868")
    a.part(("p", WHITE, [(30, 24), (42, 22), (48, 34), (50, 52), (36, 54), (34, 42), (28, 36)])); a.part(("p", AMBER, [(30, 28), (20, 30), (18, 38), (24, 36), (31, 36)]))
    a.part(("p", WHITE, [(40, 24), (46, 14), (47, 28)])); eye(a, 33, 30, GOLD)

def sphinx(a):
    a.part(("r", "a8865a", (22, 66, 80, 74))); a.part(("l", "8a6a42", [(22, 70), (80, 70)]), line=False)
    a.part(("l", "d9a85a", [(72, 56), (80, 50), (78, 42)], 3)); a.part(("e", "d9a85a", (38, 46, 76, 66))); a.part(("r", "d9a85a", (26, 60, 52, 65)))
    wing(a, 52, 48, 1, 26, "3f8fc0", "bfe6ff")
    a.part(("p", "2f6fb0", [(28, 22), (46, 20), (54, 26), (56, 50), (46, 54), (30, 54), (24, 48)])); 
    for y in (28, 34, 40, 46): a.part(("l", GOLD, [(26, y), (30, y)], 2), ("l", GOLD, [(48, y), (54, y)], 2), line=False)
    a.part(("e", TAN, (31, 24, 47, 44))); a.part(("r", GOLD, (30, 24, 48, 27)), line=False)
    a.part(("l", INK, [(33, 32), (37, 32)], 2), ("l", INK, [(41, 32), (45, 32)], 2), ("l", "a04030", [(37, 39), (41, 39)]), line=False)

def chimera(a):
    snake(a, [(68, 50), (78, 44), (80, 30), (74, 24)], "4f8a3a", (72, 24))
    beast(a, "d9822c", hoof="6b3014", x=52, y=54, w=18, h=10, leg=11, stout=5)
    a.part(("p", "cfc6b8", [(50, 44), (48, 30), (52, 22), (62, 24), (62, 34), (58, 46)])); a.part(("l", "7a6a58", [(58, 23), (68, 16), (72, 22)], 2)); eye(a, 54, 28, GOLD)
    a.part(("e", "a8481c", (20, 28, 48, 60))); a.part(("e", "f0a848", (25, 34, 43, 54))); eye(a, 30, 42); eye(a, 38, 42)
    a.part(("p", INK, [(32, 46), (36, 46), (34, 48)]), ("r", INK, (29, 50, 39, 52)), ("r", WHITE, (30, 50, 31, 51)), ("r", WHITE, (37, 50, 38, 51)), line=False)
    a.part(("p", "ff7a1c", [(28, 54), (14, 52), (18, 57), (8, 60), (20, 62), (16, 67), (32, 60)]), ("p", GOLD, [(28, 56), (18, 57), (22, 60), (30, 59)]), line=False)

def echidna(a):
    a.part(("l", "4f8a3a", [(48, 54), (56, 62), (70, 60), (74, 68), (62, 74), (40, 72), (26, 66), (20, 72), (14, 66)], 8)); 
    a.part(("l", "a8d06a", [(50, 58), (57, 64), (69, 62)], 1), ("l", "a8d06a", [(62, 75), (40, 73), (27, 68)], 1), line=False)
    person(a, robe="2f5f3a", trim="a8d06a", skin="b8d09a", hair="1f3a24", style="long", legs=False, right="up", left="up", eye=RED, mouth=WINE)
    snake(a, [(62, 34), (68, 28), (64, 20)], "7fb35a", (62, 18), w=2); snake(a, [(34, 34), (28, 28), (32, 20)], "7fb35a", (31, 18), w=2)

def shade(a):
    a.part(("p", "bfd8e8", [(34, 40), (36, 26), (44, 18), (54, 18), (61, 26), (63, 42), (66, 58), (62, 70), (57, 62), (52, 74), (47, 64), (41, 73), (37, 62), (30, 66), (33, 52)]))
    a.part(("p", "e6f4fc", [(38, 40), (40, 28), (46, 22), (50, 22), (46, 34), (42, 52)]), ("e", INK, (41, 29, 47, 38)), ("e", INK, (52, 29, 58, 38)), ("e", INK, (46, 43, 53, 52)), line=False)
    a.dots("7fe0ff", (44, 33), (45, 33), (55, 33), (56, 33)); a.part(("p", "bfd8e8", [(33, 44), (24, 42), (20, 48), (26, 47), (30, 54)])); a.part(("p", "bfd8e8", [(63, 44), (72, 40), (76, 46), (70, 46), (66, 53)]))

def charon(a):
    stick(a, 66, 16, 76); a.part(("p", WOOD, [(63, 72), (71, 72), (70, 84), (64, 84)]))
    a.part(("p", "3a3550", [(36, 30), (42, 18), (48, 14), (56, 20), (59, 32), (63, 64), (33, 64)])); a.part(("e", INK, (40, 22, 56, 41)), line=False)
    a.part(("e", "e8e2c8", (42, 24, 54, 36)), ("r", "e8e2c8", (45, 35, 51, 39)), ("r", INK, (44, 28, 46, 31)), ("r", INK, (50, 28, 52, 31)), ("r", INK, (48, 33, 48, 34)), line=False)
    a.dots("7fff9a", (45, 29), (51, 29)); a.dots(INK, (47, 37), (47, 38), (49, 37), (49, 38)); a.part(("r", "3a3550", (56, 42, 66, 47)), ("r", "e8e2c8", (65, 42, 69, 46)))
    a.part(("p", "5a3a24", [(16, 58), (24, 62), (72, 62), (82, 54), (76, 74), (68, 78), (28, 78), (20, 72)])); a.part(("l", "8a5a34", [(22, 67), (76, 67)], 2), ("l", "3a2014", [(24, 73), (72, 73)]), line=False)
    a.part(("e", GOLD, (13, 48, 21, 57)), ("r", INK, (16, 57, 18, 60)))

def fury(a):
    for s in (-1, 1): batwing(a, s, "b03a4c", "e87a7a")
    person(a, robe="8a3a6a", trim=GOLD, skin="c8b8c0", hair="1a0a14", style="long", dress=True, right="out", left="out", eye=RED, mouth=RED)
    for x in (41, 46, 51, 55): snake(a, [(x, 23), (x - 2, 17), (x + 1, 14)], "4f8a3a", (x, 13), w=2)
    a.part(("l", WOOD, [(68, 47), (74, 34), (84, 38), (80, 50), (88, 56)], 2))

def persephone(a):
    person(a, robe="6a2a5a", trim="e06aa0", hair="4a1a24", style="long", dress=True, right="out", left="out", eye="7a2a9c")
    for x, c in ((38, "ff8fb8"), (43, "fff0a0"), (48, "ff5a8a"), (53, "fff0a0"), (58, "ff8fb8")): a.part(("e", c, (x - 2, 20 + abs(x - 48) // 3, x + 2, 24 + abs(x - 48) // 3)))
    a.part(("e", "c0203a", (64, 34, 76, 46)), ("p", "c0203a", [(68, 35), (67, 30), (70, 32), (73, 30), (72, 35)])); a.part(("e", "ffb0b8", (68, 38, 73, 43)), line=False); a.dots("8a0a20", (69, 40), (71, 39), (71, 42))
    a.part(("l", LEAF, [(27, 60), (27, 38)], 2), ("e", "ff8fb8", (23, 31, 31, 39)), ("e", GOLD, (26, 34, 28, 36))); a.part(("p", LEAF, [(27, 52), (20, 47), (21, 53)]))

def thanatos(a):
    wing(a, 40, 44, -1, 30, "2a2838", "4a4860"); wing(a, 56, 44, 1, 30, "2a2838", "4a4860")
    stick(a, 68, 14, 76); a.part(("p", STEEL, [(68, 14), (54, 10), (40, 16), (34, 24), (46, 19), (58, 18), (69, 20)]))
    a.part(("p", "1c1a28", [(36, 32), (41, 22), (48, 18), (55, 22), (60, 32), (62, 74), (57, 71), (52, 75), (47, 71), (42, 75), (38, 71), (33, 74)])); a.part(("e", "0a0810", (40, 25, 56, 42)), line=False)
    a.part(("e", "d8d4e4", (42, 27, 54, 41)), ("r", INK, (44, 32, 46, 33)), ("r", INK, (50, 32, 52, 33)), ("l", "5a5070", [(46, 38), (50, 38)]), line=False); a.dots("9a7fff", (45, 33), (51, 33))
    a.part(("r", "1c1a28", (56, 46, 67, 51)), ("r", "d8d4e4", (66, 46, 71, 50))); a.part(("r", "7a5ac8", (37, 56, 59, 57)), line=False)

def siren(a):
    a.part(("p", "6a6478", [(20, 76), (26, 64), (40, 60), (62, 62), (76, 70), (80, 78)]))
    a.part(("p", "2fb0a0", [(40, 54), (56, 54), (64, 60), (76, 60), (72, 68), (54, 68), (42, 64)])); a.part(("p", "1f8a80", [(74, 62), (86, 52), (85, 62), (90, 70), (78, 68)]))
    a.dots("a8f0e0", (46, 58), (51, 58), (56, 61), (61, 64), (66, 63), (50, 63))
    person(a, robe="ff9a6a", trim="2fb0a0", hair="d9341c", style="long", legs=False, right="up", left="up", eye="1f8a80")
    a.part(("e", "8a1a2a", (45, 36, 51, 41)), line=False); a.part(("p", "ffe08a", [(38, 26), (35, 20), (41, 22), (42, 26)]))
    for x, y in ((72, 24), (22, 26)): a.part(("e", "fff3a0", (x, y, x + 5, y + 4)), ("l", "fff3a0", [(x + 5, y + 2), (x + 5, y - 9), (x + 9, y - 7)], 2))

def scylla(a):
    for pts in ([(42, 58), (30, 66), (16, 62), (12, 70)], [(54, 58), (66, 66), (80, 62), (84, 70)], [(46, 60), (40, 74), (30, 78)], [(50, 60), (56, 74), (66, 78)]): a.part(("l", "5a4a9c", pts, 6)); a.part(("l", "9a8ae0", pts, 1), line=False)
    for x, s in ((24, 1), (72, -1)):
        a.part(("p", IRON, [(x + s * 14, 58), (x + s * 6, 44), (x - s * 2, 40), (x - s * 12, 46), (x - s * 12, 50), (x - s * 2, 52), (x + s * 4, 62)])); a.part(("p", IRON, [(x + s * 2, 42), (x + s * 4, 34), (x + s * 7, 44)])); eye(a, x - s * 1, 45)
        for k in (4, 7, 10): a.dots(WHITE, (x - s * k, 50), (x - s * k, 51))
    person(a, robe="3a7a9c", trim="9a8ae0", skin="b8d8d0", hair="1f4a5a", style="long", legs=False, right="up", left="up", eye=RED)

def charybdis(a):
    a.part(("e", NAVY, (10, 34, 86, 82))); a.part(("e", SEA, (14, 36, 82, 76)), ("e", "8fd0f4", (20, 40, 76, 71)), ("e", SEA, (24, 43, 72, 69)), ("e", "7a1a30", (28, 45, 68, 67)), ("e", INK, (34, 49, 62, 64)), line=False)
    for k in range(14):
        ang = k * math.tau / 14; x, y = 48 + math.cos(ang) * 20, 56 + math.sin(ang) * 11; ix, iy = 48 + math.cos(ang) * 11, 56 + math.sin(ang) * 6
        a.part(("p", WHITE, [(x - math.sin(ang) * 3, y + math.cos(ang) * 2), (x + math.sin(ang) * 3, y - math.cos(ang) * 2), (ix, iy)]), line=False)
    for x in (30, 58): a.part(("p", SEA, [(x - 2, 38), (x, 24), (x + 5, 18), (x + 10, 24), (x + 12, 38)])); a.part(("e", GOLD, (x + 1, 23, x + 9, 31)), ("r", INK, (x + 4, 24, x + 6, 30)), line=False)

def cetus(a):
    a.part(("l", "2f7a8a", [(82, 74), (84, 60), (74, 52), (64, 60), (62, 74)], 9)); a.part(("p", "e07a3c", [(68, 53), (74, 42), (80, 54)]))
    a.part(("l", "2f7a8a", [(56, 78), (58, 60), (54, 44), (46, 34), (38, 30)], 14)); a.part(("l", "bfe0c0", [(51, 78), (53, 60), (49, 46), (42, 38)], 4), line=False)
    a.part(("p", "e07a3c", [(54, 30), (64, 24), (62, 38), (68, 40), (64, 52)]))
    a.part(("p", "2f7a8a", [(48, 22), (38, 16), (24, 20), (10, 28), (10, 33), (26, 34), (12, 40), (16, 45), (34, 44), (48, 40)])); a.part(("p", "7a1a30", [(14, 34), (32, 34), (32, 40), (17, 41)]), line=False)
    for x in range(13, 30, 4): a.part(("p", WHITE, [(x, 33), (x + 2, 33), (x + 1, 36)]), ("p", WHITE, [(x + 3, 41), (x + 5, 41), (x + 4, 38)]), line=False)
    eye(a, 30, 25, GOLD); eye(a, 31, 25, GOLD); a.part(("e", "7fc8d0", (12, 27, 15, 29)), line=False); a.part(("e", SEA, (6, 72, 90, 84)), ("r", SEA, (6, 78, 90, 84))); a.part(("l", "bfe8ff", [(10, 76), (30, 74), (50, 76), (70, 74), (88, 76)], 1), line=False)

def nemean_lion(a):
    beast(a, "e8b03c", hoof="a86a18", x=56, y=54, w=18, h=10, leg=11, stout=5, tail="e8b03c"); a.part(("e", "8a4a14", (77, 60, 84, 67)))
    a.part(("e", "8a4a14", (16, 22, 52, 60))); a.part(("e", "a85c1c", (19, 25, 49, 57)), line=False); a.part(("e", "f0c050", (24, 30, 44, 54))); a.part(("e", "f0c050", (22, 26, 28, 32)), ("e", "f0c050", (40, 26, 46, 32)))
    eye(a, 29, 39); eye(a, 39, 39); a.part(("l", INK, [(26, 36), (31, 38)]), ("l", INK, [(42, 36), (37, 38)]), ("p", "5a2a14", [(31, 43), (37, 43), (34, 46)]), ("r", "7a1a20", (30, 48, 38, 51)), ("r", WHITE, (30, 48, 31, 49)), ("r", WHITE, (37, 48, 38, 49)), line=False)

def hind(a):
    beast(a, "c98a4a", belly="f0dcb8", hoof=GOLD, x=54, y=54, w=15, h=8, leg=15, stout=3); a.part(("p", WHITE, [(67, 48), (74, 44), (71, 54)]))
    a.part(("p", "c98a4a", [(42, 54), (38, 38), (34, 34), (24, 34), (24, 30), (32, 25), (40, 26), (46, 34), (52, 48)])); a.part(("e", "c98a4a", (41, 23, 48, 28)))
    for s, x in ((-1, 34), (1, 39)): a.part(("l", GOLD, [(x, 25), (x + s * 3, 16), (x + s * 9, 10)], 2), ("l", GOLD, [(x + s * 3, 17), (x - s * 2, 10)], 2), ("l", GOLD, [(x + s * 6, 13), (x + s * 12, 15)], 2))
    eye(a, 33, 29, WHITE); a.dots(INK, (24, 31), (25, 31)); a.dots("f0dcb8", (50, 50), (55, 48), (60, 50), (57, 53), (63, 54))

def boar(a):
    a.part(("p", "2a1a14", [(26, 40), (30, 30), (36, 34), (40, 26), (46, 32), (52, 26), (57, 33), (64, 30), (68, 38), (74, 42), (72, 50)]))
    beast(a, "6b4630", hoof="1a100c", x=52, y=52, w=22, h=13, leg=8, stout=5, tail=None); a.part(("l", "6b4630", [(74, 48), (79, 44), (81, 49)], 2))
    a.part(("e", "6b4630", (18, 38, 44, 64))); a.part(("e", "b8806a", (13, 51, 26, 61))); a.dots(INK, (17, 55), (17, 56), (21, 55), (21, 56)); a.part(("p", "6b4630", [(34, 40), (40, 30), (43, 42)]))
    a.part(("p", WHITE, [(24, 60), (20, 48), (27, 56)])); a.part(("p", WHITE, [(29, 61), (29, 50), (33, 58)])); eye(a, 28, 46)

def birds(a):
    for x, y, s in ((38, 60, 1), (62, 34, 1)):
        a.part(("p", IRON, [(x + 6, y), (x + 14, y - 22), (x + 22, y - 18), (x + 18, y - 4)])); a.part(("p", STEEL, [(x - 2, y - 2), (x - 6, y - 26), (x + 4, y - 24), (x + 10, y - 4)])); a.part(("p", IRON, [(x + 12, y), (x + 24, y - 2), (x + 22, y + 6), (x + 12, y + 5)]))
        a.part(("e", STEEL, (x - 8, y - 5, x + 14, y + 7))); a.part(("e", STEEL, (x - 15, y - 9, x - 4, y + 1))); a.part(("p", "c07a2c", [(x - 13, y - 6), (x - 26, y - 1), (x - 13, y - 1)])); eye(a, x - 10, y - 5)
        for k in (0, 4, 8): a.part(("l", IRON, [(x + k - 4, y - 22 + k), (x + k - 1, y - 5)]), line=False)
        a.part(("l", "c07a2c", [(x + 1, y + 7), (x, y + 12)]), ("l", "c07a2c", [(x + 6, y + 7), (x + 6, y + 12)]), line=False)

def bull(a):
    beast(a, "e8e4dc", hoof="3a3030", x=55, y=52, w=21, h=12, leg=11, stout=5, tail="e8e4dc"); a.part(("e", "5a4a40", (80, 60, 86, 67)))
    a.part(("p", "e8e4dc", [(28, 36), (46, 36), (50, 58), (36, 62)])); a.part(("p", "e8e4dc", [(18, 36), (38, 34), (40, 48), (34, 58), (24, 60), (18, 50)])); a.part(("e", "d8a090", (17, 50, 31, 61))); a.dots(INK, (20, 55), (21, 55), (27, 55), (28, 55))
    a.part(("p", GOLD, [(18, 38), (8, 32), (8, 22), (13, 29), (22, 34)])); a.part(("p", GOLD, [(36, 36), (46, 30), (46, 20), (41, 27), (32, 33)])); eye(a, 23, 43); eye(a, 33, 43); a.part(("a", GOLD, (20, 56, 28, 65), 0, 180, 2), line=False)

def mares(a):
    horse(a, "6b2a24", "ff7a1c", dx=20, dy=-6); beast(a, "3a3038", hoof="1a1418", x=56, y=56, w=18, h=9, leg=11, tail="ff7a1c"); horse(a, "3a3038", "ff5a1c", GOLD, dx=0, dy=4)
    a.part(("p", GOLD, [(43, 38), (49, 48), (46, 50), (40, 38)]), line=False); a.part(("p", "d92b00", [(22, 46), (26, 46), (23, 52)]), line=False)
    for x in (22, 25): a.dots(WHITE, (x, 45))

def geryon(a):
    for dx, robe, plume in ((-18, "7a3a8c", "b06ac8"), (18, "7a3a8c", "b06ac8"), (0, "a02a3a", RED)):
        one = Art(); person(one, robe=robe, trim=GOLD, skin="a8b88a", right="down" if dx else "up", left="down" if dx else "out"); helmet(one, "c98a3a", plume)
        a.im.alpha_composite(one.im.transform((96, 96), Image.AFFINE, (1, 0, -dx, 0, 1, 3 if dx else 0)))
    stick(a, 62, 16, 40); a.part(("p", STEEL, [(59, 18), (62, 9), (66, 18)])); shield(a, 27, 48, 10, "7a3a8c", GOLD, GOLD)

def spell_styx(a):
    a.part(("p", "1f5a4a", [(26, 80), (32, 66), (24, 54), (36, 42), (44, 40), (56, 40), (52, 48), (64, 56), (60, 68), (72, 80)])); a.part(("l", "7fffc0", [(34, 78), (42, 66), (34, 55), (46, 44)], 2), ("l", "3fb090", [(48, 78), (54, 68), (46, 56), (52, 46)], 2), ("l", "7fffc0", [(60, 78), (57, 72)], 2), line=False)
    a.part(("e", "e8e2c8", (36, 14, 60, 36)), ("r", "e8e2c8", (41, 34, 55, 42))); a.part(("e", INK, (40, 22, 46, 29)), ("e", INK, (50, 22, 56, 29)), ("p", INK, [(48, 30), (46, 33), (50, 33)]), line=False); a.dots("7fffc0", (43, 25), (43, 26), (53, 25), (53, 26))
    for x in (44, 48, 52): a.part(("l", INK, [(x, 37), (x, 42)]), line=False)

def spell_whirlpool(a):
    a.part(("e", NAVY, (12, 24, 84, 78)))
    for t in range(0, 900):
        ang, r = t * math.pi / 90, 35 - t * 34 / 900; x, y = 48 + math.cos(ang) * r, 51 + math.sin(ang) * r * 0.72
        a.part(("e", ("8fd8f8", SEA, "bfeeff")[int(t / 90) % 3], (x - 1.5, y - 1.5, x + 1.5, y + 1.5)), line=False)
    a.part(("e", "081838", (43, 47, 53, 55)), line=False); a.part(("p", WOOD, [(62, 38), (76, 36), (72, 44), (64, 45)]), ("l", WOOD, [(68, 38), (66, 26)], 2), ("p", WHITE, [(67, 27), (76, 34), (69, 36)]))

def spell_lair(a):
    a.part(("p", "5a5060", [(10, 78), (14, 54), (24, 36), (38, 24), (56, 22), (72, 34), (82, 52), (86, 78)])); a.part(("p", INK, [(24, 78), (28, 56), (38, 44), (48, 40), (60, 44), (70, 56), (74, 78)]), ("l", "8a7f92", [(18, 54), (27, 38), (40, 27)], 2), line=False)
    for x, y in ((34, 62), (48, 54), (62, 62)): a.part(("p", "3f8a4a", [(x - 6, y - 2), (x, y - 7), (x + 6, y - 2), (x + 4, y + 4), (x + 4, 78), (x - 4, 78), (x - 4, y + 4)])); a.dots(RED, (x - 3, y - 1), (x - 2, y - 1), (x + 2, y - 1), (x + 3, y - 1)); a.dots(WHITE, (x - 2, y + 3), (x + 2, y + 3))
    for x in (36, 46, 56): a.part(("p", "8a7f92", [(x, 42), (x + 4, 42), (x + 2, 49)]), line=False)

def spell_alpheus(a):
    a.part(("p", "7a6a58", [(8, 78), (12, 30), (30, 24), (34, 78)])); a.part(("p", "7a6a58", [(62, 78), (66, 24), (84, 30), (88, 78)])); a.part(("p", SEA, [(28, 26), (68, 26), (68, 66), (28, 66)]))
    for x, c in ((32, "bfeeff"), (38, "6fc0f0"), (44, WHITE), (50, "6fc0f0"), (56, "bfeeff"), (62, WHITE)): a.part(("l", c, [(x, 28), (x, 64)], 2), line=False)
    a.part(("e", "4f9a5a", (8, 24, 32, 32)), ("e", "4f9a5a", (64, 24, 88, 32))); a.part(("e", SEA, (12, 62, 84, 82)))
    for x, y in ((22, 66), (34, 62), (48, 60), (60, 62), (70, 66)): a.part(("e", WHITE, (x - 6, y - 4, x + 6, y + 5)), line=False)
    a.part(("l", "bfeeff", [(24, 76), (40, 76)]), ("l", "bfeeff", [(52, 78), (70, 78)]), line=False)

def spell_apple(a):
    a.part(("l", WOOD, [(48, 30), (50, 18)], 3)); a.part(("p", LEAF, [(51, 22), (62, 14), (70, 17), (62, 25)])); a.part(("l", "8fc05a", [(53, 21), (66, 17)]), line=False)
    a.part(("e", GOLD, (24, 28, 54, 70)), ("e", GOLD, (42, 28, 72, 70)), ("e", GOLD, (32, 44, 64, 74))); a.part(("p", AMBER, [(70, 44), (71, 54), (64, 67), (52, 73), (44, 73), (58, 66), (66, 56)]), ("e", "fff6b8", (30, 36, 37, 48)), ("e", WHITE, (31, 38, 34, 43)), ("l", AMBER, [(42, 33), (48, 36), (54, 33)], 2), line=False)

def spell_leash(a):
    a.part(("a", "8a3a1c", (18, 34, 58, 72), 0, 360, 8)); a.part(("a", "b85a2c", (21, 37, 55, 69), 180, 300, 2), line=False)
    for k in range(8):
        ang = math.radians(k * 45 + 10); x, y = 38 + math.cos(ang) * 17, 53 + math.sin(ang) * 16; a.part(("p", STEEL, [(x - 2, y - 2), (x + 2, y - 2), (x + 2, y + 2), (x - 2, y + 2)]))
    a.part(("r", GOLD, (52, 46, 60, 56)))
    for k in range(5): a.part(("a", STEEL, (58 + k * 5, 42 - k * 7, 67 + k * 5, 51 - k * 7), 0, 360, 2))


def spell_filth(a):
    a.part(("e", "5a3a1e", (14, 52, 82, 84)), ("e", "5a3a1e", (24, 36, 72, 70)), ("e", "5a3a1e", (36, 22, 60, 52)))
    a.part(("e", "7a5230", (24, 56, 50, 72)), ("e", "7a5230", (32, 40, 54, 54)), ("e", "7a5230", (41, 26, 52, 38)), ("l", "c8a040", [(60, 76), (74, 66)], 2), ("l", "c8a040", [(22, 74), (34, 80)], 2), ("l", "c8a040", [(58, 48), (66, 56)], 2), line=False)
    for x, y in ((18, 34), (76, 40), (66, 18)): a.part(("e", "3c3c44", (x, y, x + 5, y + 4))); a.part(("e", "dfeaf6", (x - 3, y - 4, x + 2, y)), ("e", "dfeaf6", (x + 3, y - 4, x + 8, y)), line=False)


NEW = [hermes, artemis, hephaestus, dionysus, hera, aphrodite, atalanta, theseus, orpheus, jason, hector, ajax,
       centaur, griffin, sphinx, chimera, echidna, shade, charon, spell_styx, fury, persephone, thanatos,
       siren, triton, spell_whirlpool, scylla, charybdis, cetus,
       nemean_lion, spell_lair, hind, boar, spell_alpheus, birds, bull, mares, hippolyta, geryon, spell_apple, spell_leash, perseus, spell_filth]

if __name__ == "__main__":
    # Perseus's old picture was his winged horse, who now has a card of his own.
    if not (OUT / "pegasus.png").exists():
        (OUT / "perseus.png").rename(OUT / "pegasus.png")
    for draw in NEW:
        art = Art(); draw(art); art.save(draw.__name__)
    print(len(NEW), "sprites")
