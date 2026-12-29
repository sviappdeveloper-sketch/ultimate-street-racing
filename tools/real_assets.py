"""Textures and trees of the daylight motorways (scripts/real/real_world.gd).
  python tools/real_assets.py <folder with the CC0 source files> <highway font .ttf>
Sources: Poly Haven (CC0), see CREDITS.md. Signs, facades and road wear are drawn here."""
import io, json, os, struct, sys, math
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
from scipy import ndimage as nd
S, FONT = sys.argv[1], sys.argv[2]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/real"); os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(5)
op = lambda f: Image.open(os.path.join(S, f)).convert("RGB")
def sv(im, n, q=88):
    if isinstance(im, np.ndarray): im = Image.fromarray(np.clip(im, 0, 255).astype(np.uint8))
    im.save(os.path.join(OUT, n), quality=q, method=6)
def noise(n, sig, seed=0):
    a = nd.gaussian_filter(np.random.default_rng(seed).normal(size=(n, n)), sig, mode="wrap"); return (a - a.min()) / np.ptp(a)

# ---- road: neutral dark asphalt; wear mask covers 16 x 32 m: R cracks, G patches, B tyre marks
def road():
    a = np.asarray(op("asphalt_02_diff.webp"), float); g = np.asarray(op("asphalt_track_diff.webp"), float)
    a = a / nd.gaussian_filter(a, (40, 40, 0), mode="wrap") * 74; g = g / g.mean() * 74
    m = a * .55 + g * .45; m = m * [1.0, 1.0, 1.03]
    sv(m, "road_d.webp")
    n = np.asarray(op("asphalt_track_nor_gl.webp").resize((512, 512), Image.LANCZOS)); Image.fromarray(n).save(os.path.join(OUT, "road_n.webp"), quality=92)
    W, H = 1024, 1024; im = Image.new("L", (W * 3, H * 3)); d = ImageDraw.Draw(im); r = np.random.default_rng(3)
    def crack(x, y, a, L, w, depth=0):
        for _ in range(int(L)):
            a += r.normal() * .35; nx, ny = x + math.cos(a) * 7, y + math.sin(a) * 7 * .5
            for ox in (0, W, 2 * W):
                for oy in (0, H, 2 * H): d.line((x % W + ox, y % H + oy, x % W + ox + nx - x, y % H + oy + ny - y), fill=int(255 * min(1, w)), width=2 if w > .7 else 1)
            x, y = nx, ny; w *= .992
            if depth < 2 and r.random() < .06: crack(x, y, a + r.choice([-1, 1]) * r.uniform(.6, 1.3), L * .4, w * .8, depth + 1)
    for _ in range(26): crack(r.uniform(0, W), r.uniform(0, H), r.uniform(0, 6.28), r.uniform(14, 46), r.uniform(.6, 1))
    cr = np.asarray(im.crop((W, H, 2 * W, 2 * H)).filter(ImageFilter.GaussianBlur(.6)), float)
    pt = noise(1024, 60, 1); pt = np.clip((pt - .45) * 3, 0, 1) * 160 + noise(1024, 6, 2) * 60
    sk = Image.new("L", (W * 2, H)); d = ImageDraw.Draw(sk)
    for _ in range(16):
        x, y, L, b = r.uniform(0, W), r.uniform(0, H), r.uniform(80, 420), r.uniform(-20, 20)
        for dx in (0, 100):
            for oy in (-H, 0, H): d.line([(x + dx + b * t * t, y + oy + L * t) for t in np.linspace(0, 1, 12)], fill=int(r.uniform(70, 200)), width=14)
    sk = np.maximum(np.asarray(sk, float)[:, :W], np.asarray(sk, float)[:, W:]); sk = nd.gaussian_filter(sk, (14, 1.2), mode="wrap") * (.5 + noise(1024, 2, 9) * .8)
    sv(np.stack([np.clip(cr * 1.3, 0, 255), pt, sk], 2), "road_m.webp", 90)

def ground():
    a = np.asarray(op("leafy_grass_diff.jpg").resize((1024, 1024)), float); b = np.asarray(op("sparse_grass_diff.webp"), float)
    a = a / nd.gaussian_filter(a, (70, 70, 0), mode="wrap") * a.mean((0, 1)); m = a * [.80, 1.0, .62]
    sv(m, "grass_d.webp"); sv(np.asarray(Image.fromarray(np.uint8(np.clip(b / nd.gaussian_filter(b, (60, 60, 0), mode="wrap") * [142, 122, 72], 0, 255))).resize((512, 512), Image.LANCZOS)), "dry_d.webp")
    c = np.asarray(op("concrete_wall_008_diff.webp").resize((512, 512), Image.LANCZOS), float); c = c * .8 + 30
    st = nd.gaussian_filter(rng.normal(size=(512, 512)), (70, 2), mode="wrap"); st = (st - st.mean()) / st.std(); c *= (1 - np.clip(st, 0, 3)[..., None] * .07); sv(c, "concrete_d.webp")

def hdr(path):
    b = open(path, "rb").read(); i = b.index(b"\n\n") + 2; e = b.index(b"\n", i); _, h, _, w = b[i:e].split(); h, w = int(h), int(w); p = e + 1
    B = np.frombuffer(b, np.uint8); out = np.zeros((h, w, 4), np.uint8)
    for y in range(h):
        p += 4
        for c in range(4):
            x = 0
            while x < w:
                n = B[p]
                if n > 128: out[y, x:x + n - 128, c] = B[p + 1]; p += 2; x += int(n) - 128
                else: out[y, x:x + n, c] = B[p + 1:p + 1 + n]; p += 1 + int(n); x += int(n)
    return out[..., :3] * np.ldexp(1.0, out[..., 3].astype(int) - 136)[..., None]

def sky():
    f = "/tmp/w/sky.npy"
    if not os.path.exists(f): np.save(f, hdr(os.path.join(S, "kloofendal-clouds-4k.hdr")).astype(np.float32))
    h = np.load(f); H, W = h.shape[:2]; lum = h.mean(2); y, x = np.unravel_index(nd.gaussian_filter(lum, 6).argmax(), lum.shape)
    az = (x + .5) / W * 2 * math.pi - math.pi; el = math.pi / 2 - (y + .5) / H * math.pi; print("sun az/el deg", math.degrees(az), math.degrees(el), "mean", h[:H // 2].mean((0, 1)))
    k = .62 / np.median(h[int(H * .2):int(H * .45)].mean(2)); h = h * k; h = h * [1.03, 1.0, .97]
    enc = lambda c: np.sqrt(np.clip(c, 0, 8) / 8) * 255
    top = h[:H // 2 + 32]; sv(Image.fromarray(np.uint8(enc(top))).resize((4096, 1024), Image.LANCZOS), "sky.webp", 92)
    # what paint and glass mirror: the sky, a tree line and the road, seen from a car heading for -z (centre of the picture)
    eh, ew = 512, 1024; e = np.asarray(Image.fromarray(np.uint8(enc(h))).resize((ew, eh), Image.LANCZOS), float) / 255; e = e * e * 8
    v = (np.arange(eh) + .5) / eh * math.pi; u = (np.arange(ew) + .5) / ew * 2 * math.pi - math.pi; U, V = np.meshgrid(u, v)
    d = np.stack([np.sin(V) * np.sin(U), np.cos(V), -np.sin(V) * np.cos(U)], 2)
    low = d[..., 1] < 0; t = 1.1 / np.maximum(-d[..., 1], 1e-3); X = d[..., 0] * t + 1; Z = d[..., 2] * t
    nz = noise(1024, 1.5, 4)[:eh]; gr = np.where((np.abs(X) < 9)[..., None], np.array([.105, .105, .11]) * (.8 + .4 * nz[..., None]), np.array([.12, .15, .05]) * (.7 + .6 * nz[..., None]))
    ln = (np.abs((X + .8) % 3.7 - 1.85) > 1.77) & (np.abs(X) < 8.4) & ((Z % 12 < 5) | (np.abs(X) > 6)); gr[ln] = .8
    gr = gr * 1.0; far = np.clip((-d[..., 1]) / .10, 0, 1)[..., None]; e = np.where(low[..., None], gr * far + np.array([.20, .22, .20]) * (1 - far), e)
    side = np.abs(np.sin(u)) ** .8; tr = .02 + side * .22 * (.45 + .8 * nd.gaussian_filter1d(rng.random(ew), 5, mode="wrap") * 1.4 * (.6 + nd.gaussian_filter1d(rng.random(ew), 26, mode="wrap")))
    mask = (d[..., 1] >= 0) & (d[..., 1] < tr[None, :]); leaf = np.array([.055, .085, .028]) * (.5 + 1.3 * noise(1024, 2.2, 6)[:eh][..., None]); e = np.where(mask[..., None], leaf * (1 + d[..., 1:2] * 3), e)
    rail = (np.abs(d[..., 1]) < .035) & (np.abs(np.sin(U)) > .35); e = np.where(rail[..., None], .38, e)
    e = nd.gaussian_filter(e, (.8, .8, 0), mode=("nearest", "wrap", "nearest")); sv(enc(e), "env.webp", 94)

# ---- facade: 4 x 4 modules of 3.4 x 3.0 m; alpha = glass
def facade():
    P = 256; im = np.zeros((P * 4, P * 4, 4), float); pl = np.asarray(op("plaster_diff.jpg").resize((1024, 1024)), float).mean(2); pl = pl / pl.mean()
    st = nd.gaussian_filter(rng.normal(size=(1024, 1024)), (90, 3), mode="wrap"); st /= st.std()
    im[..., :3] = (226 * pl * (1 - np.clip(st, 0, 3) * .035))[..., None] * [1, .985, .95]
    I = Image.fromarray(np.uint8(np.clip(im[..., :3], 0, 255))); A = Image.new("L", I.size, 0); d = ImageDraw.Draw(I); g = ImageDraw.Draw(A); r = np.random.default_rng(8)
    for j in range(4):
        d.rectangle((0, j * P + 246, 1023, j * P + 255), fill=(196, 192, 182)); d.line((0, j * P + 245, 1023, j * P + 245), fill=(150, 146, 138), width=2)
        for i in range(4):
            x0, y0 = i * P + 58, j * P + 62; w, h = 140, 128
            if (i + j) % 4 == 1: x0 -= 14; w = 168; h = 176                         # balcony door
            d.rectangle((x0 - 9, y0 - 9, x0 + w + 9, y0 + h + 9), fill=(205, 200, 190)); d.rectangle((x0 - 9, y0 - 9, x0 + w + 9, y0 - 3), fill=(120, 116, 108))
            d.rectangle((x0, y0, x0 + w, y0 + h), fill=(242, 242, 240)); n = 2 if w < 150 else 3; cw = (w - 8) / n
            for k in range(n):
                X0 = x0 + 6 + k * cw; X1 = X0 + cw - 6; c = int(r.uniform(34, 62)); d.rectangle((X0, y0 + 6, X1, y0 + h - 6), fill=(c, c + 7, c + 14)); g.rectangle((X0, y0 + 6, X1, y0 + h - 6), fill=255)
                q = r.random()
                if q < .35:
                    cc = [(208, 200, 184), (188, 176, 160), (222, 218, 210)][r.integers(3)]; hh = h - 6 if q < .2 else h * r.uniform(.3, .7)
                    for s_ in range(int(X0), int(X1), 6): t = 1 - .16 * (s_ // 6 % 2); d.rectangle((s_, y0 + 6, min(s_ + 5, X1), y0 + hh), fill=tuple(int(v * t * .72) for v in cc))
            d.rectangle((x0 - 14, y0 + h + 9, x0 + w + 14, y0 + h + 16), fill=(214, 210, 200)); d.rectangle((x0 - 12, y0 + h + 16, x0 + w + 12, y0 + h + 21), fill=(140, 136, 128))
            if r.random() < .3: d.rectangle((x0 + w + 12, y0 + 60, x0 + w + 44, y0 + 86), fill=(226, 226, 224), outline=(150, 150, 150)); d.ellipse((x0 + w + 16, y0 + 63, x0 + w + 36, y0 + 83), fill=(90, 92, 94))
    I.putalpha(ImageChops.lighter(A, Image.new("L", I.size, 1))); I.save(os.path.join(OUT, "facade.webp"), quality=90, method=6, exact=True)
    t = np.asarray(op("roof_tile.jpg").resize((512, 512)), float); t = t / t.mean() * 118; g_ = t.mean(2, keepdims=True); sv(g_ * [1.28, .80, .62] * .8 + t * .2, "roof_d.webp")

# ---- signs: 3 x 2 panels of 682 x 512
def signs():
    I = Image.new("RGB", (2048, 1024), (4, 96, 52)); d = ImageDraw.Draw(I); f = lambda s: ImageFont.truetype(FONT, s); G = (4, 96, 52); Wt = (246, 248, 244)
    def panel(k, tags, lines, arrows=0, diag=False, exit_=False, col=G):
        X, Y = k % 3 * 682, k // 3 * 512; d.rectangle((X, Y, X + 681, Y + 511), fill=col); d.rounded_rectangle((X + 9, Y + 9, X + 672, Y + 502), 26, outline=Wt, width=8)
        y = Y + 34; tw = [d.textlength(t, f(50)) + 34 for t in tags]; left = X + 44; cx = X + 341
        x = left if diag else cx - (sum(tw) + 16 * (len(tw) - 1)) / 2
        for t, w in zip(tags, tw): d.rounded_rectangle((x, y, x + w, y + 60), 9, outline=Wt, width=5); d.text((x + w / 2, y + 32), t, font=f(50), fill=Wt, anchor="mm"); x += w + 16
        if exit_: d.rounded_rectangle((X + 480, y, X + 640, y + 60), 9, fill=Wt); d.text((X + 560, y + 32), "ÇIKIŞ", font=f(46), fill=col, anchor="mm")
        y += 78; room = 512 - (y - Y) - (104 if arrows else 30); sz = min(72, int(room / len(lines) * .88)); mw = 440 if diag else 610
        while max(d.textlength(t, f(sz)) for t in lines) > mw: sz -= 2
        for i, t in enumerate(lines): d.text((left if diag else cx, y + room * (i + .5) / len(lines)), t, font=f(sz), fill=Wt, anchor="lm" if diag else "mm")
        for i in range(arrows): ax = X + 682 * (i + 1) / (arrows + 1); ay = Y + 410; d.rectangle((ax - 9, ay, ax + 9, ay + 50), fill=Wt); d.polygon([(ax - 36, ay + 36), (ax + 36, ay + 36), (ax, ay + 80)], fill=Wt)
        if diag: ax, ay = X + 506, Y + 440; d.line((ax, ay, ax + 104, ay - 104), fill=Wt, width=26); d.polygon([(ax + 134, ay - 134), (ax + 134, ay - 48), (ax + 48, ay - 134)], fill=Wt)
    panel(0, ["O-1", "E 80"], ["15 Temmuz", "Şehitler Köprüsü", "Edirne", "Ankara"], 3); panel(1, ["O-4"], ["Sabiha Gökçen", "Havalimanı", "Kocaeli", "Ankara"], 0, True, True)
    panel(2, ["O-4", "E 80"], ["Bolu", "Gerede", "Ankara"], 3); panel(3, ["D-100"], ["Abant", "Mudurnu", "Bolu"], 0, True, True)
    panel(4, ["O-31", "E 87"], ["Aydın", "Selçuk", "İzmir"], 3); panel(5, ["P"], ["Dinlenme", "Tesisi", "5 km"], 0, True, False, (12, 62, 142))
    a = np.asarray(I, float) * (.93 + .09 * noise(2048, 40, 7)[:1024, :, None]); sv(a, "signs.webp", 90)

# ---- trees: leaf clusters painted from scanned leaves, crowns built from about 200 crossed cards
def cut(f):
    P = [Image.open(os.path.join(S, f)).convert("RGBA")] if not f.endswith(".glb") else [glb_leaf(os.path.join(S, f))]
    a = np.asarray(P[0], float); lab, n = nd.label(a[..., 3] > 128); out = []
    for i, sl in enumerate(nd.find_objects(lab)):
        h, w = sl[0].stop - sl[0].start, sl[1].stop - sl[1].start
        if h * w < a.size / 4 * .004 or h * w > a.size / 4 * .12: continue
        c = a[sl].copy(); c[..., 3] = np.where(lab[sl] == i + 1, 255, 0); out.append(Image.fromarray(np.uint8(c)))
    return out
def glb_leaf(path):
    d = open(path, "rb").read(); jl = struct.unpack("<I", d[12:16])[0]; J = json.loads(d[20:20 + jl]); B = d[28 + jl:]
    for i in J["images"]:
        if "leaves" in i.get("name", "") and "alpha" in i["name"]: bv = J["bufferViews"][i["bufferView"]]; return Image.open(io.BytesIO(B[bv.get("byteOffset", 0):][:bv["byteLength"]])).convert("RGBA")
def grow(im):          # leaf colour bleeds under the transparent parts so that edges stay green
    a = np.asarray(im.convert("RGBA"), float).copy(); m = a[..., 3] > 100; i = nd.distance_transform_edt(~m, return_distances=False, return_indices=True); a[..., :3] = a[i[0], i[1], :3]; return Image.fromarray(np.uint8(a))
def cluster(leaves, name, tint, size=62, n=330, seed=1):
    r = np.random.default_rng(seed); D = 1024; im = Image.new("RGBA", (D, D)); d = ImageDraw.Draw(im); tips = []
    for k in range(17):
        a = k / 17 * 6.283 + r.normal() * .2; L = r.uniform(.5, .92) * D * .46; p = [(D / 2 + math.cos(a + .25 * t) * L * t, D / 2 + math.sin(a + .25 * t) * L * t) for t in np.linspace(0, 1, 7)]; d.line(p, fill=(64, 52, 36, 255), width=5); tips.append(p)
    for i in range(n):
        z = i / n; p = tips[r.integers(17)]; t = r.uniform(.15, 1) ** .7 * 5.99; q = p[int(t)]; x, y = q[0] + r.normal() * 34, q[1] + r.normal() * 34
        l = leaves[r.integers(len(leaves))]; k = size * r.uniform(.75, 1.25) * 2 / max(l.size); l = l.resize((max(3, int(l.width * k)), max(3, int(l.height * k))), Image.LANCZOS)
        g = np.asarray(l, float).copy(); lum = g[..., :3].mean(2, keepdims=True); m = g[..., 3] > 100; lum = lum / max(lum[m].mean(), 1) if m.any() else lum; v = (.42 + .75 * z) * r.uniform(.85, 1.15); g[..., :3] = np.clip((.55 + .45 * lum) * np.array(tint) * v * [r.uniform(.9, 1.15), 1, r.uniform(.8, 1.1)], 0, 255)
        l = Image.fromarray(np.uint8(g)).rotate(r.uniform(0, 360), expand=True, resample=Image.BICUBIC); im.alpha_composite(l, (int(np.clip(x - l.width / 2, 0, D - l.width)), int(np.clip(y - l.height / 2, 0, D - l.height))))
    grow(im.resize((512, 512), Image.LANCZOS)).save(os.path.join(OUT, "leaf_%s.webp" % name), quality=88, exact=True, method=6)
def trees():
    a, b = cut("sta_tree_island_b.glb"), cut("sta_tree_small.glb"); print("leaves", len(a), len(b))
    cluster(a, "genis", (96, 116, 44)); cluster(a, "koyu", (70, 96, 42), 46, 520, 2)
    f = Image.open(os.path.join(S, "fir_card.png")).convert("RGBA"); g = np.asarray(f, float).copy(); lum = g[..., :3].mean(2, keepdims=True); m = g[..., 3] > 100; g[..., :3] = np.clip(lum / lum[m].mean() * [62, 82, 46], 0, 255); grow(Image.fromarray(np.uint8(g))).save(os.path.join(OUT, "leaf_cam.webp"), quality=88, exact=True, method=6)
    sv(op("bark.jpg").resize((256, 256), Image.LANCZOS), "bark.webp")
    r = np.random.default_rng(11); M = []
    def new(): return dict(leaf=[[], [], [], [], []], bark=[[], [], [], [], []])
    def add(g, V, N, U, C, T): b_ = sum(len(x) for x in g[0]); [g[i].append(np.asarray(x, float)) for i, x in enumerate((V, N, U, C))]; g[4].append(np.asarray(T) + b_)
    def limb(m, p0, p1, r0, r1, sg=4, sides=7, bend=.0):
        p0, p1 = np.array(p0, float), np.array(p1, float); ax = p1 - p0; L = np.linalg.norm(ax); ax /= L; u = np.cross(ax, [.3, .1, 1]); u /= np.linalg.norm(u); v = np.cross(ax, u); off = r.normal(size=(sg + 1, 2)) * bend * L; off[0] = 0; V, N, U, T = [], [], [], []
        for i in range(sg + 1):
            t = i / sg; c = p0 + ax * L * t + u * off[i, 0] + v * off[i, 1]
            for k in range(sides + 1): q = k / sides * 6.28318; n = u * math.cos(q) + v * math.sin(q); V.append(c + n * (r0 + (r1 - r0) * t)); N.append(n); U.append((k / sides, t * L / 1.6))
        for i in range(sg):
            for k in range(sides): a_ = i * (sides + 1) + k; b_ = a_ + sides + 1; T += [[a_, a_ + 1, b_ + 1], [a_, b_ + 1, b_]]
        V, N, T = np.array(V), np.array(N), np.array(T); fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); T[(fn * N[T[:, 0]]).sum(1) < 0] = T[(fn * N[T[:, 0]]).sum(1) < 0][:, [0, 2, 1]]
        add(m["bark"], V, N, U, np.tile([.8, .8, .8], (len(V), 1)), T)
    def broad(H, Rw, base, lobes, cards, sz, far=False):
        m = new(); top = base + (H - base) * .45; limb(m, (0, -.3, 0), (r.normal() * .2, top, r.normal() * .2), H * .026, H * .014, 1 if far else 5, 4 if far else 8, .012); cen = np.array([0, base + (H - base) * .5, 0]); Lb = []
        for i in range(lobes):
            a_ = i * 2.4 + r.normal() * .3; y = (i + .5) / lobes; rad = Rw * .62 * math.sqrt(max(.05, 1 - (2 * y - .85) ** 2)) if i else 0; c = np.array([math.cos(a_) * rad, base + (H - base) * (.18 + .66 * y), math.sin(a_) * rad]); Lb.append((c, Rw * r.uniform(.42, .56))); far or limb(m, (0, top * r.uniform(.62, .98), 0), c, H * .010, H * .003, 2, 5, .03)
        for c, R in Lb:
            for k in range(cards):
                n = r.normal(size=3); n /= np.linalg.norm(n); p = c + n * R * r.uniform(.55, 1.0) * [1, .82, 1]; o = (p - cen) / [Rw, (H - base) * .5, Rw]; e = np.linalg.norm(o); o /= max(e, 1e-6); f_ = o + r.normal(size=3) * .55; f_ /= np.linalg.norm(f_)
                u = np.cross(f_, [0, 1, .01]); u /= np.linalg.norm(u); v = np.cross(u, f_); q = r.uniform(0, 6.283); u, v = u * math.cos(q) + v * math.sin(q), v * math.cos(q) - u * math.sin(q); s_ = sz * r.uniform(.8, 1.2); sh = np.clip(.42 + .62 * min(e, 1) ** 2 + .16 * o[1], .3, 1.12) * r.uniform(.88, 1.12)
                V = [p + (u * x + v * y_) * s_ - f_ * (.18 * s_ if x or y_ else 0) for x, y_ in ((-1, -1), (1, -1), (1, 1), (-1, 1), (0, 0))]; N = [o * .8 + f_ * .15 + (u * x + v * y_) * .22 + [0, .25, 0] for x, y_ in ((-1, -1), (1, -1), (1, 1), (-1, 1), (0, 0))]; w = r.uniform(.93, 1.1); add(m["leaf"], V, N, [(0, 1), (1, 1), (1, 0), (0, 0), (.5, .5)], np.tile([sh * w, sh, sh * r.uniform(.85, 1)], (5, 1)), [[0, 1, 4], [1, 2, 4], [2, 3, 4], [3, 0, 4]] if not far else [[0, 1, 2], [0, 2, 3]])
        return m
    def fir(H, Rw, rows, per, far=False):
        m = new(); limb(m, (0, -.3, 0), (0, H * .97, 0), H * .016, H * .002, 1 if far else 5, 3 if far else 7, .004)
        for i in range(rows):
            t = i / (rows - 1); y = H * (.10 + .88 * t); L = Rw * (1 - t) ** .85 * r.uniform(.85, 1.1) + .28; n_ = max(4, int(per * (1 - t * .55)))
            for k in range(n_):
                q = k / n_ * 6.283 + i * 1.1 + r.normal() * .16; d_ = np.array([math.cos(q), 0, math.sin(q)]); s_ = np.array([-math.sin(q), 0, math.cos(q)]); dr = -.10 - .30 * (1 - t) + r.normal() * .06; w = L * r.uniform(.42, .55); l_ = L * r.uniform(.85, 1.1); V, N, U = [], [], []
                for z, dy in ((0, 0), (.55, dr * .45), (1, dr)):
                    for x in (-1, 1): V.append(np.array([0, y, 0]) + d_ * l_ * z + s_ * w * x + [0, l_ * dy - abs(x) * w * .16, 0]); N.append(d_ * .75 + [0, .65, 0] + s_ * x * .3); U.append((.5 + x * .5, 1 - z))
                sh = r.uniform(.72, 1.08); C = np.repeat(np.array([[.45], [.85], [1.15]]) * sh, 2, 0) * [1, 1, 1]; add(m["leaf"], V, N, U, C, [[0, 1, 3], [0, 3, 2], [2, 3, 5], [2, 5, 4]] if not far else [[0, 1, 5], [0, 5, 4]])
        return m
    def bush(H, W, n_, sz):
        m = new(); r2 = r
        for k in range(n_):
            n = r2.normal(size=3); n[1] = abs(n[1]); n /= np.linalg.norm(n); p = n * [W, H, W] * r2.uniform(.55, .85); f_ = n + r2.normal(size=3) * .4; f_ /= np.linalg.norm(f_); u = np.cross(f_, [0, 1, .01]); u /= np.linalg.norm(u); v = np.cross(u, f_); s_ = sz * r2.uniform(.8, 1.2); sh = np.clip(.5 + .6 * p[1] / H, .4, 1.1) * r2.uniform(.85, 1.1)
            add(m["leaf"], [p + (u * x + v * y_) * s_ for x, y_ in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [n + [0, .4, 0]] * 4, [(0, 1), (1, 1), (1, 0), (0, 0)], np.tile([sh] * 3, (4, 1)), [[0, 1, 2], [0, 2, 3]])
        return m
    M = [("cinar", "genis", broad(11, 4.2, 2.6, 9, 24, 1.25)), ("mese", "koyu", broad(9, 4.0, 2.0, 8, 24, 1.2)), ("genc", "genis", broad(6.5, 2.1, 1.7, 6, 18, .85)), ("cam", "cam", fir(14, 3.0, 17, 9)), ("cam2", "cam", fir(9.5, 2.3, 14, 8)), ("cali", "genis", bush(1.3, 1.2, 34, .55)), ("cit", "koyu", bush(1.1, 1.0, 34, .5)),
         ("cinar_u", "genis", broad(11, 4.2, 2.6, 9, 4, 2.7, True)), ("mese_u", "koyu", broad(9, 4.0, 2.0, 8, 4, 2.5, True)), ("genc_u", "genis", broad(6.5, 2.1, 1.7, 6, 3, 1.75, True)), ("cam_u", "cam", fir(14, 3.4, 8, 4, True)), ("cam2_u", "cam", fir(9.5, 2.7, 7, 4, True))]
    bin_ = bytearray(); views, accs, meshes, nodes, mats = [], [], [], [], []
    def ac(a, t, ty, tg, mm=False):
        while len(bin_) % 4: bin_.append(0)
        views.append(dict(buffer=0, byteOffset=len(bin_), byteLength=a.nbytes, target=tg)); bin_.extend(a.tobytes()); x = dict(bufferView=len(views) - 1, componentType=t, count=len(a), type=ty)
        if mm: x["min"] = a.min(0).tolist(); x["max"] = a.max(0).tolist()
        accs.append(x); return len(accs) - 1
    for nm, tex, m in M:
        prims = []
        for key in ("leaf", "bark"):
            if not m[key][0]: continue
            V, N, U, C = [np.vstack(m[key][i]) for i in range(4)]; T = np.vstack(m[key][4]); N = N / np.linalg.norm(N, axis=1, keepdims=True); mt = "bark" if key == "bark" else "leaf_" + tex
            if mt not in mats: mats.append(mt)
            C = np.uint8(np.clip(np.c_[C / 1.3, np.ones(len(C))] * 255, 0, 255)); prims.append(dict(attributes=dict(POSITION=ac(V.astype(np.float32), 5126, "VEC3", 34962, True), NORMAL=ac(N.astype(np.float32), 5126, "VEC3", 34962), TEXCOORD_0=ac(U.astype(np.float32), 5126, "VEC2", 34962), COLOR_0=ac(C, 5121, "VEC4", 34962)), indices=ac(np.ascontiguousarray(T.reshape(-1).astype(np.uint32)), 5125, "SCALAR", 34963), material=mats.index(mt))); accs[prims[-1]["attributes"]["COLOR_0"]]["normalized"] = True; print(nm, key, len(T))
        meshes.append(dict(name=nm, primitives=prims)); nodes.append(dict(name=nm, mesh=len(meshes) - 1))
    js = json.dumps(dict(asset=dict(version="2.0"), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, materials=[dict(name=q) for q in mats], accessors=accs, bufferViews=views, buffers=[dict(byteLength=len(bin_))]), separators=(",", ":")).encode(); js += b" " * (-len(js) % 4); bin_ += b"\0" * (-len(bin_) % 4)
    open(os.path.join(OUT, "trees.glb"), "wb").write(struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(bin_)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))
def tuft():            # grass tuft (left) and tuft with flowers (right)
    D = 1024; im = Image.new("RGBA", (D * 2, D)); d = ImageDraw.Draw(im); r = np.random.default_rng(4)
    for half in (0, 1):
        for i in range(260):
            z = i / 260; x = half * D + D / 2 + r.normal() * D * .17; L = D * r.uniform(.3, .9) * (1.05 - .3 * z); b = r.normal() * .32 + (x - half * D - D / 2) / D * .8; w = r.uniform(5, 11); dry = r.random() < .22
            c = np.array([150, 138, 72] if dry else [82, 112, 38]) * (.5 + .6 * z) * r.uniform(.8, 1.2); pt = [(x + b * L * t * t, D - 4 - L * t) for t in np.linspace(0, 1, 9)]
            for k in range(8): d.line((pt[k], pt[k + 1]), fill=(*[int(min(255, v * (.6 + .06 * k))) for v in c], 255), width=max(2, int(w * (1 - k / 8.5))))
            if half and i % 9 == 0:
                q = [(214, 32, 26), (236, 182, 20)][r.integers(2)]; X, Y = pt[-1]
                for a in range(6): d.ellipse((X + math.cos(a * 1.047) * 17 - 15, Y + math.sin(a * 1.047) * 12 - 11, X + math.cos(a * 1.047) * 17 + 15, Y + math.sin(a * 1.047) * 12 + 11), fill=(*q, 255))
                d.ellipse((X - 8, Y - 7, X + 8, Y + 7), fill=(90, 50, 10, 255))
    grow(im.resize((512, 256), Image.LANCZOS)).save(os.path.join(OUT, "tuft.webp"), quality=88, exact=True, method=6)
for n in (sys.argv[3:] or ["road", "ground", "sky", "facade", "signs", "trees", "tuft"]): globals()[n](); print("ok", n)
