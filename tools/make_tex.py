#!/usr/bin/env python3
"""Procedural textures for TrackWorld (assets/tex). Run: python3 tools/make_tex.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "tex")
FONT = os.path.join(ROOT, "assets", "fonts", "usr_condensed_800.ttf")
rng = np.random.default_rng(7)

IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/tex/{name}"

[params]

compress/mode=2
compress/high_quality=false
compress/normal_map={normal}
mipmaps/generate=true
detect_3d/compress_to=0
"""


def save(name, arr_or_img, normal=0):
    img = arr_or_img if isinstance(arr_or_img, Image.Image) else Image.fromarray(np.clip(arr_or_img * 255, 0, 255).astype(np.uint8))
    img.save(os.path.join(OUT, name))
    with open(os.path.join(OUT, name + ".import"), "w") as f:
        f.write(IMPORT.format(name=name, normal=normal))


def noise(n, cells):
    """Tileable value noise."""
    g = rng.random((cells, cells), dtype=np.float32)
    x = np.arange(n, dtype=np.float32) * cells / n
    i = x.astype(int)
    f = x - i
    f = f * f * (3 - 2 * f)
    i1 = (i + 1) % cells
    a = g[i][:, i] * (1 - f) + g[i][:, i1] * f
    b = g[i1][:, i] * (1 - f) + g[i1][:, i1] * f
    return a * (1 - f[:, None]) + b * f[:, None]


def fbm(n, base, octaves):
    s = 0.0
    amp = 1.0
    tot = 0.0
    for o in range(octaves):
        s = s + noise(n, base << o) * amp
        tot += amp
        amp *= 0.55
    return s / tot


def stretch(a):
    return (a - a.min()) / (a.max() - a.min())


def road():
    n = 512
    r = stretch(fbm(n, 4, 5))           # puddles
    g = stretch(fbm(n, 16, 4))          # blotches
    b = stretch(noise(n, 256) * 0.6 + noise(n, 128) * 0.4)   # grain
    save("road_noise.png", np.dstack([r, g, b]))
    h = noise(n, 200) * 0.7 + noise(n, 90) * 0.6 + noise(n, 40) * 0.25
    dx = np.roll(h, -1, 1) - np.roll(h, 1, 1)
    dy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
    nx, ny, nz = -dx * 1.4, dy * 1.4, np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    save("asphalt_n.png", np.dstack([nx / l, ny / l, nz / l]) * 0.5 + 0.5, normal=1)


def facade():
    """2x2 atlas, each tile 4 windows x 4 floors (128 px cells). RGB wall, A = glass."""
    atlas = Image.new("RGBA", (1024, 1024))
    for style in range(4):
        t = Image.new("RGB", (512, 512), (205, 205, 205))
        m = Image.new("L", (512, 512), 0)
        d = ImageDraw.Draw(t)
        dm = ImageDraw.Draw(m)

        def rect(box, col, glass=None):
            d.rectangle(box, fill=col)
            dm.rectangle(box, fill=0 if glass is None else glass)

        for fy in range(4):
            for wx in range(4):
                x, y = wx * 128, fy * 128
                if style == 0:      # classic stone apartment: tall framed windows, cornices
                    rect((x, y + 116, x + 127, y + 127), (245, 242, 232))
                    rect((x, y + 112, x + 127, y + 116), (120, 116, 110))
                    rect((x + 28, y + 14, x + 100, y + 24), (250, 246, 236))
                    rect((x + 34, y + 24, x + 94, y + 104), (235, 232, 224))
                    rect((x + 40, y + 30, x + 88, y + 98), (30, 36, 52), 255)
                    rect((x + 62, y + 30, x + 66, y + 98), (228, 225, 218))
                    rect((x + 40, y + 52, x + 88, y + 55), (228, 225, 218))
                    rect((x + 30, y + 104, x + 98, y + 108), (240, 236, 226))
                elif style == 1:    # modern glass curtain wall
                    rect((x, y, x + 127, y + 127), (70, 82, 100))
                    rect((x + 3, y + 8, x + 62, y + 104), (32, 48, 72), 255)
                    rect((x + 66, y + 8, x + 125, y + 104), (38, 56, 82), 255)
                    rect((x, y + 110, x + 127, y + 127), (150, 156, 166))
                elif style == 2:    # wide windows + balconies with railings
                    rect((x + 12, y + 18, x + 116, y + 104), (225, 222, 214))
                    rect((x + 18, y + 24, x + 110, y + 100), (34, 38, 50), 255)
                    rect((x + 62, y + 24, x + 67, y + 100), (200, 196, 188))
                    if (wx + fy) % 2 == 0:
                        rect((x + 4, y + 100, x + 124, y + 112), (170, 165, 156))
                        rect((x + 6, y + 74, x + 122, y + 78), (60, 58, 56))
                        for k in range(x + 8, x + 122, 9):
                            rect((k, y + 76, k + 2, y + 100), (60, 58, 56))
                    else:
                        rect((x + 8, y + 104, x + 120, y + 110), (240, 236, 228))
                else:               # small house windows with shutters
                    rect((x + 42, y + 36, x + 86, y + 92), (240, 234, 220))
                    rect((x + 47, y + 41, x + 81, y + 87), (36, 34, 40), 255)
                    rect((x + 62, y + 41, x + 65, y + 87), (225, 220, 208))
                    rect((x + 26, y + 36, x + 40, y + 92), (130, 148, 150))
                    rect((x + 88, y + 36, x + 102, y + 92), (130, 148, 150))
                    rect((x + 38, y + 92, x + 90, y + 98), (190, 184, 170))
        a = np.asarray(t).astype(np.float32)
        a *= (0.88 + 0.24 * fbm(512, 8, 5))[:, :, None]
        rgba = np.dstack([np.clip(a, 0, 255).astype(np.uint8), np.asarray(m)])
        atlas.paste(Image.fromarray(rgba), ((style % 2) * 512, (style // 2) * 512))
    save("facade.png", atlas)

    # rooms seen through lit windows: 4x4 variants of back wall, floor, furniture
    it = Image.new("L", (1024, 1024), 120)
    d = ImageDraw.Draw(it)
    r = np.random.default_rng(31)
    for j in range(4):
        for i in range(4):
            x, y = i * 256, j * 256
            tone = int(r.integers(120, 200))
            d.rectangle((x, y, x + 255, y + 255), fill=tone)
            # ceiling, floor and side walls converge on the back wall
            bx0, by0, bx1, by1 = x + 46, y + 40, x + 210, y + 206
            d.polygon([(x, y), (x + 255, y), (bx1, by0), (bx0, by0)], fill=min(255, tone + 40))
            d.polygon([(x, y + 255), (x + 255, y + 255), (bx1, by1), (bx0, by1)], fill=int(tone * 0.45))
            d.polygon([(x, y), (bx0, by0), (bx0, by1), (x, y + 255)], fill=int(tone * 0.66))
            d.polygon([(x + 255, y), (bx1, by0), (bx1, by1), (x + 255, y + 255)], fill=int(tone * 0.82))
            lx = int(x + r.integers(70, 180))
            for rad in range(60, 8, -4):
                d.ellipse((lx - rad, y + 62 - rad // 2, lx + rad, y + 62 + rad // 2), fill=min(255, tone + (60 - rad)))
            d.ellipse((lx - 12, y + 40, lx + 12, y + 56), fill=255)
            kind = int(r.integers(0, 5))
            if kind == 0:       # sofa and picture
                d.rounded_rectangle((x + 60, y + 150, x + 180, y + 215), 14, fill=45)
                d.rounded_rectangle((x + 66, y + 134, x + 174, y + 170), 12, fill=62)
                d.rectangle((x + 92, y + 72, x + 150, y + 112), fill=70, outline=230, width=4)
            elif kind == 1:     # shelves
                for sy in (90, 130, 170):
                    d.rectangle((x + 56, y + sy, x + 138, y + sy + 5), fill=50)
                    for k in range(x + 60, x + 134, 9):
                        d.rectangle((k, y + sy - int(r.integers(14, 30)), k + 6, y + sy), fill=int(r.integers(40, 220)))
            elif kind == 2:     # plant and table
                d.rectangle((x + 100, y + 160, x + 200, y + 172), fill=60)
                d.rectangle((x + 112, y + 172, x + 118, y + 220), fill=45)
                d.rectangle((x + 182, y + 172, x + 188, y + 220), fill=45)
                d.rectangle((x + 50, y + 180, x + 74, y + 215), fill=70)
                for _ in range(26):
                    px, py = int(r.integers(36, 90)), int(r.integers(110, 185))
                    d.ellipse((x + px - 10, y + py - 6, x + px + 10, y + py + 6), fill=int(r.integers(30, 70)))
            elif kind == 3:     # person-free desk with screen
                d.rectangle((x + 70, y + 110, x + 150, y + 156), fill=235, outline=30, width=5)
                d.rectangle((x + 56, y + 164, x + 190, y + 176), fill=50)
                d.rounded_rectangle((x + 160, y + 130, x + 200, y + 220), 12, fill=40)
            else:               # door and cabinet
                d.rectangle((x + 140, y + 78, x + 186, y + 206), fill=int(tone * 0.5))
                d.rectangle((x + 58, y + 140, x + 124, y + 206), fill=60)
                d.line((x + 91, y + 140, x + 91, y + 206), fill=110, width=3)
    save("interior.png", it.resize((512, 512), Image.LANCZOS).convert("RGB"))


def leaf(d, cx, cy, ang, ln, wd, col, rib):
    ca, sa = np.cos(ang), np.sin(ang)
    pts = []
    for t, w in ((0.0, 0.0), (0.2, 0.75), (0.45, 1.0), (0.75, 0.62), (1.0, 0.0), (0.75, -0.62), (0.45, -1.0), (0.2, -0.75)):
        u, v = (t - 0.5) * ln, w * wd * 0.5
        pts.append((cx + u * ca - v * sa, cy + u * sa + v * ca))
    d.polygon(pts, fill=col)
    d.line((pts[0], pts[4]), fill=rib, width=3)


def jitter(col, r, amt=0.22):
    k = 1.0 + (r.random() - 0.5) * 2 * amt
    return (min(255, int(col[0] * k)), min(255, int(col[1] * k)), min(255, int(col[2] * k)), 255)


def leaves():
    """Foliage atlas (painted at 2x): broadleaf, cypress spray, pine tuft, palm frond, bark."""
    r = np.random.default_rng(5)
    S = 2
    img = Image.new("RGBA", (1024 * S, 1024 * S), (60, 90, 40, 0))
    d = ImageDraw.Draw(img)

    def disc(cx, cy, rx, ry):
        a, q = r.random() * 2 * np.pi, r.random() ** 0.6
        return cx + np.cos(a) * q * rx, cy + np.sin(a) * q * ry

    # broadleaf cluster, top-left
    c = 256 * S
    for k in range(230):
        px, py = disc(c, c, 215 * S, 205 * S)
        depth = k / 230.0
        base = (int(46 + 70 * depth), int(78 + 80 * depth), int(28 + 22 * depth))
        leaf(d, px, py, r.random() * 2 * np.pi, (48 + r.random() * 26) * S, (32 + r.random() * 14) * S,
             jitter(base, r), jitter((base[0] + 30, base[1] + 34, base[2] + 10), r, 0.08))
    # cypress spray, top-right: upward scale-like strokes in a tapered outline
    cx = 768 * S
    for k in range(1500):
        t = r.random()
        wid = 200 * S * np.sin(np.pi * min(0.98, 0.08 + t * 0.9)) ** 0.7 * (0.35 + 0.65 * t)
        px = cx + (r.random() - 0.5) * 2 * wid
        py = (28 + t * 452) * S
        depth = k / 1500.0
        col = jitter((int(30 + 46 * depth), int(62 + 62 * depth), int(36 + 28 * depth)), r)
        a = -np.pi / 2 + (px - cx) / (260.0 * S) + (r.random() - 0.5) * 0.7
        leaf(d, px, py, a, (30 + r.random() * 18) * S, 11 * S, col, col)
    # pine needle tufts, bottom-left
    for k in range(70):
        px, py = disc(256 * S, 768 * S, 185 * S, 180 * S)
        depth = k / 70.0
        for _ in range(34):
            a = r.random() * 2 * np.pi
            ln = (34 + r.random() * 30) * S
            col = jitter((int(36 + 66 * depth), int(68 + 76 * depth), int(30 + 26 * depth)), r)
            d.line((px, py, px + np.cos(a) * ln, py + np.sin(a) * ln * 0.8), fill=col, width=5 * S)
    # palm frond, 512x256: midrib left to right, drooping leaflets
    x0, y0 = 512 * S, 640 * S
    for k in range(21):
        t = k / 21.0
        px = x0 + (14 + t * 470) * S
        ln = (132 * np.sin(np.pi * min(1.0, 0.12 + t * 0.86)) ** 0.6 + 14) * S
        for side in (-1, 1):
            a = side * (1.25 - 0.75 * t) + (r.random() - 0.5) * 0.15
            col = jitter((74, 128, 42) if side < 0 else (58, 108, 36), r, 0.18)
            leaf(d, px + np.cos(a) * ln * 0.5, y0 + np.sin(a) * ln * 0.5, a, ln, 12 * S, col, jitter((128, 160, 66), r, 0.1))
    d.line((x0 + 4 * S, y0, x0 + 500 * S, y0), fill=(146, 150, 74, 255), width=8 * S)
    # bark, opaque 512x256
    bx, by = 512 * S, 768 * S
    d.rectangle((bx, by, bx + 512 * S - 1, by + 256 * S - 1), fill=(120, 100, 80, 255))
    for k in range(900):
        px = bx + r.random() * 500 * S
        py = by + r.random() * 250 * S
        g = int(r.integers(60, 190))
        d.rectangle((px, py, px + (4 + r.random() * 9) * S, min(by + 256 * S - 1, py + (10 + r.random() * 46) * S)),
                    fill=(g, int(g * 0.84), int(g * 0.67), 255))
    img = img.resize((1024, 1024), Image.LANCZOS)
    a = np.asarray(img).astype(np.float32)
    # flood leaf colour under the transparent texels so mips do not darken
    rgb, al = a[:, :, :3], a[:, :, 3:] / 255.0
    avg = (rgb * al).sum((0, 1)) / al.sum()
    rgb = np.where(al > 0.05, rgb, avg)
    out = np.dstack([rgb, a[:, :, 3]]).astype(np.uint8)
    save("leaves.png", Image.fromarray(out, "RGBA"))


def text_center(d, box, text, fill, size, font=FONT, stroke=0, stroke_fill=None):
    while True:
        f = ImageFont.truetype(font, size)
        bb = d.textbbox((0, 0), text, font=f, stroke_width=stroke)
        if bb[2] - bb[0] <= box[2] - box[0] - 16 or size <= 12:
            break
        size -= 2
    x = (box[0] + box[2]) / 2 - (bb[0] + bb[2]) / 2
    y = (box[1] + box[3]) / 2 - (bb[1] + bb[3]) / 2
    d.text((x, y), text, font=f, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)


def shops():
    """8 shop fronts, 2 columns x 4 rows of 512x256. A = glow strength."""
    names = [("BOĞAZ BALIK", (40, 210, 255)), ("YILDIZ PASTANE", (255, 90, 160)), ("MARTI LOKANTA", (255, 170, 40)),
             ("NAR ÇİÇEKÇİLİK", (90, 255, 140)), ("PUSULA KİTAP", (255, 225, 90)), ("AYIŞIĞI OPTİK", (150, 130, 255)),
             ("POYRAZ ÇAY EVİ", (255, 80, 60)), ("İNCİ KUAFÖR", (80, 255, 230))]
    atlas = Image.new("RGB", (1024, 1024))
    glow = Image.new("L", (1024, 1024), 0)
    d = ImageDraw.Draw(atlas)
    g = ImageDraw.Draw(glow)
    for i, (name, col) in enumerate(names):
        x, y = (i % 2) * 512, (i // 2) * 256
        d.rectangle((x, y, x + 511, y + 255), fill=(48, 40, 38))
        d.rectangle((x + 8, y + 8, x + 503, y + 76), fill=(16, 14, 22))
        g.rectangle((x + 8, y + 8, x + 503, y + 76), fill=10)
        d.rectangle((x + 14, y + 14, x + 497, y + 70), outline=col, width=3)
        g.rectangle((x + 14, y + 14, x + 497, y + 70), outline=170, width=3)
        text_center(d, (x + 20, y + 14, x + 492, y + 70), name, col, 52)
        text_center(g, (x + 20, y + 14, x + 492, y + 70), name, 235, 52)
        # striped awning
        for k in range(0, 496, 32):
            c = tuple(int(v * 0.55) for v in col) if (k // 32) % 2 == 0 else (190, 185, 175)
            d.polygon([(x + 8 + k, y + 82), (x + 40 + k, y + 82), (x + 44 + k, y + 108), (x + 12 + k, y + 108)], fill=c)
            d.pieslice((x + 12 + k, y + 96, x + 44 + k, y + 120), 0, 180, fill=c)
        # windows and door with warm interior
        warm = [(255, 190, 110), (255, 215, 150), (210, 225, 255)][i % 3]
        for wx0, wx1 in ((20, 180), (196, 316), (332, 492)):
            for k in range(122, 244):
                s = 1.0 - (k - 122) / 190.0
                d.line((x + wx0, y + k, x + wx1, y + k), fill=tuple(int(v * s) for v in warm))
                g.line((x + wx0, y + k, x + wx1, y + k), fill=int(150 * s))
            for _ in range(16):
                px = int(rng.integers(wx0 + 4, wx1 - 24))
                ph = int(rng.integers(12, 50))
                shade = int(rng.integers(30, 110))
                d.rectangle((x + px, y + 243 - ph, x + px + int(rng.integers(8, 22)), y + 243), fill=(shade, int(shade * 0.7), int(shade * 0.5)))
            for sy in (160, 196):
                d.line((x + wx0, y + sy, x + wx1, y + sy), fill=(70, 50, 40), width=3)
            d.rectangle((x + wx0, y + 122, x + wx1, y + 243), outline=(30, 26, 26), width=5)
        d.line((x + 256, y + 122, x + 256, y + 243), fill=(30, 26, 26), width=4)
    atlas.putalpha(glow)
    save("shops.png", atlas)


def glyph(kind, fg, bg, n=104):
    """Small round badge for an app name (drawn 4x, then reduced)."""
    k = n * 4
    im = Image.new("RGB", (k, k), bg)
    d = ImageDraw.Draw(im)
    u = k / 100.0
    P = lambda pts: [(x * u, y * u) for x, y in pts]
    d.ellipse((2 * u, 2 * u, 98 * u, 98 * u), fill=fg)
    w = int(5 * u)
    if kind == "kitap":
        d.polygon(P([(18, 32), (47, 38), (47, 74), (18, 67)]), fill=bg)
        d.polygon(P([(82, 32), (53, 38), (53, 74), (82, 67)]), fill=bg)
    elif kind == "yildiz":
        import math
        d.polygon(P([(50 + r * math.sin(a * math.pi / 5), 51 - r * math.cos(a * math.pi / 5)) for a in range(10) for r in [36 if a % 2 == 0 else 15]]), fill=bg)
    elif kind == "top":
        d.line(P([(50, 4), (50, 96)]), fill=bg, width=w)
        d.line(P([(4, 50), (96, 50)]), fill=bg, width=w)
        d.arc((-42 * u, 8 * u, 30 * u, 92 * u), -90, 90, fill=bg, width=w)
        d.arc((70 * u, 8 * u, 142 * u, 92 * u), 90, 270, fill=bg, width=w)
    elif kind == "bulmaca":
        for r in range(3):
            for c in range(3):
                if (r, c) not in ((0, 2), (2, 0)):
                    d.rectangle(((24 + c * 18) * u, (24 + r * 18) * u, (39 + c * 18) * u, (39 + r * 18) * u), fill=bg)
    elif kind == "zar":
        d.rounded_rectangle((25 * u, 25 * u, 75 * u, 75 * u), 10 * u, fill=bg)
        for x, y in ((37, 37), (63, 37), (50, 50), (37, 63), (63, 63)):
            d.ellipse(((x - 5) * u, (y - 5) * u, (x + 5) * u, (y + 5) * u), fill=fg)
    elif kind == "kupa":
        d.pieslice((28 * u, -6 * u, 72 * u, 60 * u), 0, 180, fill=bg)
        d.arc((16 * u, 24 * u, 44 * u, 50 * u), 60, 290, fill=bg, width=w)
        d.arc((56 * u, 24 * u, 84 * u, 50 * u), 250, 120, fill=bg, width=w)
        d.rectangle((46 * u, 55 * u, 54 * u, 70 * u), fill=bg)
        d.rectangle((33 * u, 69 * u, 67 * u, 77 * u), fill=bg)
    return im.resize((n, n), Image.LANCZOS)


def signs():
    """8 rows of 1024x128: row 0 gantry banner, rows 1-6 the developer's own apps, row 7 the game."""
    img = Image.new("RGB", (1024, 1024))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, 1023, 127), fill=(8, 10, 24))
    for k in range(0, 1024, 32):
        for j in range(2):
            c = (235, 235, 240) if (k // 32 + j) % 2 == 0 else (10, 10, 14)
            d.rectangle((k, j * 9, k + 31, j * 9 + 8), fill=c)
            d.rectangle((k, 110 + j * 9, k + 31, 118 + j * 9), fill=c)
    text_center(d, (0, 20, 1024, 108), "ULTIMATE STREET RACING", (255, 255, 255), 100, stroke=3, stroke_fill=(255, 90, 20))
    rows = [("HATİM KARDEŞİM", (255, 214, 120), (8, 70, 48), "kitap"), ("TOP POTADA", (20, 20, 24), (255, 140, 30), "top"),
            ("HAFIZ KARDEŞİM", (190, 225, 255), (14, 26, 66), "yildiz"), ("BULMACA SAYFASI", (255, 255, 255), (0, 110, 120), "bulmaca"),
            ("OYUN KUTUSU", (255, 236, 200), (150, 36, 28), "zar"), ("TURNUVA FİKSTÜRÜ", (20, 30, 40), (222, 227, 232), "kupa"),
            ("ULTIMATE STREET RACING", (255, 120, 30), (12, 12, 18), "")]
    for i, (text, fg, bg, kind) in enumerate(rows):
        y = (i + 1) * 128
        d.rectangle((0, y, 1023, y + 127), fill=bg)
        if kind:
            b = glyph(kind, fg, bg)
            img.paste(b, (28, y + 12))
            img.paste(b, (892, y + 12))
            text_center(d, (144, y + 4, 880, y + 124), text, fg, 96)
        else:
            d.polygon([(30, y + 112), (90, y + 16), (120, y + 16), (60, y + 112)], fill=fg)
            d.polygon([(904, y + 112), (964, y + 16), (994, y + 16), (934, y + 112)], fill=fg)
            text_center(d, (130, y + 4, 894, y + 124), text, fg, 96)
    save("signs.png", img)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    road()
    facade()
    leaves()
    shops()
    signs()
    print("textures written to", OUT)
