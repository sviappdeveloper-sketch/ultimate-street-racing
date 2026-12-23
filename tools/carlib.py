"""Shared mesh and glTF helpers of the car generators.
Modelling space: x right, y forward, z up, metres. Exported to glTF as (x, z, -y): nose to -Z in Godot."""
import json, math, struct
import numpy as np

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


for _n, _v in {
    "glass_dark": ((0.02, 0.024, 0.032), 0.5, 0.08, None),
    "livery": ((0.82, 0.84, 0.86), 0.3, 0.3, None),
    "rim_dark": ((0.05, 0.055, 0.065), 0.8, 0.35, None),
    "rim_gold": ((0.55, 0.38, 0.12), 0.9, 0.3, None),
    "rim_white": ((0.8, 0.82, 0.84), 0.2, 0.35, None),
    "accent": ((0.75, 0.04, 0.03), 0.3, 0.3, None),
    "glow": ((0.3, 0.9, 1.0), 0.0, 0.3, (0.2, 0.85, 1.0)),
    "light_amber": ((1.0, 0.5, 0.05), 0.0, 0.2, (0.6, 0.25, 0.0)),
    "siren_red": ((0.6, 0.02, 0.02), 0.0, 0.15, (0.3, 0.0, 0.0)),
    "siren_blue": ((0.02, 0.08, 0.7), 0.0, 0.15, (0.0, 0.03, 0.4)),
    "sign": ((0.95, 0.72, 0.05), 0.0, 0.4, (0.5, 0.36, 0.0)),
    "suit": ((0.12, 0.13, 0.16), 0.0, 0.7, None),
    "suit2": ((0.6, 0.05, 0.04), 0.0, 0.6, None),
    "helmet": ((0.8, 0.8, 0.82), 0.3, 0.25, None),
    "visor": ((0.01, 0.012, 0.02), 0.9, 0.06, None),
    "glove": ((0.02, 0.02, 0.022), 0.0, 0.6, None),
}.items():
    MATS[_n] = _v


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


def smooth(a, b, t):
    u = min(max((t - a) / (b - a), 0.0), 1.0)
    return u * u * (3 - 2 * u)


class Pchip:
    """monotone cubic through (x, y) keys: smooth, never overshoots, so no lumps"""
    def __init__(self, keys):
        k = sorted(keys)
        x = np.array([a for a, _ in k], float)
        y = np.array([b for _, b in k], float)
        h = np.diff(x)
        d = np.diff(y) / h
        m = np.zeros(len(x))
        m[0], m[-1] = d[0], d[-1]
        for i in range(1, len(x) - 1):
            if d[i - 1] * d[i] > 0:
                w1, w2 = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
                m[i] = (w1 + w2) / (w1 / d[i - 1] + w2 / d[i])
        self.x, self.y, self.m, self.h = x, y, m, h

    def __call__(self, t):
        x, y, m, h = self.x, self.y, self.m, self.h
        t = min(max(t, x[0]), x[-1])
        i = min(max(int(np.searchsorted(x, t)) - 1, 0), len(x) - 2)
        u = (t - x[i]) / h[i]
        u2, u3 = u * u, u * u * u
        return float((2 * u3 - 3 * u2 + 1) * y[i] + (u3 - 2 * u2 + u) * h[i] * m[i] + (-2 * u3 + 3 * u2) * y[i + 1] + (u3 - u2) * h[i] * m[i + 1])


# ---------------------------------------------------------------- wheel parts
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
        if mesh is None:
            gnodes.append({"name": name, "translation": [float(tr[0]), float(tr[2]), float(-tr[1])]})
            continue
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

    used_names = sorted({p["material"] for me in meshes for p in me["primitives"]})
    for me in meshes:
        for p in me["primitives"]:
            p["material"] = used_names.index(p["material"])
    names = [names[i] for i in used_names]
    mats = []
    for n in names:
        col, met, rough, em = MATS[n]
        d = {"name": n, "pbrMetallicRoughness": {"baseColorFactor": [*col, 1.0], "metallicFactor": met, "roughnessFactor": rough}}
        if em:
            d["emissiveFactor"] = list(em)
        mats.append(d)
    js = {"asset": {"version": "2.0", "generator": "carlib.py"}, "scene": 0, "scenes": [{"nodes": list(range(len(gnodes)))}],
          "nodes": gnodes, "meshes": meshes, "materials": mats, "accessors": accs, "bufferViews": views,
          "buffers": [{"byteLength": len(bin_)}]}
    j = json.dumps(js, separators=(",", ":")).encode()
    j += b" " * (-len(j) % 4)
    bin_ += b"\0" * (-len(bin_) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(bin_)))
        f.write(struct.pack("<II", len(j), 0x4E4F534A) + j)
        f.write(struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))


