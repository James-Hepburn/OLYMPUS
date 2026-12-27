#!/usr/bin/env python3
"""Synthesises the retro sound effects into OLYMPUS/Sounds. No dependencies."""
import math, random, struct, wave
from pathlib import Path

RATE = 22050
OUT = Path(__file__).resolve().parent.parent / "OLYMPUS/Sounds"
random.seed(1)

def tone(f0, f1, secs, kind="square", vol=.4, decay=3.0, delay=0.0):
    out, phase, n, held = [0.0] * int(delay * RATE), 0.0, int(secs * RATE), 0.0
    for i in range(n):
        t = i / n; f = f0 * (f1 / f0) ** t; phase += f / RATE
        p = phase % 1
        if kind == "square": v = 1 if p < .5 else -1
        elif kind == "tri":  v = 4 * abs(p - .5) - 1
        elif kind == "sine": v = math.sin(2 * math.pi * p)
        else:                                     # noise, resampled at f
            if p < f / RATE: held = random.uniform(-1, 1)
            v = held
        out.append(v * vol * math.exp(-decay * t) * min(1, i / 60) * min(1, (n - i) / 200))
    return out

def save(name, *parts):
    n = max(map(len, parts)); mix = [sum(p[i] for p in parts if i < len(p)) for i in range(n)]
    peak = max(1.0, max(abs(v) for v in mix) / .85)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(v / peak * 32000)) for v in mix))

def notes(ns, gap, secs, kind="tri", vol=.45):
    return [tone(f, f, secs, kind, vol, 3.5, i * gap) for i, f in enumerate(ns)]

OUT.mkdir(exist_ok=True)
save("tap",    tone(700, 900, .05, "tri", .3))
save("card",   tone(3000, 7000, .12, "noise", .22, 2), tone(300, 520, .12, "tri", .4))
save("spell",  *notes([523, 659, 784, 1047], .05, .22, "sine", .35), tone(4000, 9000, .35, "noise", .06, 2))
save("attack", tone(6000, 1200, .16, "noise", .4, 2), tone(420, 120, .16, "tri", .3))
save("hit",    tone(2400, 500, .2, "noise", .6, 4), tone(190, 55, .22, "square", .35, 4))
save("shield", tone(1400, 1380, .3, "tri", .35, 5), tone(2110, 2090, .3, "sine", .25, 5))
save("death",  tone(330, 60, .45, "square", .28, 2.5), tone(1500, 300, .4, "noise", .22, 3))
save("heal",   *notes([659, 880, 1175], .08, .3, "sine"))
save("turn",   *notes([392, 587], .1, .3))
save("error",  tone(180, 150, .14, "square", .22, 2))
save("win",    *notes([523, 659, 784, 1047, 784, 1047], .13, .5), *notes([262, 330, 392, 523, 392, 523], .13, .5, "square", .12))
save("lose",   *notes([392, 349, 311, 233], .2, .6), *notes([98, 87, 78, 58], .2, .6, "square", .14))
