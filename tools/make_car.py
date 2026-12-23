#!/usr/bin/env python3
"""Writes every car GLB into assets/cars. All designs are original and invented for this game.

  make_car.py               all cars, wheels, driver and traffic
  make_car.py poyraz zirve  only these (names: the cars, wheels, driver, traffic)

carlib.py      mesh and glTF helpers        car_family.py  parametric body and dressing
car_specs.py   the ten lofted cars          car_falkon.py  the mid-engine Falkon GT
car_parts.py   wheels, rims, driver         car_traffic.py traffic vehicles
"""
import copy, os, sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carlib import Mesh, write_glb, caliper
from car_family import Car
from car_parts import wheel, option_wheels, driver_nodes, bust_nodes
import car_specs
import car_falkon
import car_traffic

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "cars")


def build_car(name, lod):
    sp = copy.deepcopy(car_specs.ALL[name])
    c = Car(sp, lod)
    c.shell()
    c.greenhouse()
    wings = [Mesh(), Mesh(), Mesh()]
    sp["dress"](c, *wings)
    nodes = [("body", c.m, (0, 0, 0))]
    for i, w in enumerate(wings):
        nodes.append(("wing%d" % i, w if w.tri_count() else None, (0, 0, 0)))
    for n, sx, ai in (("fl", -1, 0), ("fr", 1, 0), ("rl", -1, 1), ("rr", 1, 1)):
        ya, R, W, hub = c.wheels[ai]
        nodes.append(("wheel_" + n, wheel(lod, sx, R, W, sp["rim"]), (sx * hub, ya, R)))
        nodes.append(("caliper_" + n, caliper(lod, sx, R, W, ya > 0), (sx * hub, ya, R)))
    ex = 0.45
    nodes += [("seat", None, sp["seat"]), ("ex_0", None, (-ex, c.face_y("rear", ex, 0.37) - 0.04, 0.37)),
              ("ex_1", None, (ex, c.face_y("rear", ex, 0.37) - 0.04, 0.37))]
    lz = c.half_width_at("front", 0.6)
    zl = 0.62 if c.C["zc"](c.Y_NOSE) > 0.6 else 0.45
    nodes += [("lamp_l", None, (-0.62, c.face_y("front", 0.62, zl) - 0.05, zl)), ("lamp_r", None, (0.62, c.face_y("front", 0.62, zl) - 0.05, zl)),
              ("hood", None, (0.0, c.wheels[0][0] + 0.1, c.C["zc"](c.wheels[0][0]) + 0.05))]
    # exhaust positions of cars whose pipes are elsewhere
    pipes = {"atmaca": (0.11, 0.62), "yildirim": (0.18, 0.61), "kivilcim": (0.12, 0.355), "zirve": (0.34, 0.53), "golge": (0.30, 0.45),
             "karayel": (0.36, 0.41), "yagiz": (0.56, 0.335), "doruk": (0.48, 0.35), "poyraz": (0.42, 0.37), "devriye": (0.46, 0.37)}
    px, pz = pipes[name]
    nodes = [(n, m, (t[0] / ex * px, c.face_y("rear", px, pz) - 0.08, pz)) if n.startswith("ex_") else (n, m, t) for n, m, t in nodes]
    return nodes


def export(name, nodes, budget=0):
    tris = sum(m.tri_count() for n, m, _ in nodes if m is not None and n not in ("wing1", "wing2"))
    write_glb(os.path.join(OUT, name + ".glb"), nodes)
    print("%-22s %6d tris %s" % (name, tris, "" if not budget else ("OK" if tris <= budget else "OVER %d" % budget)))
    return tris


def main(want):
    os.makedirs(OUT, exist_ok=True)
    names = ["falkon"] + list(car_specs.ALL)
    for name in names:
        if want and name not in want:
            continue
        for lod, suffix, budget in ((0, "", 45000 - 3000), (1, "_lod1", 12000 - 900)):
            nodes = car_falkon.build_falkon(lod) if name == "falkon" else build_car(name, lod)
            export(name + suffix, nodes, budget)
    if not want or "wheels" in want:
        export("wheels", option_wheels(0))
        export("wheels_lod1", option_wheels(1))
    if not want or "driver" in want:
        export("driver", driver_nodes(0))
        export("driver_lod1", driver_nodes(1))
        export("bust", bust_nodes())
    if not want or "traffic" in want:
        for name, nodes in car_traffic.build_all():
            export(name, nodes, 3000)


if __name__ == "__main__":
    main(sys.argv[1:])
