"""The six civilian traffic vehicles (<= 3000 triangles each), lofted by the same builder at low detail.
Node names: body, wheel_fl..wheel_rr. Order in the game: hatch, sedan, van, taxi, kamyon, otobus."""
import copy
from carlib import *
from car_parts import wheel, rim_spec, V
from car_family import Car, prism
from car_specs import car

for _n, _v in {"ind_l": ((0.8, 0.4, 0.03), 0.0, 0.3, (0.3, 0.12, 0.0)), "ind_r": ((0.8, 0.4, 0.03), 0.0, 0.3, (0.3, 0.12, 0.0))}.items():
    MATS[_n] = _v

RIM = rim_spec(kind="disc", n=6, mat="rim", lip="rim", tyre=0.09)


def lamps(c, z_f, z_r, x=0.62, w=0.20, h=0.09):
    c.face_patch("light_front", "front", [(x - w / 2, z_f - h / 2, z_f + h / 2), (x + w / 2, z_f - h / 2, z_f + h / 2)], 0.012, 4, 2)
    c.face_patch("light_rear", "rear", [(x - w / 2, z_r - h / 2, z_r + h / 2), (x + w / 2 - 0.08, z_r - h / 2, z_r + h / 2)], 0.012, 4, 2)
    c.face_patch("light_brake", "rear", [(x - w / 2, z_r - h / 2 - 0.07, z_r - h / 2 - 0.015), (x + w / 2 - 0.08, z_r - h / 2 - 0.07, z_r - h / 2 - 0.015)], 0.012, 4, 2)
    for end, z in (("front", z_f), ("rear", z_r)):
        sh = [(x + w / 2 - 0.065, z - h / 2, z + h / 2), (x + w / 2 + 0.045, z - h / 2, z + h / 2)]
        for side, mat in ((1, "ind_r"), (-1, "ind_l")):
            c.face_patch(mat, end, [(side * a, lo, hi) for a, lo, hi in (sh if side > 0 else sh[::-1])], 0.014, 3, 2, False)
    c.face_patch("black", "front", [(0, z_f - 0.10, z_f + 0.05), (x - w / 2 - 0.06, z_f - 0.10, z_f + 0.05)], 0.008, 4, 2)
    c.face_patch("plate", "front", [(0, z_f - 0.25, z_f - 0.15), (0.2, z_f - 0.25, z_f - 0.15)], 0.014, 3, 2)
    c.face_patch("plate", "rear", [(0, z_r - 0.20, z_r - 0.08), (0.2, z_r - 0.20, z_r - 0.08)], 0.014, 3, 2)


def common(c, mirror_y, mz=None):
    c.arches("black", 0.03)
    xb, zb = c.gbase(mirror_y)
    z = zb + 0.12
    x = xb + 0.17
    tube(c.m, "black", [V(xb - 0.03, mirror_y, z - 0.08), V(x, mirror_y - 0.02, z)], 0.02, 3, True)
    box(c.m, "paint", (x + 0.02, mirror_y - 0.03, z + 0.01), (0.12, 0.10, 0.11), True)


def d_small(c):
    lamps(c, 0.66, 0.80)
    common(c, c.sp["mirror_y"])


def d_taxi(c):
    d_small(c)
    y = -0.45
    z = c.gtop(y)[2]
    box(c.m, "black", (0, y, z + 0.015), (0.62, 0.24, 0.035))
    box(c.m, "sign", (0, y, z + 0.105), (0.56, 0.18, 0.15))
    # "TAKSİ" read from the front and from behind
    for face, sg in ((0.092, -1.0), (-0.092, 1.0)):
        x = -0.235
        for ch in "TAKSİ":
            for line in GL[ch]:
                pts = [np.array([x + u * 0.07, z + 0.06 + v * 0.085]) for u, v in line]
                for a, b in zip(pts, pts[1:]):
                    t = norm(b - a)
                    s = np.array([-t[1], t[0]]) * 0.008
                    q = [V(sg * p[0], y + face, p[1]) for p in (a - s, b - s, b + s, a + s)]
                    c.m.add("black", q, [V(0, 1 if face > 0 else -1, 0)] * 4, [(0, 1, 2), (0, 2, 3)])
            x += 0.097
    # checker band along the doors
    for i in range(14):
        y0 = 0.80 - 0.115 * i
        z0 = 0.60 + 0.055 * (i % 2)
        c.side_patch("black", [(y0, z0, z0 + 0.055), (y0 - 0.115, z0, z0 + 0.055)], 0.006, 2, 2)


def d_van(c):
    lamps(c, 0.78, 1.05, 0.66)
    common(c, 1.55)
    c.side_line("black", [(0.55, 0.45), (0.55, 1.85)], 0.015, 0.008)
    c.side_line("black", [(-0.65, 0.45), (-0.65, 1.85)], 0.015, 0.008)
    c.side_line("chrome", [(-0.75, 1.20), (-1.95, 1.20)], 0.025, 0.012)


def d_truck(c):
    lamps(c, 0.85, 0.95, 0.80, 0.22, 0.12)
    common(c, 2.55)
    # cargo box on the chassis
    for y0, y1, x, z0, z1, mat in ((1.25, -3.20, 1.14, 1.12, 2.95, "rim_white"), (1.27, -3.22, 1.155, 1.04, 1.14, "black"),
                                   (1.27, -3.22, 1.155, 2.93, 3.00, "chrome")):
        box(c.m, mat, (0, (y0 + y1) / 2, (z0 + z1) / 2), (x * 2, y0 - y1, z1 - z0))
    box(c.m, "paint", (0, -0.98, 2.05), (2.30, 4.0, 0.34))
    for y in (1.22, -3.19):
        for x in (1.135,):
            box(c.m, "chrome", (x, y, 2.035), (0.05, 0.09, 1.83), True)
    box(c.m, "black", (0, -3.215, 2.03), (0.03, 0.02, 1.72))
    box(c.m, "black", (0, -3.05, 0.62), (2.0, 0.10, 0.12))
    for s in (-0.6, 0.6):
        box(c.m, "light_amber", (s, 2.75, 2.66), (0.12, 0.06, 0.05))


def d_bus(c):
    lamps(c, 0.80, 0.90, 0.85, 0.24, 0.13)
    c.arches("black", 0.04)
    tube(c.m, "black", [V(1.05, 3.85, 2.45), V(1.34, 4.20, 2.30), V(1.36, 4.22, 1.95)], 0.03, 3, True)
    box(c.m, "black", (1.36, 4.22, 1.88), (0.10, 0.09, 0.34), True)
    box(c.m, "black", (0, 4.02, 2.74), (1.7, 0.06, 0.26))
    box(c.m, "light_amber", (0, 4.055, 2.74), (1.3, 0.02, 0.09))
    box(c.m, "rim_white", (0, -0.8, 3.09), (1.6, 3.0, 0.16))
    c.side_line("rim_white", [(3.9, 1.16), (-3.9, 1.16)], 0.10, 0.008)
    c.side_line("black", [(3.0, 0.42), (3.0, 1.34)], 0.03, 0.01, False, 1)
    c.side_line("black", [(-1.0, 0.42), (-1.0, 1.34)], 0.03, 0.01, False, 1)


from car_family import GLYPHS as GL
import numpy as np


def rows_small(rows):
    return rows


HATCH = car([
    (1.92, .24, .28, .74, .80, .50, .68, .76, .73, .58, .74),
    (1.65, .18, .24, .84, .88, .52, .80, .84, .86, .66, .88),
    (1.15, .18, .24, .85, .90, .54, .88, .85, .94, .72, .97),
    (0.60, .18, .24, .83, .87, .56, .90, .83, .97, .74, 1.00),
    (-1.20, .18, .24, .85, .89, .58, .98, .85, 1.04, .72, 1.06),
    (-1.70, .24, .30, .83, .87, .58, .98, .83, 1.04, .68, 1.05),
    (-1.92, .34, .40, .76, .81, .60, .94, .77, 1.00, .63, 1.01)],
    axle_f=1.22, axle_r=-1.20, r_f=0.32, r_r=0.32, w_f=0.22, w_r=0.22, hub_f=0.79, hub_r=0.79, flare=[0, 0], closed=True,
    gh=dict(top=[(-1.86, None), (-1.55, 1.45), (-1.05, 1.53), (0.05, 1.50), (0.82, None)], tumble=0.15,
            win=(-1.35, -1.33, 0.02, 0.50), pillars=[(-0.45, -0.45, 0.09)], rear_glass=(-1.82, -1.52), windscreen=(0.08, 0.76)),
    front=dict(sweep=0.18, pow=2.6, rake=[(0.2, 0.0), (0.5, 0.0), (0.75, 0.09)], lower_z=0.45),
    rear=dict(sweep=0.08, pow=3.0, rake=[(0.25, 0.08), (0.5, 0.0), (1.0, 0.05)], lower_z=0.50), mirror_y=0.68, dress=d_small)

SEDAN = car([
    (2.22, .26, .30, .74, .80, .50, .68, .76, .73, .60, .74),
    (1.95, .18, .24, .85, .89, .52, .78, .85, .84, .68, .85),
    (1.40, .18, .24, .87, .91, .54, .86, .86, .92, .73, .95),
    (0.80, .18, .24, .86, .89, .56, .90, .85, .97, .76, .99),
    (-1.00, .18, .24, .86, .90, .58, .94, .86, 1.00, .74, 1.02),
    (-1.75, .20, .26, .86, .89, .60, .96, .85, 1.02, .70, 1.05),
    (-2.22, .34, .40, .77, .82, .60, .92, .78, .98, .64, 1.00)],
    axle_f=1.36, axle_r=-1.34, r_f=0.33, r_r=0.33, w_f=0.23, w_r=0.23, hub_f=0.80, hub_r=0.80, flare=[0, 0], closed=True,
    gh=dict(top=[(-1.66, None), (-1.05, 1.43), (-0.55, 1.50), (0.10, 1.47), (0.95, None)], tumble=0.17,
            win=(-1.20, -0.95, 0.05, 0.62), pillars=[(-0.33, -0.33, 0.09)], rear_glass=(-1.55, -1.05), windscreen=(0.14, 0.90)),
    front=dict(sweep=0.18, pow=2.6, rake=[(0.2, 0.0), (0.5, 0.0), (0.75, 0.09)], lower_z=0.45),
    rear=dict(sweep=0.08, pow=3.0, rake=[(0.25, 0.10), (0.5, 0.0), (1.0, 0.04)], lower_z=0.50), mirror_y=0.78, dress=d_small)

VAN = car([
    (2.40, .30, .34, .78, .86, .60, .78, .82, .84, .66, .86),
    (2.10, .22, .28, .91, .96, .62, .92, .92, .99, .76, 1.02),
    (1.60, .22, .28, .93, .99, .66, 1.05, .96, 1.14, .88, 1.17),
    (0.50, .22, .28, .93, .99, .70, 1.12, .96, 1.20, .93, 1.23),
    (-1.80, .22, .28, .93, .99, .70, 1.12, .96, 1.20, .93, 1.23),
    (-2.40, .34, .40, .88, .94, .70, 1.08, .92, 1.18, .88, 1.20)],
    axle_f=1.55, axle_r=-1.45, r_f=0.36, r_r=0.36, w_f=0.25, w_r=0.25, hub_f=0.85, hub_r=0.85, flare=[0, 0], closed=True,
    gh=dict(top=[(-2.36, None), (-2.20, 1.98), (-1.80, 2.08), (0.90, 2.07), (1.35, 1.95), (2.12, None)], tumble=0.10, round=3.0,
            win=(0.62, 0.62, 1.30, 1.86), rear_glass=(-2.33, -2.25), windscreen=(1.36, 2.05)),
    front=dict(sweep=0.16, pow=2.6, rake=[(0.3, 0.0), (0.65, 0.0), (0.88, 0.08)], lower_z=0.52),
    rear=dict(sweep=0.05, pow=4.0, rake=[(0.3, 0.05), (0.6, 0.0), (1.3, 0.0)], lower_z=0.52), dress=d_van)

TRUCK = car([
    (3.30, .42, .48, .95, 1.04, .80, 1.05, 1.00, 1.14, .92, 1.18),
    (3.05, .34, .42, 1.06, 1.14, .84, 1.24, 1.11, 1.36, 1.04, 1.38),
    (1.55, .34, .42, 1.06, 1.14, .84, 1.28, 1.11, 1.40, 1.06, 1.42),
    (1.30, .55, .62, .70, .74, .80, .94, .72, .98, .66, .99),
    (-3.00, .55, .62, .70, .74, .80, .94, .72, .98, .66, .99),
    (-3.30, .60, .66, .66, .70, .80, .92, .68, .96, .62, .97)],
    axle_f=2.35, axle_r=-2.05, r_f=0.50, r_r=0.50, w_f=0.32, w_r=0.44, hub_f=0.98, hub_r=0.92, flare=[0, 0], closed=True, gap=0.07,
    gh=dict(top=[(1.34, None), (1.50, 2.60), (1.95, 2.74), (2.55, 2.68), (3.18, None)], tumble=0.09, round=3.0,
            win=(1.75, 1.75, 2.50, 2.95), rear_glass=(1.36, 1.38), windscreen=(2.55, 3.10)),
    front=dict(sweep=0.14, pow=3.0, rake=[(0.4, 0.0), (0.9, 0.0), (1.2, 0.06)], lower_z=0.72, wref=1.1),
    rear=dict(sweep=0.02, pow=4.0, rake=[(0.4, 0.0), (1.0, 0.0)], lower_z=0.9, lower_mat="black", mat="black"), dress=d_truck)

BUS = car([
    (4.20, .40, .46, 1.04, 1.14, .80, 1.10, 1.11, 1.22, 1.06, 1.24),
    (4.00, .30, .38, 1.15, 1.23, .84, 1.28, 1.20, 1.40, 1.14, 1.42),
    (-3.90, .30, .38, 1.15, 1.23, .84, 1.28, 1.20, 1.40, 1.14, 1.42),
    (-4.20, .40, .46, 1.06, 1.16, .84, 1.24, 1.13, 1.38, 1.08, 1.40)],
    axle_f=2.75, axle_r=-2.35, r_f=0.50, r_r=0.50, w_f=0.32, w_r=0.42, hub_f=1.02, hub_r=0.99, flare=[0, 0], closed=True, gap=0.07,
    gh=dict(top=[(-4.14, None), (-3.98, 2.90), (-3.5, 3.02), (3.3, 3.02), (3.85, 2.92), (4.14, None)], tumble=0.07, round=4.0, crown=0.10,
            win=(-3.70, -3.66, 3.55, 3.82), pillars=[(y, y, 0.10) for y in (-2.5, -1.3, -0.1, 1.1, 2.3)],
            rear_glass=(-4.10, -4.00), windscreen=(3.86, 4.10)),
    front=dict(sweep=0.10, pow=3.0, rake=[(0.4, 0.0), (1.4, 0.0)], lower_z=0.62, wref=1.2),
    rear=dict(sweep=0.06, pow=3.0, rake=[(0.4, 0.0), (1.4, 0.0)], lower_z=0.62, wref=1.2), dress=d_bus)

SPECS = {"trafik_hatch": HATCH, "trafik_sedan": SEDAN, "trafik_van": VAN, "trafik_taxi": dict(SEDAN, dress=d_taxi),
         "trafik_kamyon": TRUCK, "trafik_otobus": BUS}


def build(name):
    sp = copy.deepcopy(SPECS[name])
    c = Car(sp, 2)
    c.shell()
    c.greenhouse()
    sp["dress"](c)
    nodes = [("body", c.m, (0, 0, 0))]
    for n, sx, ai in (("fl", -1, 0), ("fr", 1, 0), ("rl", -1, 1), ("rr", 1, 1)):
        ya, R, W, hub = c.wheels[ai]
        nodes.append(("wheel_" + n, wheel(2, sx, R, W, RIM), (sx * hub, ya, R)))
    return nodes


def build_all():
    return [(n, build(n)) for n in SPECS]
