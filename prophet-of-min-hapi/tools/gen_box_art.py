#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""Draws the retail-style box art into box-art/ from the game's own sprites.

Needs Pillow and the Inter font (set INTER_DIR if it is not in the default place).
The back cover uses the frames in box-art/screenshots/.
"""
import math, os, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
G = os.path.join(ROOT, 'assets', '')
OUT = os.path.join(ROOT, 'box-art', '')
SH = os.path.join(OUT, 'screenshots', '')
F = os.path.join(os.environ.get('INTER_DIR', '/usr/share/fonts/opentype/inter'), '')
W, H, SPINE = 1300, 1800, 240
GOLD, JADE, WHITE, INK = (255, 214, 48), (62, 240, 170), (245, 245, 240), (10, 6, 20)
random.seed(7)

def font(size, style='InterDisplay-BlackItalic'):
    return ImageFont.truetype(F + style + '.otf', size)

def grid(w, h, step=50):
    im = Image.new('RGBA', (w, h), (6, 6, 10, 255))
    d = ImageDraw.Draw(im)
    for x in range(0, w, step):
        d.line([(x, 0), (x, h)], fill=(52, 62, 92), width=2)
    for y in range(0, h, step):
        d.line([(0, y), (w, y)], fill=(52, 62, 92), width=2)
    return im

def text_layer(s, size, top, bottom, stroke=8, style='InterDisplay-BlackItalic', edge=INK, spacing=0):
    """Gradient-filled lettering with a heavy outline, cropped tight."""
    f = font(size, style)
    widths = [f.getlength(c) + spacing for c in s]
    w, h = int(sum(widths)) + size, int(size * 1.5) + stroke * 2
    mask, line = Image.new('L', (w, h), 0), Image.new('L', (w, h), 0)
    x = size // 3
    for c, cw in zip(s, widths):
        ImageDraw.Draw(mask).text((x, stroke), c, font=f, fill=255)
        ImageDraw.Draw(line).text((x, stroke), c, font=f, fill=255, stroke_width=stroke, stroke_fill=255)
        x += cw
    box = mask.getbbox()
    grad = Image.new('RGBA', (w, h))
    gd = ImageDraw.Draw(grad)
    for y in range(h):
        t = min(1, max(0, (y - box[1]) / max(1, box[3] - box[1])))
        gd.line([(0, y), (w, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(top, bottom)) + (255,))
    out = Image.new('RGBA', (w, h))
    out.paste(Image.new('RGBA', (w, h), edge + (255,)), (0, 0), line)
    out.paste(grad, (0, 0), mask)
    return out.crop(out.getbbox())

def put(canvas, layer, cx, y, max_w=None):
    if max_w and layer.width > max_w:
        layer = layer.resize((max_w, int(layer.height * max_w / layer.width)), Image.LANCZOS)
    canvas.alpha_composite(layer, (int(cx - layer.width / 2), int(y)))
    return layer.height

def union_jack(w, h):
    """Drawn to the official 60 x 30 construction, including the counter-changed saltire."""
    S = 8
    U = (w * S) / 60.0
    im = Image.new('RGB', (60 * 40, 30 * 40), (1, 33, 105))
    d = ImageDraw.Draw(im)
    P = lambda pts: [(x * 40, y * 40) for x, y in pts]
    for a, b in (((0, 0), (60, 30)), ((60, 0), (0, 30))):
        d.line(P([a, b]), fill='white', width=6 * 40)
    # red diagonals, offset so they pinwheel about the centre
    red = (200, 16, 46)
    d.polygon(P([(0, 0), (30, 15), (25.5, 15), (0, 2.236)]), fill=red)
    d.polygon(P([(30, 15), (34.5, 15), (60, 27.764), (60, 30)]), fill=red)
    d.polygon(P([(60, 0), (55.5, 0), (30, 12.764), (30, 15)]), fill=red)
    d.polygon(P([(30, 15), (30, 17.236), (4.5, 30), (0, 30)]), fill=red)
    d.rectangle(P([(25, 0), (35, 30)]), fill='white')
    d.rectangle(P([(0, 10), (60, 20)]), fill='white')
    d.rectangle(P([(27, 0), (33, 30)]), fill=red)
    d.rectangle(P([(0, 12), (60, 18)]), fill=red)
    flag = im.resize((w, h), Image.LANCZOS).convert('RGBA')
    out = Image.new('RGBA', (w + 8, h + 8), (255, 255, 255, 255))
    out.alpha_composite(flag, (4, 4))
    return out

def logo(width):
    """The MIN-HAPI console mark: our own lettering, with rules cut through it."""
    im = text_layer('MIN-HAPI', 200, (170, 255, 225), (0, 150, 110), stroke=12, edge=(235, 240, 245), spacing=4)
    px = im.load()
    for k in (0.60, 0.71, 0.82):
        for y in range(int(im.height * k), int(im.height * k) + 5):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a and g > r + 40:
                    px[x, y] = (6, 6, 10, 255)
    return im.resize((width, int(im.height * width / im.width)), Image.LANCZOS)

def sprite(sheet, frame, scale, face=1):
    s = Image.open(G + f'sprites/{sheet}.png').convert('RGBA').crop((frame * 56, 0, frame * 56 + 56, 56))
    if face < 0:
        s = s.transpose(Image.FLIP_LEFT_RIGHT)
    return s.resize((56 * scale, 56 * scale), Image.NEAREST)

def glow(canvas, cx, cy, r, color, strength=150):
    m = Image.new('L', canvas.size, 0)
    ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=strength)
    m = m.filter(ImageFilter.GaussianBlur(r * 0.45))
    canvas.paste(Image.new('RGBA', canvas.size, color + (255,)), (0, 0), m)

def bolt(d, a, b, color):
    d.line([a, b], fill=color, width=20)
    d.line([a, b], fill=(255, 255, 255), width=7)

def header(c):
    c.alpha_composite(logo(640), (50, 46))
    tag = text_layer('16-BIT', 74, GOLD, (255, 140, 0), stroke=6)
    c.alpha_composite(tag, (740, 70))
    c.alpha_composite(union_jack(180, 90), (W - 238, 62))
    ImageDraw.Draw(c).line([(40, 222), (W - 40, 222)], fill=(190, 196, 212), width=6)

# ------------------------------------------------------------------ front
def front():
    c = grid(W, H)
    header(c)
    put(c, text_layer('THE PLEIADIAN WARS', 96, WHITE, (150, 170, 210)), W / 2, 252, 1200)
    put(c, text_layer('PROPHET OF MIN-HAPI', 118, (255, 244, 150), (255, 128, 0), stroke=12), W / 2, 356, 1220)

    # painted window
    wx0, wy0, wx1, wy1 = 60, 500, W - 60, 1600
    art = Image.new('RGBA', (wx1 - wx0, wy1 - wy0))
    aw, ah = art.size
    sky = ImageDraw.Draw(art)
    stops = [(0, (8, 6, 46)), (0.45, (12, 74, 110)), (0.72, (236, 122, 40)), (1, (70, 10, 30))]
    for y in range(ah):
        t = y / ah
        for (a, ca), (b, cb) in zip(stops, stops[1:]):
            if a <= t <= b:
                k = (t - a) / (b - a)
                sky.line([(0, y), (aw, y)], fill=tuple(int(p + (q - p) * k) for p, q in zip(ca, cb)))
    for _ in range(260):
        x, y, r = random.randrange(aw), random.randrange(int(ah * .45)), random.choice((1, 1, 2, 3))
        sky.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 220))
    for k in range(7):                                     # the seven stars
        x, y = 100 + k * 163, 96 - math.sin(k / 6 * math.pi) * 56
        for dx, dy in ((28, 0), (0, 28)):
            sky.line([(x - dx, y - dy), (x + dx, y + dy)], fill=(255, 250, 190), width=5)
        sky.ellipse([x - 9, y - 9, x + 9, y + 9], fill=(255, 255, 255))
    # the Black Cube looms
    for ox, s in ((110, 92), (aw - 110, 74)):
        oy = 330
        hexa = [(ox + s * math.cos(math.radians(k * 60 - 90)), oy + s * math.sin(math.radians(k * 60 - 90))) for k in range(6)]
        sky.polygon(hexa, fill=(8, 0, 12), outline=(230, 30, 50), width=6)
        for k in (1, 3, 5):
            sky.line([(ox, oy), hexa[k]], fill=(230, 30, 50), width=4)
        sky.ellipse([ox - 9, oy - 9, ox + 9, oy + 9], fill=(255, 210, 0))
    for x, hh, hw in ((170, 330, 300), (aw - 150, 270, 260), (aw // 2, 420, 470)):
        base = 870
        sky.polygon([(x - hw, base), (x, base - hh), (x + hw, base)], fill=(10, 66, 62))
        sky.polygon([(x, base - hh), (x + hw, base), (x + hw * .25, base)], fill=(5, 40, 46))
        sky.polygon([(x - 36, base - hh + 36 * hh / hw), (x, base - hh), (x + 36, base - hh + 36 * hh / hw)], fill=GOLD)
    glow(art, aw // 2, 420, 380, (90, 255, 180), 150)
    d = ImageDraw.Draw(art)
    for k in range(-6, 7):                                 # rays behind the goddess
        a = math.radians(-90 + k * 14)
        d.polygon([(aw / 2 + math.cos(a - .025) * 300, 420 + math.sin(a - .025) * 300),
                   (aw / 2 + math.cos(a) * 620, 420 + math.sin(a) * 560),
                   (aw / 2 + math.cos(a + .025) * 300, 420 + math.sin(a + .025) * 300)], fill=(255, 222, 90, 255))
    goddess = Image.open(G + 'ui/minhapi.png').convert('RGBA').crop((0, 0, 144, 168))
    art.alpha_composite(goddess.resize((720, 840), Image.NEAREST), (aw // 2 - 360, 100))
    d = ImageDraw.Draw(art)
    d.rectangle([0, 960, aw, ah], fill=(24, 12, 30))
    for x in range(-200, aw + 200, 110):
        d.line([(aw / 2 + (x - aw / 2) * .45, 960), (x, ah)], fill=(90, 50, 70), width=4)
    for y in (962, 990, 1030, 1082):
        d.line([(0, y), (aw, y)], fill=(255, 180, 60) if y == 962 else (90, 50, 70), width=6 if y == 962 else 4)
    # the three disciples
    art.alpha_composite(sprite('jacob', 16, 7, 1), (10, ah - 392))
    art.alpha_composite(sprite('sean', 16, 7, -1), (aw - 390, ah - 390))
    glow(art, aw // 2, ah - 190, 170, (60, 255, 170), 130)
    aura = Image.new('RGBA', art.size)
    d = ImageDraw.Draw(aura)
    heart = (aw // 2 - 10, ah - 210)
    angles = [-math.pi / 2] + [-math.pi / 2 + q * (.95 + k * .42) for q in (-1, 1) for k in range(3)]
    for ang in angles:
        e = (heart[0] + math.cos(ang) * 105, heart[1] + math.sin(ang) * 105)
        a2 = ang + (-.4 if math.cos(ang) > 0 else .4)
        h = (e[0] + math.cos(a2) * 80, e[1] + math.sin(a2) * 80)
        d.line([heart, e], fill=(20, 220, 140, 150), width=16)
        d.line([e, h], fill=(120, 255, 190, 165), width=12)
        d.ellipse([h[0] - 13, h[1] - 13, h[0] + 13, h[1] + 13], fill=(220, 255, 240, 210))
    art.alpha_composite(aura)
    art.alpha_composite(sprite('moshe', 11, 8, 1), (aw // 2 - 208, ah - 436))
    d = ImageDraw.Draw(art)
    bolt(d, (aw // 2 + 112, ah - 207), (aw // 2 + 230, ah - 214), JADE)
    bolt(d, (290, ah - 164), (376, ah - 168), (80, 220, 255))
    bolt(d, (aw - 262, ah - 160), (aw - 348, ah - 163), (220, 255, 110))
    c.alpha_composite(art, (wx0, wy0))
    d = ImageDraw.Draw(c)
    d.rectangle([wx0 - 6, wy0 - 6, wx1 + 6, wy1 + 6], outline=(235, 238, 245), width=8)
    d.rectangle([wx0 - 14, wy0 - 14, wx1 + 14, wy1 + 14], outline=(200, 16, 46), width=6)

    put(c, text_layer('THE SEVENFOLD RESISTANCE', 66, (180, 255, 225), (0, 180, 130), stroke=7), W / 2, 1632, 1150)
    put(c, text_layer('THREE DISCIPLES. SEVEN SACRED ARMS. SIX FACES OF TYRANNY.', 36, WHITE, WHITE, stroke=4,
                      style='InterDisplay-SemiBold'), W / 2, 1728, 1200)
    return c

# ------------------------------------------------------------------- back
def wrap(s, f, width):
    lines, line = [], ''
    for word in s.split():
        t = (line + ' ' + word).strip()
        if f.getlength(t) > width:
            lines.append(line); line = word
        else:
            line = t
    return lines + [line]

def shot(c, name, x, y, w, caption):
    h = int(w * 224 / 320)
    im = Image.open(SH + name + '.png').convert('RGBA').resize((w, h), Image.NEAREST)
    d = ImageDraw.Draw(c)
    d.rectangle([x - 8, y - 8, x + w + 7, y + h + 7], fill=(235, 238, 245))
    c.alpha_composite(im, (x, y))
    f = font(27, 'InterDisplay-BlackItalic')
    d.text((x + w / 2, y + h + 36), caption, font=f, fill=GOLD, anchor='mm', stroke_width=4, stroke_fill=INK)

def back():
    c = grid(W, H)
    header(c)
    put(c, text_layer('OPEN WHAT HAS BEEN CLOSED!', 84, (255, 244, 150), (255, 128, 0), stroke=10), W / 2, 254, 1190)
    d = ImageDraw.Draw(c)
    d.rectangle([60, 370, W - 60, 668], fill=(8, 10, 26), outline=(62, 90, 150), width=4)
    f = font(33, 'Inter-SemiBold')
    story = ('Project PERPETUUM traps living minds in artificial worlds, to be born, made to forget and set to war '
             'again. Goddess Min-Hapi commissions her prophet, Moshe Reed, to lead the Sevenfold Resistance. With '
             'Sir Jacob and Master Sean, infiltrate the strongholds of the Black Cube, hide in doorways, make every '
             'shot count and confront NEKHAR-6, God of Perpetuity.')
    for i, line in enumerate(wrap(story, f, 1110)):
        d.text((95, 395 + i * 44), line, font=f, fill=WHITE)
    shot(c, '09_m1_boss_resonance', 72, 710, 548, 'PROPHETIC RESONANCE!')
    shot(c, '30_coop', 680, 710, 548, 'UP TO 3 PLAYERS!')
    shot(c, 'm27_boss', 72, 1160, 360, 'HUGE BOSSES')
    shot(c, 'm30_a', 470, 1160, 360, 'TAG THE TRIO')
    shot(c, 'tableau', 868, 1160, 360, 'SEVEN STARS')
    bullets = ['30 MISSIONS IN SIX ACTS', '3 PLAYABLE DISCIPLES', '1-3 PLAYER LOCAL CO-OP', 'ORIGINAL FM-STYLE SOUNDTRACK']
    f = font(31)
    for i, b in enumerate(bullets):
        x, y = 80 + (i % 2) * 590, 1490 + (i // 2) * 62
        d.polygon([(x, y - 16), (x + 16, y), (x, y + 16), (x - 16, y)], fill=JADE)
        d.text((x + 34, y), b, font=f, fill=WHITE, anchor='lm')
    d.line([(40, 1612), (W - 40, 1612)], fill=(190, 196, 212), width=4)
    emblem = Image.open(G + 'ui/emblem.png').convert('RGBA').resize((128, 128), Image.NEAREST)
    c.alpha_composite(emblem, (70, 1638))
    f = font(27, 'Inter-SemiBold')
    for i, line in enumerate(['Based on The Pleiadian Wars: The Black Cube of Mars, Volumes 1-3,',
                              'by The Logos / Moshe Reed. Story material CC BY-SA 4.0.',
                              'Code, art and music: MIT licence.  Windows, macOS and Linux.']):
        d.text((230, 1652 + i * 40), line, font=f, fill=(190, 196, 212))
    return c

# ------------------------------------------------------------------ spine
def spine():
    c = grid(SPINE, H, 40)
    strip = Image.new('RGBA', (H, SPINE))
    lg = logo(380)
    strip.alpha_composite(lg, (230, (SPINE - lg.height) // 2))
    t = text_layer('PROPHET OF MIN-HAPI', 64, (255, 244, 150), (255, 128, 0), stroke=7)
    strip.alpha_composite(t, (660, (SPINE - t.height) // 2))
    c.alpha_composite(strip.rotate(-90, expand=True))
    c.alpha_composite(union_jack(150, 75), (SPINE // 2 - 79, 90))
    emblem = Image.open(G + 'ui/emblem.png').convert('RGBA').resize((192, 192), Image.NEAREST)
    c.alpha_composite(emblem, (SPINE // 2 - 96, H - 250))
    d = ImageDraw.Draw(c)
    for x in (3, SPINE - 4):
        d.line([(x, 0), (x, H)], fill=(190, 196, 212), width=4)
    return c

fr, bk, sp = front(), back(), spine()
fr.convert('RGB').save(OUT + 'min-hapi-front-cover.png', dpi=(254, 254))
bk.convert('RGB').save(OUT + 'min-hapi-back-cover.png', dpi=(254, 254))
full = Image.new('RGB', (W * 2 + SPINE, H))
for im, x in ((bk, 0), (sp, W), (fr, W + SPINE)):
    full.paste(im.convert('RGB'), (x, 0))
full.save(OUT + 'min-hapi-full-wrap.png', dpi=(254, 254))
print('done')
