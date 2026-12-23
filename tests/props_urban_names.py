"""Rewrites PropsUrban.NAMES from measured geometry.  usage: python3 tests/props_urban_names.py"""
import re, subprocess, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
src = root / "scripts/track/props_urban.gd"
letters = lambda base, s: [f"{base}_{c}" for c in s]
names = (letters("skyscraper", "abcdefgh") + ["sky_twin", "sky_sail", "sky_needle"] + letters("neon_block", "abcde")
         + "neon_sign_v vending_box overhead_wires container_stack container_single gantry_crane harbor_crane ship_cargo warehouse silo tank_farm chimney_stack pipes hangar control_tower airliner jet_small runway_light radar grandstand pit_building tyre_wall catch_fence marshal_post podium flood_light gas_station roadworks".split()
         + letters("billboard", "abc") + "yacht pier lighthouse mosque_small_day".split() + letters("apartment_day", "abcd")
         + "market_stall ferris_wheel stadium water_tower telecom_mast wind_turbine toll_gate".split()
         + letters("parked_car", "abc") + "bus_stop police_barrier spike_strip speed_camera".split())
facade = lambda n: n.startswith(("skyscraper", "sky_", "apartment"))
sign = lambda n: n.startswith("billboard")
mat = lambda n: ', "mat": "facade"' if facade(n) else (', "mat": "sign"' if sign(n) else "")
far = lambda n: n not in ("runway_light", "vending_box", "spike_strip", "tyre_wall")

def write(sizes):
    body = "".join(
        f'\t"{n}": {{"r": {sizes.get(n, (1, 1))[0]}, "h": {sizes.get(n, (1, 1))[1]}, "far": {"true" if far(n) else "false"}{mat(n)}}},\n'
        for n in names)
    text = src.read_text()
    text = re.sub(r"const NAMES := \{\n.*?\n?\}\n", lambda m: "const NAMES := {\n" + body + "}\n", text, count=1, flags=re.S)
    src.write_text(text)

def run():
    return subprocess.run(["godot", "--headless", "--path", str(root), "res://tests/props_urban_sheet.tscn", "--", "stats"],
                          capture_output=True, text=True, timeout=600)

write({})
out = run()
sizes = {m[1]: (m[2], m[3]) for m in re.finditer(r"^(\w+)\s+\S+\s+near=\d+ far=\d+ r=([\d.]+) h=([\d.]+)", out.stdout, re.M)}
if len(sizes) != len(names):
    raise SystemExit(out.stdout[-3000:] + out.stderr[-3000:])
write(sizes)
out = run()
print(out.stdout)
print(out.stderr[-2000:])
