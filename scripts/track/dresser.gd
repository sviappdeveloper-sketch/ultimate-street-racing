extends "res://scripts/track/scenery.gd"
## Generic zone dresser for the data driven tracks: apron, barriers, lamps, tunnels, bridges,
## rock faces and quays, then props / trees / buildings scattered by zone and theme.
## Everything is merged per road chunk, so the draw count does not depend on the variety.

const Land := preload("res://scripts/track/land.gd")
const Horizon := preload("res://scripts/track/horizon.gd")

const LIBS := {"n": "res://scripts/track/props_nature.gd", "u": "res://scripts/track/props_urban.gd"}
const NEAR_CAP := 14000          # near triangles per chunk, beyond it the far versions are used
const HARD_CAP := 36000

var land: Land
var th: Dictionary
var _libs := {}
var _tpl := {}                   # "lib:name:variant:far" -> [Geo, AABB] or null
var _trees := {}                 # "type:variant:far:tone" -> Geo
var _reach := {}                 # "type:variant" -> PackedVector2Array (height, radius)
var _load := PackedInt32Array()  # triangles scattered per chunk
var _cut := []                   # [inside-side, outside-side] rock face height per sample
var _side_in := 1.0
var _mid := {}                   # chunk -> triangles of small far props (capped)
const MID_CAP := 7000
var used := {}                   # prop names that really appeared (for the tests)

func setup(world: Node3D, theme: Dictionary, l: Land) -> void:
	w = world
	t = world.track
	th = theme
	land = l
	rng.seed = hash(t.id) & 0x7fffffff
	_side_in = land.inside_side[0]
	for k: String in LIBS:
		if ResourceLoader.exists(LIBS[k]):
			var s: Script = load(LIBS[k])
			if s != null and s.can_instantiate():
				_libs[k] = {"s": s, "names": s.get_script_constant_map().get("NAMES", {})}
	_load.resize(w._nchunk)

func dress() -> void:
	_templates()
	_lamp_templates()
	_prepare_cuts()
	_apron()
	_quays()
	_cliffs()
	_barriers_generic()
	_lamps_generic()
	# bends are marked by GuideRail (track_world.gd)
	for rg: Array in _zone_range("tunnel"):
		_tunnel_at(rg[0], rg[1])
	for rg: Array in _bridge_ranges():
		_bridge_at(rg[0], rg[1])
	_landmarks()
	_scatter()
	Horizon.new().build(self)

func _zone(name_: String) -> Dictionary:
	return th.zones.get(name_, th.zones.open)

## Bridge ranges joined across the lap seam of equal neighbours.
func _bridge_ranges() -> Array:
	var out := []
	for rg: Array in _zone_range("bridge"):
		if not out.is_empty() and rg[0] - out[-1][1] < 4.0:
			out[-1][1] = rg[1]
		else:
			out.append([rg[0], rg[1]])
	return out

func _idx(s: float) -> int:
	return int(t.wrap_s(s) / t.step_len()) % t.count

## +1 / -1: the side of the road that faces out of the loop (sea side).
func outer_side() -> float:
	return -_side_in

# ---------------------------------------------------------------- road surroundings

func _prepare_cuts() -> void:
	_cut.clear()
	for key: String in ["cut_in", "cut_out"]:
		var a := PackedFloat32Array()
		for i in t.count:
			a.append(float(_zone(w.zone_of[i]).shape.get(key, 0.0)))
		_cut.append(t._smooth(a, 14))

## Height of the rock face beside the road at s on this side (0 = none).
func _cut_at(s: float, side: float) -> float:
	var i := _idx(s)
	var v: float = _cut[0 if side == _side_in else 1][i]
	if v < 0.6:
		return 0.0
	var n: float = w._noise.get_noise_2d(s * 0.021 + side * 40.0, side * 9.0)
	var n2: float = w._noise.get_noise_2d(s * 0.085, side * 23.0)
	return v * clampf(0.92 + n * 0.9 + n2 * 0.4, 0.45, 1.45)

## Apron cross-section: [distance beyond the edge, dy (null = terrain), colour (a = paving)].
func _apron_prof(i: int, side: float) -> Array:
	var zn: String = w.zone_of[i % t.count]
	var z := _zone(zn)
	var kind: String = z.apron
	var g1: Color = th.ground[0]
	var soil := g1.darkened(0.12)
	soil.a = 0.0
	var gravel := Color(0.40, 0.34, 0.28, 0.12).lerp(Color(th.rock.r, th.rock.g, th.rock.b, 0.12), 0.45)
	match kind:
		"deck":
			return [[0.0, 0.0, Color(0.22, 0.23, 0.27, 0.6)], [2.6, 0.02, Color(0.22, 0.23, 0.27, 0.6)]]
		"tunnel":
			return [[0.0, 0.0, gravel], [0.6, 0.0, gravel]]
		"pave":
			var pave := Color(0.46, 0.43, 0.41, 1.0)
			if z.shape.has("sea") and side == outer_side() and land.sea > -1.0e8:
				var q := 13.0 if z.shape.has("quay") else 8.0
				return [[0.0, 0.0, pave], [q * 0.5, 0.0, pave], [q, 0.0, pave]]
			return [[0.0, 0.0, pave], [6.0, 0.0, pave], [13.0, -0.05, pave], [21.0, null, soil]]
		"grass":
			return [[0.0, 0.0, gravel], [1.6, -0.02, gravel], [2.4, -0.04, soil], [9.0, -0.35, g1], [21.0, null, g1]]
		"snow":
			var white := Color(0.92, 0.95, 1.0, 0.0)
			return [[0.0, 0.0, Color(0.70, 0.74, 0.82, 0.1)], [1.8, 0.0, white], [9.0, -0.2, white], [21.0, null, white]]
		"sand":
			var sand: Color = th.ground[1]
			sand.a = 0.0
			return [[0.0, 0.0, sand.darkened(0.18)], [2.0, -0.02, sand], [9.0, -0.3, g1], [21.0, null, g1]]
		"ash":
			var ash := Color(0.15, 0.12, 0.12, 0.05)
			return [[0.0, 0.0, ash], [3.0, -0.02, ash], [9.0, -0.3, soil], [21.0, null, soil]]
		"tarmac":
			var tar := Color(0.27, 0.27, 0.29, 0.35)
			return [[0.0, 0.0, tar], [7.0, 0.0, tar], [12.0, -0.05, tar], [21.0, null, soil]]
		"runoff":
			var red := Color(0.62, 0.12, 0.08, 0.0) if int(i / 4) % 2 == 0 else Color(0.82, 0.80, 0.76, 0.0)
			var trap := Color(0.66, 0.54, 0.36, 0.0)
			return [[0.0, 0.0, red], [1.1, 0.0, trap], [4.2, -0.05, g1], [12.0, -0.3, g1], [21.0, null, g1]]
	return [[0.0, 0.0, gravel], [4.0, -0.02, gravel], [5.5, -0.1, soil], [11.0, -0.4, g1], [21.0, null, g1]]

func _apron_point(s: float, side: float, e: Array) -> Vector3:
	var p: Vector3 = w.edge_point(s, side, e[0])
	if e[1] == null:
		p.y = land.height(p.x, p.z) + 0.05
	else:
		var y: float = p.y + e[1]
		# never float above the land where it falls away, never sink below it
		if e[0] > 3.0:
			var gy := land.height(p.x, p.z)
			if gy > y - 0.02 and gy < y + 1.0:
				y = gy + 0.04
		p.y = y
	return p

func _apron() -> void:
	var st := t.step_len()
	var lamp_w: PackedFloat32Array = w.lamp_weight
	for ch in w._nchunk:
		var g: Geo = w.geo(ch, "ground")
		var ids: Array = w._samples_of(ch)
		var sel := []
		for k in ids.size():
			if k % 2 == 0 or k == ids.size() - 1:
				sel.append(ids[k])
		for r in sel.size() - 1:
			var i0: int = sel[r]
			var i1: int = sel[r + 1]
			var s0 := i0 * st
			var s1 := i1 * st
			for side: float in [-1.0, 1.0]:
				var p0 := _apron_prof(i0, side)
				var p1 := _apron_prof(i1, side)
				for j in maxi(p0.size(), p1.size()) - 1:
					var a0: Array = p0[mini(j, p0.size() - 1)]
					var a1: Array = p0[mini(j + 1, p0.size() - 1)]
					var b0: Array = p1[mini(j, p1.size() - 1)]
					var b1: Array = p1[mini(j + 1, p1.size() - 1)]
					var v00 := _apron_point(s0, side, a0)
					var v01 := _apron_point(s0, side, a1)
					var v10 := _apron_point(s1, side, b0)
					var v11 := _apron_point(s1, side, b1)
					var hw0 := t.hw[i0 % t.count]
					var hw1 := t.hw[i1 % t.count]
					var u00 := Vector2(side * (hw0 + a0[0]), s0)
					var u01 := Vector2(side * (hw0 + a1[0]), s0)
					var u10 := Vector2(side * (hw1 + b0[0]), s1)
					var u11 := Vector2(side * (hw1 + b1[0]), s1)
					var e := Vector2(hw0, lamp_w[i0 % t.count])
					var col: Color = a1[2]
					if side > 0.0:
						g.quad(v00, v01, v11, v10, col, e, u00, u01, u11, u10)
					else:
						g.quad(v01, v00, v10, v11, col, e, u01, u00, u10, u11)

## Walls from the edge of paved sea fronts and beside high coast roads down into the water.
func _quays() -> void:
	if land.sea < -1.0e8:
		return
	var side := outer_side()
	var st := 6.0
	var n := int(t.length / st)
	st = t.length / n
	for k in n:
		var a := k * st
		var b := a + st
		var i := _idx(a + st * 0.5)
		var z := _zone(w.zone_of[i])
		if not z.shape.has("sea") or w.zone_of[i] == "bridge":
			continue
		var pa := _apron_prof(i, side)
		if pa[-1][1] == null:
			continue                       # beach: the sand slopes into the water by itself
		var d: float = pa[-1][0]
		var p0: Vector3 = w.edge_point(a, side, d)
		var p1: Vector3 = w.edge_point(b, side, d)
		var low := land.sea - 1.5
		var d0 := Vector3(p0.x, low, p0.z)
		var d1 := Vector3(p1.x, low, p1.z)
		var tall := p0.y - land.sea
		if tall < 4.5:
			var g: Geo = w.geo(w.chunk_of(a), "prop")
			var stone := Color(0.46, 0.43, 0.40)
			var up := Vector3(0, 0.28, 0)
			if side > 0.0:
				g.quad(d0, d1, p1, p0, stone, Vector2(0, 0.9))
				g.quad(p1, p0, p0 + up, p1 + up, Color(0.70, 0.66, 0.58), Vector2(0.02, 0.8))
			else:
				g.quad(d1, d0, p0, p1, stone, Vector2(0, 0.9))
				g.quad(p0, p1, p1 + up, p0 + up, Color(0.70, 0.66, 0.58), Vector2(0.02, 0.8))
		else:
			# rocky sea cliff: a ledge profile with jitter
			var lg: Geo = w.geo(w.chunk_of(a), "land")
			var rows := []
			for s: float in [a, b]:
				var top: Vector3 = w.edge_point(s, side, d)
				var row := [top]
				for l in [[1.4, 0.3], [2.0, 0.68], [5.5, 1.0]]:
					var j: float = w._noise.get_noise_2d(s * 0.09, l[1] * 30.0) * 2.4
					var p: Vector3 = w.edge_point(s, side, d + l[0] + j)
					p.y = lerpf(top.y, low, l[1])
					row.append(p)
				rows.append(row)
			var rock: Color = th.rock
			for j in 3:
				var c := rock.darkened(0.07 * ((k + j) % 3))
				if side > 0.0:
					_rock_quad(lg, rows[0][j + 1], rows[1][j + 1], rows[1][j], rows[0][j], c)
				else:
					_rock_quad(lg, rows[1][j + 1], rows[0][j + 1], rows[0][j], rows[1][j], c)

func _rock_quad(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	g.quad(a, b, c, d, col, Vector2(1.0, 0.0))

## Profile of a rock face: [[distance, height above the road edge]] or [] where there is none.
func _cliff_prof(s: float, side: float) -> Array:
	var hgt := _cut_at(s, side)
	var zn: String = w.zone_of[_idx(s)]
	if hgt < 0.8 or zn == "bridge" or zn == "tunnel":
		return []
	var d0 := 5.2 if hgt > 8.0 else 3.6
	var j := func(level: float) -> float:
		return w._noise.get_noise_2d(s * 0.11 + level * 17.0, side * 5.0 + level * 31.0) * minf(hgt * 0.22, 3.2)
	var out := [[d0 - 0.6, -0.4], [d0 + j.call(1.0) * 0.5, hgt * 0.34], [d0 + 1.8 + j.call(2.0), hgt * 0.40],
		[d0 + 2.4 + j.call(3.0), hgt * 0.74], [d0 + 4.4 + j.call(4.0), hgt], [d0 + 11.0 + j.call(5.0), hgt * 0.90 + j.call(6.0)]]
	var p: Vector3 = w.edge_point(s, side, d0 + 30.0)
	var rel: float = land.height(p.x, p.z) - w.edge_point(s, side, 0.0).y
	out.append([d0 + 30.0, minf(rel, hgt) - 1.0])
	# tight corners: keep clear of the road on the other side of the bend
	for e: Array in out:
		var q: Vector3 = w.edge_point(s, side, e[0])
		while e[0] > 3.0 and not w.clear_of_road(q.x, q.z, minf(e[0] - 0.8, 6.0)):
			e[0] = maxf(3.0, e[0] * 0.7)
			e[1] = minf(e[1], 1.0)
			q = w.edge_point(s, side, e[0])
	return out

func _cliffs() -> void:
	var st := 5.0
	var n := int(t.length / st)
	st = t.length / n
	var rock: Color = th.rock
	var top: Color = th.ground[0].lerp(th.ground[1], 0.5)
	for side: float in [-1.0, 1.0]:
		var prev := []
		var prev_s := 0.0
		for k in n + 1:
			var s := k * st
			var prof := _cliff_prof(s, side)
			var pts := []
			for e: Array in prof:
				pts.append(w.edge_point(s, side, e[0], e[1]))
			if not pts.is_empty() and not prev.is_empty():
				var g: Geo = w.geo(w.chunk_of(prev_s), "land")
				for j in pts.size() - 1:
					var c := rock.darkened(0.05 * ((k * 3 + j) % 4))
					var rockness := 1.0
					if j >= 4:
						c = top.darkened(0.04 * ((k + j) % 3))
						rockness = 0.0
					var a: Vector3 = prev[j]
					var b: Vector3 = pts[j]
					var cc: Vector3 = pts[j + 1]
					var d: Vector3 = prev[j + 1]
					if side > 0.0:
						g.quad(b, a, d, cc, c, Vector2(rockness, 0))
					else:
						g.quad(a, b, cc, d, c, Vector2(rockness, 0))
			prev = pts
			prev_s = s

# ---------------------------------------------------------------- barriers

func _barriers_generic() -> void:
	var concrete := Color(0.60, 0.58, 0.56)
	var steel := Color(0.60, 0.62, 0.68)
	var dark := Color(0.14, 0.15, 0.18)
	var st := 8.0
	var n := int(t.length / st)
	st = t.length / n
	for k in n:
		var a := k * st
		var b := a + st
		var i := _idx(a + st * 0.5)
		var zn: String = w.zone_of[i]
		var kind: String = _zone(zn).barrier
		var ch: int = w.chunk_of((a + b) * 0.5)
		for side: float in [-1.0, 1.0]:
			match kind:
				"kerb", "jersey", "led":
					_extrude(a, b, side, [[0.08, -0.05], [0.16, 0.30], [0.22, 0.85], [0.46, 0.85], [0.55, -0.3]],
						[concrete, concrete, concrete.lightened(0.18), concrete.darkened(0.2)], Vector2(0.03, 0.8), "prop", 4.0)
					if kind == "led":
						var c := Color(1.0, 0.1, 0.65) if side < 0.0 else Color(0.05, 0.85, 1.0)
						_extrude(a, b, side, [[0.085, 0.52], [0.10, 0.64]], [c], Vector2(2.6, 0.5), "prop", 4.0)
						_extrude(a, b, side, [[0.21, 0.87], [0.26, 0.93], [0.32, 0.87]], [c], Vector2(1.6, 0.5), "prop", 4.0)
					else:
						_extrude(a, b, side, [[0.21, 0.86], [0.22, 0.93], [0.40, 0.93]],
							[Color(0.85, 0.08, 0.06) if k % 2 == 0 else Color(0.9, 0.9, 0.88)], Vector2(0.06, 0.5))
					if kind == "kerb" and k % 5 == 2 and absf(t.curv[i]) < 1.0 / 110.0:
						_ad_panel(a, st, side, 1 + (k / 5 + (3 if side > 0.0 else 0)) % 7)
				"sea":
					_extrude(a, b, side, [[0.10, -0.05], [0.10, 0.45], [0.42, 0.45], [0.45, -0.3]], [Color(0.74, 0.70, 0.62), Color(0.86, 0.82, 0.74), concrete], NO_LIT)
					_extrude(a, b, side, [[0.20, 0.98], [0.20, 1.06], [0.30, 1.06]], [Color(0.85, 0.88, 0.92)], Vector2(0, 0.3))
					for j in 3:
						var s := a + j * st / 3.0
						_box_at(w.geo(ch, "prop"), _basis(s, side), w.edge_point(s, side, 0.25), Vector3(0, 0.72, 0), Vector3(0.08, 0.55, 0.08), Color(0.8, 0.83, 0.88))
				"bridge":
					_extrude(a, b, side, [[0.08, -0.1], [0.10, 0.45], [0.36, 0.45], [0.38, -0.1]], [concrete, concrete.lightened(0.1), concrete], NO_LIT)
					_extrude(a, b, side, [[0.18, 0.95], [0.16, 1.08], [0.30, 1.08]], [steel], Vector2(0, 0.35))
					for j in 3:
						var s := a + j * st / 3.0
						_box_at(w.geo(ch, "prop"), _basis(s, side), w.edge_point(s, side, 0.23), Vector3(0, 0.7, 0), Vector3(0.09, 0.6, 0.09), steel)
				"guard":
					_guard_rail(a, b, side, steel)
				"stone":
					_stone_wall(a, b, side)
				"wood":
					var wood := Color(0.48, 0.31, 0.18)
					for y: float in [0.52, 0.90]:
						_extrude(a, b, side, [[0.30, y], [0.30, y + 0.14], [0.40, y + 0.14]], [wood, wood.lightened(0.15)], NO_LIT, "prop", 4.0)
					for j in 3:
						var s := a + j * st / 3.0
						_box_at(w.geo(ch, "prop"), _basis(s, side), w.edge_point(s, side, 0.35), Vector3(0, 0.45, 0), Vector3(0.17, 1.35, 0.17), wood.darkened(0.25))
				"posts":
					for j in 3:
						var s := a + j * st / 3.0
						var g: Geo = w.geo(ch, "prop")
						var p: Vector3 = w.edge_point(s, side, 0.55)
						_box_at(g, _basis(s, side), p, Vector3(0, 0.35, 0), Vector3(0.2, 1.0, 0.2), Color(0.93, 0.92, 0.86))
						_box_at(g, _basis(s, side), p, Vector3(0, 0.92, 0), Vector3(0.22, 0.2, 0.22), Color(0.95, 0.20, 0.08), Vector2(0.8, 0.5))
					_extrude(a, b, side, [[0.55, 0.55], [0.55, 0.62]], [Color(0.3, 0.2, 0.12)], NO_LIT, "prop", 8.0)
				"snow":
					var white := Color(0.90, 0.94, 1.0)
					var hh: float = 0.55 + 0.3 * w._noise.get_noise_2d(a * 0.2, side * 3.0)
					var h2: float = 0.55 + 0.3 * w._noise.get_noise_2d(b * 0.2, side * 3.0)
					var g: Geo = w.geo(ch, "prop")
					var q := [[0.12, -0.1], [0.45, 1.0], [1.0, 1.05], [1.9, -0.2]]
					for j in 3:
						var p0: Vector3 = w.edge_point(a, side, q[j][0], q[j][1] * hh)
						var p1: Vector3 = w.edge_point(a, side, q[j + 1][0], q[j + 1][1] * hh)
						var r0: Vector3 = w.edge_point(b, side, q[j][0], q[j][1] * h2)
						var r1: Vector3 = w.edge_point(b, side, q[j + 1][0], q[j + 1][1] * h2)
						var c := white.darkened(0.10 if j == 0 else 0.02 * j)
						if side > 0.0:
							g.quad(r0, p0, p1, r1, c, Vector2(0, 0.7))
						else:
							g.quad(p0, r0, r1, p1, c, Vector2(0, 0.7))
					var pp: Vector3 = w.edge_point(a, side, 0.85)
					_box_at(g, _basis(a, side), pp, Vector3(0, 1.0, 0), Vector3(0.11, 2.0, 0.11), Color(0.95, 0.28, 0.06))
					_box_at(g, _basis(a, side), pp, Vector3(0, 1.85, 0), Vector3(0.13, 0.32, 0.13), Color(1.0, 0.75, 0.2), Vector2(2.0, 0.5))
				"rock":
					var g: Geo = w.geo(ch, "prop")
					for j in 5:
						var s := a + (j + 0.3) * st / 5.0
						var r := rng.randf_range(0.38, 0.68)
						var p: Vector3 = w.edge_point(s, side, 0.35 + r, r * 0.45)
						g.blob(p, Vector3(r, r * 0.85, r * 1.2), Color(0.17, 0.13, 0.13), j * 7 + k, Vector2(0, 0.9), 0.3)
					if k % 2 == 0:
						var p: Vector3 = w.edge_point(a, side, 0.3)
						_box_at(g, _basis(a, side), p, Vector3(0, 0.9, 0), Vector3(0.12, 0.3, 0.12), Color(1.0, 0.45, 0.08), Vector2(3.0, 0.5))
				"circuit", "circuit_led":
					var g: Geo = w.geo(ch, "prop")
					_extrude(a, b, side, [[0.6, 0.15], [0.54, 0.34], [0.6, 0.5], [0.54, 0.68], [0.6, 0.86], [0.75, 0.86]], [steel, steel.darkened(0.2)], Vector2(0.01, 0.35), "prop", 4.0)
					var mark := Color(0.9, 0.08, 0.06) if k % 2 == 0 else Color(0.92, 0.92, 0.9)
					_extrude(a, b, side, [[0.52, 0.88], [0.56, 1.06], [0.70, 1.06]], [mark], Vector2(1.4 if kind == "circuit_led" else 0.08, 0.5), "prop", 8.0)
					_box_at(g, _basis(a, side), w.edge_point(a, side, 0.75), Vector3(0, 0.4, 0), Vector3(0.14, 1.2, 0.14), dark)
					if k % 7 == 3 and absf(t.curv[i]) < 1.0 / 110.0:
						_ad_panel(a, st, side, 1 + (k / 7) % 7)
				"tunnel":
					_extrude(a, b, side, [[0.06, -0.05], [0.12, 0.35], [0.34, 0.35]], [Color(0.75, 0.62, 0.12) if k % 2 == 0 else dark, concrete], Vector2(0.12, 0.6))

# ---------------------------------------------------------------- lamps

func _lamp_templates() -> void:
	var m := Geo.new()
	var pale := Color(0.62, 0.65, 0.72)
	m.prism(Vector3.ZERO, 0.14, 0.09, 9.0, 6, pale, Vector2(0, 0.4))
	m.box(Transform3D(Basis(Vector3.BACK, -0.18), Vector3(-1.0, 9.12, 0)), Vector3(2.1, 0.09, 0.1), pale, Vector2(0, 0.4), false)
	m.box(Transform3D(Basis.IDENTITY, Vector3(-2.0, 9.28, 0)), Vector3(0.95, 0.13, 0.42), pale.darkened(0.3), Vector2(0, 0.4), false)
	m.box(Transform3D(Basis.IDENTITY, Vector3(-2.0, 9.18, 0)), Vector3(0.8, 0.08, 0.34), Color(1.0, 0.88, 0.68), Vector2(5.5, 0.5), false)
	tmpl.modern = m
	var l := Geo.new()
	var wood := Color(0.22, 0.15, 0.10)
	l.prism(Vector3.ZERO, 0.11, 0.09, 3.4, 5, wood)
	l.box(Transform3D(Basis.IDENTITY, Vector3(-0.35, 3.3, 0)), Vector3(0.8, 0.08, 0.08), wood)
	l.box(Transform3D(Basis.IDENTITY, Vector3(-0.68, 2.98, 0)), Vector3(0.34, 0.46, 0.34), Color(1.0, 0.68, 0.32), Vector2(2.6, 0.5), false)
	l.prism(Vector3(-0.68, 3.2, 0), 0.3, 0.0, 0.22, 4, wood)
	tmpl.lantern = l
	var f := Geo.new()
	f.prism(Vector3.ZERO, 0.24, 0.14, 14.0, 6, pale.darkened(0.2), Vector2(0, 0.4))
	f.box(Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-0.3, 14.1, 0)), Vector3(0.45, 0.8, 2.4), dark_metal(), Vector2(0, 0.4), false)
	for k in 4:
		f.box(Transform3D(Basis(Vector3.BACK, 0.3), Vector3(-0.56, 14.05, -0.9 + k * 0.6)), Vector3(0.08, 0.55, 0.42), Color(0.95, 0.97, 1.0), Vector2(5.0, 0.4), false)
	tmpl.flood = f

func dark_metal() -> Color:
	return Color(0.14, 0.15, 0.18)

func _lamps_generic() -> void:
	# the light pools on the road repeat every 32 m, alternating sides: heads must follow
	var k := 0
	var s: float = w.LAMP_STEP * 0.5
	while s < t.length - 8.0:
		var side := 1.0 if k % 2 == 0 else -1.0
		var kind: String = _zone(w.zone_of[_idx(s)]).lamp
		if s > 6.0 and kind != "none" and kind != "pole":
			var name_ := "lamp" if kind == "street" else kind
			var off := 2.4 if kind == "flood" else (1.3 if kind == "lantern" else 0.9)
			var p: Vector3 = w.edge_point(s, side, off, -0.1)
			if kind != "flood" or (k % 4 < 2 and w.clear_of_road(p.x, p.z, 1.5)):
				w.geo(w.chunk_of(s), "prop").add(tmpl[name_], Transform3D(_basis(s, side), p))
		s += w.LAMP_STEP
		k += 1
	# reflector posts where there are no lamps: they trace the road at night
	s = 4.0
	while s < t.length:
		var kind: String = _zone(w.zone_of[_idx(s)]).lamp
		if kind == "none" or kind == "pole":
			for side: float in [-1.0, 1.0]:
				var g: Geo = w.geo(w.chunk_of(s), "prop")
				var p: Vector3 = w.edge_point(s, side, 0.75)
				_box_at(g, _basis(s, side), p, Vector3(0, 0.4, 0), Vector3(0.09, 0.95, 0.12), Color(0.85, 0.85, 0.82))
				_box_at(g, _basis(s, side), p, Vector3(-0.05, 0.74, 0), Vector3(0.04, 0.2, 0.13), Color(1.0, 0.55, 0.05) if side > 0.0 else Color(0.8, 0.95, 1.0), Vector2(1.8, 0.5))
		s += 14.0

# ---------------------------------------------------------------- tunnel

func _tunnel_at(s0: float, s1: float) -> void:
	var n := maxi(2, int((s1 - s0) / 4.0))
	var rock: Color = th.rock
	var concrete := Color(0.55, 0.52, 0.49).lerp(rock, 0.3)
	var g1: Color = th.ground[0]
	for i in n:
		var a := lerpf(s0, s1, float(i) / n)
		var b := lerpf(s0, s1, float(i + 1) / n)
		var ch: int = w.chunk_of((a + b) * 0.5)
		var g: Geo = w.geo(ch, "tunnel")
		var pa := _tunnel_profile(t.half_width(a))
		var pb := _tunnel_profile(t.half_width(b))
		var acc := 0.0
		for j in pa.size() - 1:
			var len_ := Vector2(pa[j + 1][0] - pa[j][0], pa[j + 1][1] - pa[j][1]).length()
			var ceil_ := Color(1, 0, 0) if (j >= 1 and j <= pa.size() - 3) else Color(0, 0, 0)
			var v0 := acc
			var v1 := acc + len_
			if j == pa.size() - 2:
				v0 = len_
				v1 = 0.0
			acc = v1
			g.quad(_ring_point(a, pa[j][0], pa[j][1]), _ring_point(b, pb[j][0], pb[j][1]), _ring_point(b, pb[j + 1][0], pb[j + 1][1]),
				_ring_point(a, pa[j + 1][0], pa[j + 1][1]), ceil_, Vector2.ZERO, Vector2(a, v0), Vector2(b, v0), Vector2(b, v1), Vector2(a, v1))
		var pg: Geo = w.geo(ch, "prop")
		var mid := a + 2.0
		var hw := t.half_width(mid)
		for lat: float in [-4.0, 4.0]:
			if i % 3 != 2:
				pg.box(Transform3D(_basis(mid, 1.0), _ring_point(mid, lat, 7.45)), Vector3(0.55, 0.12, 2.6), Color(1.0, 0.84, 0.58), Vector2(4.5, 0.5), false)
		for side: float in [-1.0, 1.0]:
			pg.box(Transform3D(_basis(mid, 1.0), _ring_point(mid, side * (hw + 0.28), 4.95)), Vector3(0.08, 0.16, 4.1), Color(1.0, 0.45, 0.08), Vector2(1.8, 0.5), false)
		# the hill over the bore, in the colours of the land
		var og: Geo = w.geo(ch, "land")
		var cover := func(s: float) -> Array:
			var h := t.half_width(s)
			var jj := sin(s * 0.11) * 1.5 + sin(s * 0.047) * 2.0
			var rise := 1.0 + 0.5 * sin(PI * clampf((s - s0) / maxf(s1 - s0, 1.0), 0.0, 1.0))
			return [_ring_point(s, -h - 30.0, -3.0), _ring_point(s, -h - 14.0, (8.0 + jj) * rise), _ring_point(s, -h - 2.0, (11.5 + jj) * rise),
				_ring_point(s, 0.0, (12.8 + jj * 0.6) * rise), _ring_point(s, h + 2.0, (11.5 - jj * 0.4) * rise), _ring_point(s, h + 14.0, (8.0 - jj) * rise), _ring_point(s, h + 30.0, -3.0)]
		var ca: Array = cover.call(a)
		var cb: Array = cover.call(b)
		for j in ca.size() - 1:
			var steep := j == 0 or j == 5
			var c := (rock if steep else g1).darkened(0.07 * ((i + j) % 3))
			og.quad(ca[j], ca[j + 1], cb[j + 1], cb[j], c, Vector2(1.0 if steep else 0.0, 0))
		if i % 2 == 0:
			var lat := rng.randf_range(-20.0, 20.0)
			var hh := 11.6 - maxf(absf(lat) - t.half_width(a), 0.0) * 0.3
			var type := "cypress" if th.id in ["toros", "ege"] else ("pine" if th.id != "tokyo" else "plane")
			_put_tree(type, _ring_point(a, lat, hh - 1.0), rng.randf_range(0.8, 1.2), ch, false)
	for end: Array in [[s0, 1.0], [s1, -1.0]]:
		var s: float = end[0]
		var dir: float = end[1]
		var hw := t.half_width(s)
		var inner := _tunnel_profile(hw)
		var outer := [[-hw - 28.0, -3.0], [-hw - 26.0, 7.0], [-hw - 10.0, 13.5], [-hw * 0.35, 14.6], [0.0, 15.0],
			[hw * 0.35, 14.6], [hw + 10.0, 13.5], [hw + 26.0, 7.0], [hw + 28.0, -3.0]]
		var g: Geo = w.geo(w.chunk_of(s), "prop")
		for j in inner.size() - 1:
			var i0 := _ring_point(s, inner[j][0], inner[j][1])
			var i1 := _ring_point(s, inner[j + 1][0], inner[j + 1][1])
			var o0 := _ring_point(s, outer[j][0], outer[j][1])
			var o1 := _ring_point(s, outer[j + 1][0], outer[j + 1][1])
			var col := concrete.darkened(0.08 * (j % 2))
			if dir > 0.0:
				g.quad(o0, i0, i1, o1, col, Vector2(0.02, 0.9))
			else:
				g.quad(i0, o0, o1, i1, col, Vector2(0.02, 0.9))
			var back: Vector3 = -t.frame(s).basis.z * (-0.25 * dir)
			_beam(g, i0 + back, i1 + back, 0.3, Color(1.0, 0.55, 0.12), Vector2(2.2, 0.5))
			_beam(g, o0 + back, o1 + back, 0.9, concrete.lightened(0.15))

# ---------------------------------------------------------------- bridge

func _bridge_at(s0: float, s1: float) -> void:
	var style: String = _zone("bridge").get("bridge", "beam")
	var deck := Color(0.30, 0.31, 0.37)
	var steel := Color(0.56, 0.58, 0.68)
	if style == "overarch":
		deck = Color(0.38, 0.24, 0.20)
		steel = Color(0.72, 0.30, 0.16)
	for side: float in [-1.0, 1.0]:
		_extrude(s0, s1, side, [[2.6, 0.02], [3.0, 0.02], [3.0, -0.6], [1.8, -2.2], [-3.0, -2.2]],
			[deck.lightened(0.2), deck, deck.darkened(0.2), deck.darkened(0.4)], Vector2(0.02, 0.7), "prop:far", 12.0)
		_extrude(s0, s1, side, [[2.55, 1.05], [2.55, 1.15], [2.68, 1.15]], [steel], Vector2(0, 0.4), "prop", 8.0)
		var s := s0
		while s < s1:
			_box_at(w.geo(w.chunk_of(s), "prop"), _basis(s, side), w.edge_point(s, side, 2.6), Vector3(0, 0.55, 0), Vector3(0.1, 1.1, 0.1), steel.darkened(0.3))
			s += 4.0
		if style == "cable":
			_extrude(s0, s1, side, [[3.03, -0.5], [3.03, -0.28]], [Color(0.3, 0.55, 1.0) if side > 0.0 else Color(1.0, 0.25, 0.7)], Vector2(2.4, 0.5), "prop:far", 12.0)
	var pg: Geo = w.geo("bridge", "prop:far")
	var floor_at := func(p: Vector3) -> float:
		var y := land.height(p.x, p.z)
		if land.sea > -1.0e8:
			y = maxf(y, land.sea - 3.0)
		return y
	if style == "cable":
		for frac: float in [0.27, 0.73]:
			var s := lerpf(s0, s1, frac)
			var f := t.frame(s)
			var b := _basis(s, 1.0)
			var hw := t.half_width(s)
			var o := Vector3(f.origin.x, f.origin.y, f.origin.z)
			var base: float = floor_at.call(o) - o.y - 3.0
			for side: float in [-1.0, 1.0]:
				_box_at(pg, b, o, Vector3(side * (hw + 4.6), (base + 46.0) * 0.5, 0), Vector3(2.6, 46.0 - base, 3.0), steel, Vector2(0.06, 0.6))
				_box_at(pg, b, o, Vector3(side * (hw + 4.6), 47.0, 0), Vector3(1.0, 1.4, 1.0), Color(1.0, 0.1, 0.05), Vector2(5.0, 0.5))
				for k in range(1, 8):
					for dir: float in [-1.0, 1.0]:
						var at := clampf(s + dir * k * (s1 - s0) * 0.033, s0, s1)
						var foot: Vector3 = w.edge_point(at, side, 2.9, 0.4)
						_beam(pg, o + b * Vector3(side * (hw + 4.6), 45.0 - k * 2.4, 0), foot, 0.16, Color(0.75, 0.78, 0.88), Vector2(0.2, 0.5))
			for y: float in [-3.6, 16.0, 38.0]:
				_box_at(pg, b, o, Vector3(0, y, 0), Vector3((hw + 4.6) * 2.0, 1.8, 2.2), steel.darkened(0.1), Vector2(0.05, 0.6), true)
		var s := s0 + 20.0
		while s < s1 - 20.0:
			_pier(pg, s, floor_at, deck.lightened(0.15))
			s += 60.0
	elif style == "overarch":
		# two steel arches over the deck with hangers and wind bracing
		var a := s0 + 8.0
		var b := s1 - 8.0
		var prev := [Vector3.ZERO, Vector3.ZERO]
		var n := 26
		for i in n + 1:
			var u := float(i) / n
			var s := lerpf(a, b, u)
			var f := t.frame(s)
			var lift := 1.0 - pow(2.0 * u - 1.0, 2.0)
			var now := [Vector3.ZERO, Vector3.ZERO]
			for k in 2:
				var side := -1.0 if k == 0 else 1.0
				var p: Vector3 = w.edge_point(s, side, 3.2)
				var foot := p
				p.y += lerpf(-3.0, 24.0, lift)
				now[k] = p
				if i > 0:
					_beam(pg, prev[k], p, 1.3, steel, Vector2(0.04, 0.55))
				if i % 2 == 0 and p.y - foot.y > 1.5:
					_beam(pg, foot, p, 0.3, steel.lightened(0.15), Vector2(0.03, 0.5))
			if i % 2 == 1 and lerpf(-3.0, 24.0, lift) > 11.0:
				_beam(pg, now[0], now[1], 0.6, steel.darkened(0.15), Vector2(0.03, 0.6))
			prev = now
		var s := s0 + 12.0
		while s < s1 - 8.0:
			_pier(pg, s, floor_at, Color(0.62, 0.42, 0.32))
			s += 46.0
	elif style == "arch":
		var a := s0 + 14.0
		var b := s1 - 14.0
		var pa := t.frame(a).origin
		var pb := t.frame(b).origin
		var foot_a: float = maxf(floor_at.call(pa), pa.y - 34.0)
		var foot_b: float = maxf(floor_at.call(pb), pb.y - 34.0)
		for side: float in [-1.0, 1.0]:
			var prev := Vector3.ZERO
			var n := 22
			for i in n + 1:
				var u := float(i) / n
				var s := lerpf(a, b, u)
				var f := t.frame(s)
				var p: Vector3 = f.origin + w.flat_right(s) * side * (t.half_width(s) + 0.4)
				var lift := 1.0 - pow(2.0 * u - 1.0, 2.0)
				p.y = lerpf(lerpf(foot_a, foot_b, u), f.origin.y - 3.4, lift)
				if i > 0:
					_beam(pg, prev, p, 1.7, steel, Vector2(0.04, 0.6))
				if i % 2 == 0 and f.origin.y - 2.2 - p.y > 2.0:
					_beam(pg, p, Vector3(p.x, f.origin.y - 2.2, p.z), 0.7, steel.lightened(0.1), Vector2(0.03, 0.6))
				prev = p
	else:
		var s := s0 + 10.0
		while s < s1 - 8.0:
			_pier(pg, s, floor_at, Color(0.56, 0.53, 0.50))
			s += 26.0

func _pier(g: Geo, s: float, floor_at: Callable, col: Color) -> void:
	var f := t.frame(s)
	var top := f.origin.y - 2.2
	var gy: float = floor_at.call(f.origin) - 3.0
	if top - gy < 1.0:
		return
	_box_at(g, _basis(s, 1.0), Vector3(f.origin.x, 0, f.origin.z), Vector3(0, (top + gy) * 0.5, 0), Vector3(t.half_width(s) * 1.1, top - gy, 2.4), col, Vector2(0.02, 0.8))

# ---------------------------------------------------------------- templates of the prop libraries

## [Geo, AABB] of a library prop, or [] when the library or the name is missing.
func prop(lib: String, name_: String, variant: int, far: bool) -> Array:
	var key := "%s:%s:%d:%d" % [lib, name_, variant, int(far)]
	if _tpl.has(key):
		return _tpl[key]
	var out := []
	if _libs.has(lib) and _libs[lib].names.has(name_):
		var g: Variant = _libs[lib].s.call("make", name_, variant, far)
		if g != null and not g.empty():
			if name_ == "basalt_column":
				g = _shade(g, 0.34)        # black rock, not concrete
			var box := AABB(g.v[0], Vector3.ZERO)
			for p: Vector3 in g.v:
				box = box.expand(p)
			out = [g, box]
	_tpl[key] = out
	return out

## A darker copy of a library prop.
func _shade(src: Geo, k: float) -> Geo:
	var g := Geo.new()
	g.v = src.v
	g.n = src.n
	g.uv = src.uv
	g.uv2 = src.uv2
	g.tg = src.tg
	for c in src.c:
		g.c.push_back(Color(c.r * k, c.g * k, c.b * k, c.a))
	return g

func _tri_count(g: Geo) -> int:
	return g.v.size() / 3

## Footprint of an AABB under a transform stays outside the road and off other large things.
func _clear_box(box: AABB, xf: Transform3D, margin: float) -> bool:
	var nx_ := maxi(1, int(ceil(box.size.x * xf.basis.x.length() / 4.0)))
	var nz_ := maxi(1, int(ceil(box.size.z * xf.basis.z.length() / 4.0)))
	for i in nx_ + 1:
		for j in nz_ + 1:
			if i > 0 and i < nx_ and j > 0 and j < nz_:
				continue
			var p := xf * Vector3(box.position.x + box.size.x * i / nx_, 0, box.position.z + box.size.z * j / nz_)
			if not w.clear_of_road(p.x, p.z, margin):
				return false
	# huge footprints: the road must not pass through the middle either
	var c := xf * Vector3(box.get_center().x, 0, box.get_center().z)
	var r := minf(box.size.x, box.size.z) * 0.5 * xf.basis.x.length()
	return w.clear_of_road(c.x, c.z, r)

## Faces the road (+Z of the prop), along it, or any way.
func _orient(s: float, side: float, face: String, scale: float) -> Basis:
	var b: Basis
	if face == "road":
		var z: Vector3 = w.flat_right(s) * -side
		b = Basis(Vector3.UP.cross(z), Vector3.UP, z)
	elif face == "along":
		var z: Vector3 = w.flat_right(s) * -side
		var x := Vector3.UP.cross(z)
		b = Basis(x, Vector3.UP, z)
	else:
		b = Basis(Vector3.UP, rng.randf() * TAU)
	return b.scaled(Vector3.ONE * scale)

## Height of what a prop at distance d would stand on; NAN inside a rock face.
func _stand(s: float, side: float, d: float, p: Vector3) -> float:
	var road_y: float = w.edge_point(s, side, 0.0).y
	var prof := _cliff_prof(s, side)
	if not prof.is_empty() and d < prof[-1][0]:
		if d < prof[0][0] - 0.5:
			return road_y - 0.1
		if d < prof[4][0]:
			return NAN
		for j in range(4, prof.size() - 1):
			if d <= prof[j + 1][0]:
				var u: float = (d - prof[j][0]) / maxf(prof[j + 1][0] - prof[j][0], 0.01)
				return road_y + lerpf(prof[j][1], prof[j + 1][1], u) - 0.2
	var gy := land.height(p.x, p.z)
	if d < 9.0:
		return maxf(gy, road_y - 0.45) - 0.05
	return gy - 0.12

# ---------------------------------------------------------------- trees

func _tree(type: String, variant: int, far: bool, tone: int) -> Geo:
	var key := "%s:%d:%d:%d" % [type, variant, int(far), tone]
	if not _trees.has(key):
		var g: Geo = Foliage.make(type, variant, far)
		var f: float = [1.0, 0.88, 0.95, 0.80][tone]
		var tint := Color(f * [1.0, 0.95, 0.9, 1.0][tone], f, f * [0.95, 1.0, 0.85, 0.9][tone])
		for i in g.c.size():
			g.c[i] = g.c[i] * tint
		_trees[key] = g
	return _trees[key]

func _put_tree(type: String, pos: Vector3, scale: float, ch: int, far: bool, variant := -1) -> void:
	if variant < 0:
		variant = _tree_variant(type)
	var tone := rng.randi() % 4
	var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale), pos)
	if type == "bush":
		_load[ch] += _add_to(ch, "foliage:lod0", _tree(type, variant, false, tone), xf)
	elif far:
		_add_to(ch, "foliage:mid", _tree(type, variant, true, tone), xf)
	else:
		_load[ch] += _add_to(ch, "foliage:lod0", _tree(type, variant, false, tone), xf)
		_add_to(ch, "foliage:lod1", _tree(type, variant, true, tone), xf)

func _tree_variant(type: String) -> int:
	if type == "pine" and (th.get("snow", 0.0) > 0.0 or th.id in ["japon_dag", "karadeniz"]):
		return 1                        # conifers only
	return rng.randi() % int(Foliage.VARIANTS[type])

## How far the parts of a tree that hang low enough to be hit reach out from the trunk.
func _canopy(type: String, variant: int, scale: float) -> float:
	var key := "%s:%d" % [type, variant]
	if not _reach.has(key):
		var out := PackedVector2Array()      # (height, radius) of every vertex
		for far: bool in [false, true]:
			for v: Vector3 in _tree(type, variant, far, 0).v:
				out.append(Vector2(v.y, Vector2(v.x, v.z).length()))
		_reach[key] = out
	var best := 0.0
	var top := 6.3 / scale
	for q: Vector2 in _reach[key]:
		if q.x < top and q.y > best:
			best = q.y
	return best * scale

func _add_to(ch: int, kind: String, g: Geo, xf: Transform3D) -> int:
	w.geo(ch, kind).add(g, xf)
	return _tri_count(g)

# ---------------------------------------------------------------- scatter

func _scatter() -> void:
	# layers run zone by zone; big things first so the small ones fill around them
	for z: Dictionary in t.zones:
		var zd := _zone(z.name)
		var layers: Array = zd.layers
		for li in layers.size():
			var layer: Array = layers[li]
			_layer(z.from, z.to, layer)

func _layer(from: float, to: float, layer: Array) -> void:
	var items := []
	for it: String in layer[0]:
		var kind := it.get_slice(":", 0)
		var name_ := it.get_slice(":", 1)
		if (kind == "n" or kind == "u") and (not _libs.has(kind) or not _libs[kind].names.has(name_)):
			continue
		items.append([kind, name_])
	if items.is_empty():
		return
	var every: float = layer[1]
	var d0: float = layer[2]
	var d1: float = layer[3]
	var chance: float = layer[4]
	var opts: Dictionary = layer[5]
	var one_side: float = 0.0
	if opts.has("side"):
		one_side = outer_side() * float(opts.side)
	if opts.has("span"):
		_span(from, to, items[0], every)
		return
	for side: float in [-1.0, 1.0]:
		if one_side != 0.0 and side != one_side:
			continue
		var s := from + every * (0.3 if side > 0.0 else 0.7)
		if every > (to - from) * 0.8:
			s = from + (to - from) * (0.4 if side > 0.0 else 0.62)
		while s < to:
			if rng.randf() < chance:
				var at := s + rng.randf_range(-0.25, 0.25) * minf(every, 12.0)
				var d := rng.randf_range(d0, d1)
				var item: Array = items[rng.randi() % items.size()]
				match item[0]:
					"t":
						_scatter_tree(item[1], at, side, d)
					"b":
						_scatter_building(item[1], at, side, d, opts)
					_:
						_scatter_prop(item[0], item[1], at, side, d, opts, every)
			s += every

func _scatter_tree(type: String, s: float, side: float, d: float) -> void:
	if type == "pine" and d < 6.0:
		type = "cypress"
	var variant := _tree_variant(type)
	var scale := rng.randf_range(0.8, 1.3)
	var rad := 0.5 if type == "bush" or type == "cypress" else 1.3
	var out := 0.0 if type == "bush" else _canopy(type, variant, scale) + 0.25
	d = maxf(d, out)
	var p: Vector3 = w.edge_point(s, side, d)
	if land.water(p.x, p.z):
		return
	if not w.clear_of_road(p.x, p.z, maxf(out - 0.1, 1.6)) or not _footprint_free(Vector2(p.x, p.z), rad):
		return
	var y := _stand(s, side, d, p)
	if is_nan(y):
		return
	p.y = y
	var ch: int = w.chunk_of(s)
	if _load[ch] > HARD_CAP:
		return
	var far := d > 30.0 or _load[ch] > NEAR_CAP * 0.8
	_put_tree(type, p, scale, ch, far, variant)

func _scatter_prop(lib: String, name_: String, s: float, side: float, d: float, opts: Dictionary, every: float) -> void:
	var info: Dictionary = _libs[lib].names[name_]
	var ch: int = w.chunk_of(s)
	if _load[ch] > HARD_CAP:
		return
	var far := d > 44.0 or (_load[ch] > NEAR_CAP and every < 80.0)
	if info.get("h", 0.0) > 25.0 and d < 100.0:
		far = d > 75.0
	var variant: int = rng.randi() % 3
	var tp := prop(lib, name_, variant, far)
	if tp.is_empty():
		return
	var small_far: bool = far and info.get("h", 0.0) < 12.0
	if small_far and int(_mid.get(ch, 0)) > MID_CAP:
		return
	var box: AABB = tp[1]
	var scale_r: Array = opts.get("scale", [0.9, 1.15])
	var scale := rng.randf_range(scale_r[0], scale_r[1])
	var face: String = opts.get("face", "any")
	var in_water: bool = opts.get("water", false)
	# the footprint pushes the prop out until its near side is clear
	var b := _orient(s, side, face, scale)
	var reach := maxf(box.size.x, box.size.z) * 0.5 * scale
	if face != "any":
		reach = (box.size.x if face == "across" else box.size.z) * 0.5 * scale
	var dist_c := maxf(d, reach + 1.2)
	var p: Vector3 = w.edge_point(s, side, dist_c)
	var xf := Transform3D(b, p)
	if not _clear_box(box, xf, 1.1):
		return
	var big := reach > 2.0
	var occ_r := minf(box.size.x, box.size.z) * 0.42 * scale
	if big:
		var off := b.x.normalized() * maxf(box.size.x * 0.5 * scale - occ_r, 0.0)
		for k: float in [-1.0, 0.0, 1.0]:
			if not _footprint_free(Vector2(p.x + off.x * k, p.z + off.z * k), occ_r * 0.8):
				return
	elif not _footprint_free(Vector2(p.x, p.z), 0.4):
		return
	if in_water:
		if not land.water(p.x, p.z):
			return
		p.y = land.sea - 0.1
	else:
		if land.water(p.x, p.z) and name_ != "pier":
			return
		var y := _stand(s, side, dist_c, p)
		if is_nan(y):
			return
		if big and dist_c > 9.0:
			# sit on the lowest corner so nothing floats on slopes
			for c: Vector3 in [Vector3(box.position.x, 0, box.position.z), Vector3(box.end.x, 0, box.end.z), Vector3(box.position.x, 0, box.end.z), Vector3(box.end.x, 0, box.position.z)]:
				var q := xf * c
				y = minf(y, land.height(q.x, q.z))
		if name_ == "pier":
			y = w.edge_point(s, side, 0.0).y - 1.6
		p.y = y
	xf.origin = p
	if big:
		var off := b.x.normalized() * maxf(box.size.x * 0.5 * scale - occ_r, 0.0)
		for k: float in [-1.0, 0.0, 1.0]:
			_occupy(Vector2(p.x + off.x * k, p.z + off.z * k), occ_r)
	var low: Array = [] if far else prop(lib, name_, variant, true)
	if small_far:
		_mid[ch] = int(_mid.get(ch, 0)) + _tri_count(tp[0])
	_emit(tp[0], xf, ch, far, d, info.get("mat", "prop"), null if low.is_empty() or not info.get("far", true) else low[0])
	used[name_] = true

func mat_of(lib: String, name_: String) -> String:
	return _libs[lib].names[name_].get("mat", "prop")

## far: already the low version. Else it goes to the near mesh, with `low` standing in far away.
func _emit(g: Geo, xf: Transform3D, ch: int, far: bool, _d: float, mat := "prop", low: Geo = null) -> void:
	if far:
		_add_to(ch, mat + ":mid", g, xf)
		return
	_load[ch] += _add_to(ch, mat + ":lod0", g, xf)
	if low != null:
		_add_to(ch, mat + ":lod1", low, xf)

## Something that spans the road (gate, rock arch): only kept if nothing of it is low over the road.
func _span(from: float, to: float, item: Array, every: float) -> void:
	var tp := prop(item[0], item[1], 0, false)
	if tp.is_empty():
		return
	var g: Geo = tp[0]
	var s := from + minf(every * 0.5, (to - from) * 0.45)
	while s < to:
		var hw := t.half_width(s)
		var f := t.frame(s)
		var y := f.origin.y
		var b := Basis(Vector3.UP.cross(Vector3(f.basis.z.x, 0, f.basis.z.z).normalized()), Vector3.UP, Vector3(f.basis.z.x, 0, f.basis.z.z).normalized())
		for scale: float in [1.0, 1.3, 1.6, 2.0, 2.4, 2.8]:
			var ok := true
			for i in range(0, g.v.size(), 3):
				var a := g.v[i] * scale
				var bb := g.v[i + 1] * scale
				var c := g.v[i + 2] * scale
				for q: Vector3 in [a, bb, c, (a + bb + c) / 3.0, (a + bb) * 0.5, (bb + c) * 0.5, (a + c) * 0.5]:
					if absf(q.x) < hw + 0.7 and q.y < 6.6:
						ok = false
						break
				if not ok:
					break
			if ok:
				_emit(g, Transform3D(b.scaled(Vector3.ONE * scale), f.origin - Vector3(0, 0.3, 0)), w.chunk_of(s), false, 0.0, mat_of(item[0], item[1]))
				_occupy(Vector2(f.origin.x, f.origin.z), hw + 4.0)
				used[item[1]] = true
				break
		s += every

# ---------------------------------------------------------------- buildings

func _scatter_building(kind: String, s: float, side: float, d: float, opts: Dictionary) -> void:
	if kind == "house":
		kind = th.get("house", "house")
	var ch: int = w.chunk_of(s)
	if _load[ch] > HARD_CAP:
		return
	var walls: Array = th.get("walls", WALL_TINTS)
	var wid := rng.randf_range(9.0, 13.0)
	var dep := rng.randf_range(8.0, 10.0)
	var floors := rng.randi_range(1, 3)
	var o := {"tint": walls[rng.randi() % walls.size()], "detail": false, "back": true, "style": 3}
	var far := false
	match kind:
		"house", "farm", "japan", "chalet", "polar":
			o.pitched = true
			o.roof = th.get("roof", Color(0.55, 0.20, 0.12))
			if kind == "chalet":
				floors = 2
				o.roof_h = 0.46
				o.tint = walls[rng.randi() % walls.size()]
			elif kind == "japan":
				o.roof_h = 0.34
		"yayla", "stilt":
			o.pitched = true
			o.roof = th.get("roof", Color(0.45, 0.32, 0.16))
			floors = 1 if rng.randf() < 0.45 else 2
			wid = rng.randf_range(7.0, 10.0)
			o.roof_h = 0.42
		"adobe", "cave", "aegean":
			wid = rng.randf_range(7.0, 11.0)
			floors = rng.randi_range(1, 2)
		"shop":
			wid = rng.randf_range(12.0, 19.0)
			floors = rng.randi_range(3, 5)
			o.shop = true
			o.style = rng.randi() % 3
			o.detail = d < 12.0
			o.pitched = floors <= 3 and rng.randf() < 0.5
		"cafe":
			wid = rng.randf_range(10.0, 15.0)
			floors = rng.randi_range(2, 3)
			o.shop = rng.randf() < 0.6
			o.pitched = rng.randf() < 0.7
			o.style = [0, 2, 3][rng.randi() % 3]
			if th.get("house", "") == "aegean":
				o.roof = th.roof
		"apart":
			wid = rng.randf_range(14.0, 20.0)
			floors = rng.randi_range(5, 9)
			o.style = [0, 2][rng.randi() % 2]
			o.back = false
			far = d > 45.0
		"office":
			wid = rng.randf_range(15.0, 22.0)
			dep = 13.0
			floors = rng.randi_range(4, 8)
			o.style = 1
			if th.has("tower_tint"):
				o.tint = th.tower_tint[rng.randi() % th.tower_tint.size()]
		"tower":
			wid = rng.randf_range(12.0, 19.0)
			dep = wid
			floors = rng.randi_range(16, 36)
			o.style = 1
			o.back = true
			far = true
			if th.has("tower_tint"):
				o.tint = th.tower_tint[rng.randi() % th.tower_tint.size()]
		"neon":
			wid = rng.randf_range(10.0, 16.0)
			floors = rng.randi_range(4, 10)
			o.style = [0, 2][rng.randi() % 2]
			o.shop = d < 14.0
		"warehouse":
			wid = rng.randf_range(20.0, 32.0)
			dep = rng.randf_range(13.0, 18.0)
			floors = 2
			o.pitched = false
			o.back = d < 40.0
	var scale_dep := dep
	var basis := _orient(s, side, "road", 1.0)
	var p: Vector3 = w.edge_point(s, side, maxf(d, 5.0) + scale_dep * 0.5)
	if not _site_ok(p, basis, wid, dep, 3.6):
		return
	var road_y: float = w.edge_point(s, side, 0.0).y
	var y := road_y - 0.15
	if d > 11.0:
		y = 1.0e9
		for c: Vector3 in [basis.x * wid * 0.5 + basis.z * dep * 0.5, -basis.x * wid * 0.5 + basis.z * dep * 0.5, basis.x * wid * 0.5 - basis.z * dep * 0.5, -basis.x * wid * 0.5 - basis.z * dep * 0.5]:
			y = minf(y, land.height(p.x + c.x, p.z + c.z))
		var prof := _cliff_prof(s, side)
		if not prof.is_empty() and d < prof[-1][0]:
			return
		if land.sea > -1.0e8 and y < land.sea + 0.3:
			return
		y += 0.1
	p.y = y
	var key: Variant = ch
	o.suffix = ":far" if far else ""
	if far:
		o.back = true
	var shop: bool = o.get("shop", false)
	_building(key, p, basis, wid, dep, floors, o)
	var top := floors * 3.2 + 0.4
	var g: Geo = w.geo(ch, "prop" + (":far" if far else ""))
	_load[ch] += 90 + floors * 8
	match kind:
		"aegean":
			# blue door, shutters and a low parapet on the whitewash
			var blue := Color(0.08, 0.34, 0.72)
			_box_at(g, basis, p, Vector3(rng.randf_range(-2.0, 2.0), 1.1, dep * 0.5 + 0.06), Vector3(1.1, 2.2, 0.1), blue)
			for k in int(wid / 3.0):
				var x := (k + 0.5) * wid / int(wid / 3.0) - wid * 0.5
				for f in floors:
					_box_at(g, basis, p, Vector3(x + 0.75, f * 3.2 + 1.75, dep * 0.5 + 0.07), Vector3(0.34, 1.35, 0.1), blue)
			if rng.randf() < 0.45:
				_dome(g, p + Vector3(0, top, 0), minf(wid, dep) * 0.33, 2.4, blue, Vector2(0, 0.6), 8)
		"adobe", "cave":
			var c: Color = o.tint
			_box_at(g, basis, p, Vector3(0, top + 0.3, 0), Vector3(wid * 0.55, 0.8, dep * 0.55), c.darkened(0.08))
			for k in 4:
				_box_at(g, basis, p, Vector3((k - 1.5) * wid / 4.0, top - 0.5, dep * 0.5 + 0.2), Vector3(0.18, 0.18, 0.55), Color(0.35, 0.22, 0.12))
			if kind == "cave" or rng.randf() < 0.3:
				_dome(g, p + Vector3(0, top + 0.6, 0), minf(wid, dep) * 0.24, 2.0, c, Vector2(0, 0.9), 8)
		"yayla", "stilt":
			var wood := Color(0.30, 0.20, 0.12)
			_box_at(g, basis, p, Vector3(0, 2.9, dep * 0.5 + 0.9), Vector3(wid + 0.6, 0.2, 2.0), wood)
			_box_at(g, basis, p, Vector3(0, 3.8, dep * 0.5 + 1.85), Vector3(wid + 0.6, 0.1, 0.1), wood)
			for k in 4:
				_box_at(g, basis, p, Vector3((k / 3.0 - 0.5) * wid, 1.4, dep * 0.5 + 1.8), Vector3(0.22, 3.0, 0.22), wood)
		"chalet":
			var wood := Color(0.34, 0.20, 0.10)
			_box_at(g, basis, p, Vector3(0, 3.4, dep * 0.5 + 0.55), Vector3(wid * 0.85, 0.18, 1.1), wood)
			_box_at(g, basis, p, Vector3(0, 4.3, dep * 0.5 + 1.08), Vector3(wid * 0.85, 0.12, 0.1), wood)
			_box_at(g, basis, p, Vector3(wid * 0.28, top + 2.2, -0.5), Vector3(0.8, 2.4, 0.8), Color(0.42, 0.34, 0.30))
		"japan":
			var tile: Color = th.get("roof", Color(0.2, 0.24, 0.3))
			_box_at(g, basis, p, Vector3(0, 3.15, dep * 0.5 + 0.55), Vector3(wid + 1.6, 0.18, 1.5), tile)
			for k in 4:
				_box_at(g, basis, p, Vector3((k / 3.0 - 0.5) * (wid - 0.4), 1.5, dep * 0.5 + 0.08), Vector3(0.2, 3.0, 0.14), Color(0.25, 0.12, 0.08))
		"tower":
			var c := Color(0.55, 0.75, 1.0) if rng.randf() < 0.6 else Color(1.0, 0.55, 0.8)
			_box_at(g, basis, p, Vector3(0, top + 1.6, 0), Vector3(wid * 0.5, 3.2, dep * 0.5), Color(0.2, 0.22, 0.28))
			for x: float in [-0.5, 0.5]:
				_box_at(g, basis, p, Vector3(x * wid, top * 0.5, dep * 0.5), Vector3(0.3, top, 0.3), c, Vector2(1.6, 0.5))
			_box_at(g, basis, p, Vector3(0, top + 7.0, 0), Vector3(0.25, 8.0, 0.25), Color(0.4, 0.42, 0.5))
		"neon":
			var front := basis.z * dep * 0.5
			if d < 30.0:
				for k in rng.randi_range(1, 2):
					_neon_blade(s, p + basis.x * rng.randf_range(-0.45, 0.45) * wid + front, basis)
			if rng.randf() < 0.5:
				_billboard(s, p, basis, floors * 3.2, wid, dep)
			var cols := [Color(1.0, 0.1, 0.6), Color(0.05, 0.85, 1.0), Color(0.65, 0.25, 1.0), Color(1.0, 0.65, 0.05)]
			var c: Color = cols[rng.randi() % cols.size()]
			_box_at(g, basis, p, Vector3(0, top + 0.1, dep * 0.5), Vector3(wid + 0.2, 0.18, 0.18), c, Vector2(2.4, 0.5))
			if rng.randf() < 0.5:
				_box_at(g, basis, p, Vector3(wid * 0.5, top * 0.5, dep * 0.5), Vector3(0.18, top, 0.18), c, Vector2(2.2, 0.5))
		"warehouse":
			var roof := Color(0.45, 0.47, 0.52)
			_box_at(g, basis, p, Vector3(0, top + 0.5, 0), Vector3(wid + 0.4, 0.3, dep * 0.6), roof)
			_box_at(g, basis, p, Vector3(rng.randf_range(-0.2, 0.2) * wid, 2.2, dep * 0.5 + 0.08), Vector3(5.5, 4.4, 0.12), Color(0.24, 0.27, 0.33))
			_box_at(g, basis, p, Vector3(0, 4.9, dep * 0.5 + 0.3), Vector3(0.9, 0.2, 0.4), Color(1.0, 0.7, 0.3), Vector2(3.0, 0.5))
	if shop and d < 14.0 and kind == "shop" and rng.randf() < 0.3:
		_neon_blade(s, p + basis.x * (wid * 0.5 - 1.0) + basis.z * dep * 0.5, basis)

# ---------------------------------------------------------------- landmarks

## A free place of radius r at least `clear` from the road, within [near, far] of it.
func _spot(r: float, near: float, far: float, sea_side := false, tries := 160) -> Variant:
	for k in tries:
		var s := rng.randf() * t.length
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		if sea_side:
			side = outer_side()
		var p: Vector3 = w.edge_point(s, side, rng.randf_range(near, far) + r)
		if not w.clear_of_road(p.x, p.z, r + near * 0.6) or not _footprint_free(Vector2(p.x, p.z), r * 0.6):
			continue
		if sea_side != land.water(p.x, p.z):
			continue
		p.y = land.sea if sea_side else land.height(p.x, p.z) - 0.5
		_occupy(Vector2(p.x, p.z), minf(r, 30.0))
		return p
	return null

## Place a big library prop, turned to the circuit, on a free spot.
func _mark(lib: String, name_: String, count: int, scale: float, near: float, far: float, lift := 0.0, sea_side := false) -> int:
	var placed := 0
	for i in count:
		var tp := prop(lib, name_, i % 3, lift == 0.0 and far > 180.0)
		if tp.is_empty():
			return 0
		var box: AABB = tp[1]
		var r := maxf(box.size.x, box.size.z) * 0.5 * scale
		var p: Variant = _spot(r, near, far, sea_side)
		if p == null:
			continue
		var at: Vector3 = p
		var to: Vector3 = land.centre - at
		to.y = 0.0
		var z := to.normalized()
		var b := Basis(Vector3.UP.cross(z), Vector3.UP, z).scaled(Vector3.ONE * scale)
		var xf := Transform3D(b, at + Vector3(0, lift * rng.randf_range(0.7, 1.25), 0))
		if lift <= 0.0 and not _clear_box(box, xf, 4.0):
			continue
		w.geo("landmarks", mat_of(lib, name_) + ":far").add(tp[0], xf)
		used[name_] = true
		placed += 1
	return placed

func _landmarks() -> void:
	for kind: String in th.get("landmarks", []):
		match kind:
			"mosques":
				for k in 3:
					var p: Variant = _spot(32.0, 60.0 + 30.0 * k, 150.0 + 60.0 * k)
					if p != null:
						_mosque("m%d" % k, Vector2(p.x, p.z), [1.0, 0.8, 1.25][k], rng.randf() * 0.6, 4 if k != 1 else 2)
			"tower":
				var p: Variant = _spot(14.0, 25.0, 70.0)
				if p != null:
					_stone_tower(Vector2(p.x, p.z))
			"balloons":
				_mark("n", "balloon", 9, 1.3, 25.0, 190.0, 46.0)
			"balloons_few":
				_mark("n", "balloon", 3, 1.1, 40.0, 200.0, 55.0)
			"fairy":
				_mark("n", "fairy_cluster", 10, 2.6, 60.0, 220.0)
			"lighthouse":
				_mark("u", "lighthouse", 1, 1.2, 14.0, 40.0)
			"windmills":
				_mark("n", "windmill_old", 5, 1.2, 30.0, 140.0)
			"sky_icons":
				_mark("u", "sky_needle", 1, 1.0, 90.0, 230.0)
				_mark("u", "sky_twin", 1, 1.0, 90.0, 230.0)
				_mark("u", "sky_sail", 1, 1.0, 70.0, 220.0)
			"needle":
				_mark("u", "sky_needle", 1, 1.15, 70.0, 200.0)
			"ferris":
				_mark("u", "ferris_wheel", 1, 1.3, 30.0, 110.0)
			"stadium":
				_mark("u", "stadium", 1, 1.0, 40.0, 160.0)
			"turbines":
				_mark("u", "wind_turbine", 7, 1.2, 90.0, 260.0)
			"city_far":
				for n_ in ["skyscraper_a", "skyscraper_d", "skyscraper_f", "skyscraper_h"]:
					_mark("u", n_, 3, 1.3, 190.0, 330.0)
				_mark("u", "sky_needle", 1, 1.3, 200.0, 320.0)
			"cranes_far":
				_mark("u", "harbor_crane", 5, 1.3, 80.0, 220.0)
				_mark("u", "gantry_crane", 3, 1.2, 80.0, 200.0)
			"plane_sky":
				_mark("u", "airliner", 2, 1.0, 40.0, 150.0, 70.0)
			"icebergs":
				_mark("n", "iceberg", 9, 2.4, 70.0, 260.0, 0.0, true)
