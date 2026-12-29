# Included by car_hero.py: own parts, fitted to the body with rays.
_P = [p for p in parts if not any("/Wheel" in p.name for _ in (0,)) and p.name.split("/")[-1].startswith("Body") and "Wiper" not in p.name]
_t = np.vstack([p.V[p.T] for p in _P]); _a = _t[:, 0]; _e1 = _t[:, 1] - _a; _e2 = _t[:, 2] - _a

def cast(o, dr):
    dr = np.asarray(dr, float); dr = dr / np.linalg.norm(dr)
    h = np.cross(dr, _e2); a = (_e1 * h).sum(1); ok = np.abs(a) > 1e-10; f = np.where(ok, 1 / np.where(ok, a, 1), 0)
    s = o - _a; u = f * (s * h).sum(1); q = np.cross(s, _e1); v = f * (q @ dr); t = f * (_e2 * q).sum(1)
    g = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 0)
    return o + dr * t[g].min() if g.any() else None

Z0 = 0.9
def back(th, y):
    c = np.array([0, y, Z0]); r = np.array([np.sin(th), 0, np.cos(th)])
    return cast(c + r * 4, -r)
def deck(x, z): return cast(np.array([x, 4., z]), [0, -1, 0])

def grid(m, key, P, lift, col=((.01, .01, .012), .3), me=0., outward=None, uv=None, close=True):
    """raised sheet: P[nu][nv] points on the body; lifted along the normals, with a skirt back to the body"""
    P = np.array(P, float); nu, nv = P.shape[:2]
    du = np.gradient(P, axis=0); dv = np.gradient(P, axis=1); N = np.cross(du, dv); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    if (N * outward).sum() < 0: N = -N
    Q = P + N * lift; V = [Q.reshape(-1, 3)]; NN = [N.reshape(-1, 3)]; T = []
    idx = np.arange(nu * nv).reshape(nu, nv)
    a, b, c, d_ = idx[:-1, :-1].ravel(), idx[1:, :-1].ravel(), idx[1:, 1:].ravel(), idx[:-1, 1:].ravel()
    T.append(np.stack([a, b, c], 1)); T.append(np.stack([a, c, d_], 1)); base = nu * nv
    if close:
        ring = np.concatenate([idx[:, 0], idx[-1, 1:], idx[-2::-1, -1], idx[0, -2:0:-1]])
        top = Q.reshape(-1, 3)[ring]; low = (P - N * .004).reshape(-1, 3)[ring]; k = len(ring); cen = Q.reshape(-1, 3).mean(0)
        for i in range(k):
            j = (i + 1) % k; e = top[j] - top[i]; n = np.cross(e, low[i] - top[i]); L = np.linalg.norm(n)
            if L < 1e-9: continue
            n /= L
            if n @ (top[i] - cen) < 0: n = -n
            V.append(np.array([top[i], top[j], low[j], low[i]])); NN.append(np.tile(n, (4, 1))); T.append(np.array([[base, base + 1, base + 2], [base, base + 2, base + 3]])); base += 4
    V = np.vstack(V); NN = np.vstack(NN); T = np.vstack(T)
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]]); bad = (fn * NN[T[:, 0]]).sum(1) < 0; T[bad] = T[bad][:, [0, 2, 1]]
    m.add(key, V, NN, np.tile([me, 0], (len(V), 1)) if uv is None else uv, np.full((len(V), 2), -1.), col if key == "hd_trim" else None, T)

def band(m, key, y0, y1, th0, th1, nu, nv, lift, col=((.01, .01, .012), .3), bend=0.0, me=0.):
    ths = np.radians(np.linspace(th0, th1, nu)); f = lambda t: bend * (np.degrees(t) / 60) ** 2
    P = [[back(t, y + f(t)) for y in np.linspace(y0, y1, nv)] for t in ths]
    if any(p is None for r_ in P for p in r_): print("miss", key, y0); return
    c = np.array([[[np.sin(t), 0, np.cos(t)]] * nv for t in ths])
    grid(m, key, P, lift, col, me, c)

# --- full width light bar: black housing, a thin glowing line and LED cells
BAR = 0.725; E = 66
band(body, "hd_trim", BAR - .024, BAR + .024, -E - 1.5, E + 1.5, 71, 3, .006, ((.006, .006, .007), .12), .035)
n = 72; ed = np.linspace(-E, E, n + 1)
for i in range(n):
    g = (ed[1] - ed[0]) * .07
    band(body, "light_brake", BAR - .011, BAR + .011, ed[i] + g, ed[i + 1] - g, 3, 2, .012, None, .035)
# --- black rear panel with ribs, frame and plate
PY0, PY1 = .405, .575
band(body, "hd_trim", PY0 - .012, PY1 + .012, -41, 41, 45, 4, .007, ((.05, .05, .055), .25), .012, .6)
band(body, "hd_trim", PY0, PY1, -40, 40, 45, 5, .010, ((.004, .004, .005), .6), .012)
for y in np.linspace(PY0 + .018, PY1 - .018, 7):
    band(body, "hd_trim", y - .004, y + .004, -39.5, 39.5, 41, 2, .017, ((.03, .03, .033), .35), .012)
p0, p1 = back(0, .435), back(0, .545); c = (p0 + p1) / 2; upv = (p1 - p0) / np.linalg.norm(p1 - p0); nz = np.cross([1., 0, 0], upv); nz = nz if nz[2] > 0 else -nz
zz = max(back(np.arcsin(x / 1.2), .49)[2] for x in (-.26, 0, .26)); c = np.array([0, .49, zz]) + nz * .024
hx_, hy_ = .26, .056
fr = np.array([[-1, -1], [1, -1], [1, 1], [-1, 1]])
V = np.array([c + a_ * (hx_ + .012) * np.array([1., 0, 0]) + b_ * (hy_ + .012) * upv - nz * .003 for a_, b_ in fr])
body.add("hd_trim", V, np.tile(nz, (4, 1)), np.zeros((4, 2)), np.full((4, 2), -1.), ((.02, .02, .02), .5), [[0, 1, 2], [0, 2, 3]])
V = np.array([c + a_ * hx_ * np.array([1., 0, 0]) + b_ * hy_ * upv for a_, b_ in fr])
body.add("hd_plate", V, np.tile(nz, (4, 1)), np.array([[0, 1], [1, 1], [1, 0], [0, 0.]]), np.full((4, 2), -1.), None, [[0, 1, 2], [0, 2, 3]])
for x in (-.2, .2):
    body.add("hd_trim", *(lambda a: (np.array([c + np.array([x + np.cos(q) * .006, 0, 0]) + upv * (-.042 + np.sin(q) * .006) + nz * .002 for q in a]), np.tile(nz, (len(a), 1))))(np.linspace(0, 2 * np.pi, 8, endpoint=False)), np.tile([1., 0], (8, 1)), np.full((8, 2), -1.), ((.5, .5, .5), .3), [[0, i, i + 1] for i in range(1, 7)])
# --- four round tips and the diffuser
zb = max(q[2] for q in (cast(np.array([x, .27, 5.]), [0, 0, -1]) for x in (-.3, 0, .3)) if q is not None)
EX = []
for x in (-.335, -.195, .195, .335):
    tube(body, np.array([x, .275, zb]), .047, .058, -.16, .055, 28, (.72, .73, .76), .1)
EX = [(-.265, .275, zb + .05), (.265, .275, zb + .05)]
box(body, (0, .175, zb - .13), (1.36, .016, .36), (.012, .012, .014), .3)
for x in np.linspace(-.64, .64, 9): box(body, (x, .19, zb - .11), (.010, .075, .36), (.014, .014, .016), .28)
box(body, (0, .172, zb + .045), (1.30, .010, .012), (.62, .02, .015), .3)
# --- louvres over the rear window
gz = np.linspace(.60, 1.44, 7)
for i, z in enumerate(gz):
    w = .43 - .012 * i
    xs = np.linspace(-w, w, 15); P = [[deck(x, zq) for zq in (z, z + .03, z + .06)] for x in xs]
    if any(q is None for r_ in P for q in r_): continue
    P = np.array(P); P[:, 0, 1] += .040; P[:, 1, 1] += .026; P[:, 2, 1] += .010
    grid(body, "paint", P, .004, None, 0, np.array([0, 1., 0]))
# --- wings
def foil(m, y, z, span, chord, bow, col, r=.22, tilt=-9, n_=25, me=0.):
    s = np.linspace(0, 1, 13); t = .13 * (2.969 * np.sqrt(s) - 1.26 * s - 3.516 * s**2 + 2.843 * s**3 - 1.036 * s**4) / 1.0
    prof = np.concatenate([np.stack([s, t * .45], 1), np.stack([s, -t * .9 - .05 * np.sin(np.pi * s)], 1)[-2:0:-1]])
    a = np.radians(tilt); R = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]])
    prof = (prof - [.5, 0]) @ R.T * chord; V = []
    for u in np.linspace(-1, 1, n_):
        k = 1 - .25 * abs(u)**6
        V.append([[u * span, y + bow * (1 - u * u) - q[1] * 0 + q[1] * k, z + q[0] * k + .04 * u * u] for q in prof])
    V = np.array(V); nu, nv = V.shape[:2]; W_ = np.concatenate([V, V[:, :1]], 1)
    N = np.cross(np.gradient(V, axis=0), np.roll(V, -1, 1) - np.roll(V, 1, 1)); N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    cen = V.mean(1, keepdims=True)
    if (N * (V - cen)).sum() < 0: N = -N
    T = []
    for i in range(nu - 1):
        for j in range(nv):
            k = (j + 1) % nv; a_, b_, c_, d2 = i * nv + j, (i + 1) * nv + j, (i + 1) * nv + k, i * nv + k; T += [[a_, b_, c_], [a_, c_, d2]]
    Vf, Nf, T = V.reshape(-1, 3), N.reshape(-1, 3), np.array(T); fn = np.cross(Vf[T[:, 1]] - Vf[T[:, 0]], Vf[T[:, 2]] - Vf[T[:, 0]]); bad = (fn * Nf[T[:, 0]]).sum(1) < 0; T[bad] = T[bad][:, [0, 2, 1]]
    m.add("hd_trim", Vf, Nf, np.tile([me, 0], (len(Vf), 1)), np.full((len(Vf), 2), -1.), (col, r), T)
CARB = (.016, .017, .020)
WINGS = [Mesh(), Mesh(), Mesh()]
for i, (y, z, span, ch, px, tl) in enumerate(((1.055, 1.72, .90, .26, .52, 7), (1.27, 1.80, .97, .34, .46, 12), None or (1.035, 1.74, .86, .22, .5, 6))):
    foil(WINGS[i], y, z, span, ch, .018, CARB, tilt=-tl)
    for s in (-1, 1):
        q = deck(s * px, z - .02); h = y - q[1] + .02
        box(WINGS[i], (s * px, q[1] + h / 2 - .01, z - .02), (.016, h, .13), CARB, .3)
        box(WINGS[i], (s * (span - .004), y - .012, z + .035), (.012, .10 if i else .075, ch * .86), CARB, .25)
    if i == 0: box(WINGS[i], (0, y + .034, z + ch * .40), (span * 1.7, .006, .010), (.55, .02, .015), .3)
# --- plate and tyre pictures
F = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
os.makedirs(HD, exist_ok=True)
im = Image.new("RGB", (1024, 220), (238, 239, 236)); g = ImageDraw.Draw(im)
g.rounded_rectangle((3, 3, 1020, 216), 20, outline=(20, 20, 22), width=7); g.rounded_rectangle((8, 8, 104, 211), 14, fill=(16, 54, 150)); g.rectangle((60, 8, 104, 211), fill=(16, 54, 150))
g.text((56, 172), "TR", font=ImageFont.truetype(F, 44), fill="white", anchor="mm")
g.text((566, 112), "34 USR 34", font=ImageFont.truetype(F, 142), fill=(16, 16, 18), anchor="mm")
im.save(os.path.join(HD, "plate.png"))
