"""Wheels (stock designs and the four after-market rims) and the helmeted driver."""
import math
import numpy as np
from carlib import *


def V(x, y, z):
    return np.array([x, y, z], float)


# ---------------------------------------------------------------- wheels
def rim_spec(kind="spoke", n=5, split=0.0, twist=0.0, wh=0.05, wr=0.045, dish=0.05, mat="rim",
             lip="chrome", tyre=0.082, deep=0.0, ring=None, cap="chrome", both=False):
    return dict(kind=kind, n=n, split=split, twist=twist, wh=wh, wr=wr, dish=dish, mat=mat, lip=lip,
                tyre=tyre, deep=deep, ring=ring, cap=cap, both=both)


# after-market choices 1..4 of the garage
RIM_OPTIONS = [
    rim_spec(n=5, wh=0.11, wr=0.055, dish=0.07, mat="rim", lip="chrome", cap="accent"),                # 1 star
    rim_spec(n=9, twist=0.55, wh=0.017, wr=0.017, dish=0.035, mat="rim_gold", lip="rim_gold", both=True),  # 2 gold lattice
    rim_spec(kind="disc", n=7, mat="rim_white", lip="rim_dark", cap="rim_dark"),                       # 3 aero disc
    rim_spec(n=6, wh=0.055, wr=0.075, dish=0.03, mat="rim_dark", lip="chrome", deep=0.07, cap="chrome"),  # 4 deep black
]


def spoke(m, side, sect_at, mat, steps):
    """swept spoke; sect_at(t) -> (radius, angle, width, x_front)"""
    sec = []
    for t in np.linspace(0, 1, steps):
        r, a, wd, x = sect_at(t)
        c = V(0, r * math.cos(a), r * math.sin(a))
        tg = V(0, -math.sin(a), math.cos(a))
        sec.append([c + tg * wd / 2 + (x - .032, 0, 0), c + tg * wd / 2 + (x - .008, 0, 0), c + tg * wd * 0.26 + (x, 0, 0),
                    c - tg * wd * 0.26 + (x, 0, 0), c - tg * wd / 2 + (x - .008, 0, 0), c - tg * wd / 2 + (x - .032, 0, 0)])
    fl = V(side, 1, 1)
    for a_, b_ in zip(sec, sec[1:]):
        mid = sum(a_) / 6 * fl
        for j in range(5):
            q = [fl * v for v in (a_[j], a_[j + 1], b_[j + 1], b_[j])]
            nn = np.cross(q[2] - q[0], q[3] - q[1])
            if np.linalg.norm(nn) < 1e-10:
                continue
            nn = norm(nn)
            if np.dot(nn, (q[0] + q[1]) / 2 - mid) < 0:
                nn = -nn
            m.add(mat, q, [nn] * 4, [(0, 1, 2), (0, 2, 3)])


def wheel(lod, side, R, W, st):
    """side=+1 right. Origin at hub centre; +x*side is outward. lod 2 = traffic."""
    m = Mesh()
    hi = lod == 0
    seg = st.get("seg", {0: 32, 1: 14, 2: 10}[lod])
    h = W / 2
    rr = R - st["tyre"]
    if hi:
        prof = [(-h + .025, rr), (-h - .004, rr + .024), (-h - .006, R - .036), (-h + .006, R - .014), (-h + .030, R - .003), (-h + .06, R),
                (-h * 0.34 - .009, R), (-h * 0.34, R - .010), (-h * 0.34 + .009, R),
                (h * 0.34 - .009, R), (h * 0.34, R - .010), (h * 0.34 + .009, R),
                (h - .06, R), (h - .030, R - .003), (h - .006, R - .014), (h + .006, R - .036), (h + .004, rr + .024), (h - .022, rr)]
    elif lod == 1:
        prof = [(-h, rr), (-h, R - .03), (-h + .04, R), (h - .04, R), (h, R - .03), (h - .02, rr)]
    else:
        prof = [(-h, rr), (-h + .02, R), (h - .02, R), (h - .02, rr)]
    revolve(m, "tyre", prof, seg, side)
    deep = st["deep"]
    xf = h - 0.020 - deep
    if lod == 2:
        revolve(m, st["mat"], [(h - .02, rr), (h - .03, rr - .03), (h - .08, rr - .05)], seg, side)
        revolve(m, "black", [(h - .08, rr - .05), (h - .08, rr * 0.34)], seg, side)
        revolve(m, st["mat"], [(h - .05, rr * 0.34), (h - .02, 0.0)], seg, side)
        return m
    lip = [(h - .022, rr + .002), (h - .006, rr - .004), (h - .008, rr - .016), (h - .030, rr - .024)]
    revolve(m, st["lip"], lip[:3], seg, side)
    if deep > 0:  # polished deep dish
        revolve(m, st["lip"], [(h - .008, rr - .016), (h - .030, rr - .034), (xf - .01, rr - .040)], seg, side)
    else:
        revolve(m, st["mat"], lip[2:], seg, side)
    revolve(m, "black", [(xf - .03, rr - .026), (-h + .03, rr - .03), (-h + .025, rr)], seg, side)
    revolve(m, "black", [(-h + .05, rr - .03), (-h + .05, 0.0)], 16 if hi else 8, side)
    xd = h - 0.135
    revolve(m, "chrome", [(xd, rr - .05), (xd, rr - .135)], 24 if hi else 8, side)
    if hi:
        revolve(m, "chrome", [(xd - .022, rr - .05), (xd, rr - .05)], 24, side)
        revolve(m, "black", [(xd + .004, rr - .135), (xd + .004, 0.0)], 16, side)
    r0, r1 = 0.060, rr - (0.040 if deep > 0 else 0.022)
    if st["kind"] == "disc":
        revolve(m, st["mat"], [(xf - .004, r1 + .004), (xf + .006, r1 * 0.72), (xf - .004, r1 * 0.45), (xf - .02, 0.07)], seg, side)
        for i in range(st["n"]):
            base = 2 * math.pi * i / st["n"]
            for t0, t1, mat in ((0.50, 0.93, "black"),):
                spoke(m, side, lambda t: (r1 * (t0 + (t1 - t0) * t), base + 0.34 * t, 0.030 + 0.028 * t,
                                          float(np.interp(r1 * (t0 + (t1 - t0) * t), [0.07, r1 * 0.45, r1 * 0.72, r1], [xf - .016, xf, xf + .010, xf]))), mat, 5 if hi else 2)
    else:
        groups = [(1, st["twist"])]
        if st["both"]:
            groups.append((-1, st["twist"]))
        for i in range(st["n"]):
            base = 2 * math.pi * i / st["n"] + math.pi / 2
            for sgn, tw in groups:
                offs = (-1, 1) if st["split"] > 0 else (0,)
                for s in offs:
                    def sect(t, s=s, base=base, sgn=sgn, tw=tw):
                        r = r0 + (r1 - r0) * t
                        a = base + sgn * tw * t + s * st["split"] * (0.35 + 0.65 * t)
                        wd = st["wh"] + (st["wr"] - st["wh"]) * t
                        return r, a, wd, xf - st["dish"] * (1 - t) ** 1.8 - 0.004
                    spoke(m, side, sect, st["mat"], (4 if st["twist"] == 0 else 6) if hi else 2)
    if st["ring"]:
        revolve(m, st["ring"], [(h - .002, rr - .006), (h + .001, rr - .020)], seg, side)
    xh = xf - st["dish"]
    revolve(m, st["mat"], [(xh - .030, 0.095), (xh - .008, 0.086), (xh + .004, 0.068), (xh + .006, 0.040)], 18 if hi else 8, side)
    revolve(m, st["cap"], [(xh + .006, 0.040), (xh + .022, 0.032), (xh + .028, 0.016), (xh + .028, 0.0)], 12 if hi else 6, side)
    return m


def option_wheels(lod):
    """nodes r1..r4: right hand wheels of nominal size 0.355 x 0.30, scaled by the game"""
    return [("r%d" % (i + 1), wheel(lod, 1, 0.355, 0.30, dict(st, seg=20) if lod == 0 else st), (0, 0, 0)) for i, st in enumerate(RIM_OPTIONS)]


# ---------------------------------------------------------------- lofts for the driver
def loft(m, rings, seg, mat_of=None, mat="suit", cap_top=False, cap_bottom=False):
    """rings: [(cx, cy, cz, rx, ry, power)] horizontal super-ellipses from bottom to top"""
    P = np.zeros((len(rings), seg + 1, 3))
    C = np.zeros((len(rings), 3))
    for i, (cx, cy, cz, rx, ry, p) in enumerate(rings):
        C[i] = (cx, cy, cz)
        for k in range(seg + 1):
            a = 2 * math.pi * k / seg
            c, s = math.cos(a), math.sin(a)
            P[i, k] = (cx + rx * math.copysign(abs(c) ** p, c), cy + ry * math.copysign(abs(s) ** p, s), cz)
    N = grid_normals(P)
    if np.sum(N * (P - C[:, None, :])) < 0:
        N = -N
    if mat_of is None:
        m.grid(mat, P, N, False)
    else:
        for i in range(len(rings) - 1):
            for k in range(seg):
                q = [P[i, k], P[i, k + 1], P[i + 1, k + 1], P[i + 1, k]]
                nn = [N[i, k], N[i, k + 1], N[i + 1, k + 1], N[i + 1, k]]
                m.add(mat_of(i, k), q, nn, [(0, 1, 2), (0, 2, 3)])
    for flag, i, d in ((cap_top, len(rings) - 1, 1.0), (cap_bottom, 0, -1.0)):
        if flag:
            vs = [C[i]] + [P[i, k] for k in range(seg)]
            m.add(mat, vs, [V(0, 0, d)] * len(vs), [(0, 1 + k, 1 + (k + 1) % seg) for k in range(seg)])


HEL = (0.128, 0.146, 0.138)     # helmet half sizes: side, front-back, up
VIS_PHI = (-0.10, 0.42)
VIS_TH = 1.22


def helmet_point(th, ph, grow=0.0):
    """th azimuth (0 = front), ph elevation"""
    cp, sp = math.cos(ph), math.sin(ph)
    # slightly boxy crown, chin bar reaching forward, flat neck opening
    pw = 0.86
    x = HEL[0] * math.copysign(abs(cp) ** pw, cp) * math.sin(th)
    front = max(math.cos(th), 0.0)
    y = HEL[1] * math.copysign(abs(cp) ** pw, cp) * math.cos(th)
    z = HEL[2] * math.copysign(abs(sp) ** pw, sp)
    low = smooth(0.0, -0.7, ph)
    y += 0.022 * front ** 2 * low
    x *= 1.0 - 0.10 * low
    z = max(z, -0.098)
    p = V(x, y, z)
    return p + norm(p) * grow


def helmet(seg_th, seg_ph, visor_mat="visor"):
    """shell + visor, origin at the head centre"""
    m = Mesh()
    ph0, ph1 = -1.05, math.pi / 2

    def patch(mat, ths, phs, grow=0.0):
        P = np.array([[helmet_point(t, p, grow) for t in ths] for p in phs])
        N = np.zeros_like(P)
        e = 1e-3
        for i, p in enumerate(phs):
            for j, t in enumerate(ths):
                pp = min(max(p, -1.04), math.pi / 2 - 2e-3)
                du = helmet_point(t + e, pp) - helmet_point(t - e, pp)
                dv = helmet_point(t, pp + e) - helmet_point(t, pp - e)
                n = np.cross(du, dv)
                if np.linalg.norm(n) < 1e-12:
                    n = helmet_point(t, pp)
                n = norm(n)
                if np.dot(n, P[i, j]) < 0:
                    n = -n
                N[i, j] = n
        m.grid(mat, P, N, False)

    ths = np.linspace(-math.pi, math.pi, seg_th + 1)
    a, b = VIS_PHI
    patch("helmet", ths, np.linspace(ph0, a, max(3, seg_ph // 3)))
    patch("helmet", ths, np.linspace(b, ph1, max(4, seg_ph // 2)))
    side = [t for t in ths if t > VIS_TH]
    patch("helmet", [VIS_TH] + side, np.linspace(a, b, max(3, seg_ph // 4)))
    patch("helmet", [-t for t in ([VIS_TH] + side)][::-1], np.linspace(a, b, max(3, seg_ph // 4)))
    front = np.linspace(-VIS_TH, VIS_TH, max(6, seg_th // 2))
    patch(visor_mat, front, np.linspace(a, b, max(3, seg_ph // 4)), 0.0035)
    # visor rubber and neck roll
    for ph in (a, b):
        tube(m, "black", [helmet_point(t, ph, 0.002) for t in front], 0.0055, 4, False, 1.0, False)
    tube(m, "black", [helmet_point(t, ph0, -0.004) for t in ths], 0.016, 5, False, 1.0, False)
    for s in (-1, 1):   # visor hinges
        p = helmet_point(s * VIS_TH, 0.10, 0.004)
        tube(m, "chrome", [p - norm(p) * 0.006, p + norm(p) * 0.004], 0.020, 10)
    if seg_th >= 40:    # portrait only: chin guard seam, breathing slots and brow vents
        tube(m, "black", [helmet_point(t, -0.36, 0.0015) for t in np.linspace(-1.5, 1.5, 30)], 0.0032, 4, False, 1.0, False)
        for ph, half in ((-0.52, 0.30), (-0.62, 0.24), (-0.72, 0.18)):
            tube(m, "black", [helmet_point(t, ph, 0.002) for t in np.linspace(-half, half, 9)], 0.0048, 5)
        for s in (-1, 1):
            tube(m, "black", [helmet_point(s * 0.28, p, 0.002) for p in np.linspace(0.62, 0.84, 6)], 0.0050, 5)
            tube(m, "chrome", [helmet_point(s * t, -0.50, 0.002) for t in np.linspace(0.62, 0.95, 6)], 0.0060, 5)
    return m


def arm_segment(r0, r1, seg, mat="suit", cuff=None):
    """unit length along +y (Godot -z), scaled to the bone length by the game"""
    m = Mesh()
    rad = [(0.0, r0 * 0.7), (0.06, r0), (0.45, (r0 + r1) / 2 * 1.04), (0.94, r1), (1.0, r1 * 0.75)]
    tube(m, mat, [V(0, y, 0) for y, _ in rad], [r for _, r in rad], seg)
    if cuff:
        tube(m, cuff, [V(0, 0.82, 0), V(0, 0.90, 0)], [r1 * 1.09, r1 * 1.09], seg, False, 1.0, False)
    return m


def glove(seg):
    m = Mesh()
    tube(m, "suit2", [V(0, -0.045, 0), V(0, -0.02, 0), V(0, 0.025, 0), V(0, 0.045, 0)], [0.026, 0.038, 0.040, 0.018], seg, False, 0.8)
    return m


SW_R = 0.135


def steering_wheel(seg):
    """in the x-z plane, facing the driver (-y)"""
    m = Mesh()
    ring = [V(SW_R * math.cos(a), 0, SW_R * 0.92 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, seg + 1)]
    tube(m, "black", ring, 0.017, 6, caps=False)
    tube(m, "black", [V(-SW_R, 0, 0), V(SW_R, 0, 0)], 0.014, 5, False, 0.6)
    tube(m, "black", [V(0, 0, 0), V(0, 0, -SW_R * 0.92)], 0.014, 5, False, 0.6)
    tube(m, "black", [V(0, -0.012, 0), V(0, 0.05, 0)], 0.040, 8)
    tube(m, "accent", [V(0, -0.001, SW_R * 0.92 - 0.02), V(0, -0.001, SW_R * 0.92 + 0.019)], 0.0185, 6, False, 1.0, False)
    return m


HEAD = (0.0, -0.115, 0.610)     # head centre relative to the hip


def torso(seg, fine=True):
    """seated, leaning back a little; origin at the hip"""
    m = Mesh()
    rings = [(0, 0.02, -0.02, 0.150, 0.115, 0.8), (0, 0.01, 0.08, 0.142, 0.105, 0.8), (0, -0.02, 0.19, 0.150, 0.105, 0.75),
             (0, -0.05, 0.30, 0.185, 0.118, 0.7), (0, -0.075, 0.38, 0.215, 0.110, 0.7), (0, -0.09, 0.425, 0.205, 0.095, 0.8),
             (0, -0.10, 0.455, 0.130, 0.080, 0.9), (0, -0.108, 0.475, 0.066, 0.062, 1.0), (0, -0.112, 0.535, 0.056, 0.056, 1.0)]

    def mat_of(i, k):
        a = 2 * math.pi * (k + 0.5) / seg
        if 3 <= i <= 4 and abs(math.sin(a)) < 0.55:
            return "suit2"      # shoulder flashes
        return "suit"

    loft(m, rings, seg, mat_of, cap_bottom=True, cap_top=True)
    if fine:
        tube(m, "black", [V(0, 0.132, 0.02), V(0, 0.084, 0.19), V(0, 0.065, 0.30), V(0, 0.035, 0.385), V(0, -0.012, 0.450)], 0.006, 4)
        for s in (-1, 1):   # thighs under the dashboard
            tube(m, "suit", [V(s * 0.08, 0.0, 0.0), V(s * 0.10, 0.34, 0.075)], [0.082, 0.062], 8)
            tube(m, "suit2", [V(s * 0.085, -0.072, 0.36), V(s * 0.06, -0.015, 0.43)], 0.012, 4)  # belts
    return m


def driver_nodes(lod):
    hi = lod == 0
    body = torso(16 if hi else 8, hi)
    head = helmet(22 if hi else 10, 13 if hi else 8)
    if not hi:
        for s in (-1, 1):   # static arms of rival drivers
            tube(body, "suit", [V(s * 0.20, -0.07, 0.40), V(s * 0.23, 0.14, 0.23), V(s * 0.12, 0.38, 0.29)], [0.055, 0.045, 0.036], 5)
    out = [("torso", body, (0, 0, 0)), ("helmet", head, HEAD)]
    if hi:
        out += [("upper", arm_segment(0.062, 0.046, 8), (0, 0, 0)), ("fore", arm_segment(0.047, 0.032, 8, "suit", "suit2"), (0, 0, 0)),
                ("glove", glove(8), (0, 0, 0)), ("swheel", steering_wheel(20), (0, 0, 0))]
    return out


def bust_nodes():
    """high detail bust for the dialogue portraits: broad shoulders, closed racing suit"""
    seg = 40
    body = Mesh()
    rings = [(0, 0.0, 0.00, 0.215, 0.135, 0.8), (0, 0.004, 0.12, 0.232, 0.150, 0.75), (0, 0.0, 0.24, 0.285, 0.152, 0.7),
             (0, -0.006, 0.33, 0.315, 0.138, 0.7), (0, -0.014, 0.385, 0.290, 0.118, 0.75), (0, -0.018, 0.425, 0.200, 0.098, 0.85),
             (0, -0.012, 0.455, 0.100, 0.088, 1.0), (0, -0.008, 0.515, 0.088, 0.086, 1.0)]

    def mat_of(i, k):
        a = 2 * math.pi * (k + 0.5) / seg
        if 3 <= i <= 4 and abs(math.sin(a)) < 0.5 and abs(math.cos(a)) > 0.45:
            return "suit2"
        if i == 6:
            return "black"
        return "suit"

    loft(body, rings, seg, mat_of, cap_bottom=True, cap_top=True)
    for s in (-1, 1):
        tube(body, "suit", [V(s * 0.255, -0.01, 0.36), V(s * 0.325, 0.0, 0.25), V(s * 0.350, 0.0, 0.08), V(s * 0.355, 0.02, -0.06)], [0.068, 0.078, 0.068, 0.060], 14)
        tube(body, "suit2", [V(s * 0.085, 0.082, 0.455), V(s * 0.20, 0.083, 0.400), V(s * 0.295, 0.070, 0.33)], 0.012, 6)
        tube(body, "black", [V(s * 0.150, 0.150, 0.22), V(s * 0.170, 0.135, 0.335), V(s * 0.150, 0.090, 0.42), V(s * 0.12, 0.0, 0.447)], 0.036, 8, False, 0.28)
    tube(body, "chrome", [V(0, 0.142, 0.0), V(0, 0.157, 0.12), V(0, 0.156, 0.24), V(0, 0.138, 0.33), V(0, 0.108, 0.40), V(0, 0.086, 0.455), V(0, 0.082, 0.505)], 0.007, 6)
    box(body, "suit2", (-0.105, 0.146, 0.255), (0.085, 0.012, 0.030))
    box(body, "rim_white", (0.105, 0.146, 0.262), (0.062, 0.012, 0.044))
    return [("torso", body, (0, 0, 0)), ("helmet", helmet(48, 28), (0, 0.004, 0.615))]
