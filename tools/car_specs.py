"""The invented cars of the game: proportions (station tables) and their faces, flanks and tails."""
import math
import numpy as np
from carlib import *
from car_parts import rim_spec, V
from car_family import prism, smooth_path


def stations(rows):
    """rows: (y, zb, zs, ws, w, zw, zsh, wsh, zd, xd, zc)"""
    names = ["ys", "zb", "zs", "ws", "w", "zw", "zsh", "wsh", "zd", "xd", "zc"]
    return {n: [r[i] for r in rows] for i, n in enumerate(names)}


def car(rows, **kw):
    d = stations(rows)
    d.update(kw)
    return d


# ====================================================================== shared dressing
def common(c, doors, hand, mirror_y, mirror="pod", lip="carbon", skirt="carbon", bonnet=None, deck=None, split=True):
    c.arches(lip)
    if split:
        c.splitter()
    c.skirts(skirt)
    c.mirrors(mirror_y, style=mirror)
    zs = c.C["zs"](0.0) + 0.06
    for i, y in enumerate(doors):
        zt = c.C["zsh"](y) + 0.02
        c.shut([(y, zs), (y - 0.01, (zs + zt) / 2), (y - (0.03 if i else -0.02), zt)])
    if len(doors) > 1:
        c.shut([(doors[0], zs), (doors[-1], zs)])
    for y, z in hand:
        c.handle(y, z)
    if bonnet and c.hi:      # (x, y_back, y_front)
        x, a, b = bonnet
        c.top_line("black", [(x, a), (x - 0.02, (a + b) / 2), (x - 0.10, b)])
    if deck and c.hi:
        x, a, b = deck
        c.top_line("black", [(x, a), (x, b), (0.0, b)])


def mesh_grille(c, end, x1, z0, z1, mat="mesh", step=0.045, off=0.012):
    """diamond lattice on a rectangle of the face"""
    if not c.hi:
        return
    h = z1 - z0
    k = -h
    while k < x1:
        for d in (1, -1):
            a, b = max(k, 0.0), min(k + h, x1)
            if b - a > 0.015:
                za = z0 + (a - k) if d > 0 else z1 - (a - k)
                zb = z0 + (b - k) if d > 0 else z1 - (b - k)
                c.face_line(mat, end, [(a, za), (b, zb)], 0.0038, off, True, 3)
        k += step


def bars(c, end, x0, x1, zs_, r=0.008, mat="chrome", off=0.014):
    for z in zs_:
        c.face_line(mat, end, [(x0, z), (x1, z)], r, off, True, 4)


def frame(c, end, shape, r=0.012, mat="chrome", off=0.01):
    """rim around a face_patch shape [(x, zlo, zhi)]"""
    c.face_line(mat, end, [(x, hi) for x, lo, hi in shape], r, off)
    c.face_line(mat, end, [(x, lo) for x, lo, hi in shape], r, off)
    c.face_line(mat, end, [(shape[-1][0], shape[-1][1]), (shape[-1][0], shape[-1][2])], r, off)
    if shape[0][0] > 0.02:
        c.face_line(mat, end, [(shape[0][0], shape[0][1]), (shape[0][0], shape[0][2])], r, off)


def stock_exhaust_and_diffuser(c, xs=(0.45,), z=0.36, r=0.07, wide=1.15, fins=(0.0, 0.2)):
    for x in xs:
        c.exhaust("rear", x, z, r, wide)
    c.diffuser(fins, 0.3, z - 0.06)


def lip_wing(c, m, y, mat="paint"):
    c.ducktail(m, y, mat=mat)


def gt_wing(c, m, y, z, half=0.84, sx=0.5, **kw):
    c.wing(m, y, z, half, kw.pop("chord", 0.28), kw.pop("support", "post"), sx, **kw)


# ====================================================================== poyraz: compact hot hatch
def d_poyraz(c, w0, w1, w2):
    common(c, [0.66, -0.50], [(-0.22, 0.83)], 0.62, bonnet=(0.60, 0.95, 1.85))
    # nose: swept lamps, slim upper grille with a red line, wide six-sided mouth
    lamp = [(0.40, 0.615, 0.665), (0.52, 0.595, 0.715), (0.70, 0.62, 0.745), (0.82, 0.665, 0.755)]
    c.face_patch("glass_dark", "front", lamp, 0.006)
    c.face_line("light_front", "front", [(0.42, 0.632), (0.56, 0.69), (0.80, 0.735)], 0.015, 0.014)
    for x, z in ((0.55, 0.64), (0.66, 0.665)):
        c.round_lamp("front", x, z, 0.030, off=0.010)
    frame(c, "front", lamp, 0.008, "black", 0.008)
    c.face_patch("black", "front", [(0.0, 0.60, 0.665), (0.36, 0.62, 0.665)], 0.005)
    c.face_line("accent", "front", [(0.0, 0.632), (0.36, 0.642)], 0.010, 0.012)
    mouth = [(0.0, 0.24, 0.54), (0.38, 0.24, 0.54), (0.55, 0.31, 0.46)]
    c.face_patch("black", "front", mouth, 0.005, 14, 4)
    mesh_grille(c, "front", 0.40, 0.27, 0.52)
    frame(c, "front", mouth, 0.014, "carbon")
    for sx in ([(0.63, 0.27, 0.40), (0.74, 0.30, 0.47)],):
        c.face_patch("black", "front", sx, 0.006)
        c.face_line("light_front", "front", [(0.645, 0.305), (0.73, 0.34)], 0.011, 0.014)
    c.plate("front", 0.40, 0.17, 0.085)
    # tail: upright C-shaped lamps, glass hatch above, roof spoiler
    tail = [(0.52, 0.66, 0.90), (0.66, 0.66, 0.92), (0.80, 0.68, 0.92)]
    c.face_patch("glass_dark", "rear", tail, 0.008)
    c.face_line("light_rear", "rear", [(0.79, 0.885), (0.57, 0.875), (0.56, 0.70), (0.79, 0.715)], 0.022, 0.018)
    c.face_line("light_brake", "rear", [(0.62, 0.795), (0.78, 0.80)], 0.018, 0.018)
    frame(c, "rear", tail, 0.010, "black")
    c.face_line("chrome", "rear", [(0.0, 0.80), (0.50, 0.80)], 0.007, 0.01)
    c.plate("rear", 0.66, 0.21, 0.105)
    c.face_line("black", "rear", [(0.0, 0.535), (0.79, 0.535)], 0.007, 0.004)
    c.face_patch("light_brake", "rear", [(0.60, 0.43, 0.465), (0.74, 0.44, 0.47)], 0.01)
    stock_exhaust_and_diffuser(c, (0.42,), 0.37, 0.062, 1.0, (0.0, 0.2))
    # hatch shut line
    if c.hi:
        c.face_line("black", "rear", [(0.49, 0.56), (0.50, 0.96)], 0.005, 0.002)
    # stock roof spoiler
    y = -1.50
    z = c.gtop(y)[2]
    prism(w0, "black", [(y + 0.12, z - 0.01), (y - 0.20, z + 0.005), (y - 0.21, z - 0.025), (y - 0.02, z - 0.055)], 0.0, 0.46, True)
    prism(w0, "paint", [(y + 0.14, z - 0.005), (y - 0.20, z + 0.022), (y - 0.20, z + 0.004), (y + 0.10, z - 0.02)], 0.0, 0.47, True)
    # choices
    prism(w1, "paint", [(y + 0.14, z - 0.005), (y - 0.36, z + 0.035), (y - 0.36, z + 0.010), (y + 0.10, z - 0.02)], 0.0, 0.52, True)
    prism(w1, "carbon", [(y - 0.20, z + 0.04), (y - 0.36, z + 0.08), (y - 0.37, z - 0.04), (y - 0.20, z - 0.02)], 0.50, 0.53, True)
    gt_wing(c, w2, -1.93, 1.62, 0.78, 0.52, foot_y=-1.96, chord=0.26, endplate=0.20)


POYRAZ = car([
    (2.03, .19, .23, .72, .79, .45, .64, .74, .68, .50, .69),
    (1.90, .15, .20, .83, .89, .48, .72, .84, .76, .57, .77),
    (1.65, .14, .19, .88, .93, .50, .79, .89, .84, .63, .84),
    (1.30, .14, .19, .90, .95, .52, .83, .91, .89, .68, .90),
    (0.90, .14, .19, .87, .91, .52, .86, .88, .93, .74, .95),
    (0.40, .14, .19, .86, .90, .52, .88, .87, .95, .76, .97),
    (-0.40, .14, .19, .86, .90, .53, .90, .87, .97, .76, .99),
    (-0.90, .14, .19, .88, .92, .54, .93, .88, .99, .74, 1.01),
    (-1.28, .15, .20, .91, .96, .56, .96, .91, 1.02, .70, 1.03),
    (-1.65, .18, .23, .89, .94, .57, .96, .89, 1.02, .68, 1.03),
    (-1.90, .25, .30, .85, .91, .58, .95, .86, 1.01, .66, 1.02),
    (-2.04, .29, .34, .80, .87, .58, .93, .83, .99, .63, 1.00)],
    axle_f=1.30, axle_r=-1.28, r_f=0.335, r_r=0.335, w_f=0.25, w_r=0.26, hub_f=0.825, hub_r=0.83, flare=[0.022, 0.028],
    gh=dict(top=[(-1.98, None), (-1.78, 1.30), (-1.50, 1.42), (-0.75, 1.48), (-0.05, 1.45), (0.22, 1.37), (0.98, None)],
            tumble=0.17, win=(-1.38, -1.40, 0.05, 0.62), pillars=[(-0.45, -0.48, 0.09)], rear_glass=(-1.94, -1.62), windscreen=(0.20, 0.92)),
    front=dict(sweep=0.30, pow=2.4, rake=[(0.1, 0.0), (0.45, 0.0), (0.68, 0.06), (0.82, 0.14)]),
    rear=dict(sweep=0.13, pow=2.6, rake=[(0.15, 0.10), (0.42, 0.0), (0.75, 0.0), (1.05, 0.07)], lower_z=0.53),
    rim=rim_spec(n=7, wh=0.034, wr=0.050, dish=0.04, mat="rim", cap="accent"),
    seat=(-0.37, -0.20, 0.52), dress=d_poyraz)


# ====================================================================== yagiz: 1970s style muscle coupe
def d_yagiz(c, w0, w1, w2):
    common(c, [0.40, -0.74], [(-0.50, 0.82)], 0.28, mirror="round", lip="chrome", split=False, bonnet=(0.66, 0.55, 2.18), deck=(0.56, -1.80, -2.20))
    # full width recessed grille with four round lamps
    g = [(0.0, 0.50, 0.745), (0.62, 0.50, 0.745), (0.82, 0.52, 0.735)]
    c.face_patch("black", "front", g, 0.004, 16, 3)
    bars(c, "front", 0.0, 0.78, (0.545, 0.59, 0.635, 0.68), 0.0055, "mesh", 0.010)
    frame(c, "front", g, 0.017)
    for x, r in ((0.69, 0.082), (0.50, 0.076)):
        c.round_lamp("front", x, 0.622, r, off=0.016)
    c.face_line("chrome", "front", [(0.0, 0.50), (0.0, 0.745)], 0.012, 0.016, False)
    # chrome blade bumper, chin spoiler
    c.face_line("chrome", "front", [(0.0, 0.435), (0.70, 0.435), (0.86, 0.45)], 0.040, 0.035, True, 8, squash=1.0)
    lo = [(0.0, 0.27, 0.36), (0.55, 0.27, 0.36), (0.66, 0.30, 0.35)]
    c.face_patch("black", "front", lo, 0.006)
    c.face_patch("light_amber", "front", [(0.70, 0.31, 0.36), (0.80, 0.32, 0.37)], 0.012)
    c.splitter(0.05, 0.21, "black")
    c.plate("front", 0.335, 0.16, 0.08)
    # shaker scoop and bonnet pins
    c.scoop(1.45, 0.30, 0.13, 0.95)
    if c.hi:
        for x in (0.52, -0.52):
            p, n = c.top_pt(x, 2.0, 0.006)
            c.disc("chrome", p, n, 0.030, x < 0)
    # hockey stick vents on the rear hips
    for k in range(3):
        y = -0.74 - 0.085 * k - 0.04
        c.side_patch("black", [(y, 0.60, 0.80), (y - 0.040, 0.60, 0.80)], 0.006, 4, 4)
    # chrome sill strip and side markers
    c.side_line("chrome", [(0.98, 0.265), (-0.82, 0.265)], 0.030, 0.008)
    c.side_patch("light_amber", [(2.14, 0.60, 0.645), (2.02, 0.60, 0.645)], 0.008, 4, 2)
    c.side_patch("light_rear", [(-1.93, 0.64, 0.685), (-2.08, 0.64, 0.685)], 0.008, 4, 2)
    # tail: dark panel with three upright bars each side
    t = [(0.0, 0.62, 0.87), (0.80, 0.62, 0.87)]
    c.face_patch("black", "rear", t, 0.006, 10, 3)
    frame(c, "rear", t, 0.014)
    for x in (0.42, 0.56, 0.70):
        c.face_patch("light_rear" if x != 0.56 else "light_brake", "rear", [(x - 0.048, 0.655, 0.835), (x + 0.048, 0.655, 0.835)], 0.018, 5, 3)
    c.disc("chrome", c.face_pt("rear", 0, 0.745, 0.014)[0], V(0, -1, 0), 0.052, False)
    c.face_line("chrome", "rear", [(0.0, 0.53), (0.72, 0.53), (0.86, 0.54)], 0.042, 0.035, True, 8)
    c.plate("rear", 0.415, 0.19, 0.095)
    stock_exhaust_and_diffuser(c, (0.56,), 0.335, 0.075, 1.0, ())
    # stock ducktail, choices
    c.ducktail(w0, -2.20)
    c.ducktail(w1, -2.18, 0.075)
    gt_wing(c, w2, -2.10, 1.30, 0.90, 0.58, chord=0.30, endplate=0.14, blade_mat="paint")


YAGIZ = car([
    (2.38, .26, .30, .84, .89, .50, .76, .86, .80, .66, .80),
    (2.25, .18, .23, .90, .94, .52, .81, .91, .86, .70, .86),
    (1.90, .15, .20, .93, .96, .52, .86, .93, .91, .74, .91),
    (1.45, .15, .20, .93, .96, .52, .87, .94, .93, .76, .94),
    (0.70, .15, .20, .90, .93, .52, .86, .90, .92, .76, .96),
    (0.20, .15, .20, .89, .92, .52, .86, .89, .93, .76, .97),
    (-0.60, .15, .20, .89, .93, .53, .88, .90, .95, .74, .98),
    (-1.00, .15, .20, .92, .98, .55, .93, .95, 1.00, .72, 1.01),
    (-1.35, .16, .21, .94, 1.01, .56, .95, .97, 1.02, .68, 1.03),
    (-1.80, .20, .25, .92, .98, .55, .90, .94, .96, .66, .99),
    (-2.15, .26, .31, .87, .93, .54, .86, .90, .92, .65, .95),
    (-2.32, .30, .35, .83, .90, .54, .86, .87, .92, .64, .96)],
    axle_f=1.46, axle_r=-1.36, r_f=0.35, r_r=0.375, w_f=0.27, w_r=0.33, hub_f=0.835, hub_r=0.84, gap=0.062, flare=[0.022, 0.055],
    gh=dict(top=[(-1.78, None), (-1.25, 1.19), (-0.82, 1.31), (-0.45, 1.335), (-0.18, 1.30), (0.45, None)],
            tumble=0.20, win=(-1.02, -0.80, -0.22, 0.14), rear_glass=(-1.66, -0.98), windscreen=(-0.20, 0.39), frame="chrome"),
    front=dict(sweep=0.09, pow=3.5, rake=[(0.2, 0.09), (0.33, 0.07), (0.5, 0.05), (0.75, 0.0), (0.9, 0.08)], lower_z=0.36, lower_mat="paint"),
    rear=dict(sweep=0.07, pow=3.5, rake=[(0.2, 0.14), (0.40, 0.02), (0.75, 0.0), (1.0, 0.0)], lower_z=0.36, lower_mat="black"),
    rim=rim_spec(n=5, wh=0.075, wr=0.11, dish=0.01, mat="rim_dark", lip="chrome", deep=0.075, cap="chrome", tyre=0.10),
    seat=(-0.37, -0.50, 0.47), dress=d_yagiz)


# ====================================================================== doruk: boxy rally saloon
def d_doruk(c, w0, w1, w2):
    common(c, [0.56, -0.38, -1.02], [(-0.12, 0.85), (-0.82, 0.86)], 0.55, mirror="box", bonnet=(0.66, 0.85, 2.05), deck=(0.62, -1.62, -2.18))
    lamp = [(0.40, 0.62, 0.76), (0.80, 0.62, 0.76)]
    c.face_patch("glass_dark", "front", lamp, 0.006)
    frame(c, "front", lamp, 0.010, "black")
    for x in (0.50, 0.69):
        c.round_lamp("front", x, 0.69, 0.052, off=0.014, bezel="chrome", inner="light_front")
    g = [(0.0, 0.63, 0.745), (0.34, 0.63, 0.745)]
    c.face_patch("black", "front", g, 0.006)
    bars(c, "front", 0.0, 0.33, (0.67, 0.705), 0.006, "chrome", 0.012)
    low = [(0.0, 0.25, 0.53), (0.55, 0.25, 0.53), (0.76, 0.30, 0.50)]
    c.face_patch("black", "front", low, 0.006, 14, 4)
    mesh_grille(c, "front", 0.60, 0.28, 0.50)
    frame(c, "front", low, 0.014, "carbon")
    # light pod on the nose
    for x in (0.17, 0.44):
        p, n = c.face_pt("front", x, 0.575, 0.07)
        for s in (1, -1):
            a = p * V(s, 1, 1)
            tube(c.m, "black", [a + V(0, -0.085, 0), a + V(0, -0.02, 0), a, a + V(0, 0.004, 0)], [0.05, 0.085, 0.098, 0.09], 14 if c.hi else 6, False, 1.0, True)
        c.disc("light_front", p + V(0, 0.008, 0), V(0, 1, 0), 0.078, True, bulge=0.018)
        c.ring("chrome", p + V(0, 0.010, 0), V(0, 1, 0), 0.090, 0.010)
    c.plate("front", 0.34, 0.16, 0.08)
    c.splitter(0.07, 0.20, "black")
    # bonnet scoop and vents
    c.scoop(1.62, 0.30, 0.085, 0.62)
    for y0 in (1.55, 1.42, 1.29):
        c.top_patch("black", [(y0, 0.46, 0.66), (y0 - 0.05, 0.47, 0.67)], 0.006, 3, 4)
    # fender air exits, mud flaps
    for k in range(3):
        y = 0.86 - 0.075 * k
        c.side_patch("black", [(y, 0.56, 0.74), (y - 0.035, 0.53, 0.71)], 0.007, 3, 4)
    for ya, r in ((c.wheels[1][0], c.arch[1]), (c.wheels[0][0], c.arch[0])):
        y = ya - r - 0.035
        prism(c.m, "accent", [(y + 0.012, 0.11), (y + 0.012, 0.36), (y - 0.008, 0.36), (y - 0.008, 0.11)], 0.66, 0.93, True)
    # tail: square two part lamps
    t = [(0.44, 0.68, 0.90), (0.80, 0.68, 0.90)]
    c.face_patch("light_rear", "rear", t, 0.008)
    c.face_patch("light_brake", "rear", [(0.50, 0.73, 0.85), (0.66, 0.73, 0.85)], 0.014)
    c.face_patch("light_amber", "rear", [(0.69, 0.73, 0.85), (0.765, 0.73, 0.85)], 0.014)
    frame(c, "rear", t, 0.014, "black", 0.012)
    c.face_patch("carbon", "rear", [(0.0, 0.70, 0.88), (0.41, 0.70, 0.88)], 0.006)
    c.plate("rear", 0.79, 0.20, 0.095)
    c.face_line("black", "rear", [(0.0, 0.60), (0.80, 0.60)], 0.012, 0.004)
    stock_exhaust_and_diffuser(c, (0.48,), 0.35, 0.092, 1.0, (0.0, 0.2))
    # big rally wing on two struts
    c.wing(w0, -2.06, 1.42, 0.86, 0.34, "post", 0.56, endplate=0.30, sweep=0.02, mat="carbon", blade_mat="paint", foot_y=-1.95)
    prism(w0, "carbon", [(-1.95, 1.02), (-2.17, 1.02), (-2.15, 1.42), (-2.03, 1.42)], 0.0, 0.016, True)
    c.ducktail(w1, -2.16, 0.045)
    c.wing(w2, -2.05, 1.60, 0.93, 0.36, "post", 0.50, endplate=0.34, sweep=0.02, mat="carbon", blade_mat="paint", foot_y=-1.93)
    c.wing(w2, -2.17, 1.34, 0.86, 0.18, "post", 0.62, endplate=0.0, sweep=0.02, mat="carbon", foot_y=-2.05)


DORUK = car([
    (2.26, .22, .26, .82, .88, .48, .76, .85, .80, .66, .81),
    (2.13, .15, .20, .89, .93, .50, .82, .90, .87, .71, .88),
    (1.80, .15, .20, .90, .93, .52, .86, .91, .92, .74, .94),
    (1.35, .15, .20, .90, .93, .52, .87, .91, .93, .76, .97),
    (0.75, .15, .20, .89, .92, .54, .90, .90, .96, .78, .99),
    (0.00, .15, .20, .89, .92, .54, .91, .90, .97, .78, .99),
    (-1.00, .15, .20, .89, .92, .55, .92, .90, .98, .77, 1.00),
    (-1.35, .15, .20, .89, .92, .55, .94, .90, 1.00, .74, 1.03),
    (-1.80, .19, .24, .89, .92, .56, .95, .89, 1.01, .73, 1.04),
    (-2.13, .24, .29, .87, .91, .56, .94, .88, 1.00, .72, 1.03),
    (-2.27, .28, .33, .83, .88, .56, .93, .85, .99, .70, 1.01)],
    axle_f=1.36, axle_r=-1.34, r_f=0.345, r_r=0.345, w_f=0.27, w_r=0.28, hub_f=0.875, hub_r=0.885, gap=0.068, flare=[0.085, 0.095], flare_box=True, flare_len=0.20,
    roll=(0.035, 0.030),
    gh=dict(top=[(-1.60, None), (-1.22, 1.37), (-1.02, 1.455), (-0.48, 1.485), (0.02, 1.455), (0.14, 1.39), (0.80, None)],
            tumble=0.15, win=(-1.24, -1.04, 0.02, 0.50), pillars=[(-0.40, -0.40, 0.11), (-1.00, -0.96, 0.05)], rear_glass=(-1.53, -1.14), windscreen=(0.09, 0.74)),
    front=dict(sweep=0.14, pow=3.5, rake=[(0.2, 0.05), (0.35, 0.0), (0.6, 0.0), (0.82, 0.07)], lower_z=0.55, lower_mat="paint"),
    rear=dict(sweep=0.09, pow=3.5, rake=[(0.2, 0.12), (0.45, 0.01), (0.8, 0.0), (1.05, 0.04)], lower_z=0.52),
    rim=rim_spec(n=8, wh=0.040, wr=0.042, dish=0.022, mat="rim_gold", lip="rim_gold", cap="rim_dark", tyre=0.09),
    seat=(-0.38, -0.25, 0.56), dress=d_doruk)


# ====================================================================== kivilcim: small light coupe
def d_kivilcim(c, w0, w1, w2):
    common(c, [0.38, -0.66], [(-0.42, 0.74)], 0.34, mirror="round", split=False, lip="paint", bonnet=(0.44, 0.60, 1.90))
    # round lamps standing in pods on the wings
    for s in (1,):
        x, y = 0.60, 1.80
        base = c.top_pt(x, y)[0]
        ctr = V(x, y + 0.10, base[2] + 0.055)
        tube(c.m, "paint", [ctr + V(0, -0.34, -0.085), ctr + V(0, -0.18, -0.040), ctr + V(0, -0.05, -0.004), ctr + V(0, 0.03, 0), ctr + V(0, 0.055, 0)],
             [0.015, 0.075, 0.118, 0.126, 0.112], 16 if c.hi else 7, True, 0.92, False)
        c.disc("black", ctr + V(0, 0.052, 0), V(0, 1, 0), 0.113)
        c.disc("light_front", ctr + V(0, 0.062, 0), V(0, 1, 0), 0.082, True, bulge=0.028)
        c.ring("chrome", ctr + V(0, 0.062, 0), V(0, 1, 0), 0.100, 0.012)
    oval = [(0.0, 0.28, 0.50), (0.20, 0.29, 0.50), (0.34, 0.33, 0.47), (0.40, 0.38, 0.43)]
    c.face_patch("black", "front", oval, 0.006, 12, 4)
    mesh_grille(c, "front", 0.28, 0.32, 0.47)
    frame(c, "front", oval, 0.014)
    for x in (0.55,):
        c.round_lamp("front", x, 0.40, 0.042, "light_amber", off=0.010)
    c.face_line("chrome", "front", [(0.45, 0.335), (0.68, 0.36)], 0.020, 0.02, True, 6)
    c.splitter(0.03, 0.23, "black")
    # centre stripe of the bonnet: two small nostrils
    c.top_patch("black", [(1.45, 0.10, 0.22), (1.30, 0.14, 0.20)], 0.006, 4, 3)
    # side scallop behind the front wheel
    c.side_patch("black", [(0.80, 0.42, 0.60), (0.64, 0.47, 0.58), (0.50, 0.52, 0.55)], 0.006, 8, 3)
    c.side_line("chrome", [(0.80, 0.61), (0.45, 0.545)], 0.016, 0.009)
    # tail: two round lamps a side on a dark band
    c.face_patch("black", "rear", [(0.0, 0.60, 0.77), (0.55, 0.60, 0.775), (0.68, 0.63, 0.74)], 0.006, 14, 3)
    for x, r in ((0.57, 0.082), (0.38, 0.068)):
        c.round_lamp("rear", x, 0.69, r, "light_rear", "chrome", 0.012, inner="light_brake")
    c.plate("rear", 0.505, 0.17, 0.085)
    stock_exhaust_and_diffuser(c, (0.12,), 0.355, 0.055, 1.0, ())
    c.face_line("chrome", "rear", [(0.30, 0.47), (0.66, 0.47)], 0.022, 0.025, True, 6)
    c.ducktail(w0, -1.98)
    c.ducktail(w1, -1.94, 0.07)
    gt_wing(c, w2, -1.86, 1.22, 0.76, 0.46, chord=0.24, endplate=0.12, blade_mat="paint")


KIVILCIM = car([
    (2.10, .24, .28, .62, .68, .40, .52, .64, .55, .44, .56),
    (1.95, .18, .23, .76, .82, .42, .60, .78, .65, .54, .64),
    (1.65, .14, .19, .84, .90, .45, .70, .86, .75, .60, .72),
    (1.28, .14, .19, .87, .93, .46, .80, .89, .86, .66, .79),
    (0.75, .14, .19, .83, .88, .48, .78, .84, .84, .70, .85),
    (0.25, .14, .19, .81, .86, .48, .78, .82, .84, .71, .88),
    (-0.50, .14, .19, .82, .87, .50, .81, .83, .87, .70, .89),
    (-1.22, .15, .20, .88, .93, .53, .88, .89, .93, .64, .93),
    (-1.65, .19, .24, .84, .90, .52, .84, .86, .89, .61, .92),
    (-1.90, .25, .30, .78, .85, .52, .81, .81, .87, .58, .91),
    (-2.05, .30, .35, .72, .79, .52, .77, .75, .84, .55, .88)],
    axle_f=1.28, axle_r=-1.22, r_f=0.32, r_r=0.32, w_f=0.23, w_r=0.25, hub_f=0.805, hub_r=0.815, gap=0.058, flare=[0.015, 0.028],
    roll=(0.075, 0.055),
    gh=dict(top=[(-1.58, None), (-1.05, 1.14), (-0.68, 1.25), (-0.22, 1.275), (0.05, 1.22), (0.66, None)],
            tumble=0.20, win=(-0.96, -0.74, -0.06, 0.36), rear_glass=(-1.48, -0.82), windscreen=(0.01, 0.60), round=2.0),
    front=dict(sweep=0.24, pow=2.0, rake=[(0.2, 0.08), (0.36, 0.0), (0.45, 0.0), (0.56, 0.06), (0.7, 0.12)], lower_z=0.30, wref=0.85),
    rear=dict(sweep=0.14, pow=2.2, rake=[(0.2, 0.12), (0.45, 0.02), (0.65, 0.0), (0.9, 0.08)], lower_z=0.47, wref=0.85),
    rim=rim_spec(n=4, split=0.20, wh=0.030, wr=0.024, dish=0.02, mat="rim_white", lip="rim_white", cap="accent"),
    seat=(-0.34, -0.36, 0.45), dress=d_kivilcim)


# ====================================================================== karayel: long grand tourer
def d_karayel(c, w0, w1, w2):
    common(c, [0.36, -0.80], [(-0.56, 0.82)], 0.34, lip="paint", split=False, bonnet=(0.56, 0.55, 2.20))
    g = [(0.0, 0.30, 0.625), (0.22, 0.31, 0.62), (0.37, 0.36, 0.585), (0.43, 0.44, 0.52)]
    c.face_patch("black", "front", g, 0.006, 16, 4)
    for x in np.arange(0.035, 0.40, 0.058) if c.hi else (0.1, 0.25):
        lo = float(np.interp(x, [p[0] for p in g], [p[1] for p in g]))
        hi_ = float(np.interp(x, [p[0] for p in g], [p[2] for p in g]))
        c.face_line("chrome", "front", [(float(x), lo), (float(x), hi_)], 0.0065, 0.014, True, 4)
    frame(c, "front", g, 0.022)
    # long almond lamps high on the wings
    lamp = [(0.36, 0.655, 0.675), (0.48, 0.63, 0.715), (0.62, 0.635, 0.73), (0.73, 0.665, 0.715)]
    c.face_patch("glass_dark", "front", lamp, 0.007, 14, 3)
    for x, z, r in ((0.52, 0.673, 0.038), (0.63, 0.683, 0.038)):
        c.round_lamp("front", x, z, r, off=0.012)
    c.face_line("light_front", "front", [(0.38, 0.662), (0.50, 0.632), (0.62, 0.638), (0.72, 0.668)], 0.009, 0.014)
    frame(c, "front", lamp, 0.008)
    lo = [(0.48, 0.30, 0.42), (0.60, 0.31, 0.45), (0.68, 0.34, 0.42)]
    c.face_patch("black", "front", lo, 0.006)
    frame(c, "front", lo, 0.010)
    c.face_line("chrome", "front", [(0.0, 0.265), (0.45, 0.27), (0.70, 0.30)], 0.016, 0.02)
    # chrome belt line and three fender slashes
    c.side_line("chrome", [(1.02, 0.255), (-0.86, 0.255)], 0.028, 0.008)
    c.side_line("chrome", [(0.72, 0.905), (0.0, 0.875), (-0.70, 0.90)], 0.014, 0.007)
    for k in range(3):
        y = 0.90 - 0.09 * k
        c.side_patch("chrome", [(y, 0.55, 0.72), (y - 0.022, 0.52, 0.69)], 0.008, 3, 4)
    if c.hi:
        for x in (0.20,):
            c.top_line("black", [(x, 0.70), (x + 0.03, 1.40)], 0.020, 0.004)
    # tail: slim full width lamp on a chrome bar, oval exhausts
    c.face_patch("glass_dark", "rear", [(0.0, 0.65, 0.73), (0.50, 0.65, 0.74), (0.62, 0.675, 0.715)], 0.008)
    c.face_line("light_rear", "rear", [(0.12, 0.695), (0.50, 0.70), (0.60, 0.697)], 0.020, 0.016)
    c.face_line("light_brake", "rear", [(0.34, 0.665), (0.54, 0.668)], 0.010, 0.02)
    c.face_line("chrome", "rear", [(0.0, 0.752), (0.52, 0.755), (0.64, 0.72)], 0.009, 0.014)
    c.plate("rear", 0.545, 0.19, 0.09)
    c.face_line("chrome", "rear", [(0.0, 0.455), (0.62, 0.455)], 0.012, 0.01)
    stock_exhaust_and_diffuser(c, (0.36,), 0.41, 0.060, 1.55, ())
    c.ducktail(w1, -2.22, 0.05)
    gt_wing(c, w2, -2.14, 1.19, 0.78, 0.42, chord=0.24, endplate=0.10, blade_mat="paint")


KARAYEL = car([
    (2.45, .28, .32, .60, .66, .45, .60, .62, .65, .46, .68),
    (2.28, .19, .24, .80, .85, .48, .69, .81, .74, .58, .75),
    (1.95, .15, .20, .89, .94, .50, .79, .90, .85, .66, .83),
    (1.50, .15, .20, .92, .97, .50, .87, .93, .93, .70, .90),
    (0.90, .15, .20, .89, .93, .50, .85, .89, .91, .73, .94),
    (0.20, .15, .20, .88, .92, .50, .84, .88, .90, .74, .96),
    (-0.60, .15, .20, .89, .93, .52, .87, .89, .93, .72, .96),
    (-1.35, .16, .21, .94, 1.00, .54, .93, .95, .99, .66, .98),
    (-1.80, .19, .24, .90, .96, .53, .88, .92, .93, .61, .96),
    (-2.15, .26, .31, .81, .87, .52, .81, .83, .87, .55, .92),
    (-2.40, .34, .39, .62, .69, .52, .70, .65, .75, .43, .80)],
    axle_f=1.50, axle_r=-1.36, r_f=0.36, r_r=0.37, w_f=0.27, w_r=0.32, hub_f=0.845, hub_r=0.85, flare=[0.018, 0.038],
    roll=(0.085, 0.060),
    gh=dict(top=[(-1.98, None), (-1.35, 1.17), (-0.82, 1.315), (-0.38, 1.345), (-0.02, 1.29), (0.55, None)],
            tumble=0.21, win=(-1.22, -0.90, -0.12, 0.25), pillars=[(-0.80, -0.74, 0.06)], rear_glass=(-1.82, -1.05), windscreen=(-0.06, 0.49), frame="chrome"),
    front=dict(sweep=0.26, pow=2.2, rake=[(0.2, 0.08), (0.36, 0.0), (0.52, 0.0), (0.72, 0.10), (0.85, 0.2)], lower_z=0.25, wref=0.85),
    rear=dict(sweep=0.12, pow=2.2, rake=[(0.3, 0.10), (0.55, 0.0), (0.72, 0.02), (0.9, 0.14)], lower_z=0.43, wref=0.85),
    rim=rim_spec(n=15, wh=0.014, wr=0.022, dish=0.045, mat="chrome", cap="chrome", tyre=0.074),
    seat=(-0.37, -0.46, 0.48), dress=d_karayel)


# ====================================================================== golge: dark angular low coupe
def d_golge(c, w0, w1, w2):
    common(c, [0.50, -0.56], [], 0.50, mirror="blade", split=False, lip="black", skirt="black")
    c.splitter(0.09, 0.14, "carbon")
    # two thin angled light slits
    lamp = [(0.34, 0.405, 0.435), (0.62, 0.41, 0.47), (0.82, 0.455, 0.50)]
    c.face_patch("black", "front", [(x, lo - 0.022, hi_ + 0.012) for x, lo, hi_ in lamp], 0.006, 14, 3)
    c.face_line("light_front", "front", [(0.36, 0.424), (0.62, 0.452), (0.82, 0.488)], 0.012, 0.014)
    c.face_line("light_front", "front", [(0.66, 0.425), (0.80, 0.452)], 0.008, 0.014)
    g = [(0.0, 0.22, 0.36), (0.26, 0.22, 0.36), (0.36, 0.29, 0.31)]
    c.face_patch("black", "front", g, 0.006, 10, 3)
    mesh_grille(c, "front", 0.28, 0.23, 0.35, "rim_dark")
    side = [(0.46, 0.27, 0.28), (0.60, 0.20, 0.37), (0.80, 0.22, 0.40), (0.86, 0.28, 0.34)]
    c.face_patch("black", "front", side, 0.006, 12, 3)
    frame(c, "front", side, 0.011, "carbon")
    c.face_line("carbon", "front", [(0.30, 0.215), (0.44, 0.37), (0.0, 0.385)], 0.010, 0.012)
    # bonnet creases and vents
    c.top_line("black", [(0.14, 0.95), (0.40, 2.08)], 0.008)
    c.top_patch("black", [(1.62, 0.26, 0.34), (1.20, 0.30, 0.54)], 0.006, 8, 4)
    # deep side intake with a knife edge
    c.side_patch("black", [(-0.42, 0.50, 0.53), (-0.72, 0.38, 0.72), (-0.92, 0.34, 0.80)], 0.006, 12, 4)
    c.side_line("carbon", [(-0.90, 0.82), (-0.40, 0.515), (-0.93, 0.32)], 0.030, 0.012)
    c.side_line("black", [(1.0, 0.33), (-0.40, 0.44)], 0.012, 0.004)
    # engine cover louvres
    for i, y in enumerate((-1.02, -1.16, -1.30, -1.44)):
        xs = np.linspace(0, 0.44 - 0.03 * i, 7)
        zz = [c.gtop(y)[2] if y > c.gy0 + 0.02 else c.deck_z(0, y) for _ in xs]
        G = np.array([[(x, y + 0.035 - 0.06 * x, zz[0] + 0.004 - 0.02 * (x / 0.5) ** 2) for x in xs],
                      [(x, y - 0.045 - 0.06 * x, zz[0] + 0.030 - 0.02 * (x / 0.5) ** 2) for x in xs]])
        N = grid_normals(G)
        if N[..., 2].mean() < 0:
            N = -N
        c.m.grid("carbon", G, N, True)
    # tail: one broken light line in the shape of a shallow bird
    c.face_patch("black", "rear", [(0.0, 0.60, 0.90), (0.84, 0.60, 0.90)], 0.006, 12, 3)
    c.face_line("light_rear", "rear", [(0.0, 0.78), (0.28, 0.78), (0.42, 0.845), (0.80, 0.86)], 0.017, 0.016)
    c.face_line("light_brake", "rear", [(0.44, 0.755), (0.56, 0.80), (0.80, 0.81)], 0.009, 0.016)
    c.plate("rear", 0.665, 0.18, 0.085)
    c.face_line("carbon", "rear", [(0.86, 0.90), (0.86, 0.45), (0.66, 0.32)], 0.022, 0.012)
    stock_exhaust_and_diffuser(c, (0.30,), 0.45, 0.055, 1.6, (0.0, 0.22, 0.46))
    c.ducktail(w0, -2.12, -0.02, mat="carbon")
    c.ducktail(w1, -2.10, 0.09, mat="carbon")
    gt_wing(c, w2, -2.04, 1.27, 0.92, 0.50, chord=0.30, endplate=0.18, sweep=0.10, support="swan")


GOLGE = car([
    (2.25, .15, .18, .70, .78, .30, .48, .74, .52, .50, .50),
    (2.00, .12, .16, .87, .93, .34, .60, .90, .65, .60, .60),
    (1.38, .12, .16, .93, .98, .40, .80, .95, .85, .68, .71),
    (0.75, .12, .16, .89, .93, .42, .77, .90, .83, .73, .81),
    (0.20, .12, .16, .87, .92, .45, .78, .88, .83, .73, .85),
    (-0.60, .12, .16, .90, .95, .50, .85, .91, .90, .72, .91),
    (-1.30, .13, .17, .96, 1.01, .56, .95, .97, 1.00, .68, .97),
    (-1.75, .17, .21, .95, 1.00, .58, .96, .96, 1.01, .67, 1.00),
    (-2.05, .24, .28, .91, .97, .58, .95, .93, 1.00, .66, .99),
    (-2.20, .30, .34, .87, .94, .58, .93, .90, .98, .63, .97)],
    axle_f=1.38, axle_r=-1.30, r_f=0.35, r_r=0.36, w_f=0.28, w_r=0.33, hub_f=0.85, hub_r=0.845, gap=0.055, flare=[0.012, 0.02],
    roll=(0.018, 0.012),
    gh=dict(top=[(-1.48, None), (-0.88, 1.09), (-0.48, 1.17), (-0.05, 1.175), (0.15, 1.13), (0.95, None)],
            tumble=0.23, crown=0.022, bulge=0.004, round=3.0, win=(-0.90, -0.70, 0.0, 0.46), rear_glass=(-1.30, -0.75), windscreen=(0.13, 0.89),
            roof_mat="black", pillar_mat="black"),
    front=dict(sweep=0.34, pow=1.6, rake=[(0.12, 0.0), (0.30, 0.0), (0.50, 0.12), (0.60, 0.20)], lower_z=0.38),
    rear=dict(sweep=0.05, pow=4.0, rake=[(0.2, 0.16), (0.55, 0.02), (0.75, 0.0), (1.05, 0.0)], lower_z=0.55, lower_mat="black"),
    rim=rim_spec(n=9, twist=0.42, wh=0.030, wr=0.052, dish=0.015, mat="rim_dark", lip="rim_dark", cap="accent", tyre=0.066),
    seat=(-0.36, -0.20, 0.37), dress=d_golge)


# ====================================================================== atmaca: track car
def d_atmaca(c, w0, w1, w2):
    common(c, [0.48, -0.52], [], 0.48, mirror="blade", split=False, lip="carbon")
    c.splitter(0.14, 0.12, "carbon", 0.86)
    c.face_line("accent", "front", [(0.0, 0.118), (0.74, 0.118)], 0.008, 0.118)
    for x in (0.34,):
        c.face_line("chrome", "front", [(x, 0.33), (x, 0.33)], 0.001, 0.0)
        p = c.face_pt("front", x, 0.34, 0.01)[0]
        tube(c.m, "chrome", [p, V(x, p[1] + 0.085, 0.13)], 0.009, 6, True)
    # dive planes on the corners
    for z, dy in ((0.30, 0.0), (0.45, 0.06)):
        y = c.face_y("front", 0.82, z) - 0.05 - dy
        prism(c.m, "carbon", [(y - 0.20, z + 0.07), (y + 0.02, z - 0.015), (y + 0.02, z - 0.030), (y - 0.20, z + 0.055)], 0.80, 1.02, True)
    lamp = [(0.56, 0.40, 0.46), (0.68, 0.385, 0.50), (0.80, 0.41, 0.50)]
    c.face_patch("black", "front", lamp, 0.006)
    for x, z in ((0.63, 0.435), (0.74, 0.452)):
        c.round_lamp("front", x, z, 0.036, off=0.012, bezel="rim_dark")
    mouth = [(0.0, 0.18, 0.40), (0.34, 0.18, 0.40), (0.48, 0.22, 0.34)]
    c.face_patch("black", "front", mouth, 0.006, 12, 4)
    mesh_grille(c, "front", 0.38, 0.20, 0.38, "rim_dark")
    frame(c, "front", mouth, 0.014, "carbon")
    c.face_patch("black", "front", [(0.58, 0.19, 0.33), (0.82, 0.22, 0.32)], 0.006)
    # nostrils in the bonnet, louvres over the wheels
    c.top_patch("black", [(1.92, 0.06, 0.34), (1.62, 0.10, 0.36), (1.30, 0.20, 0.32)], 0.006, 8, 4)
    for i in range(5):
        y = 1.64 - 0.105 * i
        c.top_patch("black", [(y, 0.66, 0.84), (y - 0.045, 0.66, 0.84)], 0.007, 3, 4)
    # side exit and air box
    c.side_patch("black", [(-0.46, 0.46, 0.50), (-0.78, 0.34, 0.66), (-0.93, 0.33, 0.70)], 0.006, 10, 4)
    c.side_line("carbon", [(-0.92, 0.72), (-0.45, 0.48), (-0.94, 0.31)], 0.034, 0.014)
    c.side_line("accent", [(0.98, 0.19), (-0.80, 0.19)], 0.020, 0.040)
    # roof scoop and shark fin
    c.scoop(0.02, 0.17, 0.12, 0.62)
    fin = [(-0.55, c.gtop(-0.55)[2] - 0.05), (-0.62, c.gtop(-0.55)[2] + 0.05), (-1.80, 1.14), (-1.95, 1.13), (-1.88, c.deck_z(0, -1.88) - 0.02), (-1.30, c.gtop(-1.30)[2] - 0.06)]
    prism(c.m, "paint", fin, -0.012, 0.012)
    # tail
    c.face_patch("black", "rear", [(0.0, 0.40, 0.76), (0.82, 0.40, 0.76)], 0.006, 10, 3)
    mesh_grille(c, "rear", 0.80, 0.42, 0.60, "rim_dark", 0.06)
    c.face_line("light_rear", "rear", [(0.46, 0.72), (0.80, 0.72), (0.82, 0.60)], 0.018, 0.016)
    c.face_line("light_brake", "rear", [(0.56, 0.665), (0.75, 0.665)], 0.014, 0.016)
    c.face_line("light_brake", "rear", [(0.0, 0.70), (0.11, 0.70)], 0.014, 0.016)
    c.plate("rear", 0.52, 0.18, 0.085)
    stock_exhaust_and_diffuser(c, (0.11,), 0.62, 0.070, 1.0, (0.0, 0.2, 0.42, 0.64))
    # huge swan neck wing
    c.wing(w0, -2.06, 1.34, 0.98, 0.38, "swan", 0.40, foot_y=-1.90, endplate=0.30, sweep=0.04)
    c.wing(w1, -2.08, 1.18, 0.86, 0.26, "post", 0.40, endplate=0.14)
    c.wing(w2, -2.08, 1.46, 1.02, 0.40, "swan", 0.40, foot_y=-1.90, endplate=0.34, sweep=0.04, blade_mat="paint")
    c.wing(w2, -2.20, 1.20, 0.96, 0.18, "post", 0.44, endplate=0.0)


ATMACA = car([
    (2.28, .15, .17, .76, .80, .28, .46, .76, .50, .50, .50),
    (2.05, .11, .15, .90, .94, .32, .58, .91, .63, .56, .58),
    (1.40, .11, .15, .94, .98, .40, .83, .95, .87, .62, .70),
    (0.80, .11, .15, .86, .90, .42, .75, .87, .81, .62, .80),
    (0.20, .11, .15, .82, .86, .45, .72, .83, .78, .62, .81),
    (-0.50, .11, .15, .88, .93, .48, .80, .89, .86, .60, .86),
    (-1.30, .12, .16, .96, 1.01, .52, .90, .97, .95, .56, .91),
    (-1.75, .17, .21, .94, .99, .52, .88, .95, .93, .54, .90),
    (-2.10, .27, .31, .89, .94, .52, .83, .90, .88, .53, .86),
    (-2.23, .33, .37, .85, .90, .52, .80, .86, .85, .51, .83)],
    axle_f=1.40, axle_r=-1.30, r_f=0.345, r_r=0.36, w_f=0.30, w_r=0.35, hub_f=0.855, hub_r=0.85, gap=0.052, flare=[0.02, 0.028],
    gh=dict(top=[(-1.38, None), (-0.70, 1.09), (-0.30, 1.18), (0.06, 1.17), (0.25, 1.11), (0.98, None)],
            tumble=0.17, win=(-0.66, -0.50, 0.05, 0.48), rear_glass=(-1.15, -0.68), windscreen=(0.22, 0.92), roof_mat="carbon", pillar_mat="black", round=2.0),
    front=dict(sweep=0.28, pow=2.0, rake=[(0.12, 0.0), (0.32, 0.0), (0.50, 0.14), (0.6, 0.22)], lower_z=0.40),
    rear=dict(sweep=0.05, pow=3.5, rake=[(0.2, 0.18), (0.45, 0.03), (0.65, 0.0), (0.95, 0.0)], lower_z=0.40, lower_mat="black"),
    rim=rim_spec(n=10, wh=0.022, wr=0.032, dish=0.012, mat="rim_dark", lip="rim_dark", ring="accent", cap="accent", tyre=0.07),
    seat=(-0.30, -0.16, 0.37), dress=d_atmaca)


# ====================================================================== yildirim: low wide hypercar
def d_yildirim(c, w0, w1, w2):
    common(c, [0.74, -0.34], [], 0.72, mirror="blade", split=False, lip="carbon")
    c.splitter(0.08, 0.13, "carbon")
    # Y shaped day lights
    lamp = [(0.46, 0.355, 0.40), (0.62, 0.33, 0.455), (0.84, 0.385, 0.47)]
    c.face_patch("black", "front", lamp, 0.006, 12, 3)
    c.face_line("light_front", "front", [(0.83, 0.455), (0.66, 0.40), (0.48, 0.375)], 0.011, 0.014)
    c.face_line("light_front", "front", [(0.66, 0.40), (0.63, 0.34)], 0.011, 0.014)
    c.disc("light_front", c.face_pt("front", 0.74, 0.415, 0.01)[0], V(0, 1, 0), 0.020)
    mouth = [(0.10, 0.17, 0.33), (0.40, 0.17, 0.31), (0.56, 0.20, 0.27)]
    side = [(0.62, 0.18, 0.30), (0.86, 0.20, 0.34)]
    for s in (mouth, side):
        c.face_patch("black", "front", s, 0.006, 12, 3)
        frame(c, "front", s, 0.011, "carbon")
    mesh_grille(c, "front", 0.40, 0.19, 0.30, "rim_dark")
    c.face_line("glow", "front", [(0.0, 0.355), (0.30, 0.36)], 0.006, 0.01)
    # hollows through the bonnet and over the front wheels
    c.top_patch("black", [(1.96, 0.10, 0.28), (1.55, 0.16, 0.44), (1.22, 0.30, 0.42)], 0.006, 10, 5)
    c.top_line("carbon", [(0.08, 1.25), (0.08, 2.20)], 0.022, 0.006)
    # the great side scoop
    c.side_patch("black", [(0.00, 0.44, 0.47), (-0.55, 0.26, 0.70), (-0.92, 0.24, 0.76)], 0.006, 16, 5)
    c.side_line("paint", [(-0.90, 0.80), (-0.45, 0.66), (0.04, 0.47)], 0.075, 0.030)
    c.side_line("carbon", [(0.04, 0.44), (-0.55, 0.245), (-0.93, 0.225)], 0.045, 0.018)
    c.side_line("glow", [(0.90, 0.165), (-0.84, 0.165)], 0.012, 0.040)
    # spine and engine slats
    for i in range(5):
        y = -0.95 - 0.15 * i
        zz = max(c.gtop(y)[2], c.deck_z(0.0, y))
        G = np.array([[(x, y + 0.03 - 0.05 * x, zz + 0.006 - 0.03 * (x / 0.4) ** 2) for x in np.linspace(0, 0.36 - 0.03 * i, 6)],
                      [(x, y - 0.05 - 0.05 * x, zz + 0.022 - 0.03 * (x / 0.4) ** 2) for x in np.linspace(0, 0.36 - 0.03 * i, 6)]])
        N = grid_normals(G)
        if N[..., 2].mean() < 0:
            N = -N
        c.m.grid("black", G, N, True)
    # tail: C shaped lamps, four pipes in the middle
    c.face_patch("black", "rear", [(0.0, 0.40, 0.75), (0.84, 0.40, 0.75)], 0.006, 12, 3)
    c.face_line("light_rear", "rear", [(0.46, 0.715), (0.82, 0.715), (0.82, 0.52), (0.56, 0.52)], 0.017, 0.018)
    c.face_line("light_brake", "rear", [(0.54, 0.65), (0.74, 0.65)], 0.012, 0.018)
    c.face_line("light_brake", "rear", [(0.60, 0.59), (0.74, 0.59)], 0.012, 0.018)
    mesh_grille(c, "rear", 0.40, 0.46, 0.72, "rim_dark", 0.06)
    for x, z in ((0.09, 0.61), (0.27, 0.61)):
        c.exhaust("rear", x, z, 0.062, 1.0)
    c.plate("rear", 0.455, 0.17, 0.08)
    c.diffuser((0.0, 0.22, 0.44, 0.66), 0.34, 0.31)
    c.wing(w0, -2.14, 0.945, 0.90, 0.22, "post", 0.48, endplate=0.08, sweep=0.06, mat="carbon")
    c.wing(w1, -2.13, 1.04, 0.94, 0.26, "post", 0.48, endplate=0.10, sweep=0.06, mat="carbon", blade_mat="paint")
    c.wing(w2, -2.04, 1.22, 0.99, 0.34, "swan", 0.42, foot_y=-1.86, endplate=0.20, sweep=0.10)


YILDIRIM = car([
    (2.30, .14, .16, .74, .80, .28, .44, .76, .48, .52, .46),
    (2.05, .11, .15, .90, .96, .32, .54, .93, .59, .60, .54),
    (1.42, .11, .15, .97, 1.03, .40, .79, 1.00, .84, .66, .66),
    (0.90, .11, .15, .91, .96, .42, .73, .93, .79, .70, .75),
    (0.30, .11, .15, .86, .92, .42, .70, .89, .76, .70, .77),
    (-0.50, .11, .15, .90, .97, .50, .80, .93, .86, .68, .83),
    (-1.32, .12, .16, .98, 1.04, .55, .92, 1.01, .96, .62, .90),
    (-1.80, .18, .22, .96, 1.02, .55, .88, .98, .92, .60, .86),
    (-2.10, .28, .32, .91, .97, .54, .81, .93, .85, .58, .80),
    (-2.25, .34, .38, .87, .93, .54, .78, .89, .82, .56, .77)],
    axle_f=1.42, axle_r=-1.32, r_f=0.35, r_r=0.372, w_f=0.30, w_r=0.37, hub_f=0.885, hub_r=0.88, gap=0.05, flare=[0.015, 0.022],
    roll=(0.040, 0.028),
    gh=dict(top=[(-1.62, None), (-0.92, 1.03), (-0.35, 1.125), (0.14, 1.135), (0.40, 1.08), (1.22, None)],
            tumble=0.25, crown=0.03, win=(-0.66, -0.42, 0.20, 0.66), rear_glass=(-1.40, -0.72), windscreen=(0.36, 1.15), roof_mat="carbon", pillar_mat="black"),
    front=dict(sweep=0.36, pow=1.8, rake=[(0.12, 0.0), (0.30, 0.0), (0.48, 0.14), (0.6, 0.24)], lower_z=0.34),
    rear=dict(sweep=0.06, pow=3.5, rake=[(0.2, 0.18), (0.45, 0.02), (0.65, 0.0), (0.9, 0.02)], lower_z=0.45, lower_mat="black"),
    rim=rim_spec(n=6, split=0.13, wh=0.045, wr=0.026, dish=0.055, mat="rim", lip="rim_dark", ring="glow", cap="rim_dark", tyre=0.062),
    seat=(-0.32, -0.04, 0.33), dress=d_yildirim)


# ====================================================================== zirve: the legend's car
def d_zirve(c, w0, w1, w2):
    common(c, [0.82, -0.42], [], 0.80, mirror="blade", split=False, lip="carbon")
    c.splitter(0.10, 0.125, "carbon")
    # light signature: a blade across the nose ending in two fangs
    c.face_patch("black", "front", [(0.0, 0.30, 0.385), (0.62, 0.30, 0.40), (0.84, 0.33, 0.47)], 0.006, 18, 3)
    c.face_line("light_front", "front", [(0.0, 0.352), (0.60, 0.352), (0.82, 0.45)], 0.010, 0.014)
    c.face_line("light_front", "front", [(0.60, 0.352), (0.70, 0.22), (0.80, 0.19)], 0.010, 0.014)
    c.face_line("glow", "front", [(0.66, 0.38), (0.80, 0.42)], 0.008, 0.016)
    mouth = [(0.0, 0.17, 0.27), (0.44, 0.17, 0.27), (0.56, 0.20, 0.25)]
    c.face_patch("black", "front", mouth, 0.006, 12, 3)
    mesh_grille(c, "front", 0.46, 0.18, 0.26, "rim_dark")
    c.face_patch("black", "front", [(0.72, 0.21, 0.30), (0.88, 0.25, 0.34)], 0.006)
    # channel down the low nose between the two tall wings, lit edges
    c.top_patch("black", [(2.20, 0.06, 0.20), (1.75, 0.10, 0.36), (1.40, 0.20, 0.34)], 0.006, 10, 5)
    c.top_line("glow", [(0.50, 1.95), (0.60, 1.45), (0.66, 0.95)], 0.012, 0.008)
    # flanks: floating blade with light along the sill
    c.side_patch("black", [(0.55, 0.30, 0.34), (-0.35, 0.26, 0.64), (-0.92, 0.24, 0.80)], 0.006, 18, 5)
    c.side_line("paint", [(-0.90, 0.83), (-0.35, 0.66), (0.20, 0.45), (0.95, 0.36)], 0.065, 0.032)
    c.side_line("glow", [(0.95, 0.335), (0.20, 0.42), (-0.35, 0.63), (-0.90, 0.80)], 0.013, 0.038)
    c.side_line("glow", [(1.00, 0.165), (-0.82, 0.165)], 0.012, 0.040)
    # canopy spine running into a fin
    ys = np.linspace(-0.30, -1.55, 9)
    fin = [(float(y), c.gtop(float(y))[2] - 0.02) for y in ys]
    fin += [(-2.06, c.deck_z(0, -2.06) + 0.02), (-2.12, 1.10), (-1.75, 1.17), (-0.95, 1.20), (-0.45, 1.19)]
    for a, b in zip(ys, ys[1:]):
        za, zb = c.gtop(float(a))[2] - 0.03, c.gtop(float(b))[2] - 0.03
        ta = float(np.interp(a, [-2.12, -1.75, -0.95, -0.45, -0.30], [1.08, 1.16, 1.20, 1.185, 1.15]))
        tb = float(np.interp(b, [-2.12, -1.75, -0.95, -0.45, -0.30], [1.08, 1.16, 1.20, 1.185, 1.15]))
        prism(c.m, "paint", [(a, za), (a, max(ta, za + 0.04)), (b, max(tb, zb + 0.04)), (b, zb)], -0.013, 0.013)
    z155 = c.gtop(-1.55)[2]
    prism(c.m, "paint", [(-1.55, z155 - 0.04), (-1.55, 1.172), (-2.06, 1.10), (-1.95, c.deck_z(0, -1.95) - 0.02)], -0.013, 0.013)
    tube(c.m, "glow", [V(0, -0.50, 1.195), V(0, -0.95, 1.205), V(0, -1.75, 1.165), V(0, -2.05, 1.105)], 0.007, 5, False)
    # tail: a ring of light all the way around
    c.face_patch("black", "rear", [(0.0, 0.42, 0.75), (0.82, 0.42, 0.74)], 0.006, 14, 3)
    c.face_line("light_rear", "rear", [(0.0, 0.725), (0.66, 0.725), (0.82, 0.64), (0.76, 0.50), (0.56, 0.45)], 0.017, 0.018)
    c.face_line("light_brake", "rear", [(0.0, 0.665), (0.52, 0.665)], 0.009, 0.018)
    mesh_grille(c, "rear", 0.52, 0.45, 0.64, "rim_dark", 0.06)
    p = c.face_pt("rear", 0.0, 0.555, 0.0)[0]
    c.ring("chrome", p + V(0, -0.05, 0), V(0, -1, 0), 0.105, 0.022, False)
    c.ring("glow", p + V(0, -0.052, 0), V(0, -1, 0), 0.078, 0.009, False)
    c.disc("black", p + V(0, -0.02, 0), V(0, -1, 0), 0.10, False)
    c.exhaust("rear", 0.34, 0.53, 0.050, 1.5, "rim_dark")
    c.plate("rear", 0.345, 0.16, 0.07)
    c.diffuser((0.0, 0.22, 0.44, 0.66), 0.36, 0.30, "carbon")
    # two piece wing carried by the end fences
    for s in (1, -1):
        y = -1.55
        prism(w0, "paint", [(y, c.deck_z(0.80, y) - 0.03), (-2.20, c.deck_z(0.74, -2.15) - 0.03), (-2.33, 1.08), (-2.14, 1.08)], s * 0.90 - 0.012, s * 0.90 + 0.012)
    c.wing(w0, -2.17, 1.045, 0.90, 0.22, "none", 0.4, endplate=0.0, sweep=0.03, mat="carbon")
    tube(w0, "glow", [V(0.914, -2.33, 1.08), V(0.914, -2.14, 1.08), V(0.914, -1.80, c.deck_z(0.8, -1.8) + 0.06)], 0.006, 5, True)
    c.wing(w1, -2.17, 1.05, 0.90, 0.22, "post", 0.46, endplate=0.12, sweep=0.04)
    c.wing(w2, -2.08, 1.34, 1.00, 0.36, "swan", 0.46, foot_y=-1.88, endplate=0.26, sweep=0.08, blade_mat="paint")


ZIRVE = car([
    (2.40, .14, .16, .62, .70, .28, .42, .66, .46, .42, .41),
    (2.12, .11, .15, .86, .93, .32, .56, .90, .63, .56, .46),
    (1.48, .11, .15, .97, 1.03, .42, .84, 1.00, .91, .66, .63),
    (0.90, .11, .15, .90, .95, .40, .72, .91, .80, .64, .74),
    (0.20, .11, .15, .84, .90, .40, .66, .86, .72, .62, .74),
    (-0.50, .11, .15, .90, .97, .48, .78, .93, .84, .62, .82),
    (-1.32, .12, .16, .99, 1.06, .55, .93, 1.02, .99, .56, .90),
    (-1.80, .18, .22, .96, 1.02, .55, .90, .98, .95, .54, .86),
    (-2.15, .28, .32, .89, .96, .54, .84, .92, .89, .52, .80),
    (-2.32, .34, .38, .84, .90, .54, .80, .86, .85, .50, .76)],
    axle_f=1.48, axle_r=-1.32, r_f=0.36, r_r=0.375, w_f=0.30, w_r=0.37, hub_f=0.885, hub_r=0.89, gap=0.048, flare=[0.012, 0.015],
    roll=(0.065, 0.045),
    gh=dict(top=[(-1.72, None), (-0.92, 1.06), (-0.30, 1.165), (0.30, 1.15), (0.80, 1.00), (1.45, None)],
            tumble=0.30, crown=0.04, bulge=0.035, round=2.0, win=(-1.05, -0.50, 0.42, 1.10), rear_glass=(-1.25, -0.45), windscreen=(0.10, 1.40),
            roof_mat="paint", pillar_mat="paint", rail="paint", frameless=True),
    front=dict(sweep=0.40, pow=1.7, rake=[(0.12, 0.0), (0.30, 0.0), (0.46, 0.14), (0.6, 0.28)], lower_z=0.30),
    rear=dict(sweep=0.08, pow=3.0, rake=[(0.2, 0.18), (0.45, 0.02), (0.65, 0.0), (0.9, 0.03)], lower_z=0.43, lower_mat="black"),
    rim=rim_spec(kind="disc", n=5, mat="rim_dark", lip="chrome", ring="glow", cap="glow", tyre=0.062),
    seat=(0.0, -0.02, 0.35), dress=d_zirve)


# ====================================================================== devriye: police saloon
def d_devriye(c, w0, w1, w2):
    common(c, [0.62, -0.34, -1.02], [(-0.08, 0.83), (-0.76, 0.85)], 0.60, bonnet=(0.66, 0.92, 2.05), deck=(0.60, -1.68, -2.18))
    lamp = [(0.44, 0.60, 0.69), (0.66, 0.59, 0.715), (0.80, 0.625, 0.72)]
    c.face_patch("glass_dark", "front", lamp, 0.006)
    c.face_line("light_front", "front", [(0.46, 0.672), (0.64, 0.69), (0.79, 0.70)], 0.012, 0.014)
    c.round_lamp("front", 0.60, 0.638, 0.034, off=0.012)
    frame(c, "front", lamp, 0.008, "chrome")
    g = [(0.0, 0.53, 0.695), (0.30, 0.53, 0.695), (0.40, 0.58, 0.68)]
    c.face_patch("black", "front", g, 0.006, 12, 3)
    bars(c, "front", 0.0, 0.36, (0.57, 0.615, 0.66), 0.008)
    frame(c, "front", g, 0.012)
    low = [(0.0, 0.26, 0.45), (0.56, 0.26, 0.45), (0.74, 0.31, 0.43)]
    c.face_patch("black", "front", low, 0.006, 12, 3)
    mesh_grille(c, "front", 0.56, 0.28, 0.43)
    # push bar
    for x in (0.24,):
        a = c.face_pt("front", x, 0.30, 0.09)[0]
        b = c.face_pt("front", x, 0.66, 0.10)[0]
        tube(c.m, "black", [a + V(0, -0.09, 0), a, b, b + V(0, -0.09, 0)], 0.028, 8, True)
    for z in (0.42, 0.60):
        c.face_line("black", "front", [(0.0, z), (0.42, z)], 0.022, 0.10, True, 6)
    for x in (0.34, 0.41):
        c.face_patch("siren_blue" if x > 0.36 else "siren_red", "front", [(x - 0.028, 0.475, 0.51), (x + 0.028, 0.475, 0.51)], 0.02, 3, 2)
    c.plate("front", 0.36, 0.15, 0.075, "34 PLS")
    t = [(0.46, 0.68, 0.87), (0.66, 0.68, 0.875), (0.80, 0.70, 0.87)]
    c.face_patch("light_rear", "rear", t, 0.008)
    c.face_patch("light_brake", "rear", [(0.52, 0.755, 0.80), (0.78, 0.755, 0.80)], 0.014)
    c.face_patch("glass_dark", "rear", [(0.52, 0.715, 0.735), (0.76, 0.715, 0.735)], 0.014)
    frame(c, "rear", t, 0.010, "chrome")
    c.face_line("chrome", "rear", [(0.0, 0.83), (0.42, 0.83)], 0.012, 0.012)
    c.plate("rear", 0.66, 0.19, 0.09, "34 PLS")
    c.face_line("black", "rear", [(0.0, 0.545), (0.80, 0.545)], 0.010, 0.004)
    stock_exhaust_and_diffuser(c, (0.46,), 0.37, 0.060, 1.5, (0.0, 0.2))
    # lettering: doors, bonnet and boot
    c.side_text("POLİS", -0.20, 0.50, 0.215, 0.14, 0.065, "paint", 0.040, 0.008)
    c.side_line("paint", [(0.86, 0.40), (-0.94, 0.40)], 0.050, 0.006)
    c.side_line("accent", [(0.86, 0.345), (-0.94, 0.345)], 0.022, 0.006)
    c.face_text("rear", "POLİS", 0.0, 0.90, 0.075, 0.055, 0.028, 0.012, 0.015, "livery")
    # roof light bar
    y = -0.38
    z = c.gtop(y)[2] + 0.015
    for s in (1, -1):
        prism(c.m, "black", [(y + 0.10, z - 0.025), (y - 0.10, z - 0.025), (y - 0.08, z + 0.03), (y + 0.08, z + 0.03)], s * 0.36, s * 0.42)
    prism(c.m, "black", [(y + 0.13, z + 0.02), (y - 0.13, z + 0.02), (y - 0.12, z + 0.045), (y + 0.12, z + 0.045)], -0.62, 0.62)
    for s, mat in ((-1, "siren_red"), (1, "siren_blue")):
        lens = [(y + 0.12, z + 0.045), (y - 0.12, z + 0.045), (y - 0.09, z + 0.125), (y + 0.08, z + 0.125)]
        prism(c.m, mat, lens, s * 0.095, s * 0.61)
        for x in (0.27, 0.44):
            prism(c.m, "chrome", [(y + 0.125, z + 0.045), (y + 0.10, z + 0.11), (y + 0.092, z + 0.11), (y + 0.115, z + 0.045)], s * x - 0.006, s * x + 0.006)
    prism(c.m, "rim_white", [(y + 0.11, z + 0.045), (y - 0.11, z + 0.045), (y - 0.08, z + 0.12), (y + 0.075, z + 0.12)], -0.095, 0.095)
    if c.hi:     # aerial
        tube(c.m, "black", [V(0.3, -1.85, c.deck_z(0.3, -1.85)), V(0.3, -2.02, c.deck_z(0.3, -1.85) + 0.42)], 0.006, 4)


DEVRIYE = car([
    (2.30, .22, .26, .74, .80, .46, .66, .76, .71, .60, .72),
    (2.12, .16, .21, .86, .91, .48, .76, .87, .81, .66, .81),
    (1.75, .15, .20, .90, .94, .50, .83, .91, .88, .72, .89),
    (1.35, .15, .20, .91, .95, .50, .86, .92, .91, .74, .93),
    (0.80, .15, .20, .90, .93, .52, .88, .90, .94, .78, .97),
    (0.00, .15, .20, .90, .93, .52, .89, .90, .95, .79, .98),
    (-1.00, .15, .20, .90, .94, .54, .92, .91, .98, .76, .99),
    (-1.35, .16, .21, .91, .95, .55, .95, .92, 1.01, .73, 1.02),
    (-1.85, .20, .25, .89, .93, .56, .95, .90, 1.01, .71, 1.04),
    (-2.15, .26, .31, .85, .89, .56, .93, .86, .99, .68, 1.02),
    (-2.30, .30, .35, .80, .85, .56, .90, .82, .96, .65, .98)],
    axle_f=1.40, axle_r=-1.36, r_f=0.345, r_r=0.345, w_f=0.26, w_r=0.27, hub_f=0.83, hub_r=0.83, flare=[0.02, 0.025],
    zones={3: [(-1.02, 0.66, "livery")], 4: [(-1.02, 0.66, "livery")]},
    gh=dict(top=[(-1.68, None), (-1.15, 1.37), (-0.68, 1.46), (-0.08, 1.465), (0.15, 1.39), (0.90, None)],
            tumble=0.18, win=(-1.28, -1.00, 0.02, 0.56), pillars=[(-0.34, -0.34, 0.09)], rear_glass=(-1.58, -1.08), windscreen=(0.12, 0.84), roof_mat="livery"),
    front=dict(sweep=0.22, pow=2.4, rake=[(0.2, 0.06), (0.38, 0.0), (0.6, 0.0), (0.75, 0.10)], lower_z=0.47),
    rear=dict(sweep=0.11, pow=2.8, rake=[(0.2, 0.12), (0.45, 0.01), (0.8, 0.0), (1.05, 0.06)], lower_z=0.54),
    rim=rim_spec(kind="disc", n=8, mat="rim_dark", lip="rim_dark", cap="chrome", tyre=0.095),
    seat=(-0.38, -0.24, 0.54), dress=d_devriye)


ALL = {"poyraz": POYRAZ, "yagiz": YAGIZ, "doruk": DORUK, "kivilcim": KIVILCIM, "karayel": KARAYEL, "golge": GOLGE,
       "atmaca": ATMACA, "yildirim": YILDIRIM, "zirve": ZIRVE, "devriye": DEVRIYE}
