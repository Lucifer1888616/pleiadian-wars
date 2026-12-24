#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Draws every sprite, portrait and background in the game. No art is imported.

Run from anywhere:  python3 tools/gen_art.py
Output goes to assets/. Colours are snapped to the 9-bit Mega Drive palette.
"""
import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets")
LEVELS = [0, 36, 73, 109, 146, 182, 219, 255]


def md(c):
    """Snap a colour to the nearest Mega Drive level."""
    rgb = tuple(min(LEVELS, key=lambda v: abs(v - x)) for x in c[:3])
    return rgb + ((c[3],) if len(c) > 3 else (255,))


def shade(c, f):
    if f >= 1:
        return md(tuple(int(x + (255 - x) * (f - 1)) for x in c[:3]))
    return md(tuple(int(x * f) for x in c[:3]))


INK = md((16, 8, 24))
GOLD = md((255, 200, 40))
EMERALD = md((0, 170, 110))
EMERALD_D = md((0, 100, 80))
IVORY = md((235, 235, 210))
TURQ = md((40, 210, 200))
LAPIS = md((40, 70, 190))
SKIN = md((235, 175, 130))
RED = md((200, 30, 40))
CRIMSON = md((120, 0, 40))
STEEL = md((110, 110, 140))


def new(w, h, fill=(0, 0, 0, 0)):
    return Image.new("RGBA", (w, h), fill)


def outline(img, color=INK):
    """One pixel dark border around every opaque shape."""
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] == 255:
                    dst[x, y] = color
                    break
    return out


def capsule(d, a, b, r, color):
    """A shaded limb from a to b with radius r."""
    def stroke(off, rad, col):
        ax, ay = a[0] + off[0], a[1] + off[1]
        bx, by = b[0] + off[0], b[1] + off[1]
        n = int(max(abs(bx - ax), abs(by - ay))) + 1
        for i in range(n + 1):
            t = i / n
            x, y = ax + (bx - ax) * t, ay + (by - ay) * t
            d.ellipse([round(x - rad), round(y - rad), round(x + rad), round(y + rad)], fill=col)
    stroke((0, 0), r, shade(color, 0.6))
    if r >= 1:
        stroke((-0.5, -0.5), r - 0.6, color)
    if r >= 2:
        stroke((-1.0, -1.0), r - 1.8, shade(color, 1.35))


def polar(p, ang, length):
    """Angle in degrees, 0 is straight down, positive swings forward (right)."""
    a = math.radians(ang)
    return (p[0] + math.sin(a) * length, p[1] + math.cos(a) * length)


# --------------------------------------------------------------------------
# Humanoid rig
# --------------------------------------------------------------------------
FW, FH = 56, 56          # frame size for ordinary characters
FOOT = (26, 53)          # where the feet stand inside a frame

# Frame order. src/assets.gd holds the same table.
ANIMS = ["idle0", "idle1", "walk0", "walk1", "walk2", "walk3", "walk4", "walk5",
         "crouch", "jump0", "jump1", "shoot0", "shoot1", "cshoot0", "cshoot1",
         "melee0", "melee1", "melee2", "hurt", "dead0", "dead1", "dead2"]


def pose(name):
    p = dict(hip=0, lean=4, legs=[(8, 2), (-8, -6)], arms=[(14, 40), (-10, 20)],
             aim=False, swing=None, head=0)
    if name == "idle1":
        p["hip"] = 1
        p["arms"] = [(16, 44), (-12, 18)]
    elif name.startswith("walk"):
        i = int(name[-1])
        cyc = [(34, 18, -26, -36), (20, -8, -6, -62), (-2, -4, 8, -48),
               (-26, -36, 34, 18), (-6, -62, 20, -8), (8, -48, -2, -4)][i]
        p["legs"] = [(cyc[0], cyc[1]), (cyc[2], cyc[3])]
        p["arms"] = [(-cyc[0] * 0.6 + 8, -cyc[0] * 0.3 + 45), (-cyc[2] * 0.6, -cyc[2] * 0.3 + 25)]
        p["hip"] = [1, 0, -1, 1, 0, -1][i]
        p["lean"] = 7
    elif name in ("crouch", "cshoot0", "cshoot1"):
        p["hip"] = 11
        p["lean"] = 16
        p["legs"] = [(88, -10), (30, -86)]
        p["arms"] = [(30, 80), (10, 60)]
    elif name == "jump0":
        p["legs"] = [(62, -20), (-4, -70)]
        p["arms"] = [(60, 130), (-40, -10)]
        p["hip"] = -2
    elif name == "jump1":
        p["legs"] = [(30, 4), (-30, -54)]
        p["arms"] = [(80, 110), (-60, -30)]
    elif name == "hurt":
        p["lean"] = -20
        p["arms"] = [(-60, -30), (70, 100)]
        p["legs"] = [(26, -10), (-14, -20)]
        p["head"] = -2
    elif name.startswith("melee"):
        i = int(name[-1])
        p["legs"] = [(34, 6), (-28, -16)]
        p["swing"] = i
        p["arms"] = [[(-130, -160), (-60, -100)], [(70, 92), (50, 80)], [(40, 30), (20, 40)]][i]
        p["lean"] = [-8, 18, 22][i]
        p["hip"] = 2
    if name in ("shoot0", "shoot1", "cshoot0", "cshoot1"):
        p["aim"] = True
        if name.startswith("shoot"):
            p["legs"] = [(18, 4), (-20, -8)]
        kick = 1 if name.endswith("1") else 0
        p["arms"] = [(78 + kick * 8, 92 + kick * 12), (60, 100)]
    return p


def humanoid(style, name):
    """Return one frame facing right."""
    img = new(FW, FH)
    d = ImageDraw.Draw(img)
    if name.startswith("dead"):
        return corpse(style, int(name[-1]))
    p = pose(name)
    bulk = style.get("bulk", 0)
    foot = (FOOT[0], FOOT[1])
    thigh, shin = 10, 10
    hip = (foot[0], foot[1] - 19 + p["hip"])
    lean = math.radians(p["lean"])
    torso = 14
    chest = (hip[0] + math.sin(lean) * torso, hip[1] - math.cos(lean) * torso)
    neck = (chest[0] + math.sin(lean) * 2, chest[1] - 2)
    head = (neck[0] + 1 + p["head"], neck[1] - 4)
    suit, legc = style["suit"], style["legs"]

    def leg(i, col, boot):
        th, sh = p["legs"][i]
        base = (hip[0] + (1 if i == 0 else -2), hip[1])
        knee = polar(base, th, thigh)
        ankle = polar(knee, sh, shin)
        if ankle[1] > foot[1] - 1:
            ankle = (ankle[0], foot[1] - 1)
        capsule(d, base, knee, 2.6 + bulk * 0.6, col)
        capsule(d, knee, ankle, 2.1 + bulk * 0.5, col)
        capsule(d, (knee[0], knee[1] + 4), ankle, 2.2 + bulk * 0.5, boot)
        d.rectangle([round(ankle[0] - 2), round(ankle[1]), round(ankle[0] + 4), round(ankle[1] + 2)], fill=boot)

    def arm(i, col, hand):
        up, fore = p["arms"][i]
        sh = (chest[0] + (1 if i == 0 else -2), chest[1] + 2)
        elbow = polar(sh, up, 7)
        wrist = polar(elbow, fore, 7)
        capsule(d, sh, elbow, 2.0 + bulk * 0.7, col)
        capsule(d, elbow, wrist, 1.6 + bulk * 0.7, style["gauntlet"])
        d.rectangle([round(wrist[0] - 1), round(wrist[1] - 1), round(wrist[0] + 1), round(wrist[1] + 1)], fill=hand)
        return wrist

    # Back to front.
    if style.get("cloak"):
        sway = {"walk": 4, "jump": 7}.get(name[:4], 1)
        d.polygon([(chest[0] - 3, chest[1]), (chest[0] + 1, chest[1]),
                   (hip[0] - 3, hip[1] + 8), (hip[0] - 9 - sway, hip[1] + 11),
                   (chest[0] - 7 - sway // 2, chest[1] + 9)], fill=style["cloak"])
        d.line([(chest[0] - 4, chest[1] + 2), (hip[0] - 7 - sway, hip[1] + 9)], fill=shade(style["cloak"], 0.6))
    arm_back = arm(1, shade(suit, 0.6), shade(style["skin"], 0.7))
    leg(1, shade(legc, 0.62), shade(style["boot"], 0.65))
    leg(0, legc, style["boot"])
    capsule(d, (hip[0], hip[1] - 1), (chest[0], chest[1] + 3), 3.6 + bulk, suit)
    capsule(d, (chest[0] - 1, chest[1] + 3), (chest[0] + 1, chest[1] + 2), 4.4 + bulk, suit)
    # belt and emblem
    d.line([(hip[0] - 4 - bulk, hip[1] - 1), (hip[0] + 3 + bulk, hip[1] - 1)], fill=style["trim"], width=2)
    ex, ey = round(chest[0] + 2), round(chest[1] + 3)
    if style.get("ankh"):
        d.line([(ex, ey), (ex, ey + 5)], fill=GOLD)
        d.line([(ex - 2, ey + 1), (ex + 2, ey + 1)], fill=GOLD)
        d.ellipse([ex - 1, ey - 3, ex + 1, ey], outline=GOLD)
    else:
        d.rectangle([ex - 1, ey, ex + 1, ey + 2], fill=style["trim"])
    if style.get("tabard"):
        d.polygon([(hip[0] - 3, hip[1]), (hip[0] + 3, hip[1]), (hip[0] + 2, hip[1] + 8),
                   (hip[0] - 2, hip[1] + 8)], fill=style["tabard"])
        d.line([(hip[0], hip[1] + 1), (hip[0], hip[1] + 7)], fill=GOLD)

    draw_head(d, style, head)

    if style.get("pauldron"):
        px, py = chest[0] - 1, chest[1] + 1
        d.ellipse([px - 4 - bulk, py - 3, px + 4 + bulk, py + 4], fill=style["pauldron"])
        d.arc([px - 4 - bulk, py - 3, px + 4 + bulk, py + 4], 180, 360, fill=GOLD)
    wrist = arm(0, suit, style["skin"])

    weapon = style.get("weapon")
    wx, wy = round(wrist[0]), round(wrist[1])
    if p["aim"]:
        big = weapon in ("rifle",)
        length = 13 if big else 7
        d.rectangle([wx - 1, wy - 2, wx + length, wy], fill=STEEL)
        d.line([(wx, wy - 2), (wx + length, wy - 2)], fill=shade(STEEL, 1.4))
        d.rectangle([wx - 1, wy, wx + 1, wy + 3], fill=shade(STEEL, 0.6))
        d.point((wx + length, wy - 1), fill=style["glow"])
    elif p["swing"] is not None:
        ang = [-150, 95, 40][p["swing"]]
        kind = style.get("melee", "blade")
        length = {"blade": 15, "sword": 21, "staff": 17, "claw": 9}[kind]
        tip = polar(wrist, ang, length)
        if p["swing"] == 1:
            d.arc([wx - length, wy - length, wx + length, wy + length], 285, 40, fill=shade(style["glow"], 1.5))
        capsule(d, wrist, tip, 1.3 if kind != "sword" else 1.9, style["glow"])
        if kind == "staff":
            tail = polar(wrist, ang + 180, 9)
            capsule(d, tail, wrist, 1.0, GOLD)
            d.ellipse([tip[0] - 2, tip[1] - 2, tip[0] + 2, tip[1] + 2], fill=GOLD)
        else:
            d.line([polar(wrist, ang - 90, 3), polar(wrist, ang + 90, 3)], fill=GOLD)
    elif style.get("melee") == "staff" and name[:4] in ("idle", "walk"):
        capsule(d, (wx - 1, wy - 17), (wx + 2, wy + 16), 0.7, GOLD)
        d.ellipse([wx - 3, wy - 21, wx + 1, wy - 17], fill=TURQ)
    elif weapon and name[:4] in ("idle", "walk", "crou"):
        d.rectangle([wx, wy - 1, wx + (8 if weapon == "rifle" else 4), wy + 1], fill=STEEL)
    return outline(img)


def draw_head(d, style, head):
    hx, hy = round(head[0]), round(head[1])
    skin = style["skin"]
    d.ellipse([hx - 4, hy - 4, hx + 3, hy + 4], fill=skin)
    d.rectangle([hx - 1, hy + 2, hx + 3, hy + 4], fill=skin)
    d.line([(hx - 2, hy + 3), (hx - 2, hy + 4)], fill=shade(skin, 0.7))
    kind = style["headgear"]
    if kind == "hair":            # short brown hair, brown eyes
        h = style["hair"]
        d.chord([hx - 5, hy - 6, hx + 4, hy + 3], 160, 360, fill=h)
        d.rectangle([hx - 5, hy - 2, hx - 3, hy + 2], fill=h)
        d.line([(hx - 2, hy - 5), (hx + 2, hy - 5)], fill=shade(h, 1.4))
        d.point((hx + 4, hy - 2), fill=h)
        d.point((hx + 1, hy), fill=md((73, 36, 0)))
    elif kind == "helm":          # knight helm with a crest
        a = style["helm"]
        d.ellipse([hx - 5, hy - 6, hx + 4, hy + 5], fill=a)
        d.line([(hx - 4, hy - 4), (hx + 1, hy - 5)], fill=shade(a, 1.4))
        d.rectangle([hx, hy - 1, hx + 4, hy], fill=INK)
        d.point((hx + 2, hy - 1), fill=TURQ)
        d.polygon([(hx - 3, hy - 6), (hx + 1, hy - 9), (hx - 8, hy - 8), (hx - 6, hy - 3)], fill=EMERALD)
        d.line([(hx - 4, hy + 4), (hx + 3, hy + 4)], fill=GOLD)
    elif kind == "topknot":       # Master Sean: cropped head, knot, gold circlet
        h = style["hair"]
        d.chord([hx - 5, hy - 5, hx + 3, hy + 1], 170, 350, fill=h)
        d.ellipse([hx - 6, hy - 8, hx - 2, hy - 4], fill=h)
        d.line([(hx - 4, hy - 3), (hx + 3, hy - 3)], fill=GOLD)
        d.point((hx + 2, hy - 3), fill=TURQ)
        d.point((hx + 1, hy), fill=INK)
        d.line([(hx + 0, hy + 3), (hx + 3, hy + 3)], fill=shade(h, 1.3))
    elif kind == "visor":         # imperial soldier
        a = style["helm"]
        d.ellipse([hx - 5, hy - 6, hx + 4, hy + 4], fill=a)
        d.line([(hx - 3, hy - 5), (hx + 1, hy - 5)], fill=shade(a, 1.5))
        d.rectangle([hx - 1, hy - 2, hx + 4, hy], fill=style["glow"])
        d.point((hx + 3, hy - 2), fill=md((255, 255, 255)))
        d.polygon([(hx - 2, hy - 6), (hx - 1, hy - 9), (hx + 2, hy - 6)], fill=a)
    elif kind == "hood":          # acolyte
        a = style["helm"]
        d.polygon([(hx - 6, hy + 5), (hx - 6, hy - 3), (hx - 1, hy - 8), (hx + 4, hy - 4), (hx + 3, hy - 2),
                   (hx - 1, hy - 2), (hx - 1, hy + 5)], fill=a)
        d.rectangle([hx - 1, hy - 2, hx + 3, hy + 3], fill=INK)
        d.point((hx + 1, hy - 1), fill=style["glow"])
        d.point((hx + 3, hy - 1), fill=style["glow"])
    elif kind == "blank":         # an empty vessel: no face yet
        d.ellipse([hx - 4, hy - 5, hx + 3, hy + 4], fill=shade(skin, 1.3))
        d.line([(hx + 1, hy), (hx + 3, hy)], fill=shade(skin, 0.6))
        d.point((hx - 2, hy - 3), fill=style["glow"])
    elif kind == "mantid":
        g = style["skin"]
        d.polygon([(hx - 5, hy - 4), (hx + 2, hy - 6), (hx + 6, hy - 1), (hx + 2, hy + 5), (hx - 2, hy + 2)], fill=g)
        d.ellipse([hx + 0, hy - 4, hx + 4, hy], fill=style["glow"])
        d.line([(hx - 1, hy - 5), (hx - 5, hy - 10)], fill=shade(g, 0.7))
        d.line([(hx + 1, hy - 5), (hx + 3, hy - 11)], fill=shade(g, 0.7))
        d.line([(hx + 3, hy + 3), (hx + 5, hy + 5)], fill=shade(g, 0.6))


def corpse(style, stage):
    """Falling and lying frames."""
    base = humanoid(style, "hurt")
    if stage == 0:
        return base.rotate(30, resample=Image.NEAREST, center=(FOOT[0], FOOT[1] - 8))
    standing = humanoid(style, "idle0")
    lying = standing.rotate(90, resample=Image.NEAREST, center=(FOOT[0], FOOT[1] - 20))
    box = lying.getbbox()
    out = new(FW, FH)
    crop = lying.crop(box)
    y = FOOT[1] - crop.height + 2 - (6 if stage == 1 else 0)
    out.paste(crop, (max(0, FOOT[0] - crop.width // 2 - 6), y))
    return out


STYLES = {
    "moshe": dict(suit=IVORY, legs=md((219, 219, 219)), boot=EMERALD_D, gauntlet=EMERALD, trim=GOLD, skin=SKIN,
                  headgear="hair", hair=md((146, 73, 36)), cloak=EMERALD_D, ankh=True, tabard=EMERALD,
                  pauldron=EMERALD, glow=md((73, 255, 182)), weapon="pistol", melee="blade"),
    "jacob": dict(suit=EMERALD, legs=md((219, 219, 182)), boot=md((182, 146, 36)), gauntlet=IVORY, trim=GOLD,
                  skin=SKIN, headgear="helm", helm=IVORY, ankh=True, pauldron=IVORY, bulk=1.3,
                  glow=md((73, 219, 255)), weapon="rifle", melee="sword", tabard=IVORY),
    "sean": dict(suit=md((36, 36, 36)), legs=md((0, 73, 73)), boot=md((36, 36, 73)), gauntlet=GOLD, trim=GOLD,
                 skin=md((219, 146, 109)), headgear="topknot", hair=md((73, 36, 36)), tabard=EMERALD,
                 glow=md((109, 255, 219)), weapon="pistol", melee="staff"),
    "legionnaire": dict(suit=CRIMSON, legs=md((73, 36, 73)), boot=md((36, 36, 36)), gauntlet=md((73, 36, 36)),
                        trim=RED, skin=md((109, 146, 73)), headgear="visor", helm=md((73, 36, 73)),
                        glow=md((255, 73, 36)), weapon="pistol", melee="blade"),
    "acolyte": dict(suit=md((73, 0, 109)), legs=md((36, 0, 73)), boot=md((36, 36, 36)), gauntlet=md((109, 73, 146)),
                    trim=md((182, 36, 219)), skin=md((109, 146, 73)), headgear="hood", helm=md((73, 0, 109)),
                    glow=md((255, 36, 219)), melee="blade", tabard=md((109, 0, 73))),
    "trooper": dict(suit=md((73, 73, 109)), legs=md((36, 36, 73)), boot=md((36, 36, 36)), gauntlet=md((109, 0, 36)),
                    trim=RED, skin=md((109, 146, 73)), headgear="visor", helm=md((109, 0, 36)), bulk=0.8,
                    pauldron=md((109, 0, 36)), glow=md((255, 182, 0)), weapon="rifle", melee="blade"),
    "mantid": dict(suit=md((73, 109, 36)), legs=md((73, 73, 36)), boot=md((36, 36, 0)), gauntlet=md((146, 182, 73)),
                   trim=md((219, 219, 109)), skin=md((146, 182, 73)), headgear="mantid",
                   glow=md((255, 219, 0)), melee="claw"),
}


STYLES.update({
    "mercenary": dict(suit=md((109, 109, 73)), legs=md((73, 73, 73)), boot=md((73, 36, 0)), gauntlet=md((219, 146, 36)),
                      trim=md((0, 219, 219)), skin=md((146, 109, 182)), headgear="visor", helm=md((73, 73, 73)),
                      glow=md((0, 255, 219)), weapon="rifle", melee="blade", cloak=md((109, 73, 36))),
    "guard": dict(suit=md((146, 73, 36)), legs=md((73, 36, 36)), boot=md((36, 36, 36)), gauntlet=STEEL,
                  trim=md((219, 219, 219)), skin=md((109, 146, 73)), headgear="visor", helm=STEEL, bulk=1.0,
                  pauldron=md((73, 73, 73)), glow=md((109, 219, 255)), weapon="pistol", melee="staff"),
    "inquisitor": dict(suit=md((36, 0, 36)), legs=md((36, 0, 0)), boot=md((36, 36, 36)), gauntlet=md((146, 0, 36)),
                       trim=GOLD, skin=md((109, 146, 73)), headgear="hood", helm=md((109, 0, 36)),
                       glow=md((255, 219, 0)), melee="staff", cloak=md((73, 0, 0)), tabard=md((36, 36, 36))),
})


STYLES.update({
    "vessel": dict(suit=md((219, 182, 182)), legs=md((182, 146, 146)), boot=md((146, 109, 109)),
                   gauntlet=md((219, 182, 182)), trim=md((73, 182, 219)), skin=md((219, 182, 182)),
                   headgear="blank", glow=md((73, 219, 255)), melee="claw", bulk=0.9),
    "usher": dict(suit=md((219, 219, 182)), legs=md((182, 182, 146)), boot=md((146, 109, 36)), gauntlet=GOLD,
                  trim=md((182, 219, 36)), skin=md((146, 182, 146)), headgear="visor", helm=GOLD,
                  glow=md((219, 36, 255)), weapon="pistol", melee="staff", tabard=md((109, 146, 0))),
})


STYLES.update({
    "sentry": dict(suit=md((182, 146, 109)), legs=md((109, 109, 109)), boot=md((73, 73, 73)), gauntlet=STEEL,
                   trim=md((0, 219, 255)), skin=md((182, 182, 182)), headgear="visor", helm=md((182, 146, 73)),
                   glow=md((0, 219, 255)), weapon="pistol", melee="blade"),
    "enforcer": dict(suit=md((73, 73, 73)), legs=md((36, 36, 73)), boot=md((36, 36, 36)), gauntlet=md((219, 146, 36)),
                     trim=md((255, 146, 0)), skin=md((146, 146, 146)), headgear="visor", helm=md((36, 36, 36)),
                     bulk=1.6, pauldron=md((219, 146, 36)), glow=md((255, 73, 0)), weapon="rifle", melee="blade"),
})


STYLES.update({
    "priest": dict(suit=md((219, 219, 182)), legs=md((182, 182, 146)), boot=md((146, 109, 36)), gauntlet=GOLD,
                   trim=LAPIS, skin=md((182, 109, 73)), headgear="hood", helm=LAPIS, glow=md((255, 73, 36)),
                   weapon="pistol", melee="staff", tabard=LAPIS),
    "pleiad": dict(suit=md((73, 109, 219)), legs=md((36, 73, 146)), boot=md((36, 36, 73)), gauntlet=md((219, 219, 255)),
                   trim=md((219, 219, 255)), skin=SKIN, headgear="visor", helm=md((182, 182, 255)),
                   glow=md((0, 255, 255)), weapon="pistol", melee="blade"),
})


def sheets():
    for key, st in STYLES.items():
        sheet = new(FW * len(ANIMS), FH)
        for i, a in enumerate(ANIMS):
            sheet.paste(humanoid(st, a), (FW * i, 0))
        sheet.save(f"{ROOT}/sprites/{key}.png")


# --------------------------------------------------------------------------
# Bosses: 96x88 frames, order: idle0 idle1 walk0 walk1 attack0 attack1 hurt dead
# --------------------------------------------------------------------------
BW, BH = 96, 88
BOSS_ANIMS = ["idle0", "idle1", "walk0", "walk1", "shoot0", "shoot1", "hurt", "dead0"]


def scaled_boss(style, extra, scale=1.5):
    frames = []
    table = {"idle0": "idle0", "idle1": "idle1", "walk0": "walk0", "walk1": "walk3",
             "shoot0": "shoot0", "shoot1": "shoot1", "hurt": "hurt", "dead0": "dead2"}
    for a in BOSS_ANIMS:
        small = humanoid(style, table[a])
        big = small.resize((int(FW * scale), int(FH * scale)), Image.NEAREST)
        f = new(BW, BH)
        ox = BW // 2 - int(FOOT[0] * scale)
        oy = BH - 4 - int(FOOT[1] * scale)
        if extra and a != "dead0":
            extra(f, a, behind=True)
        f.alpha_composite(big, (max(ox, 0), max(oy, 0)), (max(-ox, 0), max(-oy, 0)))
        if extra and a != "dead0":
            extra(f, a, behind=False)
        frames.append(f)
    return frames


def commander_extra(f, a, behind):
    d = ImageDraw.Draw(f)
    bob = 1 if a in ("idle1", "walk1") else 0
    if behind:
        d.polygon([(42, 24 + bob), (52, 24 + bob), (46, 74), (26, 80), (18, 76), (30, 48)], fill=md((146, 0, 36)))
        d.line([(40, 28), (24, 74)], fill=md((73, 0, 36)), width=2)
        d.line([(46, 30), (34, 76)], fill=md((73, 0, 36)), width=1)
    else:
        # horned command crest and six-faced medallion
        d.polygon([(46, 14 + bob), (40, 3 + bob), (50, 10 + bob)], fill=GOLD)
        d.polygon([(56, 13 + bob), (66, 4 + bob), (58, 16 + bob)], fill=GOLD)
        cx, cy = 52, 36 + bob
        d.polygon([(cx + 4 * math.cos(math.radians(k)), cy + 4 * math.sin(math.radians(k)))
                   for k in range(0, 360, 60)], fill=INK, outline=GOLD)
        d.point((cx, cy), fill=md((255, 36, 36)))


def walker_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        step = {"walk0": 6, "walk1": -6}.get(a, 0)
        drop = 18 if a == "dead0" else (1 if a == "idle1" else 0)
        body = md((109, 36, 36))
        for side, s in ((-1, -step), (1, step)):
            hip = (48 + side * 12, 46 + drop)
            knee = (48 + side * 26 + s, 58 + drop)
            foot = (48 + side * 20 + s, 82)
            capsule(d, hip, knee, 5, shade(STEEL, 0.8))
            capsule(d, knee, foot, 4, STEEL)
            d.rectangle([foot[0] - 9, 80, foot[0] + 9, 84], fill=shade(STEEL, 0.7))
        d.polygon([(22, 26 + drop), (38, 14 + drop), (66, 14 + drop), (80, 28 + drop), (74, 50 + drop),
                   (30, 50 + drop)], fill=body)
        d.line([(24, 27 + drop), (39, 16 + drop), (65, 16 + drop)], fill=shade(body, 1.5), width=2)
        d.rectangle([30, 40 + drop, 74, 46 + drop], fill=shade(body, 0.6))
        for x in range(34, 72, 8):
            d.rectangle([x, 41 + drop, x + 3, 45 + drop], fill=GOLD)
        eye = md((255, 255, 255)) if a == "hurt" else md((255, 146, 0))
        d.ellipse([58, 22 + drop, 74, 36 + drop], fill=INK)
        d.ellipse([62, 25 + drop, 72, 33 + drop], fill=eye if a != "dead0" else md((73, 36, 36)))
        rec = 3 if a == "shoot1" else 0
        d.rectangle([62 - rec, 42 + drop, 94 - rec, 49 + drop], fill=STEEL)
        d.line([(62 - rec, 43 + drop), (94 - rec, 43 + drop)], fill=shade(STEEL, 1.5))
        d.rectangle([30, 8 + drop, 44, 16 + drop], fill=shade(body, 0.8))
        for x in (32, 36, 40):
            d.line([(x, 8 + drop), (x, 4 + drop)], fill=STEEL)
        out.append(outline(f))
    return out


def construct_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        lift = {"idle1": 2, "walk1": 3}.get(a, 0) - (0 if a != "dead0" else -26)
        cx, cy = 48, 38 + lift
        metal = md((146, 109, 73))
        d.ellipse([cx - 40, cy - 8, cx + 40, cy + 12], outline=md((219, 182, 109)), width=3)
        d.ellipse([cx - 22, cy - 24, cx + 22, cy + 24], fill=metal)
        d.arc([cx - 20, cy - 22, cx + 20, cy + 22], 160, 290, fill=shade(metal, 1.6), width=2)
        d.arc([cx - 22, cy - 24, cx + 22, cy + 24], 20, 130, fill=shade(metal, 0.5), width=4)
        glow = md((255, 255, 255)) if a in ("hurt", "shoot1") else md((0, 219, 255))
        if a == "dead0":
            glow = md((36, 36, 73))
        d.ellipse([cx - 1, cy - 11, cx + 19, cy + 9], fill=INK)
        d.ellipse([cx + 4, cy - 6, cx + 16, cy + 6], fill=glow)
        d.ellipse([cx + 10, cy - 3, cx + 13, cy], fill=md((255, 255, 255)))
        d.arc([cx - 40, cy - 8, cx + 40, cy + 12], 0, 180, fill=md((255, 219, 146)), width=3)
        for k in (-30, -12, 12, 30):
            d.rectangle([cx + k - 1, cy + 8, cx + k + 1, cy + 14], fill=STEEL)
        d.line([(cx, cy - 24), (cx, cy - 34)], fill=STEEL, width=2)
        d.ellipse([cx - 3, cy - 38, cx + 3, cy - 32], fill=md((255, 36, 36)))
        out.append(outline(f))
    return out


def six_faces(f, a, behind):
    """A hovering crown of six masks."""
    if not behind:
        return
    d = ImageDraw.Draw(f)
    bob = 1 if a in ("idle1", "walk1") else 0
    d.ellipse([22, 2 + bob, 80, 54 + bob], outline=md((182, 146, 36)), width=2)
    for k in range(6):
        ang = math.radians(k * 60 - 90)
        x, y = 51 + math.cos(ang) * 30, 29 + bob + math.sin(ang) * 25
        d.polygon([(x - 5, y - 5), (x + 5, y - 5), (x + 4, y + 3), (x, y + 6), (x - 4, y + 3)],
                  fill=md((73, 0, 36)), outline=GOLD)
        d.point([(x - 2, y - 1), (x + 2, y - 1)], fill=md((255, 219, 0)))


def forge_frames():
    out = []
    for a in BOSS_ANIMS:
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 16 if a == "dead0" else (1 if a == "idle1" else 0)
        step = {"walk0": 4, "walk1": -4}.get(a, 0)
        stone = md((73, 36, 73))
        hot = md((255, 255, 182)) if a in ("hurt", "shoot1") else md((255, 109, 0))
        if a == "dead0":
            hot = md((73, 36, 36))
        for x in (26, 58):
            capsule(d, (x + 6, 56 + drop), (x + 6 + step, 80), 7, shade(stone, 0.8))
            d.rectangle([x - 3 + step, 78, x + 17 + step, 84], fill=shade(stone, 0.6))
        d.polygon([(18, 24 + drop), (34, 12 + drop), (64, 12 + drop), (80, 24 + drop), (70, 60 + drop),
                   (28, 60 + drop)], fill=stone)
        d.line([(19, 25 + drop), (35, 14 + drop), (63, 14 + drop)], fill=shade(stone, 1.6), width=2)
        d.rectangle([34, 34 + drop, 64, 52 + drop], fill=INK)
        d.rectangle([36, 36 + drop, 62, 50 + drop], fill=hot)
        for x in range(40, 62, 6):
            d.line([(x, 34 + drop), (x, 52 + drop)], fill=INK, width=2)
        d.rectangle([40, 2 + drop, 60, 14 + drop], fill=shade(stone, 0.9))
        d.rectangle([48, 6 + drop, 60, 9 + drop], fill=hot)
        arm = 8 if a in ("shoot0", "shoot1") else 0
        for x, dy in ((14, 0), (84, -arm)):
            capsule(d, (x, 26 + drop), (x + (4 if x > 40 else -4), 52 + drop + dy), 7, stone)
            d.ellipse([x - 8, 50 + drop + dy, x + 10, 66 + drop + dy], fill=shade(stone, 1.2))
            d.line([(x - 4, 60 + drop + dy), (x + 6, 60 + drop + dy)], fill=hot, width=2)
        out.append(outline(f))
    return out


def gunship_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        y = 56 + (1 if a in ("idle1", "walk1") else 0) + (14 if a == "dead0" else 0)
        hull = md((146, 36, 36))
        d.polygon([(4, y - 6), (30, y - 20), (66, y - 20), (92, y - 2), (70, y + 10), (24, y + 10)], fill=hull)
        d.line([(5, y - 6), (31, y - 19), (65, y - 19), (90, y - 3)], fill=shade(hull, 1.6), width=2)
        d.polygon([(56, y - 18), (68, y - 18), (84, y - 5), (60, y - 5)],
                  fill=md((255, 255, 255)) if a == "hurt" else md((255, 182, 36)))
        d.polygon([(18, y - 8), (44, y - 8), (30, y - 34), (20, y - 32)], fill=shade(hull, 0.7))
        d.rectangle([22, y + 8, 40, y + 16], fill=STEEL)
        d.rectangle([52, y + 8, 82, y + 13], fill=STEEL)
        d.rectangle([4, y - 4, 14, y + 4], fill=shade(STEEL, 0.7))
        if a != "dead0":
            flare = 8 + (i % 2) * 6
            d.polygon([(4, y - 3), (4 - flare, y), (4, y + 3)], fill=md((0, 219, 255)))
        for x in range(28, 56, 8):
            d.rectangle([x, y - 2, x + 3, y + 1], fill=GOLD)
        out.append(outline(f))
    return out


def turret():
    sheet = new(56, 32)
    for i, hot in enumerate((False, True)):
        f = new(28, 32)
        d = ImageDraw.Draw(f)
        d.polygon([(6, 31), (9, 18), (19, 18), (22, 31)], fill=md((73, 73, 109)))
        d.ellipse([5, 4, 21, 20], fill=md((146, 36, 36)))
        d.arc([7, 6, 19, 18], 170, 280, fill=md((255, 146, 109)))
        d.rectangle([16, 9, 26, 13], fill=STEEL)
        d.ellipse([10, 9, 15, 14], fill=md((255, 255, 109)) if hot else INK)
        sheet.paste(outline(f), (28 * i, 0))
    sheet.save(f"{ROOT}/sprites/turret.png")


def architect_crest(f, a, behind):
    d = ImageDraw.Draw(f)
    bob = 1 if a in ("idle1", "walk1") else 0
    if behind:
        for dx, dy in ((-26, -6), (-18, -16), (20, -16), (28, -6)):
            d.line([(48, 30 + bob), (48 + dx, 14 + dy + bob)], fill=md((146, 109, 219)), width=2)
            d.ellipse([46 + dx, 12 + dy + bob, 50 + dx, 16 + dy + bob], fill=GOLD)


def sentinel_frames():
    out = []
    for a in BOSS_ANIMS:
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        step = {"walk0": 5, "walk1": -5}.get(a, 0)
        drop = 18 if a == "dead0" else (1 if a == "idle1" else 0)
        shell = md((73, 109, 36))
        for k, x in enumerate((20, 38, 58)):
            s_ = step if k % 2 == 0 else -step
            capsule(d, (x + 6, 56 + drop), (x - 2 + s_, 68 + drop), 3, shade(shell, 0.8))
            capsule(d, (x - 2 + s_, 68 + drop), (x + 4 + s_, 83), 2.5, shade(shell, 0.7))
        d.ellipse([6, 32 + drop, 62, 68 + drop], fill=shell)
        for x in (18, 30, 42):
            d.arc([x - 8, 34 + drop, x + 8, 66 + drop], 270, 90, fill=shade(shell, 0.55), width=2)
        d.arc([8, 34 + drop, 60, 66 + drop], 190, 320, fill=shade(shell, 1.6), width=2)
        capsule(d, (54, 48 + drop), (68, 30 + drop), 8, shell)
        d.polygon([(62, 18 + drop), (78, 22 + drop), (84, 34 + drop), (68, 38 + drop)], fill=shade(shell, 1.2))
        eye = md((255, 255, 255)) if a == "hurt" else md((255, 219, 0))
        d.ellipse([70, 23 + drop, 78, 30 + drop], fill=eye if a != "dead0" else INK)
        d.line([(66, 19 + drop), (56, 4 + drop)], fill=shade(shell, 0.8), width=2)
        lift = -10 if a in ("shoot0", "shoot1") else 0
        for off, col in ((0, shade(shell, 1.3)), (8, shade(shell, 0.9))):   # scythe arms
            capsule(d, (62 - off, 46 + drop), (80 - off, 52 + drop + lift), 3.5, col)
            d.polygon([(80 - off, 50 + drop + lift), (94 - off, 56 + drop + lift), (86 - off, 78 + drop + lift),
                       (86 - off, 60 + drop + lift)], fill=md((219, 219, 146)))
        out.append(outline(f))
    return out


def guardian_frames():
    """A counterfeit temple colossus: plainly a machine, never Min-Hapi's likeness."""
    out = []
    for a in BOSS_ANIMS:
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 14 if a == "dead0" else (1 if a == "idle1" else 0)
        step = {"walk0": 4, "walk1": -4}.get(a, 0)
        gold = md((219, 182, 36))
        for x in (34, 54):
            d.rectangle([x + step, 56 + drop, x + 10 + step, 82], fill=shade(gold, 0.6))
            d.rectangle([x - 3 + step, 80, x + 14 + step, 84], fill=gold)
        d.polygon([(30, 24 + drop), (68, 24 + drop), (60, 58 + drop), (38, 58 + drop)], fill=gold)
        d.line([(31, 25 + drop), (67, 25 + drop)], fill=shade(gold, 1.6), width=2)
        d.rectangle([40, 8 + drop, 60, 26 + drop], fill=shade(gold, 0.85))
        d.polygon([(40, 10 + drop), (30, 30 + drop), (40, 26 + drop)], fill=md((36, 36, 146)))
        d.polygon([(60, 10 + drop), (70, 30 + drop), (60, 26 + drop)], fill=md((36, 36, 146)))
        eye = md((255, 255, 255)) if a == "hurt" else md((219, 36, 255))
        d.rectangle([48, 14 + drop, 62, 18 + drop], fill=eye if a != "dead0" else INK)
        d.rectangle([44, 2 + drop, 56, 8 + drop], fill=md((146, 219, 0)))
        d.ellipse([42, 32 + drop, 56, 46 + drop], fill=INK)
        d.ellipse([46, 36 + drop, 52, 42 + drop], fill=md((146, 255, 0)) if a != "dead0" else INK)
        arm = -12 if a in ("shoot0", "shoot1") else 0
        for x0, x1, dy in ((32, 14, 0), (66, 86, arm)):
            capsule(d, (x0, 28 + drop), (x1, 44 + drop + dy), 5, gold)
            capsule(d, (x1, 44 + drop + dy), (x1 + (8 if x1 > 48 else -4), 58 + drop + dy), 4, shade(gold, 0.8))
        out.append(outline(f))
    return out


def hatchling_and_vat():
    """The small mantid uses the common sheet layout; vats hold the captive."""
    g = md((146, 182, 36))
    sheet = new(FW * len(ANIMS), FH)
    for i, a in enumerate(ANIMS):
        f = new(FW, FH)
        d = ImageDraw.Draw(f)
        dead = a.startswith("dead")
        step = 0 if not a.startswith("walk") else [3, 1, -1, -3, -1, 1][int(a[-1])]
        y = 50 if dead else 43
        for k, x in enumerate((18, 24, 31)):
            d.line([(x, y + 2), (x + (step if k % 2 == 0 else -step), 52)], fill=shade(g, 0.6), width=2)
        d.ellipse([13, y - 4, 31, y + 6], fill=g)
        d.arc([15, y - 3, 29, y + 5], 180, 320, fill=shade(g, 1.5))
        d.polygon([(28, y - 8), (37, y - 5), (35, y + 1), (29, y)], fill=shade(g, 1.2))
        d.rectangle([33, y - 6, 35, y - 4], fill=md((255, 109, 0)))
        if a.startswith("melee"):
            d.line([(32, y + 1), (42, y - 6 + int(a[-1]) * 5)], fill=md((219, 219, 109)), width=2)
        sheet.paste(outline(f), (FW * i, 0))
    sheet.save(f"{ROOT}/sprites/hatchling.png")

    vats = new(28 * 3, 48)
    for i in range(3):
        f = new(28, 48)
        d = ImageDraw.Draw(f)
        freed = i == 2
        d.rectangle([3, 4, 24, 41], fill=md((36, 36, 73)) if freed else md((0, 109, 109)))
        if not freed:
            d.ellipse([10, 11 + i, 18, 19 + i], fill=md((182, 146, 146)))
            d.polygon([(9, 20 + i), (19, 20 + i), (17, 36 + i), (11, 36 + i)], fill=md((182, 146, 146)))
            for k in range(5):
                d.point((6 + k * 4, 38 - ((k * 9 + i * 5) % 28)), fill=md((182, 255, 255)))
        else:
            d.line([(8, 8), (14, 20), (10, 30)], fill=md((146, 219, 255)))
        d.line([(5, 6), (5, 38)], fill=md((182, 255, 255)))
        d.rectangle([1, 0, 26, 4], fill=STEEL)
        d.rectangle([1, 41, 26, 47], fill=STEEL)
        d.rectangle([11, 43, 16, 45], fill=md((73, 255, 109)) if freed else md((255, 73, 73)))
        vats.paste(outline(f), (28 * i, 0))
    vats.save(f"{ROOT}/sprites/vat.png")


def automaton_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 14 if a == "dead0" else (1 if a == "idle1" else 0)
        turn = {"walk0": 20, "walk1": 40}.get(a, 0)
        cx, cy = 48, 52 + drop
        metal = md((182, 146, 109))
        for k in range(10):
            ang = math.radians(k * 36 + turn)
            d.polygon([(cx + math.cos(ang - 0.16) * 27, cy + math.sin(ang - 0.16) * 27),
                       (cx + math.cos(ang) * 33, cy + math.sin(ang) * 31),
                       (cx + math.cos(ang + 0.16) * 27, cy + math.sin(ang + 0.16) * 27)], fill=STEEL)
        d.ellipse([cx - 28, cy - 28, cx + 28, cy + 28], fill=metal)
        d.arc([cx - 26, cy - 26, cx + 26, cy + 26], 160, 290, fill=shade(metal, 1.6), width=2)
        d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], fill=md((73, 73, 109)))
        eye = md((255, 255, 255)) if a in ("hurt", "shoot1") else md((0, 219, 255))
        d.ellipse([cx - 4, cy - 9, cx + 14, cy + 9], fill=INK)
        d.ellipse([cx + 1, cy - 4, cx + 9, cy + 4], fill=eye if a != "dead0" else md((36, 36, 73)))
        d.rectangle([cx + 16, cy + 12, cx + 40, cy + 18], fill=STEEL)
        d.rectangle([cx - 10, cy - 36, cx + 10, cy - 28], fill=shade(metal, 0.7))
        out.append(outline(f))
    return out


def mnemonic_frames():
    """A great engine of stored lives: a vat, reels and lenses."""
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 10 if a == "dead0" else 0
        d.rectangle([14, 58 + drop, 82, 84], fill=md((73, 73, 109)))
        d.rectangle([14, 58 + drop, 82, 61 + drop], fill=md((146, 146, 182)))
        for x in range(20, 80, 10):
            lit = (x // 10 + i) % 2 == 0 and a != "dead0"
            d.rectangle([x, 68 + drop, x + 5, 73 + drop], fill=md((255, 219, 73)) if lit else INK)
        d.ellipse([22, 8 + drop, 74, 60 + drop], fill=md((36, 109, 146)))
        brain = md((255, 255, 255)) if a == "hurt" else md((219, 109, 182))
        if a == "dead0":
            brain = md((73, 36, 73))
        for k, (dx, dy, r) in enumerate(((-9, 2, 11), (8, -2, 12), (0, -9, 11), (0, 8, 10))):
            d.ellipse([48 + dx - r, 32 + dy - r + drop + (i + k) % 2, 48 + dx + r, 32 + dy + r + drop], fill=brain,
                      outline=shade(brain, 0.6))
        d.arc([24, 10 + drop, 72, 58 + drop], 180, 280, fill=md((219, 255, 255)), width=2)
        for x in (10, 86):
            d.ellipse([x - 9, 20 + drop, x + 9, 38 + drop], fill=STEEL)
            ang = math.radians(i * 40)
            d.line([(x, 29 + drop), (x + math.cos(ang) * 8, 29 + drop + math.sin(ang) * 8)], fill=GOLD, width=2)
            d.line([(x, 38 + drop), (x + (8 if x < 48 else -8), 58 + drop)], fill=STEEL, width=3)
        out.append(outline(f))
    return out


def crawler_and_pylon():
    metal = md((146, 146, 182))
    sheet = new(FW * len(ANIMS), FH)
    for i, a in enumerate(ANIMS):
        f = new(FW, FH)
        d = ImageDraw.Draw(f)
        step = 0 if not a.startswith("walk") else [3, 1, -1, -3, -1, 1][int(a[-1])]
        y = 50 if a.startswith("dead") else 43
        for k, x in enumerate((17, 24, 33)):
            d.line([(x, y + 2), (x + (step if k % 2 == 0 else -step), 52)], fill=STEEL, width=2)
        d.polygon([(12, y + 4), (16, y - 5), (32, y - 6), (38, y + 4)], fill=metal)
        d.line([(17, y - 4), (31, y - 5)], fill=md((219, 219, 255)))
        d.rectangle([31, y - 2, 36, y + 1], fill=md((255, 36, 36)))
        d.line([(20, y - 6), (18, y - 10)], fill=STEEL)
        if a.startswith("melee"):
            d.line([(36, y), (43, y - 6 + int(a[-1]) * 5)], fill=md((255, 219, 73)), width=2)
        sheet.paste(outline(f), (FW * i, 0))
    sheet.save(f"{ROOT}/sprites/crawler.png")

    f = new(20, 44)
    d = ImageDraw.Draw(f)
    d.rectangle([2, 38, 17, 43], fill=md((73, 73, 109)))
    d.polygon([(10, 1), (16, 10), (14, 38), (6, 38), (4, 10)], fill=md((73, 0, 109)))
    d.line([(10, 2), (6, 10), (7, 37)], fill=md((182, 73, 219)))
    for y in (12, 22, 32):
        d.rectangle([8, y, 12, y + 3], fill=md((255, 73, 219)))
    outline(f).save(f"{ROOT}/sprites/pylon.png")


def impostor_frames():
    """Deliberately wrong: a cracked projector mask with SIX metal arms, a black iron
    spike crown and scan lines. Min-Hapi has seven arms, emerald skin and the Atef."""
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        bob = 1 if a in ("idle1", "walk1") else 0
        steel = md((109, 109, 146))
        cx = 48
        reach = 6 if a in ("shoot0", "shoot1") else 0
        for side in (-1, 1):
            for k, (ey, hy) in enumerate(((24, 12), (40, 42), (52, 66))):
                s = (cx + side * 9, 38 + k * 4 + bob)
                e = (cx + side * (24 + reach), ey + bob)
                h = (cx + side * (38 + reach), hy + bob)
                d.line([s, e, h], fill=steel, width=4)
                d.ellipse([e[0] - 3, e[1] - 3, e[0] + 3, e[1] + 3], fill=md((73, 73, 73)))
                d.rectangle([h[0] - 3, h[1] - 3, h[0] + 3, h[1] + 3], fill=md((182, 73, 219)))
        d.polygon([(cx - 11, 34 + bob), (cx + 11, 34 + bob), (cx + 16, 78), (cx - 16, 78)], fill=md((73, 36, 109)))
        d.polygon([(cx - 9, 16 + bob), (cx + 9, 16 + bob), (cx + 7, 34 + bob), (cx - 7, 34 + bob)],
                  fill=md((182, 182, 219)))
        for dx in (-9, -3, 3, 9):
            d.polygon([(cx + dx - 2, 17 + bob), (cx + dx, 3 + bob + abs(dx) // 2), (cx + dx + 2, 17 + bob)], fill=INK)
        eye = md((255, 255, 255)) if a == "hurt" else md((255, 36, 146))
        d.rectangle([cx - 7, 22 + bob, cx - 2, 24 + bob], fill=eye)
        d.rectangle([cx + 2, 22 + bob, cx + 7, 24 + bob], fill=eye)
        d.line([(cx - 2, 16 + bob), (cx + 3, 24 + bob), (cx - 1, 34 + bob)], fill=INK)
        out_f = outline(f)
        px = out_f.load()
        for y in range((i * 3) % 7, BH, 7):
            for x in range(BW):
                px[x, y] = (0, 0, 0, 0)
        if a == "dead0":
            out_f = out_f.crop((0, 0, BW, BH)).rotate(8, resample=Image.NEAREST)
        out.append(out_f)
    return out


def seraph_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        flap = (i % 2) * 8
        white = md((255, 255, 219))
        for side in (-1, 1):
            for k in range(3):
                tip = (48 + side * (44 - k * 3), 14 + k * 24 + (flap if k == 0 else -flap // 2))
                d.polygon([(48 + side * 8, 40 + k * 6), tip, (48 + side * 30, 34 + k * 20)], fill=white,
                          outline=md((219, 182, 73)))
        d.ellipse([34, 6, 62, 14], outline=GOLD, width=2)
        d.polygon([(40, 34), (56, 34), (60, 76), (36, 76)], fill=md((255, 219, 182)))
        d.ellipse([38, 16, 58, 40], fill=white)
        if a in ("shoot0", "shoot1", "hurt"):
            d.ellipse([43, 24, 53, 32], fill=md((219, 0, 0)))
            d.ellipse([46, 26, 50, 30], fill=INK)
        else:                                     # a serene closed face
            d.arc([42, 24, 47, 28], 0, 180, fill=INK)
            d.arc([49, 24, 54, 28], 0, 180, fill=INK)
            d.arc([44, 29, 52, 35], 20, 160, fill=md((182, 73, 73)))
        out.append(outline(f))
    return out


def destroyer_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 14 if a == "dead0" else (1 if a == "idle1" else 0)
        step = {"walk0": 4, "walk1": -4}.get(a, 0)
        iron = md((73, 36, 73))
        for x in (26, 56):
            capsule(d, (x + 6, 60 + drop), (x + 6 + step, 80), 7, shade(iron, 0.8))
            d.rectangle([x - 4 + step, 78, x + 18 + step, 84], fill=md((182, 146, 36)))
        d.polygon([(48, 6 + drop), (78, 22 + drop), (78, 54 + drop), (48, 70 + drop), (18, 54 + drop),
                   (18, 22 + drop)], fill=iron)
        d.line([(19, 22 + drop), (48, 7 + drop), (77, 22 + drop)], fill=shade(iron, 1.7), width=2)
        masks = ((48, 17), (66, 27), (66, 49), (48, 59), (30, 49), (30, 27))
        for k, (x, y) in enumerate(masks):
            y += drop
            d.polygon([(x - 7, y - 6), (x + 7, y - 6), (x + 5, y + 4), (x, y + 8), (x - 5, y + 4)],
                      fill=md((219, 182, 73)))
            eye = md((255, 0, 0)) if (k + i) % 6 == 0 else INK
            d.point([(x - 3, y - 1), (x - 2, y - 1), (x + 2, y - 1), (x + 3, y - 1)], fill=eye)
            d.line([(x - 2, y + 3), (x + 2, y + 3)], fill=INK)
        core = md((255, 255, 255)) if a in ("hurt", "shoot1") else md((255, 36, 36))
        d.ellipse([41, 31 + drop, 55, 45 + drop], fill=INK)
        d.ellipse([44, 34 + drop, 52, 42 + drop], fill=core if a != "dead0" else INK)
        out.append(outline(f))
    return out


def act_five_props():
    sheet = new(48, 20)
    for i in range(2):
        f = new(24, 20)
        d = ImageDraw.Draw(f)
        for side in (-1, 1):
            d.polygon([(12 + side * 4, 9), (12 + side * 11, 2 + i * 8), (12 + side * 7, 13)], fill=md((255, 255, 255)))
        d.ellipse([7, 4, 16, 15], fill=md((255, 219, 182)))
        d.ellipse([8, 0, 15, 4], outline=GOLD)
        d.point([(10, 9), (13, 9)], fill=INK)
        sheet.paste(outline(f), (24 * i, 0))
    sheet.save(f"{ROOT}/sprites/cherub.png")

    f = new(20, 44)
    d = ImageDraw.Draw(f)
    d.rectangle([2, 39, 17, 43], fill=md((109, 73, 36)))
    d.polygon([(10, 1), (14, 8), (15, 39), (5, 39), (6, 8)], fill=md((36, 36, 36)))
    d.line([(10, 2), (7, 9), (7, 38)], fill=md((146, 146, 146)))
    for y in (14, 22, 30):
        d.line([(8, y), (12, y)], fill=md((255, 36, 36)))
    d.polygon([(10, 1), (13, 7), (7, 7)], fill=GOLD)
    outline(f).save(f"{ROOT}/sprites/suppress.png")

    f = new(20, 44)
    d = ImageDraw.Draw(f)
    d.polygon([(4, 43), (8, 26), (12, 26), (16, 43)], fill=STEEL)
    d.rectangle([3, 14, 17, 27], fill=md((73, 73, 109)))
    d.ellipse([6, 16, 14, 25], fill=md((219, 73, 255)))
    d.ellipse([8, 18, 11, 21], fill=md((255, 255, 255)))
    for y in (10, 5, 0):
        d.line([(6 - (10 - y) // 4, y + 2), (14 + (10 - y) // 4, y + 2)], fill=md((219, 146, 255)))
    outline(f).save(f"{ROOT}/sprites/projector.png")


def hexagon_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 14 if a == "dead0" else (2 if a in ("idle1", "walk1") else 0)
        cx, cy = 48, 46 + drop

        def hexa(r, turn=0):
            return [(cx + r * math.cos(math.radians(k * 60 + turn)), cy + r * math.sin(math.radians(k * 60 + turn)))
                    for k in range(6)]
        d.polygon(hexa(38, i * 8), outline=md((182, 36, 36)))
        d.polygon(hexa(31), fill=md((36, 36, 36)))
        d.line(hexa(31)[3:] + [hexa(31)[0]], fill=md((146, 146, 146)), width=2)
        for x, y in hexa(31):
            d.ellipse([x - 4, y - 4, x + 4, y + 4], fill=md((182, 146, 36)))
        d.polygon(hexa(18, 30), fill=md((73, 0, 36)))
        eye = md((255, 255, 255)) if a in ("hurt", "shoot1") else md((255, 73, 36))
        d.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=INK)
        d.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=eye if a != "dead0" else md((73, 36, 36)))
        out.append(outline(f))
    return out


def nekhar_frames():
    """A throne-engine: a black cube for a head, six lamps, iron arms."""
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 12 if a == "dead0" else (1 if a == "idle1" else 0)
        iron, gold = md((73, 73, 109)), md((182, 146, 36))
        d.polygon([(20, 84), (30, 46 + drop), (66, 46 + drop), (76, 84)], fill=iron)
        d.line([(30, 47 + drop), (20, 83)], fill=shade(iron, 1.6), width=2)
        for y in (58, 70):
            d.line([(30, y), (66, y)], fill=gold, width=2)
        arm = -12 if a in ("shoot0", "shoot1") else 0
        for side in (-1, 1):
            for k, dy in enumerate((0, 16)):
                s = (48 + side * 16, 50 + k * 8 + drop)
                e = (48 + side * 36, 40 + dy + drop + arm * (1 - k))
                capsule(d, s, e, 4, iron)
                d.ellipse([e[0] - 5, e[1] - 5, e[0] + 5, e[1] + 5], fill=gold)
        d.polygon([(48, 2 + drop), (70, 14 + drop), (70, 38 + drop), (48, 50 + drop), (26, 38 + drop),
                   (26, 14 + drop)], fill=INK, outline=md((219, 36, 36)))
        d.line([(26, 14 + drop), (48, 26 + drop), (70, 14 + drop)], fill=md((146, 36, 36)))
        d.line([(48, 26 + drop), (48, 49 + drop)], fill=md((146, 36, 36)))
        for k, (x, y) in enumerate(((48, 8), (64, 18), (64, 34), (48, 42), (32, 34), (32, 18))):
            lamp = md((255, 255, 255)) if a == "hurt" or (k + i) % 6 == 0 else md((255, 182, 0))
            d.rectangle([x - 2, y - 2 + drop, x + 2, y + 2 + drop], fill=lamp if a != "dead0" else md((73, 36, 0)))
        out.append(outline(f))
    return out


def directive_frames():
    out = []
    for i, a in enumerate(BOSS_ANIMS):
        f = new(BW, BH)
        d = ImageDraw.Draw(f)
        drop = 12 if a == "dead0" else (2 if a in ("idle1", "walk1") else 0)
        cx, cy = 48, 48 + drop
        for r, col, turn in ((36, (146, 36, 182), 1), (28, (219, 73, 146), -1), (20, (255, 146, 73), 1)):
            for k in range(3):
                start = k * 120 + i * 17 * turn
                d.arc([cx - r, cy - r, cx + r, cy + r], start, start + 80, fill=md(col), width=3)
        core = md((255, 255, 255)) if a in ("hurt", "shoot1") else md((255, 219, 109))
        d.polygon([(cx, cy - 14), (cx + 12, cy), (cx, cy + 14), (cx - 12, cy)], fill=md((36, 0, 73)))
        d.polygon([(cx, cy - 8), (cx + 6, cy), (cx, cy + 8), (cx - 6, cy)], fill=core if a != "dead0" else INK)
        out.append(outline(f))
    return out


def core_sprite():
    f = new(20, 44)
    d = ImageDraw.Draw(f)
    d.polygon([(3, 43), (7, 30), (13, 30), (17, 43)], fill=md((73, 73, 73)))
    d.polygon([(10, 6), (18, 11), (18, 24), (10, 30), (2, 24), (2, 11)], fill=md((36, 36, 36)))
    d.line([(2, 11), (10, 6), (18, 11)], fill=md((182, 182, 182)))
    d.ellipse([6, 13, 14, 22], fill=md((255, 36, 36)))
    d.ellipse([8, 15, 11, 18], fill=md((255, 219, 182)))
    outline(f).save(f"{ROOT}/sprites/core.png")


def bosses():
    cmd = dict(STYLES["trooper"], suit=md((36, 36, 36)), pauldron=md((182, 0, 36)), trim=GOLD,
               helm=md((36, 36, 36)), glow=md((255, 36, 36)), bulk=1.2)
    siege = dict(STYLES["trooper"], suit=md((36, 36, 73)), pauldron=md((73, 73, 109)), helm=md((36, 36, 73)),
                 trim=md((255, 146, 0)), glow=md((255, 146, 0)), bulk=2.4, weapon="rifle")
    hunter = dict(STYLES["mantid"], suit=md((36, 73, 73)), legs=md((36, 73, 36)), glow=md((255, 73, 219)),
                  cloak=md((73, 36, 109)), bulk=0.4)
    varkon = dict(STYLES["mercenary"], suit=md((73, 36, 109)), pauldron=GOLD, helm=md((182, 146, 36)), bulk=0.9,
                  cloak=md((0, 109, 109)))
    warden = dict(STYLES["guard"], suit=md((73, 73, 73)), pauldron=md((182, 73, 0)), helm=md((36, 36, 36)),
                  glow=md((255, 36, 36)), bulk=2.2, melee="staff", weapon="rifle")
    zha = dict(STYLES["inquisitor"], suit=md((36, 36, 36)), pauldron=md((146, 0, 36)), helm=md((36, 36, 36)),
               glow=md((255, 36, 36)), bulk=0.8)
    proto = dict(STYLES["vessel"], cloak=md((36, 73, 109)), bulk=0.5, weapon="pistol", ankh=False)
    shepherd = dict(STYLES["inquisitor"], suit=md((36, 73, 73)), legs=md((36, 73, 36)), helm=md((73, 109, 73)),
                    cloak=md((36, 36, 73)), glow=md((182, 255, 219)), trim=md((182, 219, 146)), bulk=0.2)
    architect = dict(STYLES["mantid"], suit=md((219, 219, 255)), legs=md((146, 146, 182)), skin=md((219, 219, 255)),
                     gauntlet=md((182, 182, 219)), trim=GOLD, glow=md((182, 36, 255)), cloak=md((73, 0, 109)),
                     bulk=0.7)
    titan = dict(STYLES["enforcer"], suit=md((109, 73, 36)), pauldron=md((219, 182, 73)), helm=md((73, 36, 0)),
                 bulk=2.8)
    interrogator = dict(STYLES["inquisitor"], suit=md((36, 36, 73)), legs=md((36, 36, 36)), helm=md((73, 73, 109)),
                        cloak=md((36, 0, 73)), glow=md((255, 36, 36)), trim=md((182, 182, 219)), bulk=0.2)
    counterfeit = dict(STYLES["moshe"], suit=md((73, 36, 109)), legs=md((73, 73, 109)), boot=md((36, 0, 73)),
                       gauntlet=md((146, 36, 182)), trim=md((182, 182, 219)), cloak=md((36, 0, 36)),
                       tabard=md((109, 0, 146)), pauldron=md((146, 36, 182)), glow=md((255, 36, 219)),
                       skin=md((182, 182, 182)), hair=md((73, 73, 73)))
    archon = dict(STYLES["priest"], suit=md((36, 36, 36)), helm=md((219, 182, 36)), headgear="visor",
                  glow=md((255, 36, 36)), cloak=md((36, 36, 146)), bulk=1.2, pauldron=GOLD)
    warmaster = dict(STYLES["trooper"], suit=md((109, 0, 0)), pauldron=GOLD, helm=md((36, 36, 36)), trim=GOLD,
                     glow=md((255, 219, 0)), cloak=md((73, 0, 0)), bulk=2.2)
    keeper = dict(STYLES["priest"], suit=md((255, 255, 219)), helm=md((219, 182, 36)), headgear="helm",
                  trim=md((0, 182, 146)), cloak=md((0, 146, 109)), glow=md((73, 255, 182)), bulk=0.8,
                  pauldron=GOLD, weapon="pistol")
    command = dict(STYLES["trooper"], suit=md((36, 36, 73)), pauldron=md((219, 36, 36)), helm=md((146, 0, 0)),
                   trim=GOLD, cloak=md((36, 0, 0)), bulk=1.2)
    walls = dict(STYLES["enforcer"], suit=md((73, 109, 73)), pauldron=md((146, 182, 146)), helm=md((36, 73, 36)),
                 bulk=2.8)
    dims = dict(STYLES["inquisitor"], suit=md((0, 73, 109)), helm=md((0, 109, 146)), cloak=md((36, 0, 109)),
                glow=md((73, 255, 255)), trim=md((73, 219, 255)), bulk=0.4)
    table = {"trialkeeper": scaled_boss(keeper, None, 1.6), "hexagon": hexagon_frames(),
             "exec_command": scaled_boss(command, commander_extra), "exec_walls": scaled_boss(walls, None, 1.6),
             "exec_dimension": scaled_boss(dims, None), "nekhar": nekhar_frames(), "directive": directive_frames(),
             "archon": scaled_boss(archon, None, 1.6), "warmaster": scaled_boss(warmaster, commander_extra, 1.6),
             "impostor": impostor_frames(), "seraph": seraph_frames(), "destroyer": destroyer_frames(),
             "titan": scaled_boss(titan, None, 1.6), "interrogator": scaled_boss(interrogator, None),
             "counterfeit": scaled_boss(counterfeit, None, 1.15), "automaton": automaton_frames(),
             "mnemonic": mnemonic_frames(), "sentinel": sentinel_frames(), "prototype": scaled_boss(proto, None),
             "guardian": guardian_frames(), "shepherd": scaled_boss(shepherd, None),
             "architect": scaled_boss(architect, architect_crest),
             "varkon": scaled_boss(varkon, None), "warden": scaled_boss(warden, None),
             "zhakareth": scaled_boss(zha, six_faces), "forge": forge_frames(), "gunship": gunship_frames(),
             "commander": scaled_boss(cmd, commander_extra), "siege": scaled_boss(siege, None),
             "hunter": scaled_boss(hunter, None, 1.45), "walker": walker_frames(), "construct": construct_frames()}
    for key, frames in table.items():
        sheet = new(BW * len(frames), BH)
        for i, f in enumerate(frames):
            sheet.paste(f, (BW * i, 0))
        sheet.save(f"{ROOT}/sprites/boss_{key}.png")


# --------------------------------------------------------------------------
# Props and effects
# --------------------------------------------------------------------------
def props():
    # doors: 4 frames of 32x48: closed, ajar, open, supply-marked closed; per theme colour
    for theme, th in THEMES.items():
        sheet = new(32 * 3, 48)
        for i, open_w in enumerate((0, 10, 22)):
            f = new(32, 48)
            d = ImageDraw.Draw(f)
            fr = th["trim"]
            d.rectangle([1, 2, 30, 47], fill=shade(fr, 0.55))
            d.rectangle([3, 0, 28, 3], fill=fr)
            d.rectangle([4, 5, 27, 47], fill=INK)
            panel = th["door"]
            if open_w < 22:
                x0 = 4 + open_w
                d.rectangle([x0, 5, 27, 47], fill=panel)
                d.line([(x0, 5), (x0, 47)], fill=shade(panel, 1.5))
                for y in (10, 28):
                    d.rectangle([x0 + 3, y, 24, y + 13], outline=shade(panel, 0.6))
                if open_w == 0:
                    d.ellipse([13, 11, 18, 18], outline=GOLD)
                    d.rectangle([11, 19, 20, 20], fill=GOLD)
                    d.rectangle([15, 19, 16, 28], fill=GOLD)
            sheet.paste(f, (32 * i, 0))
        sheet.save(f"{ROOT}/sprites/door_{theme}.png")

    def save(name, img, line=True):
        (outline(img) if line else img).save(f"{ROOT}/sprites/{name}.png")

    # crate 24x22 (low cover)
    f = new(24, 22)
    d = ImageDraw.Draw(f)
    d.rectangle([1, 1, 22, 20], fill=md((146, 109, 36)))
    d.rectangle([3, 3, 20, 18], outline=md((219, 182, 73)))
    d.line([(3, 18), (20, 3)], fill=md((73, 36, 0)), width=2)
    d.rectangle([9, 7, 14, 14], fill=md((0, 146, 109)), outline=GOLD)
    save("crate", f)

    # terminal 2 frames 24x32: dark ward / lit ward
    sheet = new(48, 32)
    for i, lit in enumerate((False, True)):
        f = new(24, 32)
        d = ImageDraw.Draw(f)
        d.polygon([(6, 31), (9, 16), (15, 16), (18, 31)], fill=md((146, 109, 36)))
        d.rectangle([3, 4, 20, 17], fill=md((73, 73, 109)), outline=GOLD)
        col = md((73, 255, 182)) if lit else md((219, 36, 36))
        d.rectangle([5, 6, 18, 15], fill=shade(col, 0.45))
        d.ellipse([10, 6, 13, 9], outline=col)
        d.line([(11, 9), (11, 14)], fill=col)
        d.line([(8, 11), (15, 11)], fill=col)
        sheet.paste(outline(f), (24 * i, 0))
    sheet.save(f"{ROOT}/sprites/terminal.png")

    # captives 3 frames: two kneeling bound, one freed and praising
    sheet = new(72, 32)
    for i in range(3):
        f = new(24, 32)
        d = ImageDraw.Draw(f)
        up = i == 2
        y = 0 if up else 4
        d.polygon([(6, 31), (8, 15 + y), (16, 15 + y), (18, 31)], fill=IVORY)
        d.line([(10, 18 + y), (9, 30)], fill=md((182, 182, 146)))
        d.line([(8, 17 + y), (16, 17 + y)], fill=GOLD)
        d.ellipse([8, 6 + y, 16, 15 + y], fill=md((182, 109, 73)))
        d.chord([8, 5 + y, 16, 13 + y], 180, 360, fill=md((36, 36, 36)))
        d.point((13, 10 + y), fill=INK)
        if up:
            capsule(d, (8, 17), (3, 8), 1.2, md((182, 109, 73)))
            capsule(d, (16, 17), (21, 8), 1.2, md((182, 109, 73)))
        else:
            d.line([(5, 21 + y - i), (19, 21 + y - i)], fill=md((219, 36, 73)), width=2)
        sheet.paste(outline(f), (24 * i, 0))
    sheet.save(f"{ROOT}/sprites/captive.png")

    # pickups 16x16: ammo, rifle, dual, ankh, energy, relic
    names = ["ammo", "rifle", "dual", "ankh", "energy", "relic"]
    sheet = new(16 * len(names), 16)
    for i, n in enumerate(names):
        f = new(16, 16)
        d = ImageDraw.Draw(f)
        if n == "ammo":
            d.rectangle([3, 6, 12, 13], fill=md((73, 109, 73)))
            for x in (4, 7, 10):
                d.rectangle([x, 3, x + 1, 7], fill=GOLD)
        elif n == "rifle":
            d.rectangle([1, 7, 14, 9], fill=STEEL)
            d.rectangle([3, 9, 6, 13], fill=md((146, 109, 36)))
            d.rectangle([8, 5, 11, 6], fill=TURQ)
        elif n == "dual":
            for y in (3, 9):
                d.rectangle([3, y, 12, y + 2], fill=STEEL)
                d.rectangle([3, y + 2, 5, y + 5], fill=md((146, 109, 36)))
                d.point((13, y + 1), fill=TURQ)
        elif n == "ankh":
            d.ellipse([5, 1, 10, 7], outline=GOLD, width=2)
            d.rectangle([7, 7, 8, 14], fill=GOLD)
            d.rectangle([3, 8, 12, 9], fill=GOLD)
        elif n == "energy":
            d.polygon([(8, 1), (13, 8), (8, 14), (3, 8)], fill=md((0, 219, 146)))
            d.polygon([(8, 3), (8, 8), (5, 8)], fill=md((182, 255, 219)))
        else:
            d.rectangle([3, 4, 12, 13], fill=LAPIS)
            d.line([(3, 6), (12, 6)], fill=GOLD)
            d.polygon([(8, 7), (10, 10), (8, 12), (6, 10)], fill=TURQ)
        sheet.paste(outline(f), (16 * i, 0))
    sheet.save(f"{ROOT}/sprites/pickups.png")

    # flying drone 2 frames 24x20
    sheet = new(48, 20)
    for i in range(2):
        f = new(24, 20)
        d = ImageDraw.Draw(f)
        d.ellipse([5, 4, 18, 16], fill=md((109, 109, 146)))
        d.arc([6, 5, 17, 15], 170, 280, fill=md((219, 219, 255)))
        d.ellipse([11, 7, 17, 13], fill=INK)
        d.ellipse([13, 8, 16, 11], fill=md((255, 36, 36)) if i == 0 else md((255, 182, 0)))
        w = 1 + i * 3
        d.polygon([(6, 8), (1, 3 + w), (7, 12)], fill=md((146, 36, 36)))
        d.line([(9, 16), (8, 19 - i)], fill=STEEL)
        d.line([(14, 16), (15, 18 + i)], fill=STEEL)
        sheet.paste(outline(f), (24 * i, 0))
    sheet.save(f"{ROOT}/sprites/drone.png")

    # altar with the Sevenfold flame 48x40
    f = new(48, 40)
    d = ImageDraw.Draw(f)
    d.polygon([(6, 39), (10, 22), (38, 22), (42, 39)], fill=md((219, 219, 182)))
    d.rectangle([4, 19, 44, 23], fill=GOLD)
    d.rectangle([12, 28, 36, 31], fill=EMERALD)
    for k in range(7):
        a = math.radians(180 + 15 + k * 25)
        d.line([(24, 18), (24 + math.cos(a) * 17, 18 + math.sin(a) * 16)], fill=md((73, 255, 182)))
    d.ellipse([21, 3, 27, 10], outline=GOLD, width=2)
    d.rectangle([23, 10, 25, 19], fill=GOLD)
    d.rectangle([18, 11, 30, 13], fill=GOLD)
    save("altar", f)

    # projectiles 16x8: player bolt, rifle bolt, enemy bolt, heavy bolt, sean orb
    cols = [md((73, 255, 182)), md((73, 219, 255)), md((255, 73, 36)), md((255, 36, 219)), md((219, 255, 109))]
    sheet = new(16 * len(cols), 8)
    for i, c in enumerate(cols):
        d = ImageDraw.Draw(sheet)
        x = 16 * i
        if i < 3:
            d.rectangle([x + 3, 3, x + 13, 4], fill=c)
            d.rectangle([x + 9, 2, x + 14, 5], fill=c)
            d.rectangle([x + 11, 3, x + 13, 4], fill=md((255, 255, 255)))
            d.point([(x + 1, 3), (x + 2, 4)], fill=shade(c, 0.6))
        else:
            d.ellipse([x + 4, 0, x + 11, 7], fill=c)
            d.ellipse([x + 6, 2, x + 9, 5], fill=md((255, 255, 255)))
    sheet.save(f"{ROOT}/sprites/bolts.png")

    # explosion 6 frames 32x32
    rnd = random.Random(5)
    sheet = new(32 * 6, 32)
    for i in range(6):
        f = new(32, 32)
        d = ImageDraw.Draw(f)
        r = 4 + i * 2.4
        for _ in range(14 - i):
            a, q = rnd.random() * 6.28, rnd.random() * r * 0.7
            x, y = 16 + math.cos(a) * q, 16 + math.sin(a) * q
            s = max(1, 6 - i + rnd.randint(-1, 1))
            col = [md((255, 255, 219)), md((255, 219, 73)), md((255, 146, 0)), md((219, 73, 0)),
                   md((146, 36, 36)), md((73, 36, 73))][min(5, i + rnd.randint(0, 1))]
            d.ellipse([x - s, y - s, x + s, y + s], fill=col)
        sheet.paste(f, (32 * i, 0))
    sheet.save(f"{ROOT}/sprites/boom.png")


# --------------------------------------------------------------------------
# Stage backgrounds: far (parallax), mid (wall), floor and ledge strips
# --------------------------------------------------------------------------
THEMES = {
    "temple": dict(sky=[(0, 36, 73), (0, 73, 73), (36, 146, 109)], wall=md((182, 146, 109)),
                   trim=GOLD, door=md((0, 109, 73)), floor=md((219, 182, 109))),
    "districts": dict(sky=[(36, 0, 36), (146, 36, 36), (255, 146, 36)], wall=md((182, 182, 146)),
                      trim=md((0, 182, 146)), door=md((109, 73, 36)), floor=md((146, 146, 146))),
    "archives": dict(sky=[(0, 0, 36), (0, 36, 73), (36, 36, 73)], wall=md((73, 73, 109)),
                     trim=md((182, 146, 36)), door=md((36, 36, 109)), floor=md((109, 109, 146))),
    "station": dict(sky=[(0, 0, 0), (0, 0, 36), (36, 0, 73)], wall=md((146, 146, 182)),
                    trim=TURQ, door=md((73, 73, 109)), floor=md((109, 146, 182))),
    "frontier": dict(sky=[(0, 36, 109), (73, 109, 219), (219, 182, 255)], wall=md((109, 146, 182)),
                     trim=md((219, 219, 255)), door=md((73, 36, 146)), floor=md((182, 182, 219))),
    "orion": dict(sky=[(36, 0, 73), (109, 0, 109), (255, 73, 146)], wall=md((73, 73, 109)),
                  trim=md((0, 255, 219)), door=md((146, 36, 146)), floor=md((109, 73, 146))),
    "prison": dict(sky=[(36, 0, 0), (73, 36, 36), (146, 73, 36)], wall=md((109, 109, 109)),
                   trim=md((219, 146, 36)), door=md((109, 36, 0)), floor=md((146, 109, 109))),
    "foundry": dict(sky=[(36, 0, 0), (146, 36, 0), (255, 182, 36)], wall=md((109, 73, 73)),
                    trim=md((255, 109, 0)), door=md((73, 73, 73)), floor=md((146, 73, 36))),
    "cathedral": dict(sky=[(0, 0, 0), (36, 0, 36), (109, 0, 36)], wall=md((73, 36, 73)),
                      trim=md((182, 36, 36)), door=md((36, 36, 36)), floor=md((73, 73, 109))),
    "ring": dict(sky=[(0, 0, 0), (36, 0, 36), (73, 0, 0)], wall=md((146, 109, 109)),
                 trim=md((255, 182, 73)), door=md((109, 36, 36)), floor=md((146, 146, 146))),
    "sunless": dict(sky=[(0, 0, 0), (0, 0, 36), (0, 36, 36)], wall=md((73, 109, 109)),
                    trim=md((182, 255, 219)), door=md((36, 73, 73)), floor=md((73, 109, 109))),
    "laboratory": dict(sky=[(0, 36, 36), (0, 109, 109), (146, 219, 219)], wall=md((182, 182, 182)),
                       trim=md((0, 182, 219)), door=md((109, 146, 146)), floor=md((182, 182, 182))),
    "false_realm": dict(sky=[(73, 109, 0), (146, 182, 36), (255, 255, 146)], wall=md((219, 182, 109)),
                        trim=md((182, 219, 36)), door=md((73, 109, 0)), floor=md((219, 182, 73))),
    "forest": dict(sky=[(0, 36, 36), (36, 73, 73), (146, 146, 109)], wall=md((109, 73, 36)),
                   trim=md((109, 182, 73)), door=md((73, 109, 36)), floor=md((109, 109, 36))),
    "citadel": dict(sky=[(36, 0, 73), (109, 73, 146), (219, 219, 255)], wall=md((182, 182, 219)),
                    trim=md((146, 73, 219)), door=md((109, 73, 182)), floor=md((182, 182, 219))),
    "saturn": dict(sky=[(0, 0, 0), (36, 36, 73), (109, 73, 36)], wall=md((182, 146, 109)),
                   trim=md((255, 219, 146)), door=md((109, 73, 36)), floor=md((182, 146, 109))),
    "iron_city": dict(sky=[(0, 0, 0), (73, 36, 0), (182, 109, 36)], wall=md((109, 109, 109)),
                      trim=md((219, 182, 36)), door=md((109, 73, 36)), floor=md((109, 109, 109))),
    "memory": dict(sky=[(0, 0, 36), (73, 36, 109), (182, 109, 182)], wall=md((109, 109, 146)),
                   trim=md((219, 146, 255)), door=md((73, 36, 109)), floor=md((146, 109, 182))),
    "interrogation": dict(sky=[(0, 0, 0), (36, 0, 0), (73, 0, 36)], wall=md((73, 73, 73)),
                          trim=md((219, 36, 73)), door=md((73, 36, 36)), floor=md((109, 109, 109))),
    "labyrinth": dict(sky=[(0, 0, 0), (36, 0, 73), (0, 73, 73)], wall=md((73, 36, 109)),
                      trim=md((73, 255, 219)), door=md((36, 36, 109)), floor=md((109, 73, 182))),
    "egypt": dict(sky=[(36, 73, 182), (146, 182, 255), (255, 219, 146)], wall=md((219, 182, 109)),
                  trim=md((36, 73, 182)), door=md((146, 73, 36)), floor=md((219, 182, 109))),
    "false_temple": dict(sky=[(36, 0, 73), (109, 36, 146), (219, 73, 182)], wall=md((109, 73, 146)),
                         trim=md((219, 109, 255)), door=md((73, 0, 109)), floor=md((146, 109, 182))),
    "paradise": dict(sky=[(146, 182, 255), (219, 219, 255), (255, 255, 219)], wall=md((255, 255, 219)),
                     trim=md((255, 219, 109)), door=md((219, 182, 146)), floor=md((255, 219, 182))),
    "battlefield": dict(sky=[(36, 0, 0), (146, 73, 36), (219, 146, 73)], wall=md((109, 109, 73)),
                        trim=md((146, 146, 109)), door=md((73, 73, 36)), floor=md((146, 109, 73))),
    "siege": dict(sky=[(0, 36, 36), (109, 36, 36), (255, 109, 36)], wall=md((146, 146, 109)),
                  trim=md((255, 182, 36)), door=md((0, 109, 73)), floor=md((182, 146, 109))),
    "sanctuary": dict(sky=[(0, 73, 109), (73, 182, 182), (219, 255, 219)], wall=md((219, 219, 182)),
                      trim=md((255, 219, 36)), door=md((0, 146, 109)), floor=md((219, 219, 182))),
    "cube": dict(sky=[(0, 0, 0), (36, 0, 0), (73, 0, 36)], wall=md((73, 73, 73)),
                 trim=md((219, 182, 36)), door=md((36, 36, 36)), floor=md((109, 73, 73))),
    "throne": dict(sky=[(0, 0, 0), (73, 0, 36), (219, 73, 36)], wall=md((109, 73, 109)),
                   trim=md((255, 182, 0)), door=md((73, 0, 36)), floor=md((146, 109, 146))),
    "current": dict(sky=[(0, 0, 73), (0, 73, 109), (73, 219, 182)], wall=md((73, 146, 146)),
                    trim=md((182, 255, 219)), door=md((36, 73, 146)), floor=md((109, 182, 182))),
}


def gradient(w, h, stops):
    img = new(w, h)
    px = img.load()
    bayer = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]
    for y in range(h):
        t = y / (h - 1) * (len(stops) - 1)
        i = min(int(t), len(stops) - 2)
        f = t - i
        c = [stops[i][k] + (stops[i + 1][k] - stops[i][k]) * f for k in range(3)]
        for x in range(w):
            d = (bayer[y % 4][x % 4] / 16.0 - 0.5) * 36
            px[x, y] = md(tuple(max(0, min(255, int(v + d))) for v in c))
    return img


def star(d, x, y, col):
    d.point((x, y), fill=col)
    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        d.point((x + dx, y + dy), fill=shade(col, 0.6))


def far_layer(theme):
    rnd = random.Random(theme)
    W, H = 512, 224
    img = gradient(W, H, THEMES[theme]["sky"])
    d = ImageDraw.Draw(img)
    for _ in range(140 if theme != "districts" else 30):
        d.point((rnd.randrange(W), rnd.randrange(120)), fill=md((219, 219, 255)))
    if theme in ("temple", "districts", "station"):
        for k in range(7):                       # the seven stars
            star(d, 90 + k * 26, int(34 - math.sin(k / 6 * math.pi) * 18), md((255, 255, 182)))
    if theme == "temple":
        for x, hh, ww in ((40, 70, 90), (190, 46, 60), (300, 92, 120), (450, 54, 70)):
            c = md((0, 73, 73))
            d.polygon([(x - ww // 2, 178), (x, 178 - hh), (x + ww // 2, 178)], fill=c)
            d.line([(x, 178 - hh), (x + ww // 2, 178)], fill=md((36, 109, 73)))
            d.polygon([(x - 6, 178 - hh + 11), (x, 178 - hh), (x + 6, 178 - hh + 11)], fill=GOLD)
        for y in range(178, H, 3):               # sacred water
            d.line([(0, y), (W, y)], fill=md((0, 109, 109)))
            for _ in range(22):
                x = rnd.randrange(W)
                d.line([(x, y + 1), (x + rnd.randrange(3, 14), y + 1)], fill=md((73, 219, 182)))
    elif theme == "districts":
        for x in range(0, W, 22):
            hh = rnd.randrange(30, 100)
            d.rectangle([x, 190 - hh, x + 18, H], fill=md((73, 0, 36)))
            d.polygon([(x, 190 - hh), (x + 9, 180 - hh), (x + 18, 190 - hh)], fill=md((73, 0, 36)))
            for y in range(196 - hh, 190, 9):
                if rnd.random() < 0.4:
                    d.rectangle([x + 6, y, x + 8, y + 3], fill=md((255, 219, 73)))
        for x, y in ((80, 40), (330, 62)):       # invading Martian hulls
            d.polygon([(x, y), (x + 40, y - 8), (x + 74, y + 2), (x + 30, y + 8)], fill=md((36, 0, 36)))
            d.line([(x + 6, y + 2), (x + 24, y + 2)], fill=md((255, 36, 36)))
    elif theme == "archives":
        for x in range(0, W, 46):
            d.rectangle([x + 4, 20, x + 40, 200], fill=md((0, 0, 73)))
            for y in range(28, 196, 14):
                d.line([(x + 6, y + 10), (x + 38, y + 10)], fill=md((73, 36, 36)))
                bx = x + 7
                while bx < x + 36:
                    bw = rnd.randrange(2, 5)
                    d.rectangle([bx, y + rnd.randrange(0, 4), bx + bw - 1, y + 9],
                                fill=md(rnd.choice([(36, 73, 109), (109, 73, 36), (0, 109, 73), (73, 36, 73)])))
                    bx += bw + 1
        for x, y in ((150, 90), (400, 120)):     # unstable gateway glimmers
            for r in range(30, 4, -5):
                d.ellipse([x - r // 2, y - r, x + r // 2, y + r], outline=md((r * 7, 36, 219)))
    elif theme == "station":
        d.ellipse([250, 90, 620, 460], fill=md((0, 73, 109)))
        d.arc([250, 90, 620, 460], 180, 300, fill=md((73, 219, 255)), width=3)
        for _ in range(40):
            x, y = rnd.randrange(270, 500), rnd.randrange(120, 220)
            d.ellipse([x, y, x + rnd.randrange(6, 34), y + rnd.randrange(2, 9)], fill=md((0, 146, 109)))
        d.arc([20, 30, 200, 90], 0, 360, fill=md((109, 109, 146)), width=4)
    elif theme == "orion":                        # floating city and neon signs
        x = 0
        while x < W:
            ww, hh = rnd.randrange(18, 44), rnd.randrange(50, 130)
            d.rectangle([x, 200 - hh, x + ww, H], fill=md((36, 0, 73)))
            neon = md(rnd.choice([(0, 255, 219), (255, 36, 182), (255, 219, 36)]))
            d.rectangle([x + 3, 204 - hh, x + 6, 204 - hh + rnd.randrange(14, 40)], fill=neon)
            for y in range(210 - hh, 200, 7):
                for wx in range(x + 10, x + ww - 2, 6):
                    if rnd.random() < 0.3:
                        d.point([(wx, y), (wx + 1, y)], fill=md((219, 219, 255)))
            x += ww + rnd.randrange(2, 12)
    elif theme in ("prison", "ring"):             # Mars seen from above
        cy = 260 if theme == "prison" else 330
        d.ellipse([-60, cy - 120, 572, cy + 500], fill=md((146, 36, 0)))
        d.arc([-60, cy - 120, 572, cy + 500], 180, 360, fill=md((255, 146, 73)), width=3)
        for _ in range(60):
            x, y = rnd.randrange(W), rnd.randrange(cy - 80, 224) if cy - 80 < 224 else 210
            d.ellipse([x, y, x + rnd.randrange(8, 40), y + rnd.randrange(2, 8)], outline=md((109, 36, 0)))
        if theme == "prison":
            d.ellipse([380, 24, 430, 62], fill=md((146, 109, 73)))       # a small moon
            d.ellipse([394, 34, 408, 44], fill=md((109, 73, 36)))
        else:
            d.arc([-120, 30, 640, 190], 200, 340, fill=md((219, 182, 146)), width=6)
            for x in range(30, W, 90):
                d.rectangle([x, 64, x + 22, 70], fill=md((109, 109, 109)))
                d.point((x + 2, 67), fill=md((255, 36, 36)))
    elif theme == "foundry":
        for x in range(0, W, 64):
            d.rectangle([x + 10, 60, x + 30, H], fill=md((36, 0, 0)))
            d.rectangle([x + 6, 56, x + 34, 64], fill=md((73, 36, 36)))
            for k in range(8):                    # smoke
                d.ellipse([x + 12 + k * 3, 46 - k * 6, x + 26 + k * 5, 58 - k * 6], fill=md((73, 36, 36)))
        for y in range(186, H, 3):
            for _ in range(30):
                x = rnd.randrange(W)
                d.line([(x, y), (x + rnd.randrange(3, 16), y)], fill=md((255, rnd.choice([109, 182, 219]), 0)))
    elif theme == "cathedral":
        for x in (80, 250, 420):                  # the Cube and its six faces
            d.polygon([(x - 30, 60), (x, 44), (x + 30, 60), (x + 30, 96), (x, 112), (x - 30, 96)],
                      fill=md((0, 0, 0)), outline=md((182, 36, 36)))
            d.line([(x - 30, 60), (x, 76), (x + 30, 60)], fill=md((109, 0, 36)))
            d.line([(x, 76), (x, 112)], fill=md((109, 0, 36)))
            d.point((x, 76), fill=md((255, 219, 0)))
        for x in range(0, W, 34):
            hh = rnd.randrange(30, 74)
            d.polygon([(x, H), (x + 4, 200 - hh), (x + 12, 180 - hh), (x + 20, 200 - hh), (x + 24, H)],
                      fill=md((36, 0, 36)))
    elif theme == "sunless":                      # lit pathways over black mountains
        x = 0
        while x < W:
            ww = rnd.randrange(40, 100)
            d.polygon([(x, 200), (x + ww // 2, rnd.randrange(70, 150)), (x + ww, 200)], fill=md((0, 0, 0)),
                      outline=md((0, 73, 73)))
            x += ww - 20
        d.rectangle([0, 196, W, H], fill=md((0, 0, 0)))
        for y in (200, 208, 218):
            pts = [(x, y + rnd.randrange(-5, 5)) for x in range(0, W + 32, 32)]
            d.line(pts, fill=md((73, 255, 219)))
    elif theme == "laboratory":
        for x in range(10, W, 52):
            d.rounded_rectangle([x, 70, x + 30, 190], radius=12, fill=md((0, 73, 73)), outline=md((182, 255, 255)))
            d.ellipse([x + 10, 100, x + 20, 112], fill=md((73, 146, 146)))
            d.rectangle([x + 11, 112, x + 19, 160], fill=md((73, 146, 146)))
            d.line([(x + 15, 0), (x + 15, 70)], fill=md((73, 109, 109)), width=2)
    elif theme == "false_realm":                  # too bright, too regular
        for k in range(7):
            d.rectangle([44 + k * 70, 30, 48 + k * 70, 34], fill=md((255, 255, 255)))
        for x in range(30, W, 96):
            d.polygon([(x - 34, 178), (x, 108), (x + 34, 178)], fill=md((109, 146, 0)), outline=md((255, 255, 109)))
        for y in range(178, H, 4):
            d.line([(0, y), (W, y)], fill=md((182, 219, 73)))
        for x, y in ((100, 60), (330, 92), (420, 40)):      # seams in the painted sky
            d.line([(x, y), (x + 14, y + 5), (x + 9, y + 16), (x + 22, y + 24)], fill=md((219, 36, 255)))
    elif theme == "forest":
        for depth, col, n in ((150, (36, 73, 73), 26), (180, (0, 36, 36), 18)):
            for _ in range(n):
                x, hh = rnd.randrange(W), rnd.randrange(60, 130)
                d.rectangle([x - 2, depth - hh, x + 2, H], fill=md(col))
                for k in range(3):
                    r = 22 - k * 5
                    d.ellipse([x - r, depth - hh - 6 - k * 9, x + r, depth - hh + 14 - k * 9], fill=md(col))
    elif theme == "saturn":                       # the planet and its rings
        d.ellipse([300, 20, 470, 190], fill=md((219, 182, 109)))
        for y in range(34, 182, 14):
            half = math.sqrt(max(0, 85 * 85 - (y - 105) ** 2))
            d.line([(385 - half, y), (385 + half, y)], fill=md((182, 146, 73)), width=4)
        for k, col in enumerate(((219, 219, 182), (146, 109, 73), (255, 219, 146))):
            d.arc([236 - k * 14, 84 - k * 5, 534 + k * 14, 138 + k * 5], 340, 200, fill=md(col), width=3)
    elif theme == "iron_city":
        for x in range(0, W, 40):
            hh = rnd.randrange(80, 170)
            d.rectangle([x, 224 - hh, x + 30, H], fill=md((36, 36, 36)))
            d.rectangle([x + 12, 224 - hh - 12, x + 18, 224 - hh], fill=md((36, 36, 36)))
            for y in range(232 - hh, H, 12):
                d.line([(x + 3, y), (x + 27, y)], fill=md((219, 146, 36)) if rnd.random() < 0.35 else md((73, 73, 73)))
        for y in (60, 130):
            d.line([(0, y), (W, y)], fill=md((73, 73, 73)), width=4)
    elif theme == "memory":                       # drifting frames of other lives
        for _ in range(46):
            x, y = rnd.randrange(W - 30), rnd.randrange(14, 190)
            ww = rnd.randrange(14, 30)
            d.rectangle([x, y, x + ww, y + ww * 3 // 4], fill=md((73, 36, 109)), outline=md((219, 182, 255)))
            d.ellipse([x + ww // 2 - 2, y + 3, x + ww // 2 + 2, y + 7], fill=md((182, 146, 219)))
            d.rectangle([x + ww // 2 - 3, y + 8, x + ww // 2 + 3, y + ww * 3 // 4 - 1], fill=md((182, 146, 219)))
    elif theme == "interrogation":
        for x in range(40, W, 128):
            d.polygon([(x - 3, 0), (x + 3, 0), (x + 40, H), (x - 40, H)], fill=md((73, 36, 36)))
            d.ellipse([x - 9, 40, x + 9, 52], fill=md((255, 255, 219)), outline=md((219, 36, 36)))
    elif theme == "labyrinth":
        for x in range(0, W, 64):
            for k in range(6):
                m = k * 9
                d.rectangle([x + m // 2, 30 + m, x + 60 - m // 2, 200 - m], outline=md((0, 36 + k * 36, 73 + k * 36)))
    elif theme == "egypt":
        d.ellipse([400, 24, 444, 68], fill=md((255, 255, 219)))
        for x, hh, ww in ((90, 90, 170), (230, 58, 110), (440, 74, 140)):
            d.polygon([(x - ww // 2, 186), (x, 186 - hh), (x + ww // 2, 186)], fill=md((219, 182, 109)))
            d.polygon([(x, 186 - hh), (x + ww // 2, 186), (x + ww // 8, 186)], fill=md((146, 109, 73)))
        d.rectangle([0, 186, W, H], fill=md((219, 182, 73)))
        for _ in range(120):
            x, y = rnd.randrange(W), rnd.randrange(188, H)
            d.line([(x, y), (x + rnd.randrange(3, 12), y)], fill=md((182, 146, 73)))
    elif theme == "false_temple":
        for k in range(6):                        # six stars, not seven
            star(d, 100 + k * 30, int(36 - math.sin(k / 5 * math.pi) * 16), md((255, 146, 255)))
        for x in (70, 250, 430):
            d.polygon([(x - 50, 190), (x - 30, 90), (x + 30, 90), (x + 50, 190)], fill=md((73, 0, 109)))
            d.rectangle([x - 36, 80, x + 36, 90], fill=md((219, 109, 255)))
        for y in range(12, H, 9):
            x = rnd.randrange(W - 60)
            d.line([(x, y), (x + rnd.randrange(10, 60), y)], fill=md((255, 182, 255)))
    elif theme == "paradise":
        for _ in range(26):
            x, y = rnd.randrange(W), rnd.randrange(40, 200)
            for k in range(3):
                d.ellipse([x + k * 12, y - (k % 2) * 6, x + k * 12 + 30, y + 14], fill=md((255, 255, 255)))
        for x in range(60, W, 150):
            d.ellipse([x - 26, 26, x + 26, 78], outline=md((255, 219, 109)), width=2)
    elif theme == "battlefield":
        for x, y in ((60, 30), (210, 58), (390, 24)):
            d.polygon([(x, y), (x + 46, y - 7), (x + 80, y + 3), (x + 30, y + 9)], fill=md((73, 73, 109)))
        for x in range(0, W, 30):
            hh = rnd.randrange(14, 56)
            d.polygon([(x, H), (x + 6, 190 - hh), (x + 14, 196 - hh), (x + 20, 186 - hh), (x + 34, H)],
                      fill=md((73, 36, 36)))
        for _ in range(12):
            x, y = rnd.randrange(W), rnd.randrange(60, 170)
            for k in range(5):
                d.ellipse([x - 8 + k * 2, y - k * 9, x + 8 + k * 4, y + 10 - k * 9], fill=md((73, 73, 73)))
    elif theme == "siege":
        for k in range(7):
            star(d, 90 + k * 26, int(34 - math.sin(k / 6 * math.pi) * 18), md((255, 255, 182)))
        for x, hh, ww in ((60, 70, 90), (300, 92, 120), (450, 54, 70)):
            d.polygon([(x - ww // 2, 188), (x, 188 - hh), (x + ww // 2, 188)], fill=md((0, 73, 73)))
        for _ in range(24):
            x, y = rnd.randrange(W), rnd.randrange(130, 200)
            d.polygon([(x - 5, y + 8), (x, y - rnd.randrange(6, 18)), (x + 5, y + 8)], fill=md((255, 146, 0)))
        for x, y in ((170, 56), (380, 40)):
            d.polygon([(x - 14, y - 9), (x + 14, y - 9), (x + 14, y + 9), (x - 14, y + 9)], fill=md((0, 0, 0)),
                      outline=md((255, 36, 36)))
    elif theme in ("sanctuary", "current"):       # the Emerald Realm
        for _ in range(80):
            d.point((rnd.randrange(W), rnd.randrange(120)), fill=md((255, 255, 219)))
        for x, hh, ww in ((40, 60, 100), (170, 84, 120), (330, 52, 90), (460, 90, 130)):
            d.polygon([(x - ww // 2, 184), (x, 184 - hh), (x + ww // 2, 184)], fill=md((0, 109, 73)))
            d.polygon([(x - 7, 184 - hh + 11), (x, 184 - hh), (x + 7, 184 - hh + 11)], fill=GOLD)
        for x in range(20, W, 74):                # gardens
            d.rectangle([x, 160, x + 3, 186], fill=md((109, 73, 36)))
            for k in (-10, -5, 0, 5, 10):
                d.line([(x + 1, 160), (x + 1 + k, 150 + abs(k) // 2)], fill=md((36, 182, 73)), width=2)
        for y in range(186, H, 3):
            d.line([(0, y), (W, y)], fill=md((0, 146, 146)))
            for _ in range(22):
                x = rnd.randrange(W)
                d.line([(x, y + 1), (x + rnd.randrange(3, 14), y + 1)], fill=md((182, 255, 219)))
    elif theme == "cube":
        for x in range(30, W, 120):
            y = rnd.randrange(24, 90)
            d.polygon([(x, y), (x + 36, y - 18), (x + 72, y), (x + 72, y + 44), (x + 36, y + 64), (x, y + 44)],
                      fill=md((36, 36, 36)), outline=md((182, 146, 36)))
            d.line([(x, y), (x + 36, y + 20), (x + 72, y)], fill=md((182, 36, 36)))
            d.line([(x + 36, y + 20), (x + 36, y + 63)], fill=md((182, 36, 36)))
    elif theme == "throne":
        for k in range(6):
            a = math.radians(-180 + 18 + k * 29)
            d.line([(256, 200), (256 + math.cos(a) * 330, 200 + math.sin(a) * 240)], fill=md((255, 146, 0)), width=5)
        d.polygon([(256, 40), (316, 74), (316, 142), (256, 176), (196, 142), (196, 74)], fill=md((0, 0, 0)),
                  outline=md((255, 36, 36)))
    else:
        d.ellipse([360, 16, 430, 86], fill=md((255, 219, 182)))
        d.arc([330, 36, 460, 70], 340, 200, fill=md((219, 146, 109)), width=3)
        x = 0
        while x < W:
            hh = rnd.randrange(34, 110)
            c = md(rnd.choice([(36, 73, 182), (73, 73, 182), (36, 109, 182)]))
            d.polygon([(x, 224), (x + 4, 190 - hh), (x + 12, 180 - hh), (x + 22, 224)], fill=c)
            d.line([(x + 12, 180 - hh), (x + 8, 224)], fill=md((182, 219, 255)))
            x += rnd.randrange(14, 40)
    img.save(f"{ROOT}/bg/far_{theme}.png")


def forest_wall():
    """Trunks and boughs instead of masonry."""
    rnd = random.Random("forestwall")
    img = new(256, 192)
    d = ImageDraw.Draw(img)
    bark = md((109, 73, 36))
    for x, r in ((24, 11), (100, 7), (150, 12), (222, 8)):
        d.rectangle([x - r, 0, x + r, 192], fill=bark)
        d.line([(x - r + 2, 0), (x - r + 2, 192)], fill=shade(bark, 1.4), width=2)
        d.line([(x + r - 2, 0), (x + r - 2, 192)], fill=shade(bark, 0.55), width=3)
        for y in range(8, 190, 14):
            d.line([(x - r + rnd.randrange(2, 8), y), (x - r + rnd.randrange(3, 9), y + 9)], fill=shade(bark, 0.6))
        d.ellipse([x - 3, 40 + x % 50, x + 3, 50 + x % 50], fill=INK)
    for y in (0, 96):
        for _ in range(90):
            x, yy = rnd.randrange(256), y + rnd.randrange(-4, 16)
            c = md(rnd.choice([(36, 109, 36), (73, 146, 36), (36, 73, 36), (109, 182, 73)]))
            d.ellipse([x - 8, yy - 4, x + 8, yy + 5], fill=c)
    img.save(f"{ROOT}/bg/wall_forest.png")


def wall_layer(theme):
    """A repeating colonnade with openings that show the far layer."""
    if theme == "forest":
        return forest_wall()
    rnd = random.Random(theme + "w")
    th = THEMES[theme]
    W, H = 256, 192
    img = new(W, H)
    d = ImageDraw.Draw(img)
    wall = th["wall"]
    dark = shade(wall, 0.5)
    base = shade(wall, 0.72)
    d.rectangle([0, 0, W, H], fill=base)
    for y in range(0, H, 16):                    # masonry
        d.line([(0, y), (W, y)], fill=dark)
        for x in range((y // 16 % 2) * 16, W, 32):
            d.line([(x, y), (x, y + 16)], fill=dark)
    for _ in range(700):
        d.point((rnd.randrange(W), rnd.randrange(H)), fill=shade(wall, rnd.choice([0.6, 0.85])))
    # openings on the upper and lower storeys
    for y0, y1 in ((18, 70), (112, 164)):
        for x in (84, 212):
            clear = Image.new("L", (W, H), 0)
            cd = ImageDraw.Draw(clear)
            if theme in ("prison", "ring"):
                top = y0 + (14 if theme == "prison" else 6)
                left = 24 if theme == "prison" else 38
                cd.rectangle([x - left, top, x + left, y1 - 6], fill=255)
                d.rectangle([x - left - 3, top - 3, x + left + 3, y1 - 3], outline=th["trim"], width=2)
            elif theme == "cathedral":
                pts = [(x - 18, y1), (x - 18, y0 + 18), (x, y0 - 2), (x + 18, y0 + 18), (x + 18, y1)]
                cd.polygon(pts, fill=255)
                d.line(pts + [pts[0]], fill=th["trim"], width=3)
            elif theme == "laboratory":
                cd.rectangle([x - 30, y0 + 2, x + 30, y1 - 2], fill=255)
                d.rectangle([x - 33, y0 - 1, x + 33, y1 + 1], outline=th["trim"], width=3)
            elif theme in ("sunless", "citadel"):
                pts = [(x, y0 - 2), (x + 26, y0 + 16), (x + 16, y1), (x - 16, y1), (x - 26, y0 + 16)]
                cd.polygon(pts, fill=255)
                d.line(pts + [pts[0]], fill=th["trim"], width=2)
            elif theme == "memory":
                cd.ellipse([x - 26, y0, x + 26, y1], fill=255)
                d.ellipse([x - 29, y0 - 3, x + 29, y1 + 3], outline=th["trim"], width=3)
            elif theme == "interrogation":
                cd.rectangle([x - 16, y0 + 18, x + 16, y0 + 30], fill=255)
                d.rectangle([x - 19, y0 + 15, x + 19, y0 + 33], outline=th["trim"], width=2)
            elif theme in ("saturn", "iron_city"):
                cd.rounded_rectangle([x - 34, y0 + 6, x + 34, y1 - 8], radius=14, fill=255)
                d.rounded_rectangle([x - 37, y0 + 3, x + 37, y1 - 5], radius=16, outline=th["trim"], width=3)
            elif theme == "labyrinth":
                pts = [(x, y0 - 2), (x + 26, y0 + 25), (x, y1), (x - 26, y0 + 25)]
                cd.polygon(pts, fill=255)
                d.line(pts + [pts[0]], fill=th["trim"], width=2)
            elif theme in ("egypt", "battlefield"):
                pts = [(x - 26, y1), (x - 18, y0 + 6), (x + 18, y0 + 6), (x + 26, y1)]
                if theme == "battlefield":
                    pts = [(x - 26, y1), (x - 24, y0 + 20), (x - 8, y0 + 28), (x - 2, y0), (x + 14, y0 + 18),
                           (x + 28, y0 + 8), (x + 24, y1)]
                cd.polygon(pts, fill=255)
                d.line(pts + [pts[0]], fill=th["trim"], width=3)
            elif theme == "cube":
                cd.rectangle([x - 22, y0 + 8, x + 22, y1 - 10], fill=255)
                d.rectangle([x - 25, y0 + 5, x + 25, y1 - 7], outline=th["trim"], width=3)
            elif theme == "current":
                cd.ellipse([x - 34, y0 - 2, x + 34, y1 + 2], fill=255)
                d.arc([x - 37, y0 - 5, x + 37, y1 + 5], 160, 380, fill=th["trim"], width=3)
            elif theme in ("foundry", "orion"):
                pts = [(x - 24, y0 + 14), (x - 12, y0), (x + 12, y0), (x + 24, y0 + 14), (x + 24, y1 - 10),
                       (x + 12, y1), (x - 12, y1), (x - 24, y1 - 10)]
                cd.polygon(pts, fill=255)
                d.line(pts + [pts[0]], fill=th["trim"], width=3)
            elif theme in ("station", "archives"):
                cd.rounded_rectangle([x - 24, y0, x + 24, y1], radius=10, fill=255)
                d.rounded_rectangle([x - 27, y0 - 3, x + 27, y1 + 3], radius=12, outline=th["trim"], width=2)
            else:
                cd.ellipse([x - 24, y0, x + 24, y0 + 40], fill=255)
                cd.rectangle([x - 24, y0 + 20, x + 24, y1], fill=255)
                d.arc([x - 27, y0 - 3, x + 27, y0 + 43], 180, 360, fill=th["trim"], width=3)
                d.rectangle([x - 27, y1, x + 27, y1 + 3], fill=th["trim"])
            img.paste((0, 0, 0, 0), (0, 0), clear)
            if theme == "prison":
                for bx in range(x - 18, x + 24, 9):
                    d.line([(bx, y0 + 14), (bx, y1 - 6)], fill=md((73, 73, 73)), width=2)
    for x in (20, 148):                          # pillars
        for y0 in (0, 96):
            for i in range(16):
                f = 1.35 - i * 0.055
                col = shade(wall, f)
                if i % 4 == 3:
                    col = shade(wall, f * 0.75)
                d.line([(x + i, y0 + 10), (x + i, y0 + 88)], fill=col)
            d.polygon([(x - 6, y0 + 4), (x + 21, y0 + 4), (x + 16, y0 + 14), (x - 1, y0 + 14)], fill=th["trim"])
            d.line([(x - 5, y0 + 7), (x + 20, y0 + 7)], fill=LAPIS)
            d.rectangle([x - 3, y0 + 86, x + 18, y0 + 95], fill=shade(wall, 0.9))
            d.rectangle([x - 3, y0 + 86, x + 18, y0 + 87], fill=th["trim"])
    # frieze
    for y0 in (0, 96):
        d.rectangle([0, y0, W, y0 + 3], fill=th["trim"])
        for x in range(4, W, 12):
            kind = rnd.randrange(4)
            c = dark
            if kind == 0:
                d.ellipse([x, y0 + 5, x + 3, y0 + 8], outline=c)
                d.line([(x + 1, y0 + 8), (x + 1, y0 + 12)], fill=c)
            elif kind == 1:
                d.polygon([(x, y0 + 12), (x + 3, y0 + 5), (x + 6, y0 + 12)], outline=c)
            elif kind == 2:
                d.line([(x, y0 + 7), (x + 5, y0 + 7)], fill=c)
                d.line([(x + 1, y0 + 10), (x + 4, y0 + 10)], fill=c)
            else:
                d.arc([x, y0 + 5, x + 6, y0 + 13], 180, 360, fill=c)
    img.save(f"{ROOT}/bg/wall_{theme}.png")


def floor_strips(theme):
    th = THEMES[theme]
    f = new(32, 16)
    d = ImageDraw.Draw(f)
    base = th["floor"]
    d.rectangle([0, 0, 31, 15], fill=shade(base, 0.55))
    d.rectangle([0, 0, 31, 2], fill=shade(base, 1.3))
    d.rectangle([0, 3, 31, 5], fill=base)
    d.line([(0, 6), (31, 6)], fill=INK)
    d.rectangle([2, 8, 13, 14], fill=shade(base, 0.72))
    d.rectangle([18, 8, 29, 14], fill=shade(base, 0.72))
    d.rectangle([14, 9, 17, 12], fill=th["trim"])
    f.save(f"{ROOT}/bg/floor_{theme}.png")
    r = new(32, 24)
    d = ImageDraw.Draw(r)
    d.rectangle([0, 0, 31, 1], fill=shade(th["trim"], 1.3))
    d.rectangle([0, 2, 31, 3], fill=shade(th["trim"], 0.6))
    for x in (2, 10, 18, 26):
        d.rectangle([x, 4, x + 2, 23], fill=shade(th["trim"], 0.75))
        d.line([(x, 4), (x, 23)], fill=th["trim"])
    r.save(f"{ROOT}/bg/rail_{theme}.png")


# --------------------------------------------------------------------------
# Portraits and Min-Hapi
# --------------------------------------------------------------------------
def goddess_frame(blink, glow):
    """Min-Hapi: emerald skin, exactly seven arms, Atef crown, white linen."""
    W, H = 144, 168
    img = new(W, H)
    d = ImageDraw.Draw(img)
    skin = md((0, 146, 73))
    hi = md((73, 219, 146))
    lo = md((0, 109, 73))
    cx = 72

    def halo():
        for k in range(7):                       # seven rays
            a = math.radians(-180 + 12 + k * 26)
            p1 = (cx + math.cos(a - 0.05) * 30, 52 + math.sin(a - 0.05) * 30)
            p2 = (cx + math.cos(a) * (66 + glow * 4), 52 + math.sin(a) * (50 + glow * 3))
            p3 = (cx + math.cos(a + 0.05) * 30, 52 + math.sin(a + 0.05) * 30)
            d.polygon([p1, p2, p3], fill=md((182, 146, 36)))
        d.ellipse([cx - 30, 22, cx + 30, 82], outline=GOLD, width=2)

    def arm(s, e, h, r=4.2):
        capsule(d, s, e, r, skin)
        capsule(d, e, h, r - 1.0, skin)
        # gold armlet and bracelet
        mx, my = (s[0] + e[0]) / 2, (s[1] + e[1]) / 2
        d.ellipse([mx - 3, my - 2, mx + 3, my + 2], fill=GOLD)
        bx, by = e[0] + (h[0] - e[0]) * 0.75, e[1] + (h[1] - e[1]) * 0.75
        d.ellipse([bx - 3, by - 2, bx + 3, by + 2], fill=GOLD)
        d.point((bx, by), fill=TURQ)
        d.ellipse([h[0] - 3, h[1] - 3, h[0] + 3, h[1] + 3], fill=skin)
        d.point((h[0] - 1, h[1] - 1), fill=hi)

    def lotus(x, y):
        for a in (-55, -28, 0, 28, 55):
            r = math.radians(a - 90)
            tip = (x + math.cos(r) * 11, y + math.sin(r) * 11)
            d.polygon([(x - 2, y), tip, (x + 2, y)], fill=TURQ if a % 56 else IVORY)
        d.line([(x, y), (x, y + 8)], fill=md((0, 182, 73)))

    def ankh(x, y):
        d.ellipse([x - 3, y - 11, x + 3, y - 3], outline=GOLD, width=2)
        d.rectangle([x - 1, y - 3, x, y + 9], fill=GOLD)
        d.rectangle([x - 5, y - 2, x + 4, y], fill=GOLD)

    halo()
    # long jet-black hair behind everything
    hair = md((0, 0, 36))
    d.polygon([(cx - 14, 40), (cx + 14, 40), (cx + 23, 92), (cx + 18, 104), (cx + 8, 96),
               (cx - 8, 96), (cx - 18, 104), (cx - 23, 92)], fill=hair)
    for dx in (-18, -13, 13, 18):
        d.line([(cx + dx * 0.7, 46), (cx + dx, 96)], fill=md((36, 36, 73)))
    # lower body: modest white linen, seated on a lotus throne
    d.polygon([(cx - 15, 96), (cx + 15, 96), (cx + 34, 150), (cx - 34, 150)], fill=IVORY)
    for dx in (-22, -13, -4, 5, 14, 23):
        d.line([(cx + dx * 0.4, 108), (cx + dx, 149)], fill=md((182, 182, 182)))
    d.polygon([(cx - 4, 104), (cx + 4, 104), (cx + 7, 146), (cx - 7, 146)], fill=EMERALD_D, outline=GOLD)
    for k in range(-4, 5):
        x = cx + k * 11
        d.polygon([(x - 7, 148), (x, 138 + abs(k)), (x + 7, 148), (x, 158)], fill=TURQ, outline=GOLD)
    d.rectangle([cx - 52, 156, cx + 52, 165], fill=md((182, 146, 36)))
    d.rectangle([cx - 52, 156, cx + 52, 157], fill=md((255, 219, 109)))
    for x in range(cx - 48, cx + 48, 8):
        d.rectangle([x, 160, x + 3, 163], fill=LAPIS)

    # pair one, raised: lotus blossoms
    for s in (-1, 1):
        arm((cx + s * 14, 72), (cx + s * 40, 66), (cx + s * 50, 40), 3.6)
        lotus(cx + s * 50, 35)
    # pair two, spread in blessing: orbs of the sacred current
    for s in (-1, 1):
        arm((cx + s * 15, 78), (cx + s * 42, 90), (cx + s * 62, 78), 3.8)
        ox, oy = cx + s * 63, 68
        d.ellipse([ox - 5 - glow, oy - 5 - glow, ox + 5 + glow, oy + 5 + glow], outline=md((73, 255, 182)))
        d.ellipse([ox - 3, oy - 3, ox + 3, oy + 3], fill=md((182, 255, 219)))
    # torso
    d.polygon([(cx - 16, 70), (cx + 16, 70), (cx + 11, 92), (cx + 14, 100), (cx - 14, 100), (cx - 11, 92)], fill=skin)
    d.polygon([(cx - 13, 78), (cx + 13, 78), (cx + 10, 92), (cx + 13, 101), (cx - 13, 101), (cx - 10, 92)], fill=IVORY)
    d.line([(cx - 8, 82), (cx - 6, 97)], fill=md((182, 182, 182)))
    d.line([(cx + 8, 82), (cx + 6, 97)], fill=md((182, 182, 182)))
    d.rectangle([cx - 13, 97, cx + 13, 102], fill=GOLD)
    for x in range(cx - 11, cx + 12, 4):
        d.point((x, 99), fill=LAPIS)
    # pair three, lowered in giving
    for s in (-1, 1):
        arm((cx + s * 13, 82), (cx + s * 33, 112), (cx + s * 44, 126), 3.6)
        d.line([(cx + s * 44, 130), (cx + s * 46, 140)], fill=md((73, 219, 255)))
        d.line([(cx + s * 41, 131), (cx + s * 41, 137)], fill=md((73, 219, 255)))
    # neck and head
    d.rectangle([cx - 4, 60, cx + 4, 72], fill=lo)
    d.polygon([(cx - 11, 42), (cx + 11, 42), (cx + 11, 54), (cx + 5, 65), (cx - 5, 65), (cx - 11, 54)], fill=skin)
    d.line([(cx - 9, 44), (cx - 9, 54), (cx - 5, 61)], fill=hi)
    d.line([(cx + 9, 46), (cx + 9, 54), (cx + 5, 61)], fill=lo)
    d.polygon([(cx - 13, 40), (cx + 13, 40), (cx + 9, 45), (cx - 9, 45)], fill=hair)
    for s in (-1, 1):                            # golden eyes, black liner
        ex = cx + s * 5
        d.line([(ex - 3, 49), (ex + 3, 49)], fill=INK)
        if blink:
            d.line([(ex - 2, 50), (ex + 2, 50)], fill=INK)
        else:
            d.rectangle([ex - 2, 50, ex + 2, 51], fill=GOLD)
            d.point((ex, 50), fill=INK)
            d.line([(ex - 2, 52), (ex + 2, 52)], fill=INK)
        d.line([(ex + s * 3, 49), (ex + s * 6, 50)], fill=INK)
        d.line([(ex - 3, 46), (ex + 3, 46)], fill=md((0, 73, 36)))
    d.line([(cx, 51), (cx, 56)], fill=lo)
    d.line([(cx - 3, 59), (cx + 3, 59)], fill=md((146, 36, 73)))
    d.line([(cx - 1, 60), (cx + 1, 60)], fill=md((219, 73, 109)))
    for s in (-1, 1):
        d.line([(cx + s * 12, 54), (cx + s * 12, 61)], fill=GOLD)
        d.point((cx + s * 12, 62), fill=TURQ)
    # Wesekh collar
    for r, col in ((22, GOLD), (19, LAPIS), (16, GOLD), (13, TURQ), (10, GOLD), (7, lo)):
        d.chord([cx - r, 66 - r // 2, cx + r, 66 + r - 4], 0, 180, fill=col)
    # Atef crown: white centre, two feathers, golden horns and disc
    d.line([(cx - 27, 33), (cx - 10, 37)], fill=GOLD, width=3)
    d.line([(cx + 10, 37), (cx + 27, 33)], fill=GOLD, width=3)
    for s in (-1, 1):
        d.polygon([(cx + s * 7, 38), (cx + s * 18, 30), (cx + s * 17, 12), (cx + s * 11, 4),
                   (cx + s * 7, 16)], fill=TURQ, outline=GOLD)
        for y in range(10, 34, 4):
            d.line([(cx + s * 9, y + 2), (cx + s * 16, y)], fill=LAPIS)
    d.polygon([(cx - 9, 40), (cx - 8, 20), (cx - 3, 9), (cx + 3, 9), (cx + 8, 20), (cx + 9, 40)],
              fill=IVORY, outline=GOLD)
    d.ellipse([cx - 4, 2, cx + 4, 10], fill=GOLD)
    d.rectangle([cx - 11, 37, cx + 11, 41], fill=GOLD)
    d.rectangle([cx - 2, 33, cx + 2, 39], fill=md((219, 36, 36)))
    # the seventh, ceremonial arm: before the heart, holding the Ankh upright
    arm((cx + 7, 84), (cx + 24, 104), (cx + 3, 108), 3.8)
    d.ellipse([cx - 9, 80, cx + 9, 100], outline=INK, width=4)
    d.rectangle([cx - 4, 96, cx + 3, 120], fill=INK)
    d.rectangle([cx - 13, 98, cx + 12, 105], fill=INK)
    d.ellipse([cx - 8, 81, cx + 8, 99], outline=GOLD, width=3)
    d.rectangle([cx - 2, 98, cx + 1, 118], fill=GOLD)
    d.rectangle([cx - 11, 100, cx + 10, 103], fill=GOLD)
    d.line([(cx - 1, 99), (cx - 1, 117)], fill=md((255, 255, 182)))
    d.ellipse([cx - 4, 105, cx + 4, 112], fill=skin)
    d.line([(cx - 3, 108), (cx + 3, 108)], fill=lo)
    return outline(img)


def goddess():
    sheet = new(144 * 3, 168)
    for i, (blink, glow) in enumerate(((False, 0), (False, 1), (True, 0))):
        sheet.paste(goddess_frame(blink, glow), (144 * i, 0))
    sheet.save(f"{ROOT}/ui/minhapi.png")


def bust(style, bg):
    """48x56 dialogue portrait drawn at double detail."""
    img = new(48, 56, bg)
    d = ImageDraw.Draw(img)
    skin = style["skin"]
    suit = style["suit"]
    d.polygon([(2, 56), (8, 42), (18, 37), (30, 37), (40, 42), (46, 56)], fill=suit)
    d.line([(9, 43), (18, 38)], fill=shade(suit, 1.4))
    d.polygon([(18, 37), (24, 46), (30, 37)], fill=style["trim"])
    if style.get("pauldron"):
        for x in (6, 42):
            d.ellipse([x - 8, 40, x + 8, 54], fill=style["pauldron"])
            d.arc([x - 8, 40, x + 8, 54], 180, 360, fill=GOLD)
    d.rectangle([20, 30, 28, 39], fill=shade(skin, 0.7))
    kind = style["headgear"]
    d.polygon([(14, 14), (34, 14), (34, 26), (28, 34), (20, 34), (14, 26)], fill=skin)
    d.line([(32, 16), (32, 26), (28, 31)], fill=shade(skin, 0.75))
    for x in (19, 29):
        d.line([(x - 2, 19), (x + 2, 19)], fill=shade(style.get("hair", INK), 0.8))
        d.rectangle([x - 1, 21, x + 1, 22], fill=md((255, 255, 255)))
        d.rectangle([x, 21, x, 22], fill=md((73, 36, 0)))
    d.line([(24, 22), (24, 27)], fill=shade(skin, 0.7))
    d.line([(21, 30), (27, 30)], fill=md((146, 73, 73)))
    if kind == "hair":
        h = style["hair"]
        d.chord([12, 5, 36, 30], 180, 360, fill=h)
        d.polygon([(12, 16), (16, 14), (15, 24), (13, 24)], fill=h)
        d.polygon([(36, 16), (32, 13), (33, 24), (35, 24)], fill=h)
        d.polygon([(16, 15), (30, 10), (33, 16), (24, 14)], fill=h)
        d.arc([15, 7, 31, 20], 200, 300, fill=shade(h, 1.4))
    elif kind == "helm":
        a = style["helm"]
        d.chord([11, 3, 37, 32], 180, 360, fill=a)
        d.rectangle([11, 15, 15, 30], fill=a)
        d.rectangle([33, 15, 37, 30], fill=a)
        d.rectangle([23, 6, 25, 20], fill=GOLD)
        d.line([(12, 16), (36, 16)], fill=GOLD)
        d.polygon([(20, 4), (24, 0), (38, 2), (30, 6)], fill=EMERALD)
    elif kind == "topknot":
        h = style["hair"]
        d.chord([13, 8, 35, 24], 180, 360, fill=h)
        d.ellipse([20, 1, 29, 10], fill=h)
        d.line([(14, 15), (34, 15)], fill=GOLD, width=2)
        d.rectangle([23, 13, 25, 16], fill=TURQ)
        d.chord([18, 27, 30, 36], 0, 180, fill=h)
        d.line([(21, 30), (27, 30)], fill=md((146, 73, 73)))
    else:
        a = style["helm"]
        d.chord([11, 3, 37, 34], 180, 360, fill=a)
        d.rectangle([11, 18, 37, 24], fill=a)
        d.rectangle([15, 19, 33, 22], fill=style["glow"])
        d.polygon([(14, 10), (6, 1), (18, 7)], fill=GOLD)
        d.polygon([(34, 10), (42, 1), (30, 7)], fill=GOLD)
    return outline(img)


def architect_bust(skin, eye, bg):
    img = new(48, 56, bg)
    d = ImageDraw.Draw(img)
    d.polygon([(4, 56), (12, 42), (36, 42), (44, 56)], fill=shade(skin, 0.45))
    d.polygon([(18, 42), (24, 52), (30, 42)], fill=GOLD)
    d.rectangle([21, 32, 27, 43], fill=shade(skin, 0.7))
    d.polygon([(6, 12), (24, 6), (42, 12), (30, 34), (24, 39), (18, 34)], fill=skin)
    d.line([(24, 8), (24, 32)], fill=shade(skin, 0.75))
    for pts in ([(8, 14), (20, 17), (19, 25), (12, 22)], [(40, 14), (28, 17), (29, 25), (36, 22)]):
        d.polygon(pts, fill=eye)
    d.point([(13, 17), (33, 17)], fill=md((255, 255, 255)))
    for a, b in (((17, 8), (8, 0)), ((31, 8), (40, 0))):
        d.line([a, b], fill=shade(skin, 0.8))
    d.line([(20, 34), (17, 40)], fill=shade(skin, 0.6))
    d.line([(28, 34), (31, 40)], fill=shade(skin, 0.6))
    return outline(img)


def portraits():
    sheet = new(48 * 14, 56)
    cmd = dict(STYLES["trooper"], suit=md((36, 36, 36)), pauldron=md((182, 0, 36)), trim=GOLD,
               helm=md((36, 36, 36)), glow=md((255, 36, 36)))
    for i, (st, bg) in enumerate(((STYLES["moshe"], md((0, 73, 73))), (STYLES["jacob"], md((0, 36, 73))),
                                  (STYLES["sean"], md((36, 0, 73))), (cmd, md((73, 0, 0))))):
        sheet.paste(bust(st, bg), (48 * i, 0))
    zha = dict(STYLES["inquisitor"], headgear="visor", helm=md((73, 0, 36)), glow=md((255, 219, 0)),
               pauldron=md((146, 0, 36)))
    sheet.paste(bust(zha, md((36, 0, 36))), (48 * 4, 0))
    sheet.paste(architect_bust(md((219, 219, 255)), md((73, 182, 255)), md((36, 36, 73))), (48 * 5, 0))
    sheet.paste(architect_bust(md((146, 182, 73)), md((219, 36, 255)), md((73, 0, 36))), (48 * 6, 0))
    aion = dict(STYLES["sentry"], helm=md((219, 219, 219)), glow=md((73, 255, 255)), suit=md((73, 73, 109)))
    sheet.paste(bust(aion, md((0, 36, 73))), (48 * 7, 0))
    inter = dict(STYLES["inquisitor"], headgear="visor", helm=md((73, 73, 109)), glow=md((255, 36, 36)),
                 suit=md((36, 36, 73)))
    sheet.paste(bust(inter, md((73, 0, 0))), (48 * 8, 0))
    copy = dict(STYLES["moshe"], suit=md((73, 36, 109)), trim=md((182, 182, 219)), pauldron=md((146, 36, 182)),
                skin=md((182, 182, 182)), hair=md((73, 73, 73)))
    sheet.paste(bust(copy, md((36, 0, 36))), (48 * 9, 0))
    imp = impostor_frames()[0].crop((24, 0, 72, 56))
    bg = new(48, 56, md((36, 0, 73)))
    bg.alpha_composite(imp)
    sheet.paste(bg, (48 * 10, 0))
    ser = seraph_frames()[0].crop((24, 2, 72, 58))
    bg = new(48, 56, md((219, 182, 146)))
    bg.alpha_composite(ser)
    sheet.paste(bg, (48 * 11, 0))
    war = dict(STYLES["trooper"], suit=md((109, 0, 0)), pauldron=GOLD, helm=md((36, 36, 36)), trim=GOLD,
               glow=md((255, 219, 0)))
    sheet.paste(bust(war, md((73, 36, 0))), (48 * 12, 0))
    bg = new(48, 56, md((36, 0, 0)))
    bg.alpha_composite(nekhar_frames()[0].crop((24, 0, 72, 56)))
    sheet.paste(bg, (48 * 13, 0))
    sheet.save(f"{ROOT}/ui/portraits.png")


def emblem():
    """Golden Ankh surrounded by seven emerald rays."""
    img = new(64, 64)
    d = ImageDraw.Draw(img)
    for k in range(7):
        a = math.radians(-90 + k * 360 / 7)
        d.polygon([(32 + math.cos(a - 0.2) * 16, 32 + math.sin(a - 0.2) * 16),
                   (32 + math.cos(a) * 31, 32 + math.sin(a) * 31),
                   (32 + math.cos(a + 0.2) * 16, 32 + math.sin(a + 0.2) * 16)], fill=EMERALD)
    d.ellipse([26, 14, 38, 30], outline=GOLD, width=3)
    d.rectangle([30, 29, 34, 50], fill=GOLD)
    d.rectangle([21, 30, 43, 34], fill=GOLD)
    outline(img).save(f"{ROOT}/ui/emblem.png")
    outline(img).resize((256, 256), Image.NEAREST).save(f"{ROOT}/ui/icon.png")


# --------------------------------------------------------------------------
# 5x7 pixel font, 16 glyphs per row, ASCII 32..95
# --------------------------------------------------------------------------
GLYPHS = {
    "!": "..#..|..#..|..#..|..#..|..#..|.....|..#..", '"': ".#.#.|.#.#.|.....|.....|.....|.....|.....",
    "#": ".#.#.|#####|.#.#.|.#.#.|.#.#.|#####|.#.#.", "$": "..#..|.####|#.#..|.###.|..#.#|####.|..#..",
    "%": "##..#|##.#.|...#.|..#..|.#...|.#.##|#..##", "&": ".##..|#..#.|#.#..|.#...|#.#.#|#..#.|.##.#",
    "'": "..#..|..#..|.....|.....|.....|.....|.....", "(": "...#.|..#..|.#...|.#...|.#...|..#..|...#.",
    ")": ".#...|..#..|...#.|...#.|...#.|..#..|.#...", "*": ".....|..#..|#.#.#|.###.|#.#.#|..#..|.....",
    "+": ".....|..#..|..#..|#####|..#..|..#..|.....", ",": ".....|.....|.....|.....|..#..|..#..|.#...",
    "-": ".....|.....|.....|#####|.....|.....|.....", ".": ".....|.....|.....|.....|.....|.##..|.##..",
    "/": "....#|...#.|...#.|..#..|.#...|.#...|#....", "0": ".###.|#...#|#..##|#.#.#|##..#|#...#|.###.",
    "1": "..#..|.##..|..#..|..#..|..#..|..#..|.###.", "2": ".###.|#...#|....#|..##.|.#...|#....|#####",
    "3": "####.|....#|....#|.###.|....#|....#|####.", "4": "...#.|..##.|.#.#.|#..#.|#####|...#.|...#.",
    "5": "#####|#....|####.|....#|....#|#...#|.###.", "6": "..##.|.#...|#....|####.|#...#|#...#|.###.",
    "7": "#####|....#|...#.|..#..|.#...|.#...|.#...", "8": ".###.|#...#|#...#|.###.|#...#|#...#|.###.",
    "9": ".###.|#...#|#...#|.####|....#|...#.|.##..", ":": ".....|.##..|.##..|.....|.##..|.##..|.....",
    ";": ".....|..#..|.....|.....|..#..|..#..|.#...", "<": "...#.|..#..|.#...|#....|.#...|..#..|...#.",
    "=": ".....|.....|#####|.....|#####|.....|.....", ">": ".#...|..#..|...#.|....#|...#.|..#..|.#...",
    "?": ".###.|#...#|....#|..##.|..#..|.....|..#..", "@": ".###.|#...#|#.###|#.#.#|#.###|#....|.###.",
    "A": ".###.|#...#|#...#|#####|#...#|#...#|#...#", "B": "####.|#...#|#...#|####.|#...#|#...#|####.",
    "C": ".###.|#...#|#....|#....|#....|#...#|.###.", "D": "###..|#..#.|#...#|#...#|#...#|#..#.|###..",
    "E": "#####|#....|#....|####.|#....|#....|#####", "F": "#####|#....|#....|####.|#....|#....|#....",
    "G": ".###.|#...#|#....|#.###|#...#|#...#|.####", "H": "#...#|#...#|#...#|#####|#...#|#...#|#...#",
    "I": ".###.|..#..|..#..|..#..|..#..|..#..|.###.", "J": "..###|...#.|...#.|...#.|...#.|#..#.|.##..",
    "K": "#...#|#..#.|#.#..|##...|#.#..|#..#.|#...#", "L": "#....|#....|#....|#....|#....|#....|#####",
    "M": "#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#", "N": "#...#|#...#|##..#|#.#.#|#..##|#...#|#...#",
    "O": ".###.|#...#|#...#|#...#|#...#|#...#|.###.", "P": "####.|#...#|#...#|####.|#....|#....|#....",
    "Q": ".###.|#...#|#...#|#...#|#.#.#|#..#.|.##.#", "R": "####.|#...#|#...#|####.|#.#..|#..#.|#...#",
    "S": ".####|#....|#....|.###.|....#|....#|####.", "T": "#####|..#..|..#..|..#..|..#..|..#..|..#..",
    "U": "#...#|#...#|#...#|#...#|#...#|#...#|.###.", "V": "#...#|#...#|#...#|#...#|#...#|.#.#.|..#..",
    "W": "#...#|#...#|#...#|#.#.#|#.#.#|#.#.#|.#.#.", "X": "#...#|#...#|.#.#.|..#..|.#.#.|#...#|#...#",
    "Y": "#...#|#...#|.#.#.|..#..|..#..|..#..|..#..", "Z": "#####|....#|...#.|..#..|.#...|#....|#####",
    "[": ".###.|.#...|.#...|.#...|.#...|.#...|.###.", "\\": "#....|.#...|.#...|..#..|...#.|...#.|....#",
    "]": ".###.|...#.|...#.|...#.|...#.|...#.|.###.", "^": "..#..|.#.#.|#...#|.....|.....|.....|.....",
    "_": ".....|.....|.....|.....|.....|.....|#####",
}


def font():
    img = new(16 * 6, 4 * 8)
    px = img.load()
    for ch, g in GLYPHS.items():
        n = ord(ch) - 32
        ox, oy = (n % 16) * 6, (n // 16) * 8
        for y, row in enumerate(g.split("|")):
            for x, v in enumerate(row):
                if v == "#":
                    px[ox + x, oy + y] = (255, 255, 255, 255)
    img.save(f"{ROOT}/ui/font.png")


def main():
    for sub in ("sprites", "bg", "ui"):
        os.makedirs(f"{ROOT}/{sub}", exist_ok=True)
    sheets()
    bosses()
    turret()
    hatchling_and_vat()
    crawler_and_pylon()
    act_five_props()
    core_sprite()
    props()
    for t in THEMES:
        far_layer(t)
        wall_layer(t)
        floor_strips(t)
    goddess()
    portraits()
    emblem()
    font()
    print("art written to", os.path.normpath(ROOT))


if __name__ == "__main__":
    main()
