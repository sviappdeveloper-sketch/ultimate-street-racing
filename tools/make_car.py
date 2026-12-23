#!/usr/bin/env python3
"""Procedural "Falkon GT" supercar (original design). Writes assets/cars/falkon.glb and falkon_lod1.glb.

Modelling space: x right, y forward, z up, metres, origin on the ground at wheelbase centre.
Exported to glTF as (x, z, -y) so the nose points to -Z in Godot.
The body is one analytic surface B(y, u) (u runs floor centre -> side -> roof centre),
so panels, lamps, vents and shut lines are all cut from the same maths with exact normals.
"""
import json, math, os, struct
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "cars")

Y_NOSE, Y_TAIL = 2.30, -2.24
AXLE_F, AXLE_R = 1.35, -1.35
R_F, R_R = 0.350, 0.362
W_F, W_R = 0.270, 0.330
HUB_F, HUB_R = 0.838, 0.818
ARCH_F, ARCH_R = 0.408, 0.420

MATS = {  # name: (rgb, metallic, roughness, emissive)
    "paint": ((0.02, 0.2, 0.75), 0.6, 0.22, None),
    "glass": ((0.02, 0.025, 0.035), 0.6, 0.05, None),
    "carbon": ((0.025, 0.027, 0.03), 0.4, 0.38, None),
    "black": ((0.006, 0.006, 0.007), 0.0, 0.7, None),
    "chrome": ((0.75, 0.77, 0.8), 1.0, 0.18, None),
    "rim": ((0.62, 0.64, 0.69), 0.8, 0.28, None),
    "tyre": ((0.012, 0.012, 0.013), 0.0, 0.85, None),
    "caliper": ((0.9, 0.55, 0.02), 0.4, 0.3, None),
    "light_front": ((0.9, 0.95, 1.0), 0.0, 0.2, (0.85, 0.92, 1.0)),
    "light_rear": ((0.6, 0.01, 0.01), 0.0, 0.2, (1.0, 0.03, 0.02)),
    "light_brake": ((0.35, 0.01, 0.01), 0.0, 0.2, (0.45, 0.01, 0.01)),
    "interior": ((0.045, 0.043, 0.045), 0.0, 0.75, None),
    "mesh": ((0.2, 0.21, 0.23), 0.7, 0.45, None),
    "plate": ((0.72, 0.73, 0.70), 0.0, 0.5, None),
}


# ---------------------------------------------------------------- mesh container
class Mesh:
    def __init__(self):
        self.prims = {}  # mat -> [verts, normals, tris]

    def add(self, mat, verts, normals, tris):
        p = self.prims.setdefault(mat, [[], [], []])
        base = len(p[0])
        p[0].extend(verts)
        p[1].extend(normals)
        for t in tris:
            a, b, c = (verts[i] for i in t)
            fn = np.cross(b - a, c - a)
            if np.dot(fn, fn) < 1e-13:
                continue
            vn = normals[t[0]] + normals[t[1]] + normals[t[2]]
            if np.dot(fn, vn) < 0:
                t = (t[0], t[2], t[1])
            p[2].append((base + t[0], base + t[1], base + t[2]))

    def grid(self, mat, P, N, mirror=True):
        """P, N: arrays (rows, cols, 3)."""
        r, c = P.shape[:2]
        tris = []
        for i in range(r - 1):
            for j in range(c - 1):
                a = i * c + j
                d = a + c
                # split along the shorter diagonal
                if np.sum((P[i, j] - P[i + 1, j + 1]) ** 2) <= np.sum((P[i, j + 1] - P[i + 1, j]) ** 2):
                    tris += [(a, a + 1, d + 1), (a, d + 1, d)]
                else:
                    tris += [(a, a + 1, d), (a + 1, d + 1, d)]
        V = [v for v in P.reshape(-1, 3)]
        Nn = [v for v in N.reshape(-1, 3)]
        self.add(mat, V, Nn, tris)
        if mirror:
            m = np.array([-1.0, 1.0, 1.0])
            self.add(mat, [v * m for v in V], [v * m for v in Nn], tris)

    def flat(self, mat, pts, tris):
        """flat shaded triangles"""
        for t in tris:
            v = [np.asarray(pts[i], float) for i in t]
            n = np.cross(v[1] - v[0], v[2] - v[0])
            l = np.linalg.norm(n)
            if l < 1e-9:
                continue
            n = n / l
            self.add(mat, v, [n, n, n], [(0, 1, 2)])

    def tri_count(self):
        return sum(len(p[2]) for p in self.prims.values())


def norm(v):
    l = np.linalg.norm(v, axis=-1, keepdims=True)
    return v / np.maximum(l, 1e-9)


def grid_normals(P, flip=False):
    du = np.gradient(P, axis=0)
    dv = np.gradient(P, axis=1)
    n = norm(np.cross(du, dv))
    return -n if flip else n


def smooth_solid(m, mat, P, outward_from, mirror=False):
    """grid with smooth normals oriented away from the given centre line points (rows,3)"""
    N = grid_normals(P)
    ref = P - np.asarray(outward_from)[:, None, :]
    if np.sum(N * ref) < 0:
        N = -N
    m.grid(mat, P, N, mirror)


def extrude(m, mat, outline, z0, z1, mirror=False):
    """prism from a convex-ish (x,y) outline between z0 and z1 (z may be callables of (x,y))"""
    n = len(outline)
    f0 = z0 if callable(z0) else (lambda x, y: z0)
    f1 = z1 if callable(z1) else (lambda x, y: z1)
    for sx in ([1, -1] if mirror else [1]):
        lo = [np.array([sx * x, y, f0(x, y)]) for x, y in outline]
        hi = [np.array([sx * x, y, f1(x, y)]) for x, y in outline]
        cen = sum(lo + hi) / (2 * n)

        def quad(a, b, c, d):
            for tri in ((a, b, c), (a, c, d)):
                nn = np.cross(tri[1] - tri[0], tri[2] - tri[0])
                l = np.linalg.norm(nn)
                if l < 1e-9:
                    continue
                nn /= l
                if np.dot(nn, (tri[0] + tri[1] + tri[2]) / 3 - cen) < 0:
                    nn = -nn
                m.add(mat, list(tri), [nn, nn, nn], [(0, 1, 2)])

        for i in range(n):
            j = (i + 1) % n
            quad(lo[i], lo[j], hi[j], hi[i])
        for i in range(1, n - 1):
            quad(lo[0], lo[i], lo[i + 1], lo[0])
            quad(hi[0], hi[i], hi[i + 1], hi[0])


def box(m, mat, c, s, mirror=False):
    x, y, z = c
    a, b, h = s[0] / 2, s[1] / 2, s[2] / 2
    extrude(m, mat, [(x - a, y - b), (x + a, y - b), (x + a, y + b), (x - a, y + b)], z - h, z + h, mirror)


def tube(m, mat, path, radius, sides=8, mirror=False, squash=1.0, caps=True):
    path = [np.asarray(p, float) for p in path]
    n = len(path)
    rad = radius if isinstance(radius, (list, tuple)) else [radius] * n
    P = np.zeros((n, sides + 1, 3))
    up0 = np.array([0.0, 0.0, 1.0])
    prev = None
    for i in range(n):
        t = norm(path[min(i + 1, n - 1)] - path[max(i - 1, 0)])
        if prev is None:
            prev = norm(np.cross(t, up0 if abs(t[2]) < 0.9 else np.array([1.0, 0, 0])))
        a = prev = norm(prev - t * np.dot(prev, t))
        b = np.cross(a, t)
        for k in range(sides + 1):
            w = 2 * math.pi * k / sides
            P[i, k] = path[i] + (a * math.cos(w) + b * math.sin(w) * squash) * rad[i]
    N = norm(P - np.array(path)[:, None, :])
    m.grid(mat, P, N, mirror)
    if caps:
        for end, d in ((0, path[0] - path[1]), (n - 1, path[-1] - path[-2])):
            d = norm(d)
            V = [path[end]] + [P[end, k] for k in range(sides)]
            tris = [(0, 1 + k, 1 + (k + 1) % sides) for k in range(sides)]
            m.add(mat, V, [d] * len(V), tris)
            if mirror:
                s = np.array([-1.0, 1, 1])
                m.add(mat, [v * s for v in V], [d * s] * len(V), tris)


# ---------------------------------------------------------------- spline
class Curve:
    """C2 smoothing through keys (natural cubic spline) over y."""
    def __init__(self, ys, vs):
        x = np.array(ys, float)
        y = np.array(vs, float)
        o = np.argsort(x)
        x, y = x[o], y[o]
        n = len(x)
        A = np.zeros((n, n))
        r = np.zeros(n)
        A[0, 0] = A[-1, -1] = 1
        h = np.diff(x)
        for i in range(1, n - 1):
            A[i, i - 1] = h[i - 1]
            A[i, i] = 2 * (h[i - 1] + h[i])
            A[i, i + 1] = h[i]
            r[i] = 6 * ((y[i + 1] - y[i]) / h[i] - (y[i] - y[i - 1]) / h[i - 1])
        self.x, self.y, self.m, self.h = x, y, np.linalg.solve(A, r), h

    def __call__(self, t):
        x, y, M, h = self.x, self.y, self.m, self.h
        t = min(max(t, x[0]), x[-1])
        i = min(max(int(np.searchsorted(x, t)) - 1, 0), len(x) - 2)
        a = (x[i + 1] - t) / h[i]
        b = 1 - a
        return float(a * y[i] + b * y[i + 1] + ((a ** 3 - a) * M[i] + (b ** 3 - b) * M[i + 1]) * h[i] ** 2 / 6)


def smooth(a, b, t):
    u = min(max((t - a) / (b - a), 0.0), 1.0)
    return u * u * (3 - 2 * u)


# ---------------------------------------------------------------- body surface
KY = [2.30, 2.19, 2.00, 1.72, 1.35, 0.98, 0.65, 0.20, -0.30, -0.70, -1.02, -1.35, -1.75, -2.05, -2.24]
KEYS = {
    "zb": [.150, .122, .112, .118, .130, .120, .118, .118, .118, .120, .130, .145, .175, .260, .315],
    "zs": [.185, .150, .138, .142, .150, .142, .138, .138, .140, .145, .155, .170, .205, .300, .360],
    "xs": [.700, .805, .895, .945, .968, .945, .925, .915, .920, .945, .975, .990, .975, .935, .875],
    "ze": [.225, .230, .245, .272, .290, .280, .272, .275, .295, .325, .350, .370, .400, .460, .500],
    "xe": [.735, .842, .932, .975, .992, .962, .915, .895, .900, .935, .985, 1.005, .992, .950, .895],
    "zf": [.285, .322, .405, .495, .540, .500, .470, .475, .500, .545, .600, .640, .650, .655, .660],
    "xf": [.730, .835, .922, .968, .990, .945, .865, .842, .852, .915, .990, 1.012, 1.000, .958, .900],
    "zg": [.330, .410, .545, .690, .780, .745, .690, .665, .690, .760, .850, .892, .880, .850, .825],
    "xg": [.715, .820, .912, .962, .985, .972, .945, .920, .918, .945, .990, 1.008, .995, .955, .895],
    "zh": [.358, .448, .600, .755, .852, .822, .770, .755, .765, .835, .930, .975, .950, .900, .862],
    "xh": [.655, .745, .815, .845, .850, .840, .835, .825, .825, .835, .850, .850, .840, .815, .780],
    "zi": [.362, .438, .555, .670, .752, .780, .795, .795, .805, .830, .872, .895, .890, .870, .850],
    "xi": [.480, .530, .570, .590, .600, .640, .715, .750, .755, .700, .630, .600, .580, .590, .595],
    "zk": [.366, .432, .530, .618, .690, .752, .795, .810, .815, .840, .878, .882, .875, .868, .855],
}
C = {k: Curve(KY, v) for k, v in KEYS.items()}
# point ids: A B C D E F G H I J K ; smooth groups between creases
GROUPS = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 6), (6, 8), (8, 10)]
CAB_R, CAB_F = -0.55, 0.56


def arch_z(y):
    z = -1.0
    for ya, hub, r in ((AXLE_F, R_F, ARCH_F), (AXLE_R, R_R, ARCH_R)):
        d = abs(y - ya)
        if d < r:
            z = max(z, hub + math.sqrt(r * r - d * d))
    return z


def intake_depth(y):
    """side radiator intake ahead of the rear wheel"""
    if y < -0.915 or y > -0.10:
        return 0.0
    front = smooth(-0.10, -0.80, y)
    return 0.150 * front * smooth(-0.915, -0.885, y)


def section(y, cab, noarch=False):
    g = {k: c(y) for k, c in C.items()}
    za = -1.0 if noarch else arch_z(y)
    k = min(max((za - g["zs"]) / 0.05, 0.0), 1.0)
    zg = max(g["zg"], za + 0.052)
    zh = max(g["zh"], zg + 0.03)
    zs = g["zs"]

    def lift(z):
        if za <= zs:
            return z
        return za + (z - zs) * (zg - za) / (zg - zs)

    zd, ze, zf = lift(zs), lift(g["ze"]), lift(g["zf"])
    prof_z = [zs, g["ze"], g["zf"], g["zg"]]
    prof_x = [g["xs"], g["xe"], g["xf"], g["xg"]]

    def side_x(z, x):
        return float(np.interp(z, prof_z, prof_x)) if za > zs else x
    bx = 0.62 + (0.56 - 0.62) * k
    cx = 0.76 + (0.565 - 0.76) * k
    cz = g["zb"] + (zd - 0.012 - g["zb"]) * k
    flare = 0.012 * k
    dep = intake_depth(y)
    pts = [
        (0.0, g["zb"]), (bx, g["zb"]), (cx, cz),
        (side_x(zd, g["xs"]) + flare, zd),
        (side_x(ze, g["xe"]) + flare - dep * 0.25, ze),
        (side_x(zf, g["xf"]) - dep, zf),
        (g["xg"] - dep * 0.12, zg),
        (g["xh"], zh),
        (g["xi"], g["zi"] + max(0.0, zh - g["zh"]) * 0.5),
        (g["xi"] * 0.52, g["zk"] - (g["zk"] - g["zi"]) * 0.22),
        (0.0, g["zk"]),
    ]
    if cab:
        pts[9] = (g["xi"] * 0.9, 0.46)
        pts[10] = (0.0, 0.44)
    return pts


def plan_bend(y, x, z=0.8):
    """sweeps the outer corners of the nose and tail back in plan view"""
    f = smooth(1.74, Y_NOSE, y)
    r = smooth(-1.78, Y_TAIL, y)
    a = min(abs(x) / 0.92, 1.1)
    # the lower tail tucks forward under the light bar
    return y - 0.43 * f * a ** 2.6 + 0.13 * r * a ** 3 + 0.17 * r * smooth(0.76, 0.28, z)


_cache = {}


def B(y, u, cab=False, noarch=False):
    """surface point; u in [0,10]"""
    key = (round(y, 5), cab, noarch)
    pts = _cache.get(key)
    if pts is None:
        pts = _cache[key] = [np.array(p) for p in section(y, cab, noarch)]
    for a, b in GROUPS:
        if u <= b + 1e-9:
            break
    i = min(max(int(u), a), b - 1)
    t = u - i
    p1, p2 = pts[i], pts[i + 1]
    if b - a == 1:
        q = p1 + (p2 - p1) * t
    else:
        def tang(j):
            if j == 10:
                return np.array([-pts[9][0], 0.0])
            if j == a:
                return pts[a + 1] - pts[a]
            if j == b:
                return pts[b] - pts[b - 1]
            return (pts[j + 1] - pts[j - 1]) * 0.5
        m1, m2 = tang(i), tang(i + 1)
        t2, t3 = t * t, t * t * t
        q = (2 * t3 - 3 * t2 + 1) * p1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2 + (t3 - t2) * m2
    x = float(q[0])
    return np.array([x, plan_bend(y, x, float(q[1])), float(q[1])])


def seg_bounds(u):
    for a, b in GROUPS:
        if u < b - 1e-9:
            return a, b
    return GROUPS[-1]


def BN(y, u, cab=False, seg=None, noarch=False):
    if not noarch and not cab and 3.0 <= u <= 8.0 and arch_z(y) > C["zs"](y):
        z = B(y, u)[2]
        lo, hi = 3.0, 8.0
        for _ in range(14):
            mid = (lo + hi) / 2
            if B(y, mid, False, True)[2] < z:
                lo = mid
            else:
                hi = mid
        return BN(y, (lo + hi) / 2, False, None, True)
    a, b = seg if seg else seg_bounds(u)
    e = 1e-3
    u0, u1 = max(a, u - e), min(b, u + e)
    y0, y1 = max(Y_TAIL, y - e), min(Y_NOSE, y + e)
    du = B(y, u1, cab, noarch) - B(y, u0, cab, noarch)
    dy = B(y1, u, cab, noarch) - B(y0, u, cab, noarch)
    n = np.cross(dy, du)
    l = np.linalg.norm(n)
    if l < 1e-10:
        return np.array([1.0 if u > 2.5 else 0.0, 0.0, 0.0 if u > 2.5 else -1.0])
    n = n / l
    if u >= 9.999:
        n[0] = 0.0
        n = norm(n)
    return n


def patch(m, mat, ys, us, offset=0.0, cab=False, mirror=True):
    """ys: list of station values or function(u)->list; us: rows within ONE smooth group"""
    seg = seg_bounds((us[0] + us[-1]) * 0.5)
    cols = None
    P, N = [], []
    for u in us:
        yy = ys(u) if callable(ys) else ys
        row_p, row_n = [], []
        for y in yy:
            n = BN(y, u, cab, seg)
            row_p.append(B(y, u, cab) + n * offset)
            row_n.append(n)
        P.append(row_p)
        N.append(row_n)
    m.grid(mat, np.array(P), np.array(N), mirror)


def shape(m, mat, pts_yu, offset, nt=14, nu=4, mirror=True):
    """overlay patch between two parametric polylines: pts_yu = [(y, u_lo, u_hi), ...]"""
    ys = [p[0] for p in pts_yu]
    order = np.argsort(ys)
    ys = np.array(ys)[order]
    lo = np.array([p[1] for p in pts_yu])[order]
    hi = np.array([p[2] for p in pts_yu])[order]
    T = np.linspace(ys[0], ys[-1], nt)
    LO = np.interp(T, ys, lo)
    HI = np.interp(T, ys, hi)
    um = (LO.mean() + HI.mean()) * 0.5
    seg = seg_bounds(um)
    P = np.zeros((nu, nt, 3))
    N = np.zeros((nu, nt, 3))
    for k in range(nu):
        for j, y in enumerate(T):
            u = LO[j] + (HI[j] - LO[j]) * k / (nu - 1)
            u = min(max(u, seg[0]), seg[1])
            n = BN(y, u, False, seg)
            P[k, j] = B(y, u) + n * offset
            N[k, j] = n
    m.grid(mat, P, N, mirror)


def seam(m, mat, curve, width=0.006, offset=0.0022, steps=24, mirror=True):
    """thin ribbon along a parametric polyline [(y,u),...] (shut lines, LED strips)"""
    c = np.array(curve, float)
    seglen = [0.0]
    pts = [B(y, u) for y, u in c]
    for i in range(1, len(c)):
        seglen.append(seglen[-1] + np.linalg.norm(pts[i] - pts[i - 1]) + 1e-6)
    T = np.linspace(0, seglen[-1], steps)
    ys = np.interp(T, seglen, c[:, 0])
    us = np.interp(T, seglen, c[:, 1])
    Pm = np.array([B(y, u) for y, u in zip(ys, us)])
    Nm = np.array([BN(y, u) for y, u in zip(ys, us)])
    tg = norm(np.gradient(Pm, axis=0))
    side = norm(np.cross(Nm, tg))
    P = np.stack([Pm + Nm * offset - side * width / 2, Pm + Nm * offset + side * width / 2])
    N = np.stack([Nm, Nm])
    m.grid(mat, P, N, mirror)


def stations(step):
    ys = list(np.arange(Y_TAIL, Y_NOSE - 1e-6, step)) + [Y_NOSE, CAB_R, CAB_F, -0.915, -0.885, -0.80, -0.10]
    for ya, hub, r in ((AXLE_F, R_F, ARCH_F), (AXLE_R, R_R, ARCH_R)):
        for a in np.linspace(0, math.pi, 23 if step < 0.08 else 12):
            ys.append(ya + r * 0.9999 * math.cos(a))
    ys = sorted(float(v) for v in ys if Y_TAIL - 1e-6 <= v <= Y_NOSE + 1e-6)
    out = [ys[0]]
    for v in ys[1:]:
        if v - out[-1] > 0.0095:
            out.append(v)
    out[-1] = Y_NOSE
    # a station pair hugging each arch end gives the opening truly vertical flanks
    for ya, r in ((AXLE_F, ARCH_F), (AXLE_R, ARCH_R)):
        for edge in (ya - r, ya + r):
            out = [v for v in out if abs(v - edge) > 0.006] + [edge - 0.0025, edge + 0.0025]
    out.sort()
    return out


def body_shell(m, lod):
    ys = stations(0.058 if lod == 0 else 0.155)
    div = [2, 1, 1, 4, 5, 4, 4] if lod == 0 else [1, 1, 1, 1, 2, 2, 1]
    for gi, (a, b) in enumerate(GROUPS):
        n = div[gi] * (b - a)
        us = list(np.linspace(a, b, n + 1))
        base = "black" if gi < 2 else ("black" if gi == 2 else "paint")
        if gi == 4:
            # side intake: black region with a swept front edge
            def yf(u):
                return float(np.interp(u, [4.0, 4.6, 5.3, 6.0], [-0.64, -0.50, -0.30, -0.16]))
            ni = 16 if lod == 0 else 5
            patch(m, "paint", [y for y in ys if y < -0.915 - 0.003] + [-0.915], us)
            patch(m, "black", lambda u: list(np.linspace(-0.915, yf(u), ni)), us)
            patch(m, "paint", lambda u: list(np.linspace(yf(u), 0.05, ni)), us)
            patch(m, "paint", [0.05] + [y for y in ys if y > 0.053], us)
        elif gi == 6:
            r = [y for y in ys if y <= CAB_R + 1e-6]
            c = [y for y in ys if CAB_R - 1e-6 <= y <= CAB_F + 1e-6]
            f = [y for y in ys if y >= CAB_F - 1e-6]
            patch(m, "paint", r, us)
            patch(m, "interior", c, us, cab=True)
            patch(m, "paint", f, us)
        else:
            patch(m, base, ys, us)

    # ---- front mouth: a real cavity behind the splitter lip
    us = []
    for gi, (a, b) in enumerate(GROUPS):
        us += list(np.linspace(a, b, div[gi] * (b - a) + 1))[(1 if gi else 0):]
    outline = [B(Y_NOSE, u) for u in us]
    cols = 18 if lod == 0 else 7
    P = np.zeros((len(us), cols, 3))
    for i, p in enumerate(outline):
        for j in range(cols):
            x = p[0] * (1 - (1 - j / (cols - 1)) ** 1.5)  # dense towards the edge
            z = p[2]
            d = MOUTH_DEPTH * smooth(0.0, 0.05, p[0] - x) * smooth(0.158, 0.185, z) * smooth(0.362, 0.335, z)
            P[i, j] = (x, plan_bend(Y_NOSE, x, z) - d, z)
    N = grid_normals(P)
    if np.sum(N[..., 1]) < 0:
        N = -N
    m.grid("black", P, N, True)
    rear_fascia(m, lod)


MOUTH_DEPTH = 0.16


def tail_y(x, z):
    return plan_bend(Y_TAIL, x, z)


_outline = []


def tail_edge(z):
    """half width of the tail at height z (where the side surface ends)"""
    if not _outline:
        pts = [B(Y_TAIL, u) for u in np.linspace(2.0, 7.0, 41)]
        _outline.extend([np.array([p[2] for p in pts]), np.array([p[0] for p in pts])])
    return float(np.interp(z, _outline[0], _outline[1]))


def rpanel(m, mat, z0, z1, x0, x1, depth=0.0, nx=10, nz=2):
    """piece of the tail surface; depth moves it forward (into the car); x0/x1 may depend on z"""
    P = np.zeros((nz, nx, 3))
    for i, z in enumerate(np.linspace(z0, z1, nz)):
        a = x0(z) if callable(x0) else x0
        b = x1(z) if callable(x1) else x1
        for j, x in enumerate(np.linspace(a, b, nx)):
            P[i, j] = (x, tail_y(x, z) + depth, z)
    N = grid_normals(P)
    if N[..., 1].sum() > 0:
        N = -N
    m.grid(mat, P, N, True)


def rwall(m, mat, pts, d0, d1, inward):
    """side wall of a recess: strip along (x, z) points from depth d0 to d1, facing `inward` (x, z)"""
    P = np.array([[(x, tail_y(x, z) + d, z) for x, z in pts] for d in (d0, d1)])
    n = np.array([inward[0], -0.25, inward[1]])
    m.grid(mat, P, np.tile(n / np.linalg.norm(n), (2, len(pts), 1)), True)


def recess(m, mat, back, z0, z1, x0, x1, depth, nx):
    """rectangular pocket x0..x1 (x0 = 0: open across the centre line)"""
    rpanel(m, back, z0, z1, x0, x1, depth, nx, 2)
    xs = np.linspace(x0, x1, nx)
    rwall(m, mat, [(x, z1) for x in xs], 0, depth, (0, -1))
    rwall(m, mat, [(x, z0) for x in xs], 0, depth, (0, 1))
    rwall(m, mat, [(x1, z0), (x1, z1)], 0, depth, (-1, 0))
    if x0 > 0:
        rwall(m, mat, [(x0, z0), (x0, z1)], 0, depth, (1, 0))


# 5x7 stroke glyphs for the plate
GLYPHS = {
    "U": [[(0, 1), (0, .18), (.2, 0), (.8, 0), (1, .18), (1, 1)]],
    "S": [[(1, .86), (.8, 1), (.2, 1), (0, .82), (0, .64), (.2, .5), (.8, .5), (1, .36), (1, .18), (.8, 0), (.2, 0), (0, .14)]],
    "R": [[(0, 0), (0, 1), (.8, 1), (1, .82), (1, .66), (.8, .5), (0, .5)], [(.5, .5), (1, 0)]],
    "3": [[(0, 1), (.8, 1), (1, .82), (1, .66), (.8, .5), (.3, .5)], [(.8, .5), (1, .34), (1, .18), (.8, 0), (0, 0)]],
    "4": [[(.72, 0), (.72, 1), (0, .3), (1, .3)]],
}


def plate_text(m, text, z0, h, w, gap, space, depth, stroke=0.0108):
    total = sum(space if c == " " else w + gap for c in text) - gap
    x = -total / 2
    for c in text:
        if c == " ":
            x += space
            continue
        for line in GLYPHS[c]:
            pts = [np.array([x + u * w, z0 + v * h]) for u, v in line]
            for a, b in zip(pts, pts[1:]):
                t = (b - a) / np.linalg.norm(b - a)
                side = np.array([-t[1], t[0]]) * stroke / 2
                a2, b2 = a - t * stroke * 0.35, b + t * stroke * 0.35
                q = [np.array([p[0], tail_y(p[0], p[1]) + depth, p[1]]) for p in (a2 - side, b2 - side, b2 + side, a2 + side)]
                m.add("black", q, [np.array([0, -1.0, 0])] * 4, [(0, 1, 2), (0, 2, 3)])
        x += w + gap


def rear_fascia(m, lod):
    hi = lod == 0
    nx = 16 if hi else 6
    edge = lambda z: tail_edge(min(z, 0.852))
    rpanel(m, "black", 0.315, 0.362, 0.0, edge, 0.0, nx, 2)                       # floor lip
    rpanel(m, "carbon", 0.362, 0.535, 0.0, edge, 0.0, nx, 5 if hi else 3)         # valance
    # bumper band with the plate pocket and two outlet vents
    Z0, Z1, P0, P1, V0, V1 = 0.535, 0.708, 0.562, 0.690, 0.555, 0.680
    PX, VA, VB = 0.232, 0.49, 0.785
    rpanel(m, "paint", Z0, V0, 0.0, edge, 0.0, nx, 2)
    rpanel(m, "paint", V1, Z1, PX, edge, 0.0, nx, 2)
    rpanel(m, "paint", P1, Z1, 0.0, PX, 0.0, 6, 2)
    rpanel(m, "paint", V0, P0, 0.0, PX, 0.0, 6, 2)
    rpanel(m, "paint", V0, V1, PX, VA, 0.0, 8 if hi else 4, 5 if hi else 3)
    rpanel(m, "paint", V0, V1, VB, edge, 0.0, 4, 5 if hi else 3)
    recess(m, "carbon", "black", P0, P1, 0.0, PX, 0.045, 7 if hi else 4)
    recess(m, "carbon", "black", V0, V1, VA, VB, 0.075, 7 if hi else 3)
    # plate
    rpanel(m, "plate", 0.574, 0.678, 0.0, 0.205, 0.034, 6, 3)
    if hi:
        plate_text(m, "USR 34", 0.594, 0.065, 0.040, 0.016, 0.028, 0.0305)
    # vent mesh: two slats and fine uprights set back in the pocket
    for z in (0.586, 0.618, 0.650):
        tube(m, "rim", [(x, tail_y(x, z) + 0.022, z) for x in np.linspace(VA + 0.01, VB - 0.01, 5 if hi else 3)], 0.0060, 4, True, 1.0, False)
    if hi:
        for x in np.linspace(VA + 0.035, VB - 0.035, 7):
            tube(m, "mesh", [(x, tail_y(x, z) + 0.058, z) for z in (V0, V1)], 0.0045, 4, True, 1.0, False)
    # light channel, sunk into the tail
    L0, L1, LX = 0.727, 0.808, 0.795
    rpanel(m, "paint", Z1, L0 - 0.010, 0.0, edge, 0.0, nx, 2)
    rpanel(m, "carbon", L0 - 0.010, L0, 0.0, LX, 0.0, nx, 2)
    rpanel(m, "carbon", L1, L1 + 0.011, 0.0, LX, 0.0, nx, 2)
    rpanel(m, "paint", L0 - 0.010, L0, LX, edge, 0.0, 3, 2)
    rpanel(m, "paint", L1, L1 + 0.011, LX, edge, 0.0, 3, 2)
    rpanel(m, "paint", L0, L1, LX, edge, 0.0, 3, 4)
    rpanel(m, "paint", L1 + 0.011, 0.857, 0.0, edge, 0.0, nx, 3)
    recess(m, "black", "black", L0, L1, 0.0, LX, 0.062, 16 if hi else 6)
    # surrounds of the vent pockets
    for z in (V0, V1):
        tube(m, "carbon", [(x, tail_y(x, z) - 0.002, z) for x in np.linspace(VA, VB, 5 if hi else 3)], 0.008, 4, True, 1.0, False)
    for x in (VA, VB):
        tube(m, "carbon", [(x, tail_y(x, z) - 0.002, z) for z in (V0, (V0 + V1) / 2, V1)], 0.008, 4, True, 1.0, False)


# ---------------------------------------------------------------- greenhouse
GY = [0.90, 0.66, 0.40, 0.10, -0.25, -0.62, -1.00, -1.38, -1.62]
G = {k: Curve(GY, v) for k, v in {
    "xb": [.680, .722, .752, .765, .765, .735, .655, .540, .470],
    "zb": [.778, .780, .785, .792, .805, .830, .865, .880, .875],
    "xr": [.660, .640, .595, .548, .540, .505, .440, .385, .350],
    "zr": [.780, .880, .990, 1.085, 1.122, 1.085, .992, .910, .876],
    "zt": [.788, .905, 1.028, 1.128, 1.160, 1.122, 1.025, .932, .884],
}.items()}


def Gs(y, v):
    """greenhouse side: v 0 = belt, 1 = roof edge"""
    xb, zb, xr, zr = (G[k](y) for k in ("xb", "zb", "xr", "zr"))
    x = xb + (xr - xb) * v + 0.030 * math.sin(math.pi * v) * (1 - v * 0.3)
    z = zb + (zr - zb) * v
    return np.array([x, y, z])


def Gt(y, w):
    """greenhouse top: w 0 = roof edge, 1 = centre line"""
    xr, zr, zt = (G[k](y) for k in ("xr", "zr", "zt"))
    x = xr * (1 - w)
    z = zr + (zt - zr) * (1 - (1 - w) ** 2.2)
    return np.array([x, y - 0.0, z])


def gpatch(m, mat, fn, vs, ylo, yhi, ny, offset=0.0, top=False):
    P = np.zeros((len(vs), ny, 3))
    N = np.zeros((len(vs), ny, 3))
    e = 1e-3
    for i, v in enumerate(vs):
        a = ylo(v) if callable(ylo) else ylo
        b = yhi(v) if callable(yhi) else yhi
        for j, y in enumerate(np.linspace(a, b, ny)):
            dv = fn(y, min(1, v + e)) - fn(y, max(0, v - e))
            dy = fn(min(GY[0], y + e), v) - fn(max(GY[-1], y - e), v)
            n = norm(np.cross(dy, dv))
            if top and w_is_centre(v):
                n[0] = 0
                n = norm(n)
            if (top and n[2] < 0) or (not top and n[0] < 0):
                n = -n
            P[i, j] = fn(y, v) + n * offset
            N[i, j] = n
    m.grid(mat, P, N, True)


def w_is_centre(w):
    return w > 0.999


def win_front(v):
    return 0.60 - 0.50 * v ** 1.3


def win_rear(v):
    return -0.86 + 0.34 * v ** 0.8


def greenhouse(m, lod):
    hi = lod == 0
    nv = 7 if hi else 3
    ny = 20 if hi else 8
    V0, V1 = 0.07, 0.90
    all_v = list(np.linspace(0, 1, nv))
    win_v = list(np.linspace(V0, V1, nv))
    y0, y1 = GY[-1], GY[0]
    # pillars and frame around the side window
    gpatch(m, "black", Gs, [0, V0 * 0.5, V0], win_rear, win_front, ny)
    gpatch(m, "paint", Gs, [V1, (1 + V1) / 2, 1], win_rear, win_front, ny)
    gpatch(m, "paint", Gs, all_v, y0, win_rear, ny)
    gpatch(m, "paint", Gs, all_v, win_front, y1, ny)
    gpatch(m, "glass", Gs, win_v, win_rear, win_front, ny)
    # top: windscreen, roof, rear screen with a painted rail along the edge
    nw = [0.11, 0.25, 0.42, 0.62, 0.82, 1.0] if hi else [0.11, 0.55, 1.0]
    rail = [0, 0.055, 0.11]
    gpatch(m, "paint", Gt, rail, y0, y1, ny * 2, top=True)
    gpatch(m, "glass", Gt, nw, 0.02, 0.86, ny, top=True)
    gpatch(m, "paint", Gt, nw, 0.86, y1, 3, top=True)
    gpatch(m, "carbon", Gt, nw, -0.46, 0.02, ny // 2, top=True)
    gpatch(m, "glass", Gt, nw, -1.30, -0.46, ny, top=True)
    gpatch(m, "paint", Gt, nw, y0, -1.30, 6, top=True)


# ---------------------------------------------------------------- details
EXH_X, EXH_Z = 0.215, 0.452


def front_mesh(m, hi):
    """diamond lattice set inside the mouth"""
    x0, x1, z0, z1 = 0.03, 0.70, 0.160, 0.355
    step = 0.052 if hi else 0.13
    slope = 0.75
    for sgn in (1, -1):
        c = x0 - (z1 - z0) / slope
        while c < x1 + (z1 - z0) / slope:
            # line x = c + sgn * (z - zmid) / slope, clipped to the box
            zm = (z0 + z1) / 2
            za = zm + (x0 - c) * slope * sgn
            zb = zm + (x1 - c) * slope * sgn
            lo, hi_z = max(z0, min(za, zb)), min(z1, max(za, zb))
            c += step
            if hi_z - lo < 0.02:
                continue
            path = []
            for z in np.linspace(lo, hi_z, 3):
                x = c - step + sgn * (z - zm) / slope
                path.append((x, plan_bend(Y_NOSE, x, z) - 0.048, z))
            tube(m, "mesh", path, 0.0050, 3, True, 1.0, False)


def side_intake(m, hi):
    """lip around the intake, mesh in the throat and two guide vanes"""
    yf = lambda u: float(np.interp(u, [4.0, 4.6, 5.3, 6.0], [-0.64, -0.50, -0.30, -0.16]))
    us = np.linspace(4.0, 6.0, 11 if hi else 5)
    edge = [B(yf(u), u) + BN(yf(u), u) * 0.006 for u in us]
    tube(m, "paint", edge, 0.017, 6 if hi else 4, True, 0.8, False)
    bottom = [B(y, 4.0) + BN(y, 4.0) * 0.004 for y in np.linspace(-0.915, yf(4.0), 6)]
    tube(m, "carbon", bottom, 0.014, 5 if hi else 4, True, 0.8, False)
    rear = [B(-0.912, u) + BN(-0.912, u) * -0.001 for u in np.linspace(4.0, 6.0, 7 if hi else 4)]
    tube(m, "paint", rear, 0.015, 6 if hi else 4, True, 0.8, False)
    if not hi:
        return
    for k, mid in [(k, mid) for k in range(9) for mid in (4.55, 5.5)]:
        y = -0.905 + 0.075 * k
        half = 0.5 if mid < 5 else 0.43
        for du in (1.0, -1.0):
            a = (y, mid - half * du)
            b = (y + 0.26, mid + half * du)
            t = 1.0
            # clip against the swept front edge
            while t > 0.05 and a[0] + (b[0] - a[0]) * t > yf(a[1] + (b[1] - a[1]) * t) - 0.02:
                t -= 0.05
            if t > 0.15:
                seam(m, "mesh", [a, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)], 0.0095, 0.014, 6)


def details(m, lod):
    hi = lod == 0
    k = 1.0 if hi else 0.5
    n = lambda a: max(4, int(a * k))

    # headlamps: swept slim lens with LED blade, wraps the front fender
    lamp = [(2.215, 6.05, 6.55), (2.10, 6.02, 6.95), (1.96, 6.18, 7.20), (1.82, 6.55, 7.22), (1.66, 6.98, 7.14)]
    shape(m, "glass", lamp, 0.006, n(16), 4 if hi else 2)
    seam(m, "light_front", [(2.21, 6.12), (2.08, 6.14), (1.95, 6.34), (1.82, 6.70), (1.68, 7.04)], 0.022, 0.011, n(20))
    if hi:
        seam(m, "black", [(p[0], p[1]) for p in lamp], 0.012, 0.008, 18)
        seam(m, "black", [(p[0], p[2]) for p in lamp], 0.012, 0.008, 18)
        for y, u in ((2.10, 6.62), (2.02, 6.78), (1.94, 6.88)):
            shape(m, "light_front", [(y - 0.022, u - 0.09, u + 0.09), (y + 0.022, u - 0.12, u + 0.06)], 0.012, 3, 2)
    # front brake ducts on the bumper corners
    shape(m, "black", [(2.268, 3.25, 4.9), (2.15, 3.15, 5.15), (2.00, 3.2, 4.2)], 0.004, n(12), 3)
    shape(m, "black", [(2.268, 4.9, 5.35), (2.15, 5.15, 5.55)], 0.004, n(8), 2)
    if hi:
        seam(m, "chrome", [(2.268, 3.95), (2.14, 3.9), (2.02, 3.6)], 0.012, 0.009, 14)
        seam(m, "carbon", [(2.268, 4.5), (2.14, 4.55)], 0.016, 0.009, 8)
    # hood vents
    shape(m, "black", [(1.93, 8.42, 8.50), (1.60, 8.34, 8.74), (1.18, 8.56, 9.02)], 0.004, n(12), 3)
    if hi:
        # shut lines: bonnet, door, engine deck, bumpers
        seam(m, "black", [(2.14, 8.02), (1.80, 8.04), (1.40, 8.03), (0.98, 8.02), (0.66, 8.0)], 0.007, 0.0025, 30)
        seam(m, "black", [(0.66, 8.0), (0.69, 8.7), (0.71, 10.0)], 0.007, 0.0025, 14)
        seam(m, "black", [(0.64, 3.04), (0.68, 4.0), (0.70, 5.0), (0.66, 6.0)], 0.007, 0.0025, 30)
        seam(m, "black", [(0.66, 6.0), (0.66, 7.0), (0.64, 8.0)], 0.007, 0.0025, 14)
        seam(m, "black", [(-0.42, 3.9), (-0.55, 5.0), (-0.66, 6.0)], 0.007, 0.0025, 20)
        seam(m, "black", [(-0.66, 6.0), (-0.66, 7.0), (-0.60, 8.0)], 0.007, 0.0025, 14)
        seam(m, "black", [(0.64, 3.35), (0.2, 3.35), (-0.3, 3.40), (-0.42, 3.9)], 0.007, 0.0025, 24)
        seam(m, "black", [(-1.55, 8.05), (-2.0, 8.05), (-2.22, 8.05)], 0.007, 0.0025, 20)
        # flush door handle
        seam(m, "chrome", [(-0.30, 5.82), (-0.47, 5.84)], 0.018, 0.004, 8)
    # intakes
    side_intake(m, hi)
    seam(m, "paint", [(-0.40, 4.75), (-0.62, 4.95), (-0.90, 5.05)], 0.034, 0.050, n(12))
    seam(m, "carbon", [(-0.56, 5.45), (-0.72, 5.55), (-0.90, 5.62)], 0.022, 0.046, n(8))
    front_mesh(m, hi)

    # wheel arch lips
    for ya, hub, r in ((AXLE_F, R_F, ARCH_F), (AXLE_R, R_R, ARCH_R)):
        # outline of the opening: up one flank, over the arc, down the other
        outline = [(ya + r, C["zs"](ya + r) + 0.012), (ya + r, (C["zs"](ya + r) + hub) / 2)]
        na = 36 if hi else 12
        outline += [(ya + r * math.cos(a), hub + r * math.sin(a)) for a in np.linspace(0, math.pi, na)]
        outline += [(ya - r, (C["zs"](ya - r) + hub) / 2), (ya - r, C["zs"](ya - r) + 0.012)]
        ring = []
        for y, z in outline:
            # x of the body side at this height
            yo = y + (0.004 if y > ya else -0.004) if abs(abs(y - ya) - r) < 1e-3 else y
            d = norm(np.array([0.0, y - ya, max(z - hub, 0.0)]))
            x = float(np.interp(z, [C[k](yo) for k in ("zs", "ze", "zf", "zg")], [C[k](yo) for k in ("xs", "xe", "xf", "xg")])) + 0.010
            p = np.array([x, plan_bend(y, x, z), z])
            o = np.array([1.0, 0, 0])
            ring.append([p + d * 0.028 + o * 0.002, p + d * 0.012 + o * 0.016, p - d * 0.010 + o * 0.010, p - d * 0.008 - o * 0.07])
        P = np.array(ring).transpose(1, 0, 2)
        for a in range(3):
            Q = P[a:a + 2]
            N = grid_normals(Q)
            if np.mean(N[..., 0] + N[..., 2] * (1 if a < 2 else -1)) < 0:
                N = -N
            m.grid("carbon", Q, N, True)
        # dark inner wheel tub so nothing shows through
        tub = []
        for t in np.linspace(0, math.pi, 14 if hi else 8):
            y = ya + (r + 0.004) * math.cos(t)
            z = hub + (r + 0.004) * math.sin(t)
            tub.append((y, z))
        V = [np.array([0.555, ya, hub - 0.2])] + [np.array([0.555, y, z]) for y, z in tub]
        T = [(0, i, i + 1) for i in range(1, len(tub))]
        for sx in (1, -1):
            m.add("black", [v * np.array([sx, 1, 1]) for v in V], [np.array([sx * 1.0, 0, 0])] * len(V), T)

    # ---- front splitter
    def nose_y(x):
        return plan_bend(Y_NOSE, x)
    xs = [0.0, 0.2, 0.4, 0.56, 0.68, 0.78]
    for a, b in zip(xs, xs[1:]):
        extrude(m, "carbon", [(a, nose_y(a) - 0.22), (b, nose_y(b) - 0.22), (b, nose_y(b) + 0.055), (a, nose_y(a) + 0.055)],
                0.098, 0.124, mirror=True)
    extrude(m, "carbon", [(0.775, 1.83), (0.90, 1.79), (0.895, 1.93), (0.775, nose_y(0.775) + 0.055)], 0.098, 0.124, True)
    box(m, "carbon", (0.905, 1.87, 0.17), (0.018, 0.17, 0.11), True)
    # mouth: a painted V keel splits it into two intakes, each with one carbon blade
    keel = []
    for t in np.linspace(0, 1, 5):
        z = 0.125 + 0.245 * t
        w = 0.035 + 0.135 * t ** 1.6
        keel.append([(0.0, nose_y(0) + 0.030 - 0.012 * t, z), (w * 0.6, nose_y(w * 0.6) + 0.022 - 0.01 * t, z), (w, nose_y(w) + 0.003, z)])
    K = np.array(keel)
    NK = grid_normals(K)
    if NK[..., 1].mean() < 0:
        NK = -NK
    m.grid("paint", K, NK, True)
    tube(m, "carbon", [(x, nose_y(x) + 0.008, 0.232 + 0.03 * max(0.0, x - 0.4)) for x in np.linspace(0.07, 0.66, n(10))], 0.012, 6 if hi else 4, True, 0.55)

    # ---- side skirts
    ys = np.linspace(-0.93, 0.93, n(12))
    for a, b in zip(ys, ys[1:]):
        xa, xb = B(a, 3.0)[0], B(b, 3.0)[0]
        extrude(m, "carbon", [(xa - 0.09, a), (xa + 0.040, a), (xb + 0.040, b), (xb - 0.09, b)], 0.100, 0.138, True)

    # ---- mirrors
    tube(m, "carbon", [(0.74, 0.50, 0.79), (0.85, 0.45, 0.855), (0.93, 0.44, 0.87)], 0.017, 6, True, 0.55)
    path, rad = [], []
    for t, r in ((0, 0.012), (0.12, 0.047), (0.4, 0.063), (0.75, 0.066), (1.0, 0.055)):
        path.append((0.985 + 0.012 * (1 - t), 0.555 - 0.175 * t, 0.892))
        rad.append(r)
    tube(m, "paint", [(p[0], p[1], p[2]) for p in path], rad, 12 if hi else 6, True, 0.72, caps=False)
    m.add("chrome", [np.array(v) for v in [(0.985, 0.38, 0.892)] + [(0.985 + 0.055 * math.cos(a), 0.38, 0.892 + 0.040 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]]],
          [np.array([0, -1.0, 0])] * 13, [(0, 1 + i, 1 + (i + 1) % 12) for i in range(12)])
    m.add("chrome", [np.array(v) for v in [(-0.985, 0.38, 0.892)] + [(-0.985 + 0.055 * math.cos(a), 0.38, 0.892 + 0.040 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 13)[:-1]]],
          [np.array([0, -1.0, 0])] * 13, [(0, 1 + i, 1 + (i + 1) % 12) for i in range(12)])

    # ---- rear wing
    def airfoil(x):
        sweep = -0.045 * (x / 0.86) ** 2
        yc, zc = -2.07 + sweep, 1.010
        prof = [(0.14, 0.000), (0.11, 0.014), (0.04, 0.022), (-0.06, 0.022), (-0.13, 0.030), (-0.14, 0.018), (-0.06, -0.002), (0.05, -0.008), (0.11, -0.008), (0.14, 0.000)]
        return [np.array([x, yc + a, zc + b]) for a, b in prof]
    P = np.array([airfoil(x) for x in np.linspace(0, 0.86, n(12))])
    cen = np.array([p.mean(axis=0) for p in P])
    smooth_solid(m, "carbon", P, cen, True)
    for sx in (1, -1):
        V = airfoil(sx * 0.86)
        m.add("carbon", V, [np.array([sx * 1.0, 0, 0])] * len(V), [(0, i, i + 1) for i in range(1, len(V) - 1)])
    end = [(-1.92, 1.015), (-2.02, 1.045), (-2.27, 1.055), (-2.28, 0.955), (-2.17, 0.950), (-2.04, 0.975)]
    for sx in (1, -1):
        for off in (0.0, 0.018):
            V = [np.array([sx * (0.855 + off), y, z]) for y, z in end]
            m.add("carbon", V, [np.array([sx * (1.0 if off else -1.0), 0, 0])] * len(V), [(0, i, i + 1) for i in range(1, len(V) - 1)])
        for i in range(len(end)):
            (ya, za), (yb, zb) = end[i], end[(i + 1) % len(end)]
            q = [(sx * 0.855, ya, za), (sx * 0.873, ya, za), (sx * 0.873, yb, zb), (sx * 0.855, yb, zb)]
            m.flat("carbon", q, [(0, 1, 2), (0, 2, 3)])
        for t in (0.0, 0.03):
            V = [np.array([sx * (0.42 + t), y, z]) for y, z in [(-1.82, 0.865), (-1.96, 0.870), (-2.13, 1.005), (-2.03, 1.007)]]
            m.add("carbon", V, [np.array([sx * (1.0 if t else -1.0), 0, 0])] * 4, [(0, 1, 2), (0, 2, 3)])
        for y0, z0, y1, z1 in ((-1.82, 0.865, -2.03, 1.007), (-1.96, 0.870, -2.13, 1.005)):
            q = [(sx * 0.42, y0, z0), (sx * 0.45, y0, z0), (sx * 0.45, y1, z1), (sx * 0.42, y1, z1)]
            m.flat("carbon", q, [(0, 1, 2), (0, 2, 3)])

    # ---- engine cover louvres
    for i, y in enumerate((-1.50, -1.62, -1.74, -1.86)):
        if not hi and i % 2:
            continue
        w = 0.40 - i * 0.018
        z = C["zk"](y) + 0.006
        xs_ = np.linspace(0, w, n(7))
        P = np.array([[(x, y - 0.042 - 0.02 * (x / w) ** 2, z + 0.004), (x, y + 0.028 - 0.02 * (x / w) ** 2, z + 0.022)] for x in xs_])
        N = grid_normals(P)
        if N[..., 2].mean() < 0:
            N = -N
        m.grid("black", P, N, True)
        tube(m, "carbon", [P[j, 1] for j in range(len(xs_))], 0.007, 5, True)

    # ---- tail: ducktail lip, light bar, diffuser, exhausts
    w = B(Y_TAIL, 8.0)[0]
    tube(m, "paint", [(x, tail_y(x, 0.86) + 0.004, C["zk"](Y_TAIL) + 0.002) for x in np.linspace(0, w + 0.12, n(16))], 0.016, 8 if hi else 4, True, 0.8)
    span = np.linspace(0, 0.778, n(22))
    tube(m, "light_rear", [(x, tail_y(x, 0.778) + 0.026, 0.778) for x in span], 0.0125, 6 if hi else 4, True, 1.0)
    for x0, x1, z in ((0.50, 0.778, 0.752), (0.60, 0.775, 0.734)):
        tube(m, "light_brake", [(x, tail_y(x, z) + 0.022, z) for x in np.linspace(x0, x1, n(8))], 0.0075, 6 if hi else 4, True)
    tube(m, "light_brake", [(x, tail_y(x, 0.830) - 0.004, 0.830) for x in np.linspace(0, 0.13, 4)], 0.009, 6 if hi else 4, True)
    # crease between bumper band and valance
    tube(m, "paint", [(x, tail_y(x, 0.538) - 0.002, 0.538) for x in np.linspace(0, 0.845, n(18))], 0.015, 6 if hi else 4, True, 0.8, False)
    # body-colour surround that frames the rear fascia
    frame = []
    for u in np.linspace(3.0, 8.0, 17 if hi else 9):
        p = B(Y_TAIL, u)
        frame.append(np.array([p[0] - 0.022, p[1], p[2]]))
    end = frame[-1]
    frame.append(np.array([end[0] - 0.09, tail_y(end[0] - 0.09, end[2]), end[2] + 0.004]))
    tube(m, "paint", frame, [float(v) for v in np.interp(np.linspace(0, 1, len(frame)), [0, 0.3, 0.7, 1.0], [0.042, 0.050, 0.040, 0.018])],
         8 if hi else 5, True, 0.85)
    # exhausts: deep round tips standing proud of the valance
    sides = 18 if hi else 8
    for sx in (1, -1):
        c = np.array([sx * EXH_X, tail_y(EXH_X, EXH_Z), EXH_Z])
        ang = np.linspace(0, 2 * math.pi, sides + 1)
        ring = lambda dy, r: np.array([c + np.array([r * 1.10 * math.cos(a), dy, r * 0.90 * math.sin(a)]) for a in ang])
        prof = [(0.035, 0.092), (-0.085, 0.086), (-0.098, 0.077), (-0.088, 0.067), (-0.040, 0.062), (0.012, 0.054)]
        mats = ["chrome", "chrome", "chrome", "mesh", "black"]
        rings = [ring(*q) for q in prof]
        for i in range(len(prof) - 1):
            rad = norm((rings[i] - c) * np.array([1.0, 0, 1.0]))
            tilt = [0.0, -1.0, -1.0, 0.0, 0.0][i]
            N = norm(rad * (1 if i < 2 else -1) + np.array([0, tilt, 0]))
            m.grid(mats[i], np.stack([rings[i], rings[i + 1]]), np.stack([N, N]), False)
        V = [c + np.array([0, 0.012, 0])] + [rings[-1][j] for j in range(sides)]
        m.add("black", V, [np.array([0, -1.0, 0])] * len(V), [(0, 1 + j, 1 + (j + 1) % sides) for j in range(sides)])
        # collar on the valance
        tube(m, "black", list(ring(-0.004, 0.104)), 0.014, 5 if hi else 3, False, 1.0, False)
    # diffuser: five thin vertical fins under the rising floor
    fin = [(-1.70, 0.165), (-2.05, 0.318), (-2.165, 0.330), (-2.225, 0.215), (-2.04, 0.150)]
    for x in (0.0, 0.215, 0.44):
        for sx in ((1,) if x == 0 else (1, -1)):
            for t in (-0.009, 0.009):
                V = [np.array([sx * x + t, y, z]) for y, z in fin]
                m.add("mesh", V, [np.array([1.0 if t > 0 else -1.0, 0, 0])] * len(V), [(0, i, i + 1) for i in range(1, len(V) - 1)])
            cy, cz = sum(p[0] for p in fin) / 5, sum(p[1] for p in fin) / 5
            for i in range(len(fin)):
                (ya, za), (yb, zb) = fin[i], fin[(i + 1) % len(fin)]
                nn = norm(np.array([0.0, (ya + yb) / 2 - cy, (za + zb) / 2 - cz]))
                q = [np.array(v) for v in [(sx * x - .009, ya, za), (sx * x + .009, ya, za), (sx * x + .009, yb, zb), (sx * x - .009, yb, zb)]]
                m.add("rim" if i == 2 else "mesh", q, [nn] * 4, [(0, 1, 2), (0, 2, 3)])
    # frame across the fin roots and a lip above the diffuser
    tube(m, "mesh", [(x, tail_y(x, 0.335) - 0.075, 0.332) for x in np.linspace(0, 0.66, n(9))], 0.014, 5 if hi else 3, True, 0.6, False)
    tube(m, "carbon", [(x, tail_y(x, 0.385) - 0.010, 0.385) for x in np.linspace(0, 0.80, n(14))], 0.020, 6 if hi else 4, True, 0.6, False)
    tube(m, "mesh", [(x, tail_y(x, 0.405) - 0.022, 0.405) for x in np.linspace(0, 0.76, n(14))], 0.0055, 4, True, 1.0, False)
    # reflectors at the valance corners and a central rain lamp
    tube(m, "light_brake", [(x, tail_y(x, 0.455) - 0.006, 0.455) for x in np.linspace(0.54, 0.77, n(6))], 0.010, 5 if hi else 3, True, 0.8)
    box(m, "black", (0.0, tail_y(0, 0.462) - 0.012, 0.462), (0.082, 0.02, 0.088))
    box(m, "light_brake", (0.0, tail_y(0, 0.462) - 0.026, 0.462), (0.050, 0.012, 0.056))
    # corner strakes
    for sx in (1, -1):
        q = [np.array(v) for v in [(sx * 0.70, -1.80, 0.17), (sx * 0.71, -2.11, 0.215), (sx * 0.71, -2.07, 0.33), (sx * 0.70, -1.80, 0.20)]]
        m.add("carbon", q, [np.array([sx * 1.0, 0, 0])] * 4, [(0, 1, 2), (0, 2, 3)])
        m.add("carbon", q, [np.array([-sx * 1.0, 0, 0])] * 4, [(0, 1, 2), (0, 2, 3)])

    # wipers
    if hi:
        tube(m, "black", [Gt(0.80, 0.9) + (0, 0, 0.016), Gt(0.70, 0.35) + (0, 0, 0.02)], 0.008, 4)


def interior(m):
    # floor and firewall
    box(m, "black", (0, -0.57, 0.70), (1.34, 0.03, 0.40))
    box(m, "black", (0, 0.57, 0.62), (1.34, 0.03, 0.32))
    # dashboard, tunnel
    tube(m, "interior", [(x, 0.50, 0.735) for x in np.linspace(0, 0.66, 5)], 0.065, 8, True, 0.6)
    box(m, "carbon", (0, 0.05, 0.53), (0.22, 0.95, 0.14))
    # seats
    for x in (-0.36, 0.36):
        tube(m, "interior", [(x, 0.02, 0.50), (x, -0.22, 0.49)], [0.19, 0.20], 10, False, 0.35)
        tube(m, "interior", [(x, -0.24, 0.50), (x, -0.36, 0.75), (x, -0.44, 0.93), (x, -0.47, 1.00)], [0.20, 0.20, 0.13, 0.085], 10, False, 0.42)
        box(m, "caliper", (x, -0.318, 0.78), (0.045, 0.03, 0.24))
    # steering wheel (left hand drive) and screen
    c = np.array([-0.36, 0.34, 0.725])
    ring = [c + np.array([0.135 * math.cos(a), 0.045 * math.sin(a), 0.125 * math.sin(a)]) for a in np.linspace(0, 2 * math.pi, 19)]
    tube(m, "black", ring, 0.018, 6, caps=False)
    box(m, "black", (-0.36, 0.36, 0.725), (0.25, 0.02, 0.035))
    box(m, "chrome", (0.02, 0.44, 0.79), (0.24, 0.012, 0.085))


# ---------------------------------------------------------------- wheels
def revolve(m, mat, prof, seg, side, smooth_n=True):
    """prof: [(x_out, r)] revolved around the wheel axle (x). side=+1 right, -1 left."""
    ang = np.linspace(0, 2 * math.pi, seg + 1)
    P = np.array([[(side * x, r * math.cos(a), r * math.sin(a)) for a in ang] for x, r in prof])
    # profile normals
    pr = np.array(prof, float)
    t = np.gradient(pr, axis=0)
    nx, nr = -t[:, 1], t[:, 0]
    l = np.hypot(nx, nr) + 1e-9
    nx, nr = nx / l, nr / l
    N = np.array([[(side * nx[i], nr[i] * math.cos(a), nr[i] * math.sin(a)) for a in ang] for i in range(len(prof))])
    m.grid(mat, P, N, False)


def wheel(lod, side, R, W):
    """side=+1 right. Local origin at hub centre; +x*side is outward."""
    m = Mesh()
    hi = lod == 0
    seg = 34 if hi else 15
    h = W / 2
    rr = R - 0.082  # rim radius
    # tyre: inner bead -> inner wall -> tread -> outer wall -> outer bead
    if hi:
        prof = [(-h + .025, rr), (-h - .004, rr + .030), (-h - .006, R - .040), (-h + .006, R - .016), (-h + .030, R - .003), (-h + .06, R),
                (-h * 0.34 - .009, R), (-h * 0.34, R - .010), (-h * 0.34 + .009, R),
                (h * 0.34 - .009, R), (h * 0.34, R - .010), (h * 0.34 + .009, R),
                (h - .06, R), (h - .030, R - .003), (h - .006, R - .016), (h + .006, R - .040), (h + .004, rr + .030), (h - .022, rr)]
    else:
        prof = [(-h, rr), (-h, R - .03), (-h + .04, R), (h - .04, R), (h, R - .03), (h - .02, rr)]
    revolve(m, "tyre", prof, seg, side)
    # rim barrel and outer lip
    lip = [(h - .022, rr + .002), (h - .006, rr - .004), (h - .008, rr - .016), (h - .030, rr - .024)]
    revolve(m, "chrome", lip[:2], seg, side)
    revolve(m, "rim", lip[1:], seg, side)
    revolve(m, "rim", [(h - .030, rr - .024), (-h + .03, rr - .03), (-h + .025, rr)], seg if not hi else 28, side)
    # back plate
    revolve(m, "black", [(-h + .05, rr - .03), (-h + .05, 0.0)], 20 if hi else 10, side)
    # brake disc + bell
    xd = h - 0.135
    revolve(m, "chrome", [(xd, rr - .05), (xd, rr - .135)], 28 if hi else 10, side)
    if hi:
        revolve(m, "chrome", [(xd - .022, rr - .05), (xd, rr - .05)], 28, side)
        revolve(m, "black", [(xd + .004, rr - .135), (xd + .004, 0.0)], 20, side)
    # spokes: five split pairs, dished towards the hub
    xf = h - 0.020
    r0, r1 = 0.062, rr - 0.020
    spokes = 5
    pair = (-1, 1)
    for i in range(spokes):
        base = 2 * math.pi * i / spokes + math.pi / 2
        for s in pair:
            sect = []
            steps = [0.0, 0.35, 0.7, 1.0] if hi else [0.0, 1.0]
            for t in steps:
                r = r0 + (r1 - r0) * t
                a = base + s * (0.085 + 0.20 * t ** 1.4)
                wd = 0.030 - 0.008 * math.sin(math.pi * t) + 0.004 * t
                x = xf - 0.050 * (1 - t) ** 1.8 - 0.004
                c = np.array([0, r * math.cos(a), r * math.sin(a)])
                tg = np.array([0, -math.sin(a), math.cos(a)])
                sect.append([c + tg * wd / 2 + (x - .030, 0, 0), c + tg * wd / 2 + (x - .007, 0, 0), c + tg * wd * 0.24 + (x, 0, 0),
                             c - tg * wd * 0.24 + (x, 0, 0), c - tg * wd / 2 + (x - .007, 0, 0), c - tg * wd / 2 + (x - .030, 0, 0)])
            for a_, b_ in zip(sect, sect[1:]):
                for j in range(5):
                    q = [np.array([side, 1, 1]) * v for v in (a_[j], a_[j + 1], b_[j + 1], b_[j])]
                    nn = np.cross(q[1] - q[0], q[3] - q[0])
                    if np.linalg.norm(nn) < 1e-9:
                        continue
                    nn = norm(nn)
                    mid = sum(np.array([side, 1, 1]) * v for v in a_) / 6
                    if np.dot(nn, (q[0] + q[1]) / 2 - mid) < 0:
                        nn = -nn
                    m.add("rim", q, [nn] * 4, [(0, 1, 2), (0, 2, 3)])
    # hub and centre lock
    revolve(m, "rim", [(xf - .075, 0.098), (xf - .048, 0.090), (xf - .038, 0.070), (xf - .036, 0.040)], 20 if hi else 10, side)
    revolve(m, "chrome", [(xf - .036, 0.040), (xf - .012, 0.034), (xf - .006, 0.018), (xf - .006, 0.0)], 12 if hi else 8, side)
    return m


def caliper(lod, side, R, W, front):
    m = Mesh()
    hi = lod == 0
    rr = R - 0.082
    xd = W / 2 - 0.135
    # arc hugging the rear of the front disc / front of the rear disc
    mid = math.pi * (0.92 if front else 0.08)
    ang = np.linspace(mid - 0.62, mid + 0.62, 10 if hi else 5)
    prof = [(xd - .035, rr - .100), (xd + .030, rr - .100), (xd + .040, rr - .082), (xd + .040, rr - .048), (xd + .024, rr - .036), (xd - .035, rr - .036)]
    loop = prof + [prof[0]]
    for i in range(len(loop) - 1):
        P = np.array([[(side * x, r * math.cos(a), r * math.sin(a)) for a in ang] for x, r in loop[i:i + 2]])
        N = grid_normals(P)
        cx = sum(p[0] for p in prof) / len(prof)
        cr = sum(p[1] for p in prof) / len(prof)
        ref = np.array([[(side * cx, cr * math.cos(a), cr * math.sin(a)) for a in ang]] * 2)
        if np.sum(N * (P - ref)) < 0:
            N = -N
        m.grid("caliper", P, N, False)
    for a, sgn in ((ang[0], -1), (ang[-1], 1)):
        V = [np.array((side * x, r * math.cos(a), r * math.sin(a))) for x, r in prof]
        n = np.array([0, -math.sin(a), math.cos(a)]) * sgn
        m.add("caliper", V, [n] * len(V), [(0, i, i + 1) for i in range(1, len(V) - 1)])
    return m


# ---------------------------------------------------------------- glTF
def to_gl(a):
    a = np.asarray(a, np.float32)
    return np.stack([a[:, 0], a[:, 2], -a[:, 1]], axis=1).astype(np.float32)


def write_glb(path, nodes):
    """nodes: [(name, Mesh, translation(model space))]"""
    bin_ = bytearray()
    views, accs, meshes, gnodes = [], [], [], []
    names = list(MATS)

    def view(data, target):
        while len(bin_) % 4:
            bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": len(data), "target": target})
        bin_.extend(data)
        return len(views) - 1

    for name, mesh, tr in nodes:
        prims = []
        for mat in names:
            if mat not in mesh.prims:
                continue
            V, N, T = mesh.prims[mat]
            V = np.array(V, np.float32)
            N = norm(np.array(N, float)).astype(np.float32)
            # weld identical vertex/normal pairs
            key = np.round(np.hstack([V, N]) * [4000, 4000, 4000, 200, 200, 200]).astype(np.int64)
            _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
            inv = inv.reshape(-1)
            V, N = V[first], N[first]
            T = inv[np.array(T)]
            T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
            used, T2 = np.unique(T, return_inverse=True)
            V, N = to_gl(V[used]), to_gl(N[used])
            T = T2.reshape(-1).astype(np.uint16 if len(used) < 65535 else np.uint32)
            a0 = len(accs)
            accs.append({"bufferView": view(V.tobytes(), 34962), "componentType": 5126, "count": len(V), "type": "VEC3",
                         "min": V.min(0).tolist(), "max": V.max(0).tolist()})
            accs.append({"bufferView": view(N.tobytes(), 34962), "componentType": 5126, "count": len(N), "type": "VEC3"})
            accs.append({"bufferView": view(T.tobytes(), 34963), "componentType": 5123 if T.dtype == np.uint16 else 5125, "count": len(T), "type": "SCALAR"})
            prims.append({"attributes": {"POSITION": a0, "NORMAL": a0 + 1}, "indices": a0 + 2, "material": names.index(mat)})
        meshes.append({"name": name, "primitives": prims})
        gnodes.append({"name": name, "mesh": len(meshes) - 1, "translation": [float(tr[0]), float(tr[2]), float(-tr[1])]})

    mats = []
    for n in names:
        col, met, rough, em = MATS[n]
        d = {"name": n, "pbrMetallicRoughness": {"baseColorFactor": [*col, 1.0], "metallicFactor": met, "roughnessFactor": rough}}
        if em:
            d["emissiveFactor"] = list(em)
        mats.append(d)
    js = {"asset": {"version": "2.0", "generator": "make_car.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(gnodes)))}],
          "nodes": gnodes, "meshes": meshes, "materials": mats, "accessors": accs, "bufferViews": views,
          "buffers": [{"byteLength": len(bin_)}]}
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    bin_ += b"\0" * (-len(bin_) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(bin_)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
        f.write(struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))


def build(lod):
    _cache.clear()
    body = Mesh()
    body_shell(body, lod)
    greenhouse(body, lod)
    details(body, lod)
    if lod == 0:
        interior(body)
    nodes = [("body", body, (0, 0, 0))]
    for nm, sx, ya, hub, R, W in (("fl", -1, AXLE_F, HUB_F, R_F, W_F), ("fr", 1, AXLE_F, HUB_F, R_F, W_F),
                                  ("rl", -1, AXLE_R, HUB_R, R_R, W_R), ("rr", 1, AXLE_R, HUB_R, R_R, W_R)):
        nodes.append(("wheel_" + nm, wheel(lod, sx, R, W), (sx * hub, ya, R)))
        nodes.append(("caliper_" + nm, caliper(lod, sx, R, W, ya > 0), (sx * hub, ya, R)))
    return nodes


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for lod, fn, budget in ((0, "falkon.glb", 45000), (1, "falkon_lod1.glb", 12000)):
        nodes = build(lod)
        tris = sum(m.tri_count() for _, m, _ in nodes)
        write_glb(os.path.join(OUT, fn), nodes)
        parts = {n: m.tri_count() for n, m, _ in nodes[:3]}
        print(fn, "tris", tris, parts, "body surfaces", len(nodes[0][1].prims), "OK" if tris <= budget else "OVER BUDGET")
