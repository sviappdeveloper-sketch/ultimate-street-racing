"""Parametric car family: one lofted body + greenhouse, shaped by per-car curves and dressed with
face drawings (lamps, grilles), side drawings (vents, shut lines, text) and add-ons (wings, scoops).

Body cross-section, right half, control points (x, z):
 0 floor centre, 1 floor, 2 sill bottom, 3 sill top, 4 widest, 5 shoulder, 6 shoulder roll,
 7 deck edge (= greenhouse base), 8 deck middle, 9 centre line."""
import math
import numpy as np
from carlib import *
from car_parts import wheel, V

KEYNAMES = ["zb", "zs", "ws", "w", "zw", "zsh", "wsh", "zd", "xd", "zc"]
GROUPS = [(0, 1), (1, 2), (2, 3), (3, 5), (5, 7), (7, 9)]


class Car:
    def __init__(self, sp, lod):
        self.sp = sp
        self.lod = lod          # 0 hero, 1 rival, 2 traffic
        self.hi = lod == 0
        ys = sp["ys"]
        self.Y_NOSE, self.Y_TAIL = max(ys), min(ys)
        self.C = {k: Pchip(list(zip(ys, sp[k]))) for k in KEYNAMES}
        self.C["zm"] = Pchip(list(zip(ys, sp["zm"]))) if "zm" in sp else None
        self.wheels = [(sp["axle_f"], sp["r_f"], sp["w_f"], sp["hub_f"]), (sp["axle_r"], sp["r_r"], sp["w_r"], sp["hub_r"])]
        self.arch = [sp["r_f"] + sp.get("gap", 0.06), sp["r_r"] + sp.get("gap", 0.06)]
        self.m = Mesh()
        self.cache = {}
        gh = sp.get("gh")
        self.gh = gh
        self.cab = None
        if gh:
            top = gh["top"]
            y0, y1 = top[0][0], top[-1][0]
            self.gy0, self.gy1 = y0, y1
            keys = [(y, self.C["zc"](y) if z is None else z) for y, z in top]
            self.ztop = Pchip(keys)
            self.roof_h = max(z for _, z in keys) - self.C["zd"]((y0 + y1) / 2)
            if not sp.get("closed"):
                self.cab = (y0 + 0.07, y1 - 0.05)
        for end in ("front", "rear"):
            f = sp[end]
            f["_rake"] = Pchip(f["rake"])

    # ------------------------------------------------------------ end surfaces (nose and tail faces)
    def face_off(self, end, x, z):
        """how far the face at (x, z) is set back from the extreme end"""
        f = self.sp[end]
        a = min(abs(x) / f.get("wref", 0.95), 1.15)
        return f["sweep"] * a ** f.get("pow", 2.6) + f["_rake"](z)

    def face_y(self, end, x, z):
        d = self.face_off(end, x, z)
        return self.Y_NOSE - d if end == "front" else self.Y_TAIL + d

    def bend(self, y, x, z):
        bl = 0.62
        if y > self.Y_NOSE - bl:
            return y - smooth(self.Y_NOSE - bl, self.Y_NOSE, y) * self.face_off("front", x, z)
        if y < self.Y_TAIL + bl:
            return y + smooth(self.Y_TAIL + bl, self.Y_TAIL, y) * self.face_off("rear", x, z)
        return y

    # ------------------------------------------------------------ section and surface
    def arch_z(self, y):
        z = -1.0
        for (ya, R, W, hub), r in zip(self.wheels, self.arch):
            d = abs(y - ya)
            if d < r:
                z = max(z, R + math.sqrt(r * r - d * d))
        return z

    def shoulder(self, y, zsh):
        """the belt line, pushed up over each wheel in one soft swell (never a copy of the arch circle)"""
        for (ya, R, W, hub), r in zip(self.wheels, self.arch):
            d = abs(y - ya)
            need = R + r + 0.088 - 0.10 * (d / r) ** 2 if d < r else R + r - 0.012 - (d - r) * 1.15
            k = 0.06
            h = max(k - abs(zsh - need), 0.0) / k
            zsh = max(zsh, need) + h * h * k * 0.25
        return zsh

    def flare(self, y):
        f = 0.0
        sp = self.sp
        for i, ((ya, R, W, hub), r) in enumerate(zip(self.wheels, self.arch)):
            amp = sp["flare"][i]
            t = abs(y - ya) / (r + sp.get("flare_len", 0.22))
            if t < 1.0:
                if sp.get("flare_box"):
                    f = max(f, amp * min(1.0, (1.0 - t) * 3.2))
                else:
                    f = max(f, amp * (1.0 - t * t) ** 2)
        return f

    def section(self, y, cab, noarch=False):
        sp = self.sp
        g = {k: self.C[k](y) for k in KEYNAMES}
        za = -1.0 if noarch else self.arch_z(y)
        zs, zb = g["zs"], g["zb"]
        zsh = self.shoulder(y, g["zsh"])
        rx, rz = sp.get("roll", (0.055, 0.045))
        z6 = zsh + rz
        zd = max(g["zd"], z6 + 0.006)
        zc = g["zc"] + 0.0
        if za > zc - 0.02:
            zc = max(zc, zd - 0.05)

        def lift(z):
            if za <= zs:
                return z
            return za + (z - zs) * (zsh - za) / (zsh - zs)

        k = min(max((za - zs) / 0.05, 0.0), 1.0)
        fl = self.flare(y)
        ws, w, wsh, xd = g["ws"], g["w"], g["wsh"], g["xd"]
        zw = min(max(g["zw"], zs + 0.05), zsh - 0.05)
        bx = (ws - 0.26) * (1 - k) + 0.56 * k
        cx = ws * (1 - k) + 0.57 * k
        cz = (zb + 0.015) * (1 - k) + max(zb, lift(zs) - 0.012) * k
        zmid = (zd + zc) / 2 + (zc - zd) * 0.22 if self.C["zm"] is None else self.C["zm"](y)
        pts = [
            (0.0, zb), (bx, zb), (cx, cz),
            (ws + 0.012 + fl * 0.7, lift(zs)),
            (w + fl, lift(zw)),
            (wsh + fl * 0.9, zsh),
            (wsh - rx + fl * 0.45, z6),
            (xd, zd),
            (xd * 0.52, zmid),
            (0.0, zc),
        ]
        if cab:
            floor = sp.get("floor", 0.40)
            pts[8] = (xd - 0.05, floor + 0.04)
            pts[9] = (0.0, floor)
        return pts

    def B(self, y, u, cab=False, noarch=False):
        key = (round(y, 5), cab, noarch)
        pts = self.cache.get(key)
        if pts is None:
            pts = self.cache[key] = [np.array(p) for p in self.section(y, cab, noarch)]
        for a, b in GROUPS:
            if u <= b + 1e-9:
                break
        i = min(max(int(u), a), b - 1)
        t = u - i
        p1, p2 = pts[i], pts[i + 1]
        if b - a == 1 or (cab and a == 7):
            q = p1 + (p2 - p1) * t
        else:
            def tang(j):
                if j == 9:
                    return np.array([-pts[8][0], 0.0])
                if j == a:
                    return pts[a + 1] - pts[a]
                if j == b:
                    return pts[b] - pts[b - 1]
                return (pts[j + 1] - pts[j - 1]) * 0.5
            m1, m2 = tang(i), tang(i + 1)
            t2, t3 = t * t, t * t * t
            q = (2 * t3 - 3 * t2 + 1) * p1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2 + (t3 - t2) * m2
        x = float(q[0])
        return np.array([x, self.bend(y, x, float(q[1])), float(q[1])])

    def BN(self, y, u, seg, cab=False, noarch=False):
        if not noarch and not cab and 3.0 <= u <= 7.0 and self.arch_z(y) > self.C["zs"](y):
            # arch flanks take the normal of the uncut body at the same height: no pinched shading
            z = self.B(y, u)[2]
            lo, hi = 3.0, 7.0
            for _ in range(11):
                mid = (lo + hi) / 2
                if self.B(y, mid, False, True)[2] < z:
                    lo = mid
                else:
                    hi = mid
            v = (lo + hi) / 2
            return self.BN(y, v, (3, 5) if v <= 5 else (5, 7), False, True)
        a, b = seg
        e = 2e-3
        u0, u1 = max(a, u - e), min(b, u + e)
        y0, y1 = max(self.Y_TAIL, y - e), min(self.Y_NOSE, y + e)
        du = self.B(y, u1, cab, noarch) - self.B(y, u0, cab, noarch)
        dy = self.B(y1, u, cab, noarch) - self.B(y0, u, cab, noarch)
        n = np.cross(dy, du)
        l = np.linalg.norm(n)
        if l < 1e-11:
            return np.array([1.0 if 2.5 < u < 7 else 0.0, 0.0, 1.0 if u >= 7 else (-1.0 if u < 2.5 else 0.0)])
        n = n / l
        if u >= 8.999:
            n[0] = 0.0
            n = norm(n)
        return n

    def seg_of(self, u):
        for a, b in GROUPS:
            if u < b - 1e-9:
                return a, b
        return GROUPS[-1]

    # ------------------------------------------------------------ lookups on the surface
    def side_pt(self, y, z, off=0.0):
        """point (and normal) on the right flank at height z"""
        lo, hi = 2.0, 7.0
        for _ in range(16):
            mid = (lo + hi) / 2
            if self.B(y, mid, False, True)[2] < z:
                lo = mid
            else:
                hi = mid
        u = (lo + hi) / 2
        n = self.BN(y, u, self.seg_of(u), False, True)
        return self.B(y, u, False, True) + n * off, n

    def top_pt(self, x, y, off=0.0):
        """point (and normal) on bonnet or deck at half width x"""
        x = abs(x)
        lo, hi = 5.0, 9.0       # x falls as u rises
        for _ in range(16):
            mid = (lo + hi) / 2
            if self.B(y, mid)[0] > x:
                lo = mid
            else:
                hi = mid
        u = (lo + hi) / 2
        n = self.BN(y, u, self.seg_of(u))
        return self.B(y, u) + n * off, n

    def deck_z(self, x, y):
        return float(self.top_pt(x, y)[0][2])

    def end_outline(self, end):
        y = self.Y_NOSE if end == "front" else self.Y_TAIL
        us = []
        for a, b in GROUPS:
            n = (b - a) * (5 if self.hi else 2)
            us += list(np.linspace(a, b, n + 1))[(1 if us else 0):]
        return [self.B(y, u) for u in us]

    def half_width_at(self, end, z):
        """right edge of the nose or tail face at height z"""
        key = "out_" + end
        if key not in self.sp:
            y = self.Y_NOSE if end == "front" else self.Y_TAIL
            pts = [self.B(y, u) for u in np.linspace(2.0, 9.0, 71)]
            zs = np.array([p[2] for p in pts])
            xs = np.array([p[0] for p in pts])
            o = np.argsort(zs, kind="stable")
            self.sp[key] = (zs[o], xs[o])
        return float(np.interp(z, *self.sp[key]))

    def face_pt(self, end, x, z, off=0.0):
        """point of the nose or tail at (x, z); past the flat of the face it wraps round the corner on the flank"""
        w = self.half_width_at(end, z) - 0.004
        if abs(x) > w:
            y_end = self.Y_NOSE if end == "front" else self.Y_TAIL
            inward = -1.0 if end == "front" else 1.0
            lo, hi = 0.0, 0.6
            for _ in range(10):
                mid = (lo + hi) / 2
                if self.side_pt(y_end + inward * mid, z)[0][0] < abs(x):
                    lo = mid
                else:
                    hi = mid
            p, n = self.side_pt(y_end + inward * hi, z, off)
            if x < 0:
                p, n = p * V(-1, 1, 1), n * V(-1, 1, 1)
            return p, n
        y = self.face_y(end, x, z)
        e = 0.004
        dx = (self.face_y(end, x + e, z) - self.face_y(end, x - e, z)) / (2 * e)
        dz = (self.face_y(end, x, z + e) - self.face_y(end, x, z - e)) / (2 * e)
        sg = 1.0 if end == "front" else -1.0
        n = norm(V(-dx, 1.0, -dz) * sg)
        return V(x, y, z) + n * off, n

    # ------------------------------------------------------------ drawing on faces, flanks, decks
    def face_patch(self, mat, end, shape, off=0.004, nx=12, nz=3, mirror=True, clamp=True, m=None):
        """shape: [(x, zlo, zhi)] with rising x. Mirrored unless the shape starts left of 0."""
        xs = np.array([p[0] for p in shape])
        lo = np.array([p[1] for p in shape])
        hi = np.array([p[2] for p in shape])
        T = np.linspace(xs[0], xs[-1], int(nx * 1.4) if self.hi else max(4, nx // 2))
        for x_ in xs[1:-1]:
            T = np.append(T, x_)
        T = np.unique(T)
        rows = max(nz, 5) if self.hi else 3
        off = off + 0.002
        P = np.zeros((rows, len(T), 3))
        N = np.zeros_like(P)
        for i in range(rows):
            for j, x in enumerate(T):
                a, b = np.interp(x, xs, lo), np.interp(x, xs, hi)
                z = a + (b - a) * i / (rows - 1)
                P[i, j], N[i, j] = self.face_pt(end, x, z, off)
        (m or self.m).grid(mat, P, N, mirror and xs[0] >= -1e-6)

    def face_line(self, mat, end, pts, radius, off=0.004, mirror=True, sides=5, m=None, squash=1.0):
        """tube following the face through [(x, z)]"""
        path = []
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            n = max(2, int(math.hypot(x1 - x0, z1 - z0) / (0.08 if self.hi else 0.3)) + 1)
            for t in np.linspace(0, 1, n)[:-1]:
                path.append((x0 + (x1 - x0) * t, z0 + (z1 - z0) * t))
        path.append(pts[-1])
        P = [self.face_pt(end, x, z, off)[0] for x, z in path]
        tube(m or self.m, mat, P, radius, sides if self.hi else 3, mirror, squash)

    def disc(self, mat, c, n, r, mirror=True, squash=1.0, seg=16, bulge=0.0, m=None):
        """round lens or cap facing n"""
        n = norm(n)
        a = norm(np.cross(n, V(0, 0, 1)))
        b = np.cross(a, n)
        seg = seg if self.hi else 7
        P = np.zeros((3, seg + 1, 3))
        N = np.zeros_like(P)
        for i, (k, d) in enumerate(((1.0, 0.0), (0.66, 0.7), (0.02, 1.0))):
            for j in range(seg + 1):
                w = 2 * math.pi * j / seg
                off = (a * math.cos(w) + b * math.sin(w) * squash) * r * k
                P[i, j] = c + off + n * bulge * d
                N[i, j] = norm(n + norm(off) * (bulge / max(r, 1e-3)) * (1 - d) * 1.6)
        (m or self.m).grid(mat, P, N, mirror)

    def ring(self, mat, c, n, r, tr, mirror=True, squash=1.0, seg=18, m=None):
        n = norm(n)
        a = norm(np.cross(n, V(0, 0, 1)))
        b = np.cross(a, n)
        seg = seg if self.hi else 8
        path = [c + (a * math.cos(w) + b * math.sin(w) * squash) * r for w in np.linspace(0, 2 * math.pi, seg + 1)]
        tube(m or self.m, mat, path, tr, 6 if self.hi else 3, mirror, caps=False)

    def round_lamp(self, end, x, z, r, lens="light_front", bezel="chrome", off=0.008, mirror=True, inner=None):
        c, n = self.face_pt(end, x, z, off)
        self.disc("black", c - n * 0.004, n, r * 1.12, mirror)
        self.disc(lens, c + n * 0.004, n, r * (0.74 if inner else 0.86), mirror, bulge=0.014)
        if inner:
            self.ring(inner, c + n * 0.008, n, r * 0.86, r * 0.07, mirror)
        self.ring(bezel, c + n * 0.008, n, r * 1.04, max(0.008, r * 0.14), mirror)

    def side_patch(self, mat, shape, off=0.004, ny=12, nz=3, mirror=True, m=None):
        """shape: [(y, zlo, zhi)]"""
        order = np.argsort([p[0] for p in shape])
        ys = np.array([shape[i][0] for i in order])
        lo = np.array([shape[i][1] for i in order])
        hi = np.array([shape[i][2] for i in order])
        T = np.unique(np.concatenate([np.linspace(ys[0], ys[-1], ny if self.hi else max(3, ny // 3)), ys]))
        rows = nz if self.hi else 2
        P = np.zeros((rows, len(T), 3))
        N = np.zeros_like(P)
        for i in range(rows):
            for j, y in enumerate(T):
                a, b = np.interp(y, ys, lo), np.interp(y, ys, hi)
                P[i, j], N[i, j] = self.side_pt(y, a + (b - a) * i / (rows - 1), off)
        (m or self.m).grid(mat, P, N, mirror)

    def side_line(self, mat, pts, width=0.006, off=0.0048, mirror=True, side=1, m=None, step=0.04):
        """thin ribbon on the flank through [(y, z)]"""
        path = []
        for (y0, z0), (y1, z1) in zip(pts, pts[1:]):
            n = max(2, int(math.hypot(y1 - y0, z1 - z0) / (step if self.hi else 0.3)) + 1)
            for t in np.linspace(0, 1, n)[:-1]:
                path.append((y0 + (y1 - y0) * t, z0 + (z1 - z0) * t))
        path.append(pts[-1])
        PN = [self.side_pt(y, z, off) for y, z in path]
        self.ribbon(mat, [p for p, _ in PN], [n for _, n in PN], width, mirror, side, m)

    def top_line(self, mat, pts, width=0.006, off=0.0052, mirror=True, m=None):
        path = []
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(2, int(math.hypot(x1 - x0, y1 - y0) / (0.045 if self.hi else 0.35)) + 1)
            for t in np.linspace(0, 1, n)[:-1]:
                path.append((x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
        path.append(pts[-1])
        PN = [self.top_pt(x, y, off) for x, y in path]
        self.ribbon(mat, [p for p, _ in PN], [n for _, n in PN], width, mirror, 1, m)

    def top_patch(self, mat, shape, off=0.005, ny=10, nx=4, mirror=True, m=None):
        """shape: [(y, xlo, xhi)] on bonnet or deck"""
        order = np.argsort([p[0] for p in shape])
        ys = np.array([shape[i][0] for i in order])
        lo = np.array([shape[i][1] for i in order])
        hi = np.array([shape[i][2] for i in order])
        T = np.unique(np.concatenate([np.linspace(ys[0], ys[-1], ny if self.hi else 4), ys]))
        cols = nx if self.hi else 2
        P = np.zeros((cols, len(T), 3))
        N = np.zeros_like(P)
        for i in range(cols):
            for j, y in enumerate(T):
                a, b = np.interp(y, ys, lo), np.interp(y, ys, hi)
                P[i, j], N[i, j] = self.top_pt(a + (b - a) * i / (cols - 1), y, off)
        (m or self.m).grid(mat, P, N, mirror)

    def top_vent(self, shape, slats=3, lip="paint"):
        """opening in a bonnet or deck: dark floor, raised lip in body colour, slats. shape: [(y, xlo, xhi)]"""
        order = sorted(shape)
        self.top_patch("black", shape, 0.008, 14, 7)
        if not self.hi:
            return
        for k in (1, 2):
            self.top_line(lip, [(p[k], p[0]) for p in order], 0.001, 0.006)
            path = [self.top_pt(p[k], p[0], 0.006)[0] for p in order]
            tube(self.m, lip, smooth_path(path, 4), 0.012, 5, True, 0.8)
        for p in (order[0], order[-1]):
            tube(self.m, lip, [self.top_pt(p[1] + (p[2] - p[1]) * t, p[0], 0.006)[0] for t in np.linspace(0, 1, 5)], 0.012, 5, True, 0.8)
        y0, y1 = order[0][0], order[-1][0]
        for i in range(slats):
            y = y0 + (y1 - y0) * (i + 1) / (slats + 1)
            lo = float(np.interp(y, [p[0] for p in order], [p[1] for p in order]))
            hi = float(np.interp(y, [p[0] for p in order], [p[2] for p in order]))
            tube(self.m, "carbon", [self.top_pt(lo + (hi - lo) * t, y, 0.016)[0] for t in np.linspace(0, 1, 5)], 0.009, 4, True, 0.6, False)

    def side_vent(self, shape, blades=2, lip="paint", blade="paint"):
        """intake in a flank: dark throat, rolled lip round it and blades across. shape: [(y, zlo, zhi)]"""
        order = sorted(shape)
        self.side_patch("black", shape, 0.007, 18, 6)
        if not self.hi:
            return
        ys = [p[0] for p in order]
        edge = [(p[0], p[1]) for p in order] + [(p[0], p[2]) for p in order[::-1]]
        edge.append(edge[0])
        path = []
        for (a, b), (c, d) in zip(edge, edge[1:]):
            for t in np.linspace(0, 1, 6)[:-1]:
                path.append(self.side_pt(a + (c - a) * t, b + (d - b) * t, 0.008)[0])
        path.append(path[0])
        tube(self.m, lip, path, 0.014, 6, True, 0.8, False)
        for i in range(blades):
            f = (i + 1) / (blades + 1)
            line = []
            for y in np.linspace(ys[0] + 0.02, ys[-1] - 0.02, 10):
                lo = float(np.interp(y, ys, [p[1] for p in order]))
                hi = float(np.interp(y, ys, [p[2] for p in order]))
                line.append(self.side_pt(float(y), lo + (hi - lo) * f, 0.016)[0])
            tube(self.m, blade, line, 0.011, 4, True, 0.7)

    def ribbon(self, mat, pts, nrm, width, mirror=True, side=1, m=None):
        P = np.array(pts)
        N = np.array(nrm)
        tg = norm(np.gradient(P, axis=0))
        sd = norm(np.cross(N, tg))
        G = np.stack([P - sd * width / 2, P + sd * width / 2])
        NN = np.stack([N, N])
        fl = V(side, 1, 1)
        (m or self.m).grid(mat, G * fl, NN * fl, mirror)

    # ------------------------------------------------------------ shell
    def stations(self):
        step = {0: 0.062, 1: 0.19, 2: 0.55}[self.lod]
        ys = list(np.arange(self.Y_TAIL, self.Y_NOSE, step)) + [self.Y_NOSE]
        ys += [self.Y_NOSE - d for d in ((0.03, 0.09, 0.2) if self.lod < 2 else (0.12,))]
        ys += [self.Y_TAIL + d for d in ((0.03, 0.09, 0.2) if self.lod < 2 else (0.12,))]
        if self.cab:
            ys += list(self.cab)
        for (ya, R, W, hub), r in zip(self.wheels, self.arch):
            for a in np.linspace(0, math.pi, {0: 21, 1: 9, 2: 5}[self.lod]):
                ys.append(ya + r * 0.9999 * math.cos(a))
        ys = sorted(float(v) for v in ys if self.Y_TAIL - 1e-6 <= v <= self.Y_NOSE + 1e-6)
        keep = [ys[0]]
        for v in ys[1:]:
            if v - keep[-1] > 0.012:
                keep.append(v)
        keep[-1] = self.Y_NOSE
        for (ya, R, W, hub), r in zip(self.wheels, self.arch):
            for edge in (ya - r, ya + r):
                keep = [v for v in keep if abs(v - edge) > 0.008] + [edge - 0.003, edge + 0.003]
        if self.cab:
            for edge in self.cab:
                if not any(abs(v - edge) < 1e-6 for v in keep):
                    keep.append(edge)
        keep.sort()
        return keep

    def patch(self, mat, ys, us, cab=False):
        seg = self.seg_of((us[0] + us[-1]) * 0.5)
        P = np.array([[self.B(y, u, cab) for y in ys] for u in us])
        N = np.array([[self.BN(y, u, seg, cab) for y in ys] for u in us])
        self.m.grid(mat, P, N, True)

    def shell(self):
        ys = self.stations()
        sp = self.sp
        div = {0: [1, 1, 1, 4, 3, 3], 1: [1, 1, 1, 2, 1, 1], 2: [1, 1, 1, 1, 1, 1]}[self.lod]
        mats = ["black", "black", sp.get("sill", "carbon"), "paint", "paint", "paint"]
        for gi, (a, b) in enumerate(GROUPS):
            us = list(np.linspace(a, b, div[gi] * (b - a) + 1))
            mat = mats[gi]
            zones = sp.get("zones", {}).get(gi)     # [(y0, y1, mat)] overrides, e.g. police doors
            if gi == 5 and self.cab:
                c0, c1 = self.cab
                self.patch(mat, [y for y in ys if y <= c0 + 1e-6], us)
                self.patch("black", [y for y in ys if c0 - 1e-6 <= y <= c1 + 1e-6], us, True)
                self.patch(mat, [y for y in ys if y >= c1 - 1e-6], us)
                for yc, d in ((c0, 1.0), (c1, -1.0)):     # bulkheads
                    A = [self.B(yc, u) for u in us]
                    Bq = [self.B(yc, u, True) for u in us]
                    G = np.array([Bq, A])
                    self.m.grid("black", G, np.tile(V(0, d, 0), (2, len(us), 1)), True)
            elif zones:
                cuts = sorted(set([self.Y_TAIL, self.Y_NOSE] + [v for z in zones for v in z[:2]]))
                for y0, y1 in zip(cuts, cuts[1:]):
                    mm = next((z[2] for z in zones if z[0] <= (y0 + y1) / 2 <= z[1]), mat)
                    self.patch(mm, [y0] + [y for y in ys if y0 + 0.01 < y < y1 - 0.01] + [y1], us)
            else:
                self.patch(mat, ys, us)
        for end in ("front", "rear"):
            self.cap(end)

    def cap(self, end):
        """closes the nose or tail; its rim is exactly the outline of the last section"""
        out = self.end_outline(end)
        y_end = self.Y_NOSE if end == "front" else self.Y_TAIL
        zc = self.B(y_end, 9.0)[2]
        cols = {0: 14, 1: 6, 2: 3}[self.lod]
        P = np.zeros((len(out), cols, 3))
        N = np.zeros_like(P)
        for i, p in enumerate(out):
            x1, z1 = p[0], p[2]
            z0 = min(z1, zc)
            for j in range(cols):
                t = j / (cols - 1)
                x = x1 * t
                z = z0 + (z1 - z0) * t ** 2
                P[i, j], N[i, j] = self.face_pt(end, x, z)
        zs = self.C["zs"](y_end)
        sp = self.sp[end]
        split = sp.get("lower_z", zs + 0.07)     # below this the face is dark bumper
        lower = [i for i, p in enumerate(out) if p[2] <= split + 1e-6]
        k = max(lower) if lower else 0
        if k > 0:
            self.m.grid(sp.get("lower_mat", "carbon"), P[:k + 1], N[:k + 1], True)
        self.m.grid(sp.get("mat", "paint"), P[k:], N[k:], True)

    # ------------------------------------------------------------ greenhouse
    def gbase(self, y):
        return self.C["xd"](y), self.C["zd"](y)

    def gtop(self, y):
        """roof edge (x, z) and centre height at y"""
        xb, zb = self.gbase(y)
        zc = self.C["zc"](y)
        zt = max(self.ztop(y), zc)
        h = min(max((zt - zc) / max(self.roof_h, 0.1), 0.0), 1.0)
        crown = self.gh.get("crown", 0.045)
        zr = max(zb + (zt - zb) * 0.55, zt - crown)
        xr = xb - self.gh["tumble"] * h - 0.015
        return xr, max(zr, zb + 0.002), max(zt, zb + 0.004)

    def Gs(self, y, v):
        xb, zb = self.gbase(y)
        xr, zr, _ = self.gtop(y)
        h = min(max((zr - zb) / 0.4, 0.0), 1.0)
        x = xb + (xr - xb) * v + self.gh.get("bulge", 0.022) * math.sin(math.pi * v) * h
        return V(x, y, zb + (zr - zb) * v)

    def Gt(self, y, w):
        xr, zr, zt = self.gtop(y)
        return V(xr * (1 - w), y, zr + (zt - zr) * (1 - (1 - w) ** self.gh.get("round", 2.2)))

    def gpatch(self, mat, fn, vs, ylo, yhi, ny, off=0.0, top=False, m=None):
        span = []
        for v in vs:
            a = ylo(v) if callable(ylo) else ylo
            span.append((a, max(a, yhi(v) if callable(yhi) else yhi)))
        # low detail: put a sample on every roof-line key so long roofs do not cut their corners
        knots = [[k for k, _ in self.gh["top"] if a + 0.05 < k < b - 0.05] if self.lod == 2 else [] for a, b in span]
        count = ny + max(len(k) for k in knots)
        P = np.zeros((len(vs), count, 3))
        N = np.zeros_like(P)
        e = 2e-3
        for i, v in enumerate(vs):
            a, b = span[i]
            ys = sorted(list(np.linspace(a, b, count - len(knots[i]))) + knots[i])
            for j, y in enumerate(ys):
                yy = min(max(y, self.gy0 + e), self.gy1 - e)
                dv = fn(yy, min(1, v + e)) - fn(yy, max(0, v - e))
                dy = fn(yy + e, v) - fn(yy - e, v)
                n = norm(np.cross(dy, dv))
                if top and v > 0.999:
                    n[0] = 0
                    n = norm(n)
                if (top and n[2] < 0) or (not top and n[0] < 0):
                    n = -n
                P[i, j] = fn(y, v) + n * off
                N[i, j] = n
        (m or self.m).grid(mat, P, N, True)

    def greenhouse(self):
        gh = self.gh
        hi = self.hi
        y0, y1 = self.gy0, self.gy1
        nv = {0: 6, 1: 3, 2: 2}[self.lod]
        ny = {0: 18, 1: 7, 2: 4}[self.lod]
        V0, V1 = 0.07, 0.89
        yr0, yr1, yf1, yf0 = gh["win"]
        front = lambda v: yf0 + (yf1 - yf0) * (v - V0) / (V1 - V0)
        rear = lambda v: yr0 + (yr1 - yr0) * ((v - V0) / (V1 - V0)) ** gh.get("cpow", 1.0)
        lo_v = lambda v: min(max(v, V0), V1)
        fr = lambda v: front(lo_v(v))
        rr = lambda v: rear(lo_v(v))
        all_v = list(np.linspace(0, 1, nv + 1))
        win_v = list(np.linspace(V0, V1, nv))
        roof = gh.get("roof_mat", "paint")
        pil = gh.get("pillar_mat", "paint")
        glass = "glass_dark" if self.lod == 2 else "glass"
        frame = gh.get("frame", "black")
        self.gpatch(frame, self.Gs, [0, V0 * 0.5, V0], rr, fr, ny)
        self.gpatch(pil if gh.get("frameless") else "paint", self.Gs, [V1, (1 + V1) / 2, 1], rr, fr, ny)
        self.gpatch(pil, self.Gs, all_v, y0, rr, max(4, ny * 2 // 3))
        self.gpatch("paint", self.Gs, all_v, fr, y1, max(4, ny * 2 // 3))
        self.gpatch(glass, self.Gs, win_v, rr, fr, ny)
        for yb, yt, wd in gh.get("pillars", []):
            line = lambda v, d, yb=yb, yt=yt: yb + (yt - yb) * (v - V0) / (V1 - V0) + d
            self.gpatch("black", self.Gs, win_v, lambda v: line(v, -wd / 2), lambda v: line(v, wd / 2), 3, 0.003)
        for yb, yt in gh.get("strips", []):     # window frame strips
            self.gpatch("black", self.Gs, win_v, lambda v: yb + (yt - yb) * v - 0.012, lambda v: yb + (yt - yb) * v + 0.012, 2, 0.004)
        # top
        nw = {0: [0.10, 0.2, 0.34, 0.52, 0.72, 0.88, 1.0], 1: [0.10, 0.45, 1.0], 2: [0.10, 1.0]}[self.lod]
        rail = [0, 0.05, 0.10]
        r0, r1 = gh["rear_glass"]
        f1, f0 = gh["windscreen"]
        n2 = ny * 2
        self.gpatch(gh.get("rail", "paint"), self.Gt, rail, y0, y1, n2, top=True)
        self.gpatch(pil, self.Gt, nw, y0, r0, max(3, ny // 3), top=True)
        self.gpatch(glass, self.Gt, nw, r0, r1, ny, top=True)
        self.gpatch(roof, self.Gt, nw, r1, f1, ny, top=True)
        self.gpatch(glass, self.Gt, nw, f1, f0, ny, top=True)
        self.gpatch("paint", self.Gt, nw, f0, y1, max(3, ny // 4), top=True)
        if hi:
            # rubber seals round the screens
            for yy in (r0, r1, f1, f0):
                tube(self.m, "black", [self.Gt(yy, w) + V(0, 0, 0.002) for w in np.linspace(0.10, 1.0, 9)], 0.0065, 4, True, 1.0, False)
            for yy0, yy1 in ((r0, r1), (f1, f0)):
                tube(self.m, "black", [self.Gt(y, 0.10) + V(0, 0, 0.002) for y in np.linspace(yy0, yy1, 12)], 0.0065, 4, True, 1.0, False)
            # wipers
            for x0, x1 in ((0.62, 0.20), (0.02, -0.0)):
                a, b = self.Gt(f0 - 0.015, 0.45 if x0 > 0.5 else 0.98), self.Gt(f0 - 0.15, 0.75)
                if x0 > 0.5:
                    tube(self.m, "black", [a + V(0, 0, 0.018), b + V(0, 0, 0.022)], 0.007, 4)

    # ------------------------------------------------------------ common dressing
    def arches(self, lip="carbon", width=0.030):
        hi = self.hi
        for (ya, R, W, hub), r in zip(self.wheels, self.arch):
            zs0 = self.C["zs"](ya + r)
            zs1 = self.C["zs"](ya - r)
            outline = [(ya + r, zs0 + 0.012), (ya + r, (zs0 + R) / 2)]
            outline += [(ya + r * math.cos(a), R + r * math.sin(a)) for a in np.linspace(0, math.pi, {0: 30, 1: 10, 2: 6}[self.lod])]
            outline += [(ya - r, (zs1 + R) / 2), (ya - r, zs1 + 0.012)]
            ring = []
            for y, z in outline:
                yy = y
                if abs(abs(y - ya) - r) < 1e-3:
                    yy = y + (0.004 if y > ya else -0.004)
                d = norm(V(0.0, y - ya, max(z - R, 0.0)))
                p = self.side_pt(yy, z, 0.0)[0] + V(0.008, 0, 0)
                p[1] = self.bend(y, p[0], z)
                o = V(1.0, 0, 0)
                ring.append([p + d * width + o * 0.0, p + d * width * 0.45 + o * 0.016, p - d * 0.010 + o * 0.010, p - d * 0.008 - o * 0.09])
            P = np.array(ring).transpose(1, 0, 2)
            for a in range(3):
                Q = P[a:a + 2]
                N = grid_normals(Q)
                if np.mean(N[..., 0] + N[..., 2] * (1 if a < 2 else -1)) < 0:
                    N = -N
                self.m.grid(lip, Q, N, True)
            # inner wheel tub
            xt = max(0.30, hub - W / 2 - 0.035)
            pts = [(ya + (r + 0.004) * math.cos(t), R + (r + 0.004) * math.sin(t)) for t in np.linspace(0, math.pi, 12 if hi else 7)]
            Vs = [V(xt, ya, R - 0.2)] + [V(xt, y, z) for y, z in pts]
            T = [(0, i, i + 1) for i in range(1, len(pts))]
            for sx in (1, -1):
                self.m.add("black", [v * V(sx, 1, 1) for v in Vs], [V(sx, 0, 0)] * len(Vs), T)
            # tub roof
            G = np.array([[(xt, y, z) for y, z in pts], [(hub + W / 2 - 0.02, y, z) for y, z in pts]])
            Ng = grid_normals(G)
            if Ng[..., 2].mean() > 0:
                Ng = -Ng
            self.m.grid("black", G, Ng, True)

    def splitter(self, depth=0.06, z=None, mat="carbon", upto=None):
        z = self.C["zb"](self.Y_NOSE) if z is None else z
        half = self.half_width_at("front", z + 0.05) if upto is None else upto
        xs = np.linspace(0, half, 7 if self.hi else 4)
        yf = lambda x: self.face_y("front", x, z + 0.04)
        for a, b in zip(xs, xs[1:]):
            extrude(self.m, mat, [(a, yf(a) - 0.24), (b, yf(b) - 0.24), (b, yf(b) + depth), (a, yf(a) + depth)], z - 0.018, z + 0.012, True)

    def skirts(self, mat="carbon", out=0.035, z=None, y0=None, y1=None):
        (af, Rf, _, _), (ar, Rr, _, _) = self.wheels
        y1 = af - self.arch[0] - 0.01 if y1 is None else y1
        y0 = ar + self.arch[1] + 0.01 if y0 is None else y0
        ys = np.linspace(y0, y1, 9 if self.hi else 4)
        for a, b in zip(ys, ys[1:]):
            xa, xb = self.B(a, 2.0)[0], self.B(b, 2.0)[0]
            zz = self.C["zs"](a) - 0.02 if z is None else z
            extrude(self.m, mat, [(xa - 0.10, a), (xa + out, a), (xb + out, b), (xb - 0.10, b)], zz - 0.03, zz + 0.012, True)

    def mirrors(self, y, z=None, style="pod", mat="paint", m=None):
        m = m or self.m
        xb, zb = self.gbase(y)
        base = V(xb - 0.02, y, zb + 0.03)
        z = zb + 0.11 if z is None else z
        x = max(xb + 0.14, self.C["w"](y) - 0.01)
        tube(m, mat, [base, V((xb + x) / 2, y - 0.04, z - 0.022), V(x - 0.02, y - 0.05, z)], [0.038, 0.028, 0.032], 6, True, 0.6)
        if style == "round":    # chrome classic
            c = V(x, y - 0.06, z + 0.01)
            tube(m, "chrome", [c + V(0, 0.05, 0), c + V(0, 0.02, 0), c + V(0, -0.02, 0), c + V(0, -0.028, 0)], [0.016, 0.05, 0.062, 0.058], 10 if self.hi else 6, True, 0.9, False)
            self.disc("visor", c + V(0, -0.028, 0), V(0, -1, 0), 0.056)
            return
        if style == "box":
            path, rad = [(0, 0.055), (0.035, 0.085), (0.09, 0.085), (0.11, 0.075)], None
            tube(m, mat, [V(x + 0.005, y + 0.0 - t, z + 0.01) for t, _ in path], [r for _, r in path], 4, True, 0.75, False)
            box(m, "visor", (x + 0.005, y - 0.112, z + 0.01), (0.115, 0.006, 0.075), True)
            return
        path, rad = [], []
        for t, r in ((0, 0.010), (0.12, 0.038), (0.4, 0.052), (0.75, 0.056), (1.0, 0.047)):
            path.append(V(x + 0.012 * (1 - t), y + 0.02 - 0.15 * t, z + 0.01))
            rad.append(r)
        tube(m, mat, path, rad, 10 if self.hi else 6, True, 0.72 if style == "pod" else 0.5, False)
        self.disc("visor", path[-1], V(0, -1, 0), 0.046, True, 0.72 if style == "pod" else 0.5)

    def handle(self, y, z, mat="chrome"):
        if self.hi:
            self.side_line(mat, [(y, z), (y - 0.13, z + 0.004)], 0.022, 0.006)

    def shut(self, pts, width=0.0085):
        if self.hi:
            self.side_line("black", pts, width)

    def plate(self, end, z, half=0.20, h=0.10, text="USR 34"):
        self.face_patch("black", end, [(0, z - h / 2 - 0.012, z + h / 2 + 0.012), (half + 0.012, z - h / 2 - 0.012, z + h / 2 + 0.012)], 0.012, 6, 2)
        self.face_patch("plate", end, [(0, z - h / 2, z + h / 2), (half, z - h / 2, z + h / 2)], 0.018, 6, 2)
        if self.hi:
            self.face_text(end, text, 0.0, z - h * 0.30, h * 0.6, h * 0.34, 0.012, 0.022, 0.009)

    def face_text(self, end, text, cx, z0, h, w, gap, off, stroke, mat="black", m=None):
        sg = -1.0 if end == "front" else 1.0      # reading direction for someone facing the end
        total = sum(w * 0.7 if c == " " else w + gap for c in text) - gap
        x = -total / 2
        for c in text:
            if c == " ":
                x += w * 0.7
                continue
            for line in GLYPHS[c]:
                pts = [np.array([x + u * w, z0 + v * h]) for u, v in line]
                for a, b in zip(pts, pts[1:]):
                    t = norm(b - a)
                    s = np.array([-t[1], t[0]]) * stroke / 2
                    a2, b2 = a - t * stroke * 0.4, b + t * stroke * 0.4
                    q = [self.face_pt(end, cx + sg * p[0], p[1], off) for p in (a2 - s, b2 - s, b2 + s, a2 + s)]
                    (m or self.m).add(mat, [p for p, _ in q], [n for _, n in q], [(0, 1, 2), (0, 2, 3)])
            x += w + gap

    def side_text(self, text, yc, z0, h, w, gap, mat="black", stroke=0.03, off=0.006, m=None):
        total = len(text) * (w + gap) - gap
        for side in (1, -1):     # both flanks read left to right: not a mirror image
            x = -total / 2
            for c in text:
                for line in GLYPHS[c]:
                    pts = [(x + u * w, z0 + v * h) for u, v in line]
                    for a, b in zip(pts, pts[1:]):
                        n = 4
                        P, N = [], []
                        for k in range(n):
                            t = k / (n - 1)
                            tx = a[0] + (b[0] - a[0]) * t
                            z = a[1] + (b[1] - a[1]) * t
                            p, nn = self.side_pt(yc + side * tx, z, off)
                            P.append(p)
                            N.append(nn)
                        self.ribbon(mat, P, N, stroke, False, side, m)
                x += w + gap

    def wing(self, m, y, z, half, chord=0.26, support="post", sx=0.42, foot_y=None, endplate=0.11, mat="carbon", blade_mat=None, sweep=0.05, thick=0.03):
        hi = self.hi
        def foil(x):
            yc = y - sweep * (x / half) ** 2
            c = chord / 0.28
            prof = [(0.14, 0.000), (0.11, 0.016), (0.03, 0.024), (-0.06, 0.020), (-0.14, 0.024), (-0.14, 0.008), (-0.06, -0.006), (0.04, -0.012), (0.11, -0.010), (0.14, 0.000)]
            return [V(x, yc + a * c, z + b * thick / 0.03) for a, b in prof]
        P = np.array([foil(x) for x in np.linspace(0, half, 12 if hi else 5)])
        cen = np.array([p.mean(axis=0) for p in P])
        smooth_solid(m, blade_mat or mat, P, cen, True)
        for s in (1, -1):
            Vs = foil(s * half)
            m.add(mat, Vs, [V(s, 0, 0)] * len(Vs), [(0, i, i + 1) for i in range(1, len(Vs) - 1)])
        yt = y - sweep
        if endplate > 0:
            e = [(yt + chord * 0.58, z + 0.01), (yt + chord * 0.2, z + endplate * 0.45), (yt - chord * 0.6, z + endplate * 0.5),
                 (yt - chord * 0.62, z - endplate * 0.55), (yt - chord * 0.1, z - endplate * 0.6), (yt + chord * 0.45, z - endplate * 0.25)]
            prism(m, mat, e, half - 0.006, half + 0.012, True)
        fy = y - 0.02 if foot_y is None else foot_y
        fz = self.deck_z(sx, fy) - 0.03
        if support == "post":
            prism(m, mat, [(fy + 0.09, fz), (fy - 0.05, fz), (y - chord * 0.3, z - 0.004), (y + chord * 0.12, z - 0.004)], sx - 0.014, sx + 0.014, True)
        elif support == "swan":   # stays hook over the top of the blade
            path = [V(sx, fy + 0.16, fz), V(sx, fy + 0.10, (fz + z) / 2 + 0.04), V(sx, y + chord * 0.52, z + 0.05), V(sx, y + chord * 0.20, z + 0.085), V(sx, y - chord * 0.08, z + 0.022)]
            tube(m, mat, smooth_path(path, 5 if hi else 2), 0.020, 6 if hi else 4, True, 0.7)

    def ducktail(self, m, y, z_off=0.0, half=None, r=0.022, mat="paint"):
        half = self.C["xd"](y) + 0.05 if half is None else half
        xs = np.linspace(0, half, 10 if self.hi else 4)
        a = [self.top_pt(x, y + 0.10, -0.004)[0] for x in xs]
        b = [self.top_pt(x, y, 0.0)[0] + V(0, -0.03, 0.055 + z_off) for x in xs]
        c = [self.top_pt(x, y, -0.004)[0] + V(0, -0.02, 0) for x in xs]
        for lo, hi_ in ((a, b), (b, c)):
            G = np.array([lo, hi_])
            N = grid_normals(G)
            if N[..., 2].mean() + N[..., 1].mean() * (-0.5) < 0:
                N = -N
            m.grid(mat, G, N, True)
        for s in (1, -1):
            m.flat(mat, [a[-1] * V(s, 1, 1), b[-1] * V(s, 1, 1), c[-1] * V(s, 1, 1)], [(0, 1, 2)])
        tube(m, "black", b, 0.007, 4, True, 1.0, False)

    def scoop(self, y, w, h, l, mat="paint", mouth="black", x=0.0):
        """raised intake on the bonnet or roof, open towards the front"""
        base = lambda xx, yy: self.deck_z(abs(xx), yy) - 0.012 if not (self.gh and self.gy0 < yy < self.gy1) else self.gtop(yy)[2] - 0.02
        hi = self.hi
        ts = np.linspace(0, 1, 9 if hi else 4)
        rows = []
        for t in ts:                 # t 0 back, 1 mouth
            yy = y - l + l * t
            hh = h * smooth(0.0, 0.75, t)
            zz = base(x, yy)
            ww = w * (0.72 + 0.28 * t)
            rows.append([V(x - ww, yy, base(x - ww, yy)), V(x - ww * 0.86, yy, zz + hh * 0.82), V(x - ww * 0.5, yy, zz + hh),
                         V(x, yy, zz + hh * 1.02), V(x + ww * 0.5, yy, zz + hh), V(x + ww * 0.86, yy, zz + hh * 0.82), V(x + ww, yy, base(x + ww, yy))])
        P = np.array(rows)
        N = grid_normals(P)
        if N[..., 2].mean() < 0:
            N = -N
        self.m.grid(mat, P, N, False)
        face = rows[-1]
        cen = V(x, y - 0.012, base(x, y) + h * 0.4)
        front = [p + V(0, -0.012, -0.0) for p in face]
        self.m.add(mouth, [cen] + front, [V(0, 1, 0)] * 8, [(0, i, i + 1) for i in range(1, 7)])
        tube(self.m, mat, face, 0.012, 5, False, 1.0, False)

    def exhaust(self, end, x, z, r=0.07, wide=1.1, mat="chrome", proud=0.022, mirror=True):
        sides = 16 if self.hi else 7
        c = V(x, self.face_y(end, x, z), z)
        ang = np.linspace(0, 2 * math.pi, sides + 1)
        ring = lambda dy, rr: np.array([c + V(rr * wide * math.cos(a), dy, rr * math.sin(a)) for a in ang])
        prof = [(0.05, r * 1.02), (-proud, r), (-proud - 0.012, r * 0.88), (-proud, r * 0.76), (0.0, r * 0.66)]
        rings = [ring(*q) for q in prof]
        for i in range(len(prof) - 1):
            rad = norm((rings[i] - c) * V(1.0, 0, 1.0))
            N = norm(rad * (1 if i < 2 else -1) + V(0, [0.0, -1.0, -1.0, 0.0][i], 0))
            self.m.grid([mat, mat, mat, "black"][i], np.stack([rings[i], rings[i + 1]]), np.stack([N, N]), mirror)
        Vs = [c] + [rings[-1][j] for j in range(sides)]
        for s in ((1, -1) if mirror else (1,)):
            self.m.add("black", [v * V(s, 1, 1) for v in Vs], [V(0, -1, 0)] * len(Vs), [(0, 1 + j, 1 + (j + 1) % sides) for j in range(sides)])

    def diffuser(self, xs=(0.0, 0.22, 0.44), length=0.34, z=0.30, mat="carbon"):
        for x in xs:
            for s in ((1,) if x == 0 else (1, -1)):
                y = self.face_y("rear", x, z)
                prism(self.m, mat, [(y + length, z - 0.055), (y + 0.06, z - 0.055), (y + 0.015, z - 0.025), (y + 0.035, z + 0.025), (y + length, z - 0.035)],
                      s * x - 0.008, s * x + 0.008, False)


def smooth_path(pts, n):
    """Catmull-Rom through the points"""
    P = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for t in np.linspace(0, 1, n + 1)[:-1]:
            out.append(0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (-p0 + 3 * p1 - 3 * p2 + p3) * t ** 3))
    out.append(pts[-1])
    return out


def prism(m, mat, outline_yz, x0, x1, mirror=False):
    """extrusion along x of a (y, z) outline"""
    n = len(outline_yz)
    for s in ((1, -1) if mirror else (1,)):
        a = [V(s * x0, y, z) for y, z in outline_yz]
        b = [V(s * x1, y, z) for y, z in outline_yz]
        cen = sum(a + b) / (2 * n)

        def tri(p, q, r):
            nn = np.cross(q - p, r - p)
            l = np.linalg.norm(nn)
            if l < 1e-9:
                return
            nn = nn / l
            if np.dot(nn, (p + q + r) / 3 - cen) < 0:
                nn = -nn
            m.add(mat, [p, q, r], [nn] * 3, [(0, 1, 2)])
        for i in range(n):
            j = (i + 1) % n
            tri(a[i], a[j], b[j])
            tri(a[i], b[j], b[i])
        for i in range(1, n - 1):
            tri(a[0], a[i], a[i + 1])
            tri(b[0], b[i], b[i + 1])


GLYPHS = {
    "U": [[(0, 1), (0, .18), (.2, 0), (.8, 0), (1, .18), (1, 1)]],
    "S": [[(1, .86), (.8, 1), (.2, 1), (0, .82), (0, .64), (.2, .5), (.8, .5), (1, .36), (1, .18), (.8, 0), (.2, 0), (0, .14)]],
    "R": [[(0, 0), (0, 1), (.8, 1), (1, .82), (1, .66), (.8, .5), (0, .5)], [(.5, .5), (1, 0)]],
    "3": [[(0, 1), (.8, 1), (1, .82), (1, .66), (.8, .5), (.3, .5)], [(.8, .5), (1, .34), (1, .18), (.8, 0), (0, 0)]],
    "4": [[(.72, 0), (.72, 1), (0, .3), (1, .3)]],
    "1": [[(.2, .8), (.6, 1), (.6, 0)]],
    "P": [[(0, 0), (0, 1), (.8, 1), (1, .82), (1, .62), (.8, .46), (0, .46)]],
    "O": [[(.2, 0), (0, .2), (0, .8), (.2, 1), (.8, 1), (1, .8), (1, .2), (.8, 0), (.2, 0)]],
    "L": [[(0, 1), (0, 0), (.9, 0)]],
    "İ": [[(.5, 0), (.5, .72)], [(.5, .98), (.5, 1.12)]],
    "T": [[(0, 1), (1, 1)], [(.5, 1), (.5, 0)]],
    "A": [[(0, 0), (.5, 1), (1, 0)], [(.2, .38), (.8, .38)]],
    "K": [[(0, 0), (0, 1)], [(1, 1), (0, .42)], [(.3, .62), (1, 0)]],
    "D": [[(0, 0), (0, 1), (.7, 1), (1, .7), (1, .3), (.7, 0), (0, 0)]],
    "E": [[(1, 1), (0, 1), (0, 0), (1, 0)], [(0, .5), (.7, .5)]],
    "V": [[(0, 1), (.5, 0), (1, 1)]],
    "Y": [[(0, 1), (.5, .5), (1, 1)], [(.5, .5), (.5, 0)]],
}
