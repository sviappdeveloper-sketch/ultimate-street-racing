"""Builds the high detail player car (Falkora GT) from the Khronos "Car Concept" model (CC BY 4.0, see CREDITS.md).
  python tools/car_hero.py <car concept .glb>
Logos, the wipers, the steering emblem and the original plate are left out; tail bar, plate, exhausts, diffuser,
louvres and wing are our own. Output: assets/cars/falkon.glb + assets/cars/hd/*.webp|png
Surfaces: paint, glass, light_*, hd_trim (vertex colour = albedo, alpha = roughness, UV = metal/grain, UV2 = AO),
hd_side / hd_tread / hd_disc / hd_plate (UV = texture)."""
import io, json, os, struct, sys
import numpy as np
import meshoptimizer as mo
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets/cars")
HD = os.path.join(OUT, "hd")
CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

d = open(sys.argv[1], "rb").read()
jl = struct.unpack("<I", d[12:16])[0]
J = json.loads(d[20:20 + jl]); B = d[28 + jl:]

def acc(i):
    a = J["accessors"][i]; bv = J["bufferViews"][a["bufferView"]]
    t = CT[a["componentType"]]; n = NC[a["type"]]
    o = bv.get("byteOffset", 0) + a.get("byteOffset", 0); st = bv.get("byteStride", 0) or np.dtype(t).itemsize * n
    raw = np.frombuffer(B, np.uint8, count=st * (a["count"] - 1) + np.dtype(t).itemsize * n, offset=o)
    r = np.lib.stride_tricks.as_strided(raw, (a["count"], np.dtype(t).itemsize * n), (st, 1)).copy()
    v = r.view(t).reshape(a["count"], n)
    if a.get("normalized"): v = v / float(np.iinfo(t).max)
    return v

def image(i):
    bv = J["bufferViews"][J["images"][J["textures"][i]["source"]]["bufferView"]]
    return Image.open(io.BytesIO(B[bv.get("byteOffset", 0):][:bv["byteLength"]]))

def mat4(n):
    if "matrix" in n: return np.array(n["matrix"], float).reshape(4, 4).T
    M = np.eye(4)
    x, y, z, w = n.get("rotation", [0, 0, 0, 1]); q = np.array([x, y, z, w]) / np.linalg.norm([x, y, z, w]); x, y, z, w = q
    R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    M[:3, :3] = R * np.array(n.get("scale", [1, 1, 1])); M[:3, 3] = n.get("translation", [0, 0, 0])
    return M

class Part:
    __slots__ = "name mat V N U A T".split()

parts = []
def walk(i, M, path):
    n = J["nodes"][i]; M = M @ mat4(n); path = path + "/" + str(n.get("name") or "")
    if "mesh" in n:
        for p in J["meshes"][n["mesh"]]["primitives"]:
            q = Part(); at = p["attributes"]; q.name = path; q.mat = J["materials"][p["material"]].get("name") or "Black" if "material" in p else "Black"
            V = acc(at["POSITION"]).astype(float); N = acc(at["NORMAL"]).astype(float)
            q.V = V @ M[:3, :3].T + M[:3, 3]; q.N = N @ np.linalg.inv(M[:3, :3]); q.N /= np.maximum(np.linalg.norm(q.N, axis=1, keepdims=True), 1e-9)
            q.U = acc(at["TEXCOORD_0"]).astype(float) if "TEXCOORD_0" in at else np.zeros((len(V), 2))
            q.A = acc(at["TEXCOORD_1"]).astype(float) if "TEXCOORD_1" in at else np.full((len(V), 2), -1.0)
            q.T = acc(p["indices"]).reshape(-1, 3).astype(np.int64)
            parts.append(q)
    for c in n.get("children", []): walk(c, M, path)
for r in J["scenes"][J.get("scene", 0)]["nodes"]: walk(r, np.eye(4), "")
A = np.vstack([p.V for p in parts]); print("source box", A.min(0).round(3), A.max(0).round(3))
up = 1 if (A.max(0) - A.min(0)).argmin() == 1 else 2
if up == 2:                     # z up, nose at -y  ->  y up, nose at -z
    for p in parts:
        p.V = np.stack([-p.V[:, 0], p.V[:, 2], p.V[:, 1]], 1); p.N = np.stack([-p.N[:, 0], p.N[:, 2], p.N[:, 1]], 1)
else:
    flip = np.vstack([p.V for p in parts if "BodyHeadlights" in p.name])[:, 2].mean() > 0
    if flip:
        for p in parts: p.V = p.V * [-1, 1, -1]; p.N = p.N * [-1, 1, -1]
wheels = {}
for s, w in (("L", "l"), ("R", "r")):
    for e, k in (("Front", "f"), ("Rear", "r")):
        wheels[k + w] = [p for p in parts if "Wheel%s%s" % (e, s) in p.name]
hub = {}
for k, ps in wheels.items():
    V = np.vstack([p.V for p in ps if p.mat.startswith("Tire")]); hub[k] = (V.min(0) + V.max(0)) / 2; print(k, hub[k].round(3), (V.max(0) - V.min(0)).round(3))
for k in ("fl", "fr"):              # the source has its front wheels turned
    V = np.vstack([p.V for p in wheels[k] if p.mat.startswith("Tire")]) - hub[k]
    rot = lambda a: np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    best = min(np.radians(np.arange(-45, 45.1, .25)), key=lambda a: np.ptp((V @ rot(a).T)[:, 0]))
    print(k, "steer", np.degrees(best), np.ptp((V @ rot(best).T)[:, 0]))
    for p in wheels[k]: p.V = (p.V - hub[k]) @ rot(best).T + hub[k]; p.N = p.N @ rot(best).T
mid = (hub["fl"][2] + hub["rl"][2]) / 2
ground = min(np.vstack([p.V for p in ps])[:, 1].min() for ps in wheels.values())
SHIFT = np.array([0, -ground, -mid])
for p in parts: p.V = p.V + SHIFT
for k in hub: hub[k] = hub[k] + SHIFT

# ---- materials: colour (linear), roughness, metal, grain
TRIM = {"Mechanical": ((.03, .03, .032), .55, .5, 0), "Black": ((.012, .012, .013), .55, 0, 0), "Interior 1": ((.02, .02, .022), .55, 0, 1), "Interior 2": ((.03, .03, .033), .6, 0, 1),
        "Interior 3 Carmine": ((.30, .012, .008), .5, 0, 1), "Panel Sides": ((.02, .02, .022), .5, 0, 0), "Floormat": ((.01, .01, .01), .9, 0, 1), "Hardware": ((.30, .30, .31), .4, 1, 0),
        "Dashboard": ((.02, .012, .004), .4, 0, 0), "Mirror": ((.7, .72, .75), .04, 1, 0), "Rim2": ((.62, .63, .66), .22, 1, 0), "Rim1": ((.17, .175, .19), .24, 1, 0),
        "Brake": ((.62, .30, .0), .25, 0, 0), "Paint 2 Carmine": ((.010, .010, .012), .16, 0, 0)}
KEY = {"Glass": "glass", "Paint 1 Carmine": "paint", "Signallight": "light_amber", "Brakelight": "light_rear", "Headlight": "light_front", "Tireside": "hd_side", "Tiretread": "hd_tread", "Disc": "hd_disc"}
DROP = ("Emblem", "License Plate", "Pedal", "Engine")

class Mesh:
    def __init__(s): s.g = {}
    def add(s, key, V, N, U, A, C, T):
        s.g.setdefault(key, []).append((np.asarray(V, float), np.asarray(N, float), np.asarray(U, float), np.asarray(A, float), C, np.asarray(T, np.int64)))
    def tris(s): return {k: sum(len(x[5]) for x in v) for k, v in s.g.items()}

def simplify(V, N, U, T, ratio, err):
    if ratio >= 1: return T
    ix = T.reshape(-1).astype(np.uint32); out = np.zeros(len(ix), np.uint32); P = V.astype(np.float32).copy(order="C")
    e = np.zeros(1, np.float32)
    n = mo.simplify(out, ix, P, target_index_count=int(len(ix) * ratio) // 3 * 3, target_error=err, result_error=e)
    return out[:n].reshape(-1, 3).astype(np.int64)

INSIDE = set()
def put(m, p, off, ratio=1.0, err=0.01, key=None, trim=None):
    key = key or KEY.get(p.mat, "hd_trim")
    inside = "Interior" in p.name
    T = simplify(p.V, p.N, p.U, p.T, ratio, err)
    if key == "hd_trim":
        c, r, me, g = trim or TRIM[p.mat]
        m.add(key, p.V - off, p.N, np.tile([me, g], (len(p.V), 1)), p.A, (c, r), T)
        if inside: INSIDE.add((key, len(m.g[key]) - 1))
    else:
        m.add(key, p.V - off, p.N, p.U, p.A, None, T)

body = Mesh()
RATIO = [("Wipers", 0.10, .02), ("InteriorSeatsFrame", 0.2, .03), ("InteriorCage", 0.4, .02), ("Steering", 0.35, .03), ("HoodInterior", 0.3, .02), ("InteriorDoor", 0.4, .02), ("InteriorSeats", 0.5, .02), ("Interior", .5, .02), ("BodyPanelsColor2", .6, .003), ("BodyRearPanels", .75, .002), ("BodyHoodTop", .6, .003), ("BodyHood", .75, .002), ("BodyPillars", .7, .002), ("Handle", .5, .02), ("Windshield", .6, .003), ("BodyWindow", .6, .003), ("BodyRearwindow", .6, .003), ("Taillights", .5, .01)]
for p in parts:
    if any("/Wheel" in q for q in ("/" + p.name.split("/")[-1], p.name)) and any(p in w for w in wheels.values()): continue
    if any(x in p.name for x in DROP): continue
    ra, er = 1.0, .01
    for k, a, b in RATIO:
        if k in p.name: ra, er = a, b; break
    key = None
    if p.mat == "Paint 2 Carmine" and any(k in p.name for k in ("Roof", "Mirror", "Handle")): key = "paint" if "Roof" in p.name else None
    put(body, p, np.zeros(3), ra, er, key)

W = {}
for k, ps in wheels.items():
    w, c = Mesh(), Mesh()
    for p in ps:
        if p.mat == "Brake": put(c, p, hub[k], 0.4, .01)
        else: put(w, p, hub[k], 0.45 if p.mat == "Rim1" else (.6 if p.mat == "Rim2" else 1.0), .006)
    W[k] = (w, c)

# ---- our own parts
def box(m, c, s, col, r=.4, me=0., rot=None):
    c = np.array(c, float); s = np.array(s, float) / 2; V, N, T = [], [], []
    for ax in range(3):
        for sg in (-1, 1):
            n = np.zeros(3); n[ax] = sg; u = np.roll(n, 1) * sg; v = np.cross(n, u); b = len(V)
            for a_, b_ in ((-1, -1), (1, -1), (1, 1), (-1, 1)): V.append((n + a_ * u + b_ * v) * s); N.append(n)
            T += [[b, b + 1, b + 2], [b, b + 2, b + 3]]
    V, N = np.array(V), np.array(N)
    if rot is not None: V = V @ rot.T; N = N @ rot.T
    T = np.array(T)[:, ::1]
    m.add("hd_trim", V + c, N, np.tile([me, 0], (len(V), 1)), np.full((len(V), 2), -1.), (col, r), T)

def tube(m, c, r0, r1, z0, z1, seg, col, r=.2, me=1.):
    """exhaust tip: outer wall, rolled lip, inner wall and a dark bottom, axis z"""
    prof = [(r1, z0, 0, 1), (r1, z1 - .01, 1, .2), (r1 - .003, z1 - .003, .6, .8), ((r0 + r1) / 2, z1, 0, 1), (r0 + .003, z1 - .003, -.6, .8), (r0, z1 - .01, -1, .2), (r0, z0 + .02, -1, 0)]
    V, N, T = [], [], []
    a = np.linspace(0, 2 * np.pi, seg + 1)
    for (rr, z, nr, nz) in prof:
        for x in a: V.append([np.cos(x) * rr, np.sin(x) * rr, z]); N.append([np.cos(x) * (nr or (1 if rr == r1 and nz == 1 and z == z0 else 0)), np.sin(x) * nr, nz if nr else (1 if z != z0 else 0)])
    for i in range(len(prof) - 1):
        for k in range(seg):
            p, q = i * (seg + 1) + k, (i + 1) * (seg + 1) + k
            T += [[p, p + 1, q + 1], [p, q + 1, q]]
    N = np.array(N, float); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    m.add("hd_trim", np.array(V) + c, N, np.tile([me, 0], (len(V), 1)), np.full((len(V), 2), -1.), (col, r), T)
    b = len(a); D = np.array([[np.cos(x) * r0, np.sin(x) * r0, z0 + .02] for x in a] + [[0, 0, z0 + .02]])
    m.add("hd_trim", D + c, np.tile([0, 0, 1.], (len(D), 1)), np.tile([0, 0], (len(D), 1)), np.full((len(D), 2), -1.), ((.002, .002, .002), .9), [[k, k + 1, b] for k in range(seg)])

if os.path.exists(os.path.join(os.path.dirname(os.path.abspath(__file__)), "car_hero_parts.py")):
    exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "car_hero_parts.py")).read())

# ---- write
def write(path, nodes):
    bin_ = bytearray(); views, accs, meshes, gn, mats = [], [], [], [], []
    def view(a, t):
        while len(bin_) % 4: bin_.append(0)
        views.append({"buffer": 0, "byteOffset": len(bin_), "byteLength": a.nbytes, "target": t}); bin_.extend(a.tobytes()); return len(views) - 1
    def ac(a, t, ty, tg=34962, nm=False, mm=False):
        x = {"bufferView": view(a, tg), "componentType": t, "count": len(a), "type": ty}
        if nm: x["normalized"] = True
        if mm: x["min"] = a.min(0).tolist(); x["max"] = a.max(0).tolist()
        accs.append(x); return len(accs) - 1
    for name, m, tr in nodes:
        n = {"name": name, "translation": [float(x) for x in tr]}
        if m is not None and m.g:
            prims = []
            for key, gs in m.g.items():
                b = 0; Vs, Ns, Us, As, Cs, Ts = [], [], [], [], [], []
                for V, N, U, A_, C, T in gs:
                    Vs.append(V); Ns.append(N); Us.append(U); As.append(A_); Ts.append(T + b); b += len(V)
                    c = np.array([*(np.sqrt(C[0])), C[1]]) if C else np.ones(4)
                    Cs.append(np.tile(np.round(c * 255), (len(V), 1)))
                V, N, U, A_, C, T = [np.vstack(x) for x in (Vs, Ns, Us, As, Cs, Ts)]
                key_ = np.round(np.hstack([V * 5000, N * 100, U * 4000, A_ * 4000, C])).astype(np.int64)
                _, first, inv = np.unique(key_, axis=0, return_index=True, return_inverse=True); inv = inv.reshape(-1)
                T = inv[T]; T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 0] != T[:, 2])]
                us, T2 = np.unique(T, return_inverse=True); sel = first[us]; T = T2.reshape(-1, 3).astype(np.uint32)
                T = np.ascontiguousarray(T)
                at = {"POSITION": ac(V[sel].astype(np.float32), 5126, "VEC3", mm=True), "NORMAL": ac(N[sel].astype(np.float32), 5126, "VEC3")}
                if key.startswith("hd_"): at["TEXCOORD_0"] = ac(U[sel].astype(np.float32), 5126, "VEC2"); at["TEXCOORD_1"] = ac(A_[sel].astype(np.float32), 5126, "VEC2")
                if key == "hd_trim": at["COLOR_0"] = ac(C[sel].astype(np.uint8), 5121, "VEC4", nm=True)
                if key not in mats: mats.append(key)
                prims.append({"attributes": at, "indices": ac(T.reshape(-1), 5125, "SCALAR", 34963), "material": mats.index(key)})
            meshes.append({"name": name, "primitives": prims}); n["mesh"] = len(meshes) - 1
        gn.append(n)
    js = {"asset": {"version": "2.0", "generator": "car_hero.py", "copyright": "Car Concept (c) 2024 Darmstadt Graphics Group GmbH, model and textures Eric Chadwick, CC BY 4.0, based on Unity Fan's CC0 Free Concept Car 004; modified"},
          "scene": 0, "scenes": [{"nodes": list(range(len(gn)))}], "nodes": gn, "meshes": meshes, "materials": [{"name": k, "doubleSided": False} for k in mats], "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": len(bin_)}]}
    s = json.dumps(js, separators=(",", ":")).encode(); s += b" " * (-len(s) % 4); bin_ += b"\0" * (-len(bin_) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(s) + len(bin_))); f.write(struct.pack("<II", len(s), 0x4E4F534A) + s); f.write(struct.pack("<II", len(bin_), 0x004E4942) + bytes(bin_))

nodes = [("body", body, (0, 0, 0))] + [("wing%d" % i, globals().get("WINGS", [None] * 3)[i], (0, 0, 0)) for i in range(3)]
for k in ("fl", "fr", "rl", "rr"):
    nodes += [("wheel_" + k, W[k][0], hub[k]), ("caliper_" + k, W[k][1], hub[k])]
allV = np.vstack([p.V for p in parts]); print("box", allV.min(0).round(3), allV.max(0).round(3))
seat = globals().get("SEAT", (-0.36, 0.30, 0.15))
ex = globals().get("EX", [(-.3, .3, 2.2), (.3, .3, 2.2)])
hl = np.vstack([p.V for p in parts if "BodyHeadlights" in p.name]); hx = np.abs(hl[:, 0]).mean()
nodes += [("seat", None, seat), ("ex_0", None, ex[0]), ("ex_1", None, ex[1]), ("lamp_l", None, (-hx, hl[:, 1].mean(), hl[:, 2].min())), ("lamp_r", None, (hx, hl[:, 1].mean(), hl[:, 2].min())), ("hood", None, (0, .8, hub["fl"][2]))]
write(os.path.join(OUT, "falkon.glb"), nodes)
# rivals: the same car without its interior, about 14 000 triangles
def light(m, keep, inside=False):
    o = Mesh()
    for key, gs in m.g.items():
        for i, (V, N, U, A_, C, T) in enumerate(gs):
            if inside and (key, i) in INSIDE: continue
            if len(T) > 150: T = simplify(V, N, U, T, keep, .012 if key == "paint" else .03)
            if len(T): o.add({"glass": "glass_dark", "light_brake": "light_brake"}.get(key, key), V, N, U, A_, C, T)
    return o
nl = []
for name, m, tr in nodes:
    if m is not None: m = light(m, .17 if name == "body" else (.10 if name[:5] == "wheel" else .12), name == "body")
    nl.append((name, m, tr))
write(os.path.join(OUT, "falkon_lod1.glb"), nl); print("lod1", nl[0][1].tris(), nl[4][1].tris())
print("tris body", body.tris(), "wheel", W["fl"][0].tris(), W["fl"][1].tris(), os.path.getsize(os.path.join(OUT, "falkon.glb")) // 1024, "KB")
os.makedirs(HD, exist_ok=True)
image(2).convert("RGB").getchannel(0).resize((512, 512), Image.LANCZOS).save(os.path.join(HD, "ao.webp"), quality=88)
# the source has sponsor logos on the tyre: painted over with plain rubber, our own small lettering instead
_sd = image(11).convert("RGB"); _a = np.asarray(_sd, float); _bg = np.median(_a.reshape(-1, 3), 0); _lg = np.abs(_a - _bg).max(2) > 14
_im = Image.new("RGB", (1024, 1024), tuple(int(v) for v in _bg)); _d = ImageDraw.Draw(_im); _f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 46)
for _x, _y in ((26, 512), (998, 512)):
    _t = Image.new("RGB", (220, 50), tuple(int(v) for v in _bg)); ImageDraw.Draw(_t).text((110, 25), "USR SPORT", font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 34), fill=(176, 176, 174), anchor="mm"); _t = _t.rotate(90, expand=True); _im.paste(_t, (_x - 25, _y - 110))
_im.resize((512, 512), Image.LANCZOS).save(os.path.join(HD, "tyre_side.webp"), quality=90)
_n = np.asarray(image(12).convert("RGB")).copy(); from scipy import ndimage as _nd
_m = _nd.binary_dilation(_lg, iterations=14); _n[_m] = np.roll(_n, 300, 0)[_m]; Image.fromarray(_n).resize((512, 512), Image.LANCZOS).save(os.path.join(HD, "tyre_side_n.png"))
image(13).convert("RGB").resize((512, 512) if image(13).size[0] > 512 else image(13).size).save(os.path.join(HD, "tyre_tread_n.png"))
image(9).convert("RGB").save(os.path.join(HD, "disc.webp"), quality=90)
for i in (2, 9, 11, 12, 13): print(i, image(i).size, image(i).mode)
