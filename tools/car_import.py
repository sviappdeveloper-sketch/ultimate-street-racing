"""Turns the CC0 concept cars of Unity Fan into game cars (same GLB layout as make_car.py). Needs Blender as a module (pip bpy).
  python tools/car_import.py <folder with the sources> [body ...]
Sources and licence: CREDITS.md."""
import sys, os, math, re, bisect
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from carlib import Mesh, write_glb, caliper, tube
from gltf_read import load

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "cars")
SRC = sys.argv[1] if len(sys.argv) > 1 else ""

DROP = r"shadow|bolt|floor|nut\b|whiper|light001|WHEEL|tire|rubber___|rims|brake(?!.*light)|wheel_disk|Metal_3|tablet|blockerBlackHole|text"
# first match wins: (pattern on material name, class)
COMMON = [(r"taillights?_cover|taillight_cover", "light_rear"), (r"taillights?(_chrome)?$|StopLight", "light_brake"),
          (r"headlight_?[cC]overs?", "glass_dark"), (r"headlights?|fog_lights|turnlight|^lights?$", "light_front"),
          (r"^glass", "glass"), (r"plastic_?[sS]hiny", "gloss"), (r"chrome|^metal", "chrome"),
          (r"grill|pattern", "mesh"), (r"^body|silver|supra", "paint"), (r"red_deco", "accent"),
          (r"blocker|wheel_well|plastic_?matte|plasticBlur|plasticMatte", "black"), (r"plastic|rubber|Material", "gloss")]
C003 = [(r"Material.005", "paint"), (r"Material.007", "glass_dark"), (r"Material.008", "light_front"), (r"Material.006", "black"), (r"Material", None), (r"^metal|chrome|pattern", None)]
CARS = {
    # body: source, length, height, extra rules, wheel source, options
    "poyraz": dict(src="rr11/freeconcept11.gltf", L=4.35, H=1.24, rules=[(r"^metal_1$|metal_dark$|plastic_matte_2|chrome_2", None)], wheel="cr", rim="rim", tail=("twin", 0.50), wing=0),
    "yagiz": dict(src="suv.glb", L=4.75, H=1.62, rules=[(r"^metal|pattern", None)], wheel="suv", rim="rim_dark", tail=("quad", 0.52), wing=0),
    "doruk": dict(src="c003/scene.gltf", L=4.62, H=1.27, rules=C003, wheel="cr", rim="rim_white", tail=("quad", 0.44), wing=2),
    "kivilcim": dict(src="cgvr/scene.gltf", L=4.50, H=1.18, rules=[(r"chrome.001", None), (r"Material.001", "light_rear"), (r"Material.002", "light_front")], wheel="cgvr", rim="rim_dark", tail=("center", 0.14), wing=0),
    "karayel": dict(src="gt.glb", L=4.70, H=1.19, rules=[(r"Material.010", "light_rear"), (r"Material.011", "light_brake"), (r"Material.007", "glass_dark"), (r"Material.009", "chrome"), (r"^metal|pattern|chrome", None)], wheel="ai050", rim="rim", tail=("none", 0.62), wing=0),
    "falkon": dict(src="c004/scene.gltf", L=4.52, H=1.16, rules=[(r"Material.006", "light_front"), (r"Material.00", None), (r"^metal|chrome|pattern", None)], wheel="ai049", rim="rim_gold", tail=("twin", 0.42), wing=1),
    "golge": dict(src="ai049/scene.gltf", L=4.62, H=1.15, rules=[(r"chrome", None)], wheel="ai049", rim="rim_dark", tail=("quad", 0.50), wing=0),
    "atmaca": dict(src="cr/scene.gltf", L=4.50, H=1.20, rules=[], wheel="c025", rim="rim_gold", tail=("twin", 0.46), wing=0),
    "yildirim": dict(src="c025/scene.gltf", L=4.62, H=1.10, rules=[], wheel="ai050", rim="rim", tail=("center", 0.17), wing=2),
    "zirve": dict(src="ai050/scene.gltf", L=4.65, H=1.13, rules=[], wheel="ai050", rim="rim_dark", tail=("center", 0.18), wing=0),
    "devriye": dict(src="gt.glb", L=4.75, H=1.24, rules=[(r"Material.010", "light_rear"), (r"Material.011", "light_brake"), (r"Material.007", "glass_dark"), (r"Material.009", "chrome"), (r"^metal|pattern|chrome", None)], wheel="cr", rim="rim_dark", tail=("none", 0.62), wing=0, cop=True),
}
WHEEL_SRC = {"cr": "cr/scene.gltf", "suv": "suv.glb", "cgvr": "cgvr/scene.gltf", "ai049": "ai049/scene.gltf", "ai050": "ai050/scene.gltf", "c025": "c025/scene.gltf"}
OPAQUE = ("golge", "yildirim", "kivilcim", "atmaca", "zirve")      # sources without a cabin
SHARE = {"paint": 0.54, "gloss": 0.16, "glass": 0.07, "glass_dark": 0.05, "black": 0.09, "chrome": 0.05, "mesh": 0.03, "accent": 0.05, "light_front": 0.03, "light_rear": 0.04, "light_brake": 0.04}
WHEELISH = r"rims|rubber|tire|chrome\.001|chrome$|WHEEL|wheel_|spoke"


def model_space(V):
    """source: nose +z, y up, x -> game modelling space: x right, y forward, z up"""
    return np.stack([-V[:, 0], V[:, 2], V[:, 1]], 1)


def smooth_normals(V, T):
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    N = np.zeros_like(V)
    for k in range(3):
        np.add.at(N, T[:, k], fn)
    return N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)


def fetch(path):
    out = []
    for p in load(os.path.join(SRC, path)):
        V = model_space(p["V"])
        N = model_space(p["N"]) if p["N"] is not None else smooth_normals(V, p["T"])
        out.append(dict(mat=p["mat"], node=p["node"], V=V, N=N, T=p["T"]))
    # metres: a few files are in centimetres
    big = np.median([np.abs(p["V"]).max() for p in out])
    if big > 20:
        for p in out:
            p["V"] = p["V"] / 100.0
    return [p for p in out if np.abs(p["V"]).max() < 8]


def join(parts):
    V, N, T, n = [], [], [], 0
    for p in parts:
        V.append(p["V"]); N.append(p["N"]); T.append(p["T"] + n); n += len(p["V"])
    return np.vstack(V), np.vstack(N), np.vstack(T)


def reduce(V, N, T, target):
    """quadric reduction; the shading normals come from the full model so that surfaces stay smooth"""
    used, inv = np.unique(T, return_inverse=True)
    V, N, T = V[used], N[used], inv.reshape(-1, 3)
    # orient triangles like their normals
    fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    flip = np.einsum("ij,ij->i", fn, N[T].sum(1)) < 0
    T[flip] = T[flip][:, ::-1]
    ok = np.linalg.norm(fn, axis=1) > 1e-12
    T = T[ok]
    me = bpy.data.meshes.new("m")
    me.from_pydata(V.tolist(), [], T.tolist())
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("m", me)
    bpy.context.scene.collection.objects.link(ob)
    n = len(me.polygons)
    if n > target:
        mod = ob.modifiers.new("d", "DECIMATE"); mod.ratio = target / n; mod.use_collapse_triangulate = True
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    m2 = ev.to_mesh(); m2.calc_loop_triangles()
    V2 = np.array([v.co[:] for v in m2.vertices]); T2 = np.array([t.vertices[:] for t in m2.loop_triangles])
    ev.to_mesh_clear(); bpy.data.objects.remove(ob); bpy.data.meshes.remove(me)
    tree = BVHTree.FromPolygons(V.tolist(), T.tolist())
    pv, pn = [], []
    cache = {}
    F = np.cross(V2[T2[:, 1]] - V2[T2[:, 0]], V2[T2[:, 2]] - V2[T2[:, 0]])
    F /= np.maximum(np.linalg.norm(F, axis=1, keepdims=True), 1e-12)
    for t, f in zip(T2, F):
        for i in t:
            best = None
            p = V2[i]
            near = cache.get(i)
            if near is None:
                near = tree.find_nearest_range(Vector(p), 0.012) or [tree.find_nearest(Vector(p))]
                near = sorted([q for q in near if q[2] is not None], key=lambda q: q[3])[:24]
                cache[i] = near
            for co, nn, idx, d in near:
                a, b, c = V[T[idx]]
                na, nb, nc = N[T[idx]]
                w = bary(np.array(co), a, b, c)
                nrm = na * w[0] + nb * w[1] + nc * w[2]
                l = np.linalg.norm(nrm)
                if l > 1e-6 and np.dot(nrm / l, f) > 0.55:
                    best = nrm / l
                    break
            pv.append(p); pn.append(f if best is None else best)
    return np.array(pv), np.array(pn)


def calm_normals(P, N, radius=0.028, same=0.93):
    """evens out small wobbles of the shading normals; real creases (more than about 20 degrees) stay sharp"""
    from scipy.spatial import cKDTree
    key = np.round(np.hstack([P * 5000, N * 200])).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1); p, n = P[first], N[first].copy()
    tree = cKDTree(p)
    for _ in range(2):
        out = np.empty_like(n)
        for a in range(0, len(p), 4000):
            d, i = tree.query(p[a:a + 4000], k=min(28, len(p)), distance_upper_bound=radius)
            ok = np.isfinite(d); i = np.where(ok, i, 0)
            q = n[i]; dot = np.einsum("ijk,ik->ij", q, n[a:a + 4000])
            w = np.where(ok & (dot > same), np.exp(-(np.where(ok, d, 0) / (radius * 0.5)) ** 2), 0.0)
            out[a:a + 4000] = np.einsum("ij,ijk->ik", w, q)
        n = out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
    return n[inv]


def bary(p, a, b, c):
    v0, v1, v2 = b - a, c - a, p - a
    d00, d01, d11, d20, d21 = v0 @ v0, v0 @ v1, v1 @ v1, v2 @ v0, v2 @ v1
    q = d00 * d11 - d01 * d01
    if abs(q) < 1e-18:
        return (1.0, 0.0, 0.0)
    v = (d11 * d20 - d01 * d21) / q; w = (d00 * d21 - d01 * d20) / q
    v = min(max(v, 0), 1); w = min(max(w, 0), 1 - v)
    return (1 - v - w, v, w)


def put(m, mat, pv, pn):
    m.prims.setdefault(mat, [[], [], []])
    P = m.prims[mat]; o = len(P[0])
    P[0].extend(pv); P[1].extend(pn)
    P[2].extend((o + i, o + i + 1, o + i + 2) for i in range(0, len(pv), 3))


def classify(cfg, mat):
    for pat, cl in cfg["rules"]:
        if re.search(pat, mat):
            return cl
    if re.search(DROP, mat):
        return None
    for pat, cl in COMMON:
        if re.search(pat, mat):
            return cl
    return "black"


def compact(V, N, T):
    """drops vertices that no triangle uses: the width of a wheel is measured from what is left"""
    used, inv = np.unique(T, return_inverse=True)
    return V[used], N[used], inv.reshape(-1, 3)


# ------------------------------------------------------------------------------------------- wheels
_wheels = {}


def wheel_source(key):
    """one clean wheel: axle at the origin, outer face to +x, unit radius"""
    if key in _wheels:
        return _wheels[key]
    P = fetch(WHEEL_SRC[key])
    ty = [p for p in P if re.search(r"rubber___tires|rubber_tires|wheel_nitto|WHEEL_Material.010|tir?re?_protector|tireProtector", p["mat"])]
    V, N, T = join(ty)
    c = V[(V[:, 0] > 0)]
    mid = (V[:, 1].min() + V[:, 1].max()) / 2
    c = c[c[:, 1] < mid]                                  # rear right wheel, never steered
    cen = (c.min(0) + c.max(0)) / 2; R = (c[:, 2].max() - c[:, 2].min()) / 2
    out = {}
    for p in P:
        m = p["mat"]
        if re.search(r"shadow", m) or not re.search(WHEELISH, m):
            continue
        d = p["V"] - cen
        inside = (np.hypot(d[:, 1], d[:, 2]) < R * 1.04) & (np.abs(d[:, 0]) < 0.30)
        t = p["T"][inside[p["T"]].all(1)]
        if len(t) == 0:
            continue
        if re.search(r"rubber|tire|nitto", m): k = "tyre"
        elif re.search(r"chrome|bolt|brakeDisk|brakedisk|metal", m): k = "chrome"
        elif re.search(r"Material.04", m): continue
        elif re.search(r"Material.010", m): k = "tyre"
        else: k = "rim"
        out.setdefault(k, []).append(dict(V=d / R, N=p["N"], T=t))
    _wheels[key] = {k: compact(*join(v)) for k, v in out.items()}
    return _wheels[key]


_red = {}


def wheel_mesh(key, side, R, W, rim, lod):
    src = wheel_source(key)
    m = Mesh()
    budget = {"rim": (5000, 700), "tyre": (1800, 260), "chrome": (900, 130)}
    width = np.ptp(np.vstack([v[0] for v in src.values()])[:, 0])
    for k, (V, N, T) in src.items():
        id_ = (key, k, lod)
        if id_ not in _red:
            _red[id_] = reduce(V, N, T, budget[k][lod])
        pv, pn = _red[id_]
        s = np.array([W / width, R, R])
        q = pv * s; n = pn / s
        if side < 0:
            q = q * [-1, 1, 1]; n = n * [-1, 1, 1]
            q = q.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3); n = n.reshape(-1, 3, 3)[:, ::-1].reshape(-1, 3)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        put(m, rim if k == "rim" else k, list(q), list(n))
    return m


# ------------------------------------------------------------------------------------------- dressing
def solid(m, mat, pts, faces, bevel=0.0):
    """closed solid from points and faces with an optional small bevel, flat plus soft edges"""
    bm = bmesh.new()
    vs = [bm.verts.new(p) for p in pts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", profile=0.6, clamp_overlap=True)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    pv, pn = [], []
    for f in bm.faces:
        for v in f.verts:
            n = v.normal if v.normal.dot(f.normal) > 0.8 else f.normal
            pv.append(np.array(v.co)); pn.append(np.array(n))
    bm.free()
    put(m, mat, pv, pn)


def slab(m, mat, outline, x0, x1, bevel=0.0):
    """outline in (y, z), pulled from x0 to x1"""
    n = len(outline)
    pts = [(x0, y, z) for y, z in outline] + [(x1, y, z) for y, z in outline]
    solid(m, mat, pts, [list(range(n)), list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], bevel)


def foil(m, mat, half, y, z, chord, thick, tilt, bevel_tip=0.0, crown=0.0, seg=10):
    """wing blade: cambered section pulled across the car, ends swept a little"""
    sec = []
    for i in range(9):
        u = i / 8; sec.append((0.5 - u, thick * (0.25 + 1.15 * math.sin(math.pi * min(u * 1.15, 1)) ** 0.8 * 0.75)))
    for i in range(7, 0, -1):
        u = i / 8; sec.append((0.5 - u, -thick * 0.35 * math.sin(math.pi * u)))
    rows = []
    for k in range(seg + 1):
        x = -half + 2 * half * k / seg; e = abs(x) / half
        rows.append([(x, y - 0.05 * e ** 3 + (a * math.cos(tilt) + b * math.sin(tilt)) * chord if False else y - 0.05 * e ** 3 + a * chord * math.cos(tilt) - b * math.sin(tilt), z + crown * (1 - e * e) + b * math.cos(tilt) - a * chord * math.sin(tilt)) for a, b in sec])
    n = len(sec); pts = [p for r in rows for p in r]
    faces = [[k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i] for k in range(seg) for i in range(n)]
    faces += [list(range(n)), [seg * n + i for i in range(n)]]
    solid(m, mat, pts, faces)


class Rays:
    def __init__(self, V, T):
        self.t = BVHTree.FromPolygons(V.tolist(), T.tolist())

    def hit(self, o, d):
        p = self.t.ray_cast(Vector(o), Vector(d))[0]
        return None if p is None else np.array(p)

    def rear(self, x, z):
        p = self.hit((x, -6, z), (0, 1, 0)); return None if p is None else p[1]

    def front(self, x, z):
        p = self.hit((x, 6, z), (0, -1, 0)); return None if p is None else p[1]

    def top(self, x, y):
        p = self.hit((x, y, 4), (0, 0, -1)); return None if p is None else p[2]


def letters(m, mat, text, x, y, z, h, face, depth=0.006, off=0.0):
    """raised lettering; face: 'rear' or -1/1 for the flanks"""
    cu = bpy.data.curves.new("t", "FONT"); cu.body = text; cu.font = bpy.data.fonts.load(os.path.join(ROOT, "assets/fonts/usr_condensed_600.ttf"), check_existing=True); cu.size = h * 1.4; cu.align_x = "CENTER"; cu.align_y = "CENTER"; cu.resolution_u = 2
    ob = bpy.data.objects.new("t", cu); bpy.context.scene.collection.objects.link(ob)
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); me.calc_loop_triangles()
    pv, pn = [], []
    for t in me.loop_triangles:
        tri = [me.vertices[i].co for i in t.vertices]
        q = []
        for p in tri:
            if face == "rear": q.append(np.array([x + p.x, y, z + p.y]))
            else: q.append((p.x, p.y))
        if face != "rear":
            q = [np.array([x(z + b, y + face * a), y + face * a, z + b]) for a, b in q]
            nn = np.array([face, 0, 0.0])
        else:
            nn = np.array([0, -1.0, 0])
        if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), nn) < 0: q = q[::-1]
        pv += q; pn += [nn] * 3
    bpy.data.objects.remove(ob)
    put(m, mat, pv, pn)


def dress(m, wings, ry, cfg, name, axles, lod):
    style, ex = cfg["tail"]
    low = 0.20 if name != "yagiz" else 0.42
    y0 = ry.rear(0.0, low + 0.14) or -2.2
    half = 0.62
    # rear diffuser: dark tray with fins, its lip a little behind the bumper
    lip = y0 - 0.012
    slab(m, "black", [(lip, low - 0.03), (lip, low + 0.045), (lip + 0.55, low - 0.05), (lip + 0.55, low - 0.10)], -half, half, 0.008 if lod == 0 else 0)
    for i in range(-2, 3):
        x = i * half / 2.6
        slab(m, "carbon", [(lip - 0.022, low - 0.062), (lip - 0.022, low + 0.030), (lip + 0.10, low + 0.03), (lip + 0.42, low - 0.10)], x - 0.006, x + 0.006, 0.002 if lod == 0 else 0)
    slab(m, "light_rear", [(lip - 0.010, low + 0.004), (lip - 0.010, low + 0.030), (lip + 0.03, low + 0.030), (lip + 0.03, low + 0.004)], -0.06, 0.06, 0.004 if lod == 0 else 0)
    # plate
    zp = low + 0.235
    yp = min(v for v in (ry.rear(-0.2, zp - 0.05), ry.rear(0.2, zp + 0.05), ry.rear(0, zp), ry.rear(0, zp - 0.05), y0) if v is not None)
    if name != "devriye":
        slab(m, "black", [(yp - 0.012, zp - 0.062), (yp - 0.012, zp + 0.062), (yp + 0.04, zp + 0.062), (yp + 0.04, zp - 0.062)], -0.235, 0.235, 0.006 if lod == 0 else 0)
        slab(m, "plate", [(yp - 0.016, zp - 0.05), (yp - 0.016, zp + 0.05), (yp, zp + 0.05), (yp, zp - 0.05)], -0.22, 0.22)
        if True:
            letters(m, "black", "USR 34", 0, yp - 0.0175, zp, 0.062, "rear")
    # pipes
    zx = low + (0.145 if style == "center" else 0.13)
    xs = {"twin": [ex], "quad": [ex - 0.062, ex + 0.062], "center": [ex * 0.55], "none": [ex]}[style]
    r = {"twin": 0.062, "quad": 0.048, "center": 0.055, "none": 0.0}[style]
    ye = min(v for v in (ry.rear(xs[-1], zx), y0) if v is not None)
    if r:
        seg = 18 if lod == 0 else 8
        for x in xs:
            for s in (-1, 1):
                ring(m, "chrome", s * x, ye - 0.022, zx, r, 0.16, seg)
                disc(m, "black", s * x, ye + 0.02, zx, r * 0.9, seg)
    # front splitter
    yf = ry.front(0.0, low) or ry.front(0.0, low + 0.12) or 2.2
    if name != "yagiz":
        rows = []
        for i in range(13):
            x = -0.86 + 1.72 * i / 12
            y = ry.front(x * 0.96, low + 0.02) or ry.front(x * 0.96, low + 0.10) or (yf - 0.35 * abs(x) ** 2)
            rows.append((x, y))
        pts = []
        z0 = low - 0.075
        for x, y in rows:
            pts += [(x, y + 0.045, z0), (x, y + 0.045, z0 + 0.018), (x, y - 0.30, z0 + 0.018), (x, y - 0.30, z0)]
        n = len(rows)
        faces = [[k * 4 + i, k * 4 + (i + 1) % 4, k * 4 + 4 + (i + 1) % 4, k * 4 + 4 + i] for k in range(n - 1) for i in range(4)] + [[0, 1, 2, 3], [n * 4 - 4 + i for i in range(4)]]
        solid(m, "carbon", pts, faces)
    # wings on the tail deck
    yd = (ry.rear(0.45, low + 0.5) or y0) + 0.20
    def deck(x, y): return ry.top(x, y) or 0.9
    zt = max(deck(0.45, yd), deck(0, yd))
    top_z = max(deck(0.0, yy) for yy in np.linspace(-1.2, 0.8, 9))
    if name == "yagiz":
        yd += 0.05
    # lip spoiler
    pts = []
    lw = 0.60 if name == "falkon" else 0.80
    xs_ = np.linspace(-lw, lw, 15)
    for x in xs_:
        z = deck(x, yd - 0.04); zb = deck(x, yd + 0.13)
        rise = 0.055 * (1 - (abs(x) / lw) ** 4 * 0.7)
        pts += [(x, yd + 0.13, zb - 0.01), (x, yd - 0.075, z + rise + 0.012), (x, yd - 0.085, z + rise - 0.006), (x, yd - 0.04, z - 0.03)]
    n = len(xs_)
    f = [[k * 4 + i, k * 4 + (i + 1) % 4, k * 4 + 4 + (i + 1) % 4, k * 4 + 4 + i] for k in range(n - 1) for i in range(4)] + [[0, 1, 2, 3], [n * 4 - 4 + i for i in range(4)]]
    order = {0: (None, "lip", "gt"), 1: ("lip", "low", "gt"), 2: ("low", "lip", "gt")}[cfg["wing"]]
    for slot, kind in enumerate(order):
        w = wings[slot]
        if kind == "lip":
            solid(w, "carbon", pts, f)
        elif kind in ("low", "gt"):
            h = 0.15 if kind == "low" else 0.30
            hw = 0.86 if kind == "low" else 0.92
            zz = zt + h
            foil(w, "carbon", hw, yd - 0.10, zz, 0.25 if kind == "low" else 0.31, 0.022, 0.13, crown=0.012, seg=10 if lod == 0 else 4)
            if kind == "gt":
                foil(w, "accent", hw - 0.02, yd - 0.285, zz + 0.045, 0.10, 0.012, 0.42, seg=8 if lod == 0 else 3)
            for s in (-1, 1):
                x = s * 0.44
                zb = deck(x, yd - 0.02) - 0.03
                slab(w, "black", [(yd + 0.09, zb), (yd - 0.06, zb), (yd - 0.17, zz - 0.004), (yd - 0.05, zz - 0.004)], x - 0.009, x + 0.009, 0.003 if lod == 0 else 0)
                slab(w, "carbon", [(yd + 0.05, zz - 0.012), (yd + 0.03, zz + 0.022), (yd - 0.24, zz + 0.062), (yd - 0.31, zz + 0.055), (yd - 0.28, zz - 0.045), (yd - 0.10, zz - 0.05)], s * hw - 0.007, s * hw + 0.007, 0.003 if lod == 0 else 0)
    return dict(ex=(xs[0], ye - 0.05, zx), low=low, deck=(yd, zt), top=top_z)


def ring(m, mat, x, y, z, r, l, seg):
    pv, pn = [], []
    prof = [(0.0, r * 0.90), (-0.006, r * 0.96), (0.0, r), (l, r), ]
    prof_in = [(0.0, r * 0.90), (0.05, r * 0.88)]
    for pr, sg in ((prof, 1), (prof_in, -1)):
        for i in range(len(pr) - 1):
            (y0, r0), (y1, r1) = pr[i], pr[i + 1]
            for k in range(seg):
                a, b = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg
                q = [np.array([x + math.cos(t) * rr, y + yy, z + math.sin(t) * rr]) for t, yy, rr in ((a, y0, r0), (b, y0, r0), (b, y1, r1), (a, y1, r1))]
                n = [np.array([math.cos(t) * sg, -0.0 if i else -0.7, math.sin(t) * sg]) for t in (a, b, b, a)]
                for t in ((0, 1, 2), (0, 2, 3)):
                    tri = [q[j] for j in t]; nn = [n[j] for j in t]
                    if np.dot(np.cross(tri[1] - tri[0], tri[2] - tri[0]), sum(nn)) < 0: tri, nn = tri[::-1], nn[::-1]
                    pv += tri; pn += nn
    put(m, mat, pv, pn)


def disc(m, mat, x, y, z, r, seg):
    pv, pn = [], []
    for k in range(seg):
        a, b = 2 * math.pi * k / seg, 2 * math.pi * (k + 1) / seg
        tri = [np.array([x, y, z]), np.array([x + math.cos(b) * r, y, z + math.sin(b) * r]), np.array([x + math.cos(a) * r, y, z + math.sin(a) * r])]
        if np.cross(tri[1] - tri[0], tri[2] - tri[0])[1] > 0: tri = tri[::-1]
        pv += tri; pn += [np.array([0, -1.0, 0])] * 3
    put(m, mat, pv, pn)


def rear_panel(m, z0, z1, w, slant):
    """gloss black lower half of the bumper with clean cut edges"""
    V, N, T = m.prims["paint"]
    bm = bmesh.new(); lay = bm.verts.layers.float_vector.new("n")
    keep = {"paint": ([], []), "glass_dark": ([], [])}
    for t in T:
        c = (V[t[0]] + V[t[1]] + V[t[2]]) / 3; f = np.cross(V[t[1]] - V[t[0]], V[t[2]] - V[t[0]]); f = f / max(np.linalg.norm(f), 1e-12)
        if f[1] < -0.45 and c[1] < -1.4 and c[2] < z1 + 0.35:
            vs = []
            for i in t:
                v = bm.verts.new(V[i]); v[lay] = Vector(N[i]); vs.append(v)
            bm.faces.new(vs)
        else:
            for i in t: keep["paint"][0].append(V[i]); keep["paint"][1].append(N[i])
    for co, no in (((0, 0, z0), (0, 0, 1)), ((0, 0, z1), (0, 0, 1)), ((w, 0, z1), (1, 0, slant)), ((-w, 0, z1), (-1, 0, slant))):
        bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=Vector(no).normalized(), dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    for f in bm.faces:
        c = f.calc_center_median()
        k = "glass_dark" if z0 < c.z < z1 and abs(c.x) < w + (z1 - c.z) * slant else "paint"
        for v in f.verts:
            n = np.array(v[lay]); l = np.linalg.norm(n)
            keep[k][0].append(np.array(v.co)); keep[k][1].append(n / l if l > 1e-6 else np.array(f.normal))
    bm.free(); del m.prims["paint"]
    for k, (a, b) in keep.items():
        if a: put(m, k, a, b)


def police(m, ry, lod):
    """light bar on the roof, push bar, white doors with lettering"""
    y = -0.05
    z = ry.top(0, y) + 0.012
    slab(m, "black", [(y + 0.12, z - 0.02), (y + 0.10, z + 0.03), (y - 0.10, z + 0.03), (y - 0.12, z - 0.02)], -0.52, 0.52, 0.006 if lod == 0 else 0)
    for s, mat in ((-1, "siren_red"), (1, "siren_blue")):
        a, b = sorted((s * 0.10, s * 0.53))
        slab(m, mat, [(y + 0.105, z + 0.03), (y + 0.075, z + 0.115), (y - 0.075, z + 0.115), (y - 0.105, z + 0.03)], a, b, 0.012 if lod == 0 else 0)
    slab(m, "livery", [(y + 0.10, z + 0.03), (y + 0.08, z + 0.10), (y - 0.08, z + 0.10), (y - 0.10, z + 0.03)], -0.095, 0.095, 0.008 if lod == 0 else 0)
    # push bar
    yf = ry.front(0, 0.5) + 0.02
    for s in (-1, 1):
        slab(m, "black", [(yf + 0.09, 0.22), (yf + 0.11, 0.66), (yf + 0.06, 0.68), (yf - 0.06, 0.62), (yf - 0.06, 0.24)], s * 0.30 - 0.018, s * 0.30 + 0.018, 0.004)
    for zz in (0.32, 0.58):
        slab(m, "black", [(yf + 0.085, zz - 0.02), (yf + 0.085, zz + 0.02), (yf + 0.05, zz + 0.02), (yf + 0.05, zz - 0.02)], -0.42, 0.42, 0.006)


def split_livery(m, box):
    """repaints the flank of the paint shell inside box (y0, y1, z0, z1) with clean cut edges"""
    V, N, T = m.prims["paint"]
    bm = bmesh.new()
    lay = bm.verts.layers.float_vector.new("n")
    for a, b, c in T:
        vs = []
        for i in (a, b, c):
            v = bm.verts.new(V[i]); v[lay] = Vector(N[i]); vs.append(v)
        bm.faces.new(vs)
    y0, y1, z0, z1, slant = box
    for co, no in (((0, y0, z0), (0, 1, -slant)), ((0, y1, z0), (0, 1, -slant)), ((0, 0, z0), (0, 0, 1)), ((0, 0, z1), (0, 0, 1))):
        geom = list(bm.verts) + list(bm.edges) + list(bm.faces)
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=Vector(no).normalized(), dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    A = {"paint": ([], []), "livery": ([], [])}
    for f in bm.faces:
        c = f.calc_center_median()
        k = "livery" if abs(c.x) > 0.55 and z0 < c.z < z1 and y0 + (c.z - z0) * slant < c.y < y1 + (c.z - z0) * slant and abs(f.normal.x) > 0.25 else "paint"
        for v in f.verts:
            n = np.array(v[lay]); l = np.linalg.norm(n)
            A[k][0].append(np.array(v.co)); A[k][1].append(n / l if l > 1e-6 else np.array(f.normal))
    bm.free()
    del m.prims["paint"]
    for k, (a, b) in A.items():
        if a: put(m, k, a, b)


# ------------------------------------------------------------------------------------------- what the eye can see
def _directions(n=46):
    k = np.arange(n) + 0.5; z = 1 - 2 * k / n; a = math.pi * (1 + 5 ** 0.5) * k
    d = np.stack([np.sqrt(1 - z * z) * np.cos(a), np.sqrt(1 - z * z) * np.sin(a), z], 1)
    return d[d[:, 2] > -0.55]


def cull_hidden(joined):
    """drops triangles that nobody can see from outside. The sources carry inner shells a millimetre under the skin;
    after the reduction these used to poke through as torn edges, and they ate half of the triangle budget."""
    solid_ = [k for k in joined if k != "glass"]
    V, _, T = join([dict(V=joined[k][0], N=joined[k][1], T=joined[k][2]) for k in solid_])
    tree = BVHTree.FromPolygons(V.tolist(), T.tolist())
    D = _directions()
    for k in list(joined):
        if k == "glass":
            continue
        V, N, T = joined[k]; P = V[T]; c = P.mean(1)
        n = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        n *= np.where(np.einsum("ij,ij->i", n, N[T].sum(1)) < 0, -1, 1)[:, None]
        w = n @ D.T
        seen = np.zeros(len(T), bool)
        for i in range(len(T)):
            o = Vector(c[i] + n[i] * 0.0006)
            for j in np.argsort(-w[i]):
                if w[i, j] < 0.05:
                    break
                if tree.ray_cast(o, Vector(D[j]), 9.0)[0] is None:
                    seen[i] = True
                    break
        # keep the neighbours too, so that no gap opens at the seams
        vis = np.zeros(len(V), bool); vis[T[seen]] = True
        keep = seen | vis[T].any(1)
        print("   hidden", k, len(T), "->", int(keep.sum()))
        if keep.any():
            joined[k] = (V, N, T[keep])
        else:
            del joined[k]


def led(m, cover, lod):
    """daytime running light inside a dark headlight cover: a thin glowing line that follows the glass"""
    V, T = cover
    ry = Rays(V, T); xm = np.abs(V[T][:, :, 0]).max(); z0, z1 = V[T][:, :, 2].min(), V[T][:, :, 2].max()
    n = 26 if lod == 0 else 8
    for s in (-1, 1):
        row = []
        for x in np.linspace(0.50, 0.93, n) * xm * s:
            hits = [(z, ry.front(x, z)) for z in np.linspace(z0, z1, 60)]
            hits = [h for h in hits if h[1] is not None]
            if not hits:
                continue
            za, zb = hits[0][0], hits[-1][0]
            z = za + (zb - za) * 0.60; h = min(0.011, (zb - za) * 0.22)
            ya, yb = ry.front(x, z - h), ry.front(x, z + h)
            if ya is not None and yb is not None:
                row.append((np.array([x, ya + 0.004, z - h]), np.array([x, yb + 0.004, z + h])))
        pv = []
        for (a, b), (c, d) in zip(row, row[1:]):
            if abs(a[1] - c[1]) > 0.12:
                continue
            for t in ((a, c, d), (a, d, b)):
                pv += t if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0 else t[::-1]
        if pv:
            put(m, "light_front", [np.array(p) for p in pv], [np.array([0, 1.0, 0])] * len(pv))


# ------------------------------------------------------------------------------------------- wheel arches
def clear_arches(joined, hubs):
    """no part of the body may stand inside a wheel, or it would cover the rim"""
    for k, (V, N, T) in list(joined.items()):
        bad = np.zeros(len(T), bool)
        for hx, hy, R, W in hubs:
            P = V[T]; c = P.mean(1)
            d = np.hypot(c[:, 1] - hy, c[:, 2] - R)
            far = np.hypot(P[:, :, 1] - hy, P[:, :, 2] - R).max(1)
            inner = np.abs(c[:, 0]) > abs(hx) - W * 0.62
            side = c[:, 0] * hx > 0
            # paint only when it is wholly behind the tyre outline: a skirt over the wheel is part of the design
            # ledges at the foot of the arch mirror the sky and shine like scraps beside the tyre
            fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]); fn /= np.maximum(np.linalg.norm(fn, axis=1, keepdims=True), 1e-12)
            if k in ("gloss", "glass_dark"):
                bad |= side & inner & (np.abs(fn[:, 2]) > 0.45) & (c[:, 2] < 0.26) & (d < R * 1.42)
            bad |= side & inner & ((far < R * 1.0) if k == "paint" else ((d < R * 1.05) | ((d < R * 1.18) & (c[:, 2] < 0.17) & (k in ("gloss", "glass_dark")))))
        if bad.any():
            print("   arch", k, int(bad.sum()))
            joined[k] = (V, N, T[~bad])


def arch_liner(m, ry, hx, hy, R, W, lod):
    """dark housing round the tyre, so nothing behind it shows through"""
    s = np.sign(hx); seg = 28 if lod == 0 else 10
    r = R * 1.10; inn = abs(hx) - W * 0.5 - 0.09
    rim = []
    for k in range(seg + 1):
        a = math.pi * (-0.06 + 1.12 * k / seg)
        y, z = hy + math.cos(a) * r, max(R + math.sin(a) * r, 0.14)
        h = ry.hit((s * 3, y, z), (-s, 0, 0))
        out = min(abs(h[0]) - 0.035 if h is not None and h[0] * s > 0 else inn, abs(hx) + W * 0.5)
        rim.append((y, z, max(out, inn)))
    pv, pn = [], []
    def tri(p, n):
        p = [np.array(q, float) for q in p]; n = np.array(n, float); n /= np.linalg.norm(n)
        if np.cross(p[1] - p[0], p[2] - p[0]) @ n < 0: p = p[::-1]
        pv.extend(p); pn.extend([n] * 3)
    for (y0, z0, o0), (y1, z1, o1) in zip(rim, rim[1:]):
        n = (0, hy - (y0 + y1) / 2, R - (z0 + z1) / 2)
        A, B, C, D = (s * inn, y0, z0), (s * inn, y1, z1), (s * o1, y1, z1), (s * o0, y0, z0)
        if o0 > inn or o1 > inn:
            tri((A, B, C), n); tri((A, C, D), n)
        tri((A, B, (s * inn, hy, R * 0.6)), (s, 0, 0))
    put(m, "black", pv, pn)


# ------------------------------------------------------------------------------------------- one car
_seen = {}
LED = ("poyraz", "kivilcim", "atmaca", "yildirim")


def build(name, lod, budget):
    cfg = CARS[name]
    P = fetch(cfg["src"])
    # axles from the tyres
    ty = [p for p in P if re.search(r"rubber___tires|rubber_tires|nitto|tireProtector|tire_protector|^Material.00[23]$|WHEEL_Material.001", p["mat"]) and p["V"][:, 2].min() < 0.15]
    V = np.vstack([p["V"] for p in ty])
    ym = (V[:, 1].min() + V[:, 1].max()) / 2
    ax = []
    for q in (V[V[:, 1] > ym], V[V[:, 1] < ym]):
        ax.append(((q[:, 1].min() + q[:, 1].max()) / 2, (q[:, 2].max() - q[:, 2].min()) / 2, np.abs(q[:, 0]).max()))
    groups = {}
    for p in P:
        cl = classify(cfg, p["mat"])
        if cl is None or re.search(r"rim_|tire_|wheel|brakes_|Wheel|Mesh[567]\.|nut\.", p["node"].split("/")[0]):
            continue
        if re.search(r"SW_|seats_|Text", p["node"]):
            continue
        if cl == "glass" and name in OPAQUE:
            cl = "glass_dark"
        if re.search("blocker", p["mat"]):          # backing sheets: keep them safely under the thinner skin
            c = (p["V"].min(0) + p["V"].max(0)) / 2
            p["V"] = (p["V"] - c) * [0.975, 0.985, 0.97] + c
        groups.setdefault(cl, []).append(p)
    A = np.vstack([p["V"] for g in groups.values() for p in g])
    y0, y1 = A[:, 1].min(), A[:, 1].max(); zt = A[:, 2].max()
    sy = cfg["L"] / (y1 - y0); sz = cfg["H"] / zt
    w = 2 * np.abs(np.vstack([p["V"] for p in groups["paint"]])[:, 0]).max()
    sx = min(max(sy, 1.96 / w), 2.10 / w)
    mid = (ax[0][0] + ax[1][0]) / 2
    S = np.array([sx, sy, sz])
    def place(V): return (V - [0, mid, 0]) * S
    for g in groups.values():
        for p in g:
            p["V"] = place(p["V"]); n = p["N"] / S; p["N"] = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    joined = {k: join(g) for k, g in groups.items()}
    cover = [p for g in groups.values() for p in g if re.search(r"headlight_?[cC]over", p["mat"])]
    if cover:
        cover = (lambda q: (q[0], q[2]))(join(cover))
    if name == "atmaca":                              # arch liners reach over the wings
        V, N, T = joined["black"]; c = V[T].mean(1)
        joined["black"] = (V, N, T[~((c[:, 2] > 0.58) & (np.abs(c[:, 0]) > 0.55))])
    hubs = []
    for s in (-1, 1):
        for ai in (0, 1):
            y, R, hx = ax[ai]; W = 0.29 if ai == 0 else 0.33
            hubs.append((s * (min(hx * sx, 1.02) - W / 2), (y - mid) * sy, R * min(sy, sz), W))
    clear_arches(joined, hubs)
    if name not in _seen:
        cull_hidden(joined)
        _seen[name] = joined
    joined = dict(_seen[name])
    allV, _, allT = join([dict(V=v[0], N=v[1], T=v[2]) for k, v in joined.items()])
    ry = Rays(allV, allT)
    m = Mesh()
    have = {k: len(v[2]) for k, v in joined.items()}
    left, share = budget, {k: SHARE.get(k, 0.05) for k in have}
    target = {}
    for k in sorted(have, key=lambda k: have[k] / share[k]):     # small groups first, what they leave goes to the others
        t = min(have[k], int(left * share[k] / sum(share[j] for j in have if j not in target)))
        if k != "paint":
            t = min(t, int(budget * share[k] * 1.6))       # what small groups leave over belongs to the paint
        target[k] = t; left -= t
    for k, (V, N, T) in joined.items():
        pv, pn = reduce(V, N, T, target[k])
        if k in ("paint", "gloss", "glass", "glass_dark", "accent"):
            pn = calm_normals(pv, pn, 0.028 if lod == 0 else 0.06)
        put(m, {"gloss": "glass_dark"}.get(k, k), list(pv), list(pn))
    if name in LED:
        led(m, cover, lod)
    for h in hubs:
        arch_liner(m, ry, *h, lod)
    # closed under-tray: keeps the light out of the shadow and hides the empty inside
    zf = 0.17 if name != "yagiz" else 0.34
    yb, yf_ = allV[:, 1].min() + 0.28, allV[:, 1].max() - 0.30
    r0, r1 = max(h[2] for h in hubs) * 1.14, hubs[0][1]
    for y0_, y1_, hw in ((yb, yf_, 0.55), (hubs[1][1] + r0, r1 - r0, 0.84)):
        slab(m, "black", [(y0_, zf), (y0_, zf + 0.03), (y1_, zf + 0.03), (y1_, zf)], -hw, hw)
    wings = [Mesh(), Mesh(), Mesh()]
    info = dress(m, wings, ry, cfg, name, ax, lod)
    band = {"poyraz": (0.20, 0.56, 0.52, 0.5), "doruk": (0.20, 0.58, 0.60, 0.35), "karayel": (0.24, 0.55, 0.58, 0.6), "devriye": (0.24, 0.55, 0.58, 0.6), "falkon": (0.24, 0.60, 0.50, 0.8),
            "golge": (0.20, 0.60, 0.58, 0.7), "atmaca": (0.20, 0.62, 0.55, 0.6), "yildirim": (0.18, 0.62, 0.62, 0.55), "kivilcim": (0.18, 0.52, 0.55, 0.5)}.get(name)
    if band:
        rear_panel(m, *band)
    if cfg.get("cop"):
        split_livery(m, (-0.72, 0.80, 0.05, 0.86, -0.22))
        police(m, ry, lod)
        side = {s: (lambda s: lambda z, y: (lambda h: s * 1.0 if h is None else h[0] + s * 0.004)(ry.hit((s * 3, y, z), (-s, 0, 0))))(s) for s in (-1, 1)}
        for s in (-1, 1):
            letters(m, "paint", "POLİS", side[s], -0.05, 0.56, 0.34, s)
    nodes = [("body", m, (0, 0, 0))] + [("wing%d" % i, w if w.tri_count() else None, (0, 0, 0)) for i, w in enumerate(wings)]
    for n, sd, ai in (("fl", -1, 0), ("fr", 1, 0), ("rl", -1, 1), ("rr", 1, 1)):
        y, R, hx = ax[ai]
        y = (y - mid) * sy; R = R * min(sy, sz); W = 0.29 if ai == 0 else 0.33
        hub = min(hx * sx, 1.02) - W / 2
        nodes.append(("wheel_" + n, wheel_mesh(cfg["wheel"], sd, R, W, cfg["rim"], lod), (sd * hub, y, R)))
        nodes.append(("caliper_" + n, caliper(lod, sd, R, W, y > 0), (sd * hub, y, R)))
    ex, ey, ez = info["ex"]
    zl = 0.60 if name != "yagiz" else 0.95
    yl = (ry.front(0.62, zl) or 1.9) - 0.05
    sy_ = 0.18; roof = ry.top(0.36, -sy_ - 0.1) or 1.1
    nodes += [("seat", None, (-0.36, -sy_, roof - 0.84)), ("ex_0", None, (-ex, ey, ez)), ("ex_1", None, (ex, ey, ez)),
              ("lamp_l", None, (-0.62, yl, zl)), ("lamp_r", None, (0.62, yl, zl)), ("hood", None, (0.0, ax[0][0] - mid + 0.1, (ry.top(0, ax[0][0] - mid) or 0.8) + 0.05))]
    print(name, lod, "scale", S.round(2), "tris", m.tri_count(), {k: len(v[2]) for k, v in m.prims.items()}, "axles", [round((a[0] - mid) * sy, 2) for a in ax], "wheel", nodes[4][1].tri_count(), flush=True)
    return nodes


if __name__ == "__main__":
    import carlib
    carlib.MATS["gloss"] = ((0.008, 0.009, 0.011), 0.3, 0.12, None)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in sys.argv[2:] or CARS:
        for lod, suf, bud in ((0, "", 104000), (1, "_lod1", 8500)):
            _nodes = build(name, lod, bud)
            write_glb(os.path.join(OUT, name + suf + ".glb"), _nodes)
