extends RefCounted
## Scenery placement for TrackWorld: barriers, lamps, buildings, trees, bridge, tunnel, skyline.

const Geo := preload("res://scripts/track/geo.gd")

const Foliage := preload("res://scripts/track/foliage.gd")
const TREE_CELL := 260.0
const NEAR_RANGE := 190.0
const NO_LIT := Vector2(0, 0.85)
const WALL_TINTS := [
	Color(0.86, 0.72, 0.58), Color(0.78, 0.55, 0.47), Color(0.93, 0.87, 0.75), Color(0.62, 0.68, 0.75),
	Color(0.80, 0.66, 0.40), Color(0.66, 0.74, 0.64), Color(0.90, 0.90, 0.88), Color(0.70, 0.50, 0.55),
]

var w: Node3D                      # TrackWorld
var t: TrackData
var rng := RandomNumberGenerator.new()
var _shop_id := 0
var tmpl := {}                     # type -> Geo template (also used for MultiMesh)
var _occ := {}                     # building footprints: Vector2i -> Array[[Vector2, r]]

func build(world: Node3D) -> void:
	w = world
	t = world.track
	rng.seed = 20261
	_templates()
	_barriers()
	_lamps()
	# bends are marked by GuideRail (track_world.gd)
	_tunnel()
	_bridge()
	_street_city()
	_roadside_nature()
	_coast()
	_skyline()

func commit_multi(multi: Dictionary) -> void:
	var trees := {}
	var meshes := {}
	for key: String in multi:
		var type := key.get_slice("|", 0)
		if Foliage.VARIANTS.has(type):
			if not trees.has(type):
				trees[type] = []
			trees[type].append_array(multi[key])
			continue
		if not meshes.has(type):
			meshes[type] = tmpl[type].mesh(w.mats.prop)
		var mi := _multimesh(meshes[type], multi[key])
		mi.visibility_range_end = 900.0 if type == "boat" else 430.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if type != "lamp" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_commit_trees(trees)

func _multimesh(mesh: Mesh, list: Array, tints := [], warm := []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not tints.is_empty()
	mm.use_custom_data = not warm.is_empty()
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, list[i])
		if mm.use_colors:
			mm.set_instance_color(i, tints[i])
		if mm.use_custom_data:
			mm.set_instance_custom_data(i, warm[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	w.add_child(mi)
	return mi

## Near: detailed variants per cell. Far: one few-triangle mesh per species and cell.
func _commit_trees(trees: Dictionary) -> void:
	for type: String in trees:
		var cells := {}
		for xf: Transform3D in trees[type]:
			var cell := Vector2i(floori(xf.origin.x / TREE_CELL), floori(xf.origin.z / TREE_CELL))
			if not cells.has(cell):
				cells[cell] = []
			cells[cell].append(xf)
		var near := []
		for v in Foliage.VARIANTS[type]:
			near.append(Foliage.make(type, v, false).mesh(w.mats.foliage))
		# the two pines have different silhouettes, so they keep separate far meshes
		var fars := []
		if type != "bush":
			for v in (Foliage.VARIANTS[type] if type == "pine" else 1):
				fars.append(Foliage.make(type, v, true).mesh(w.mats.foliage))
		for cell: Vector2i in cells:
			var groups := {}
			var far_groups := {}
			for xf: Transform3D in cells[cell]:
				var h := absi(hash(Vector2i(roundi(xf.origin.x * 3.0), roundi(xf.origin.z * 3.0))))
				var v: int = h % near.size()
				var bright := 0.86 + (h % 97) / 97.0 * 0.26
				var tint := Color(bright * (0.94 + (h % 13) * 0.012), bright, bright * (0.90 + (h % 7) * 0.025))
				var q: Array = w.nearest_xz(xf.origin.x, xf.origin.z, 30.0)
				var town: bool = q[1] >= 0 and (w.zone_of[q[1]] == "city" or w.zone_of[q[1]] == "coast")
				var warm := Color(0.38 if town else 0.03, 0, 0)
				var scaled := Transform3D(xf.basis.scaled_local(Vector3(1.0, 0.9 + (h % 11) * 0.022, 1.0)), xf.origin)
				if not groups.has(v):
					groups[v] = [[], [], []]
				groups[v][0].append(scaled)
				groups[v][1].append(tint)
				groups[v][2].append(warm)
				if not fars.is_empty():
					var fv: int = v % fars.size()
					if not far_groups.has(fv):
						far_groups[fv] = [[], [], []]
					far_groups[fv][0].append(scaled)
					far_groups[fv][1].append(tint)
					far_groups[fv][2].append(warm)
			for v: int in groups:
				var mi := _multimesh(near[v], groups[v][0], groups[v][1], groups[v][2])
				mi.visibility_range_end = 230.0 if fars.is_empty() else NEAR_RANGE
				if type == "bush":
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# every node of a cell switches at the same distance from the same point
				mi.custom_aabb = _cell_box(cell)
			for fv: int in far_groups:
				var mi := _multimesh(fars[fv], far_groups[fv][0], far_groups[fv][1], far_groups[fv][2])
				mi.visibility_range_begin = NEAR_RANGE
				mi.visibility_range_end = 520.0
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.custom_aabb = _cell_box(cell)

func _cell_box(cell: Vector2i) -> AABB:
	return AABB(Vector3(cell.x * TREE_CELL - 6.0, -5.0, cell.y * TREE_CELL - 6.0), Vector3(TREE_CELL + 12.0, 90.0, TREE_CELL + 12.0))

# ---------------------------------------------------------------- helpers

func _basis(s: float, side: float) -> Basis:
	var r: Vector3 = w.flat_right(s) * side
	return Basis(r, Vector3.UP, r.cross(Vector3.UP))

func _xf(pos: Vector3, yaw := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos)

func _box_at(g: Geo, b: Basis, origin: Vector3, local: Vector3, size: Vector3, col: Color, e := NO_LIT, bottom := false) -> void:
	g.box(Transform3D(b, origin + b * local), size, col, e, not bottom)

## Thin beam between two points.
func _beam(g: Geo, a: Vector3, b: Vector3, th: float, col: Color, e := NO_LIT) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var z := d / l
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 0.001:
		x = Vector3.RIGHT
	x = x.normalized()
	g.box(Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(th, th, l), col, e, false)

func _zone_range(zone: String) -> Array:
	var out := []
	for z: Dictionary in t.zones:
		if z.name == zone:
			out.append([z.from, z.to])
	return out

# ---------------------------------------------------------------- templates

func _templates() -> void:
	# street lamp: arm reaches toward local -x, head 8 m up
	var lamp := Geo.new()
	var metal := Color(0.32, 0.34, 0.40)
	lamp.prism(Vector3.ZERO, 0.17, 0.10, 8.3, 6, metal, Vector2(0, 0.5))
	lamp.box(Transform3D(Basis.IDENTITY, Vector3(-0.9, 8.3, 0)), Vector3(1.9, 0.1, 0.12), metal, Vector2(0, 0.5), false)
	lamp.box(Transform3D(Basis.IDENTITY, Vector3(-1.75, 8.23, 0)), Vector3(0.9, 0.2, 0.46), metal)
	lamp.box(Transform3D(Basis.IDENTITY, Vector3(-1.75, 8.07, 0)), Vector3(0.78, 0.18, 0.40), Color(1.0, 0.78, 0.48), Vector2(6.0, 0.5), false)
	tmpl.lamp = lamp

	# small moored boat, bow toward +x
	var boat := Geo.new()
	var white := Color(0.86, 0.86, 0.88)
	var keel := Color(0.10, 0.14, 0.30)
	var deck := [Vector3(-4, 1.0, -1.5), Vector3(2, 1.0, -1.5), Vector3(4.6, 1.15, 0), Vector3(2, 1.0, 1.5), Vector3(-4, 1.0, 1.5)]
	var hull := [Vector3(-3.6, 0.0, -0.9), Vector3(1.8, 0.0, -0.9), Vector3(3.6, 0.0, 0), Vector3(1.8, 0.0, 0.9), Vector3(-3.6, 0.0, 0.9)]
	for i in 5:
		var j := (i + 1) % 5
		boat.quad(hull[j], hull[i], deck[i], deck[j], white, Vector2(0.03, 0.4))
		var up := Vector3(0, 0.3, 0)
		boat.quad(hull[j] * 1.012 + up * 0.0, hull[i] * 1.012, hull[i].lerp(deck[i], 0.4) * 1.012, hull[j].lerp(deck[j], 0.4) * 1.012, keel, Vector2(0.05, 0.4))
	for i in range(1, 4):
		boat.tri(deck[0], deck[i + 1], deck[i], Color(0.45, 0.33, 0.22), NO_LIT)
	boat.box(Transform3D(Basis.IDENTITY, Vector3(-1.0, 1.6, 0)), Vector3(3.0, 1.2, 1.9), white, Vector2(0.04, 0.4))
	boat.box(Transform3D(Basis.IDENTITY, Vector3(-1.0, 1.75, 0)), Vector3(3.05, 0.45, 1.94), Color(1.0, 0.72, 0.36), Vector2(1.5, 0.3))
	boat.box(Transform3D(Basis.IDENTITY, Vector3(0.6, 4.0, 0)), Vector3(0.09, 6.0, 0.09), Color(0.7, 0.7, 0.72))
	boat.box(Transform3D(Basis.IDENTITY, Vector3(0.6, 7.05, 0)), Vector3(0.16, 0.16, 0.16), Color(1.0, 0.9, 0.7), Vector2(6.0, 0.5), false)
	tmpl.boat = boat

# ---------------------------------------------------------------- barriers

## Extrude a profile of [distance beyond edge, height] from s0 to s1 along one side.
func _extrude(s0: float, s1: float, side: float, prof: Array, cols: Array, e: Vector2, kind := "prop", step := 4.0) -> void:
	var n := maxi(1, int(ceil((s1 - s0) / step)))
	for i in n:
		var a := lerpf(s0, s1, float(i) / n)
		var b := lerpf(s0, s1, float(i + 1) / n)
		var g: Geo = w.geo(w.chunk_of((a + b) * 0.5), kind)
		for j in prof.size() - 1:
			var p: Array = prof[j]
			var q: Array = prof[j + 1]
			var a0: Vector3 = w.edge_point(a, side, p[0], p[1])
			var a1: Vector3 = w.edge_point(a, side, q[0], q[1])
			var b0: Vector3 = w.edge_point(b, side, p[0], p[1])
			var b1: Vector3 = w.edge_point(b, side, q[0], q[1])
			var col: Color = cols[j % cols.size()]
			if side > 0.0:
				g.quad(b0, a0, a1, b1, col, e)
			else:
				g.quad(a0, b0, b1, a1, col, e)

func _barriers() -> void:
	var concrete := Color(0.52, 0.50, 0.50)
	var steel := Color(0.55, 0.57, 0.62)
	var dark := Color(0.14, 0.15, 0.18)
	var st := 8.0
	var total := t.length
	var n := int(total / st)
	st = total / n
	for k in n:
		var a := k * st
		var b := a + st
		var zn: String = t.zone_at(a + st * 0.5)
		for side: float in [-1.0, 1.0]:
			match zn:
				"city", "":
					if zn == "city":
						_extrude(a, b, side, [[0.08, -0.05], [0.16, 0.35], [0.22, 0.95], [0.48, 0.95], [0.55, -0.3]],
							[concrete, concrete, concrete.lightened(0.15), concrete.darkened(0.2)], Vector2(0.05, 0.8))
						_extrude(a, b, side, [[0.21, 0.96], [0.22, 1.03], [0.30, 1.03]],
							[Color(0.85, 0.08, 0.06) if k % 2 == 0 else Color(0.85, 0.85, 0.83)], Vector2(0.25, 0.5))
						_extrude(a, b, side, [[0.085, 0.10], [0.095, 0.17]],
							[Color(0.1, 0.75, 1.0) if side < 0.0 else Color(1.0, 0.45, 0.1)], Vector2(1.1, 0.5))
						# dark plinth, cast-block joints and road studs
						_extrude(a, b, side, [[0.075, -0.05], [0.105, 0.085]], [Color(0.13, 0.13, 0.15)], NO_LIT)
						for i in 2:
							var js := a + (i + 0.02) * st * 0.5
							var jg: Geo = w.geo(w.chunk_of(js), "prop")
							var jf := _basis(js, side)
							jg.box(Transform3D(jf, w.edge_point(js, side, 0.165, 0.50)), Vector3(0.11, 0.92, 0.09), Color(0.17, 0.17, 0.19), NO_LIT)
							if k % 3 != 1:
								jg.box(Transform3D(jf, w.edge_point(js + 1.9, side, 0.14, 0.66)), Vector3(0.05, 0.10, 0.34),
									Color(1.0, 0.62, 0.1) if side > 0.0 else Color(0.85, 0.92, 1.0), Vector2(1.5, 0.4))
						if k % 3 == 1:
							_ad_panel(a, st, side, 1 + (k / 3 + (3 if side > 0.0 else 0)) % 7)
					else:
						_guard_rail(a, b, side, steel)
				"bridge":
					_extrude(a, b, side, [[0.08, -0.1], [0.10, 0.45], [0.36, 0.45], [0.38, -0.1]], [concrete, concrete.lightened(0.1), concrete], NO_LIT)
					_extrude(a, b, side, [[0.18, 0.95], [0.16, 1.08], [0.30, 1.08]], [steel], Vector2(0, 0.35))
					for i in 3:
						var s := a + i * st / 3.0
						var bs := _basis(s, side)
						_box_at(w.geo(w.chunk_of(s), "prop"), bs, w.edge_point(s, side, 0.23), Vector3(0, 0.7, 0), Vector3(0.09, 0.6, 0.09), steel)
				"hill":
					_stone_wall(a, b, side)
				"coast":
					_extrude(a, b, side, [[0.10, -0.05], [0.10, 0.5], [0.42, 0.5], [0.45, -0.3]], [Color(0.70, 0.66, 0.58), Color(0.80, 0.76, 0.68), concrete], NO_LIT)
					_extrude(a, b, side, [[0.20, 1.0], [0.20, 1.08], [0.30, 1.08]], [Color(0.75, 0.78, 0.82)], Vector2(0, 0.3))
					_extrude(a, b, side, [[0.24, 0.74], [0.24, 0.79]], [dark], NO_LIT)
					for i in 4:
						var s := a + i * st / 4.0
						var bs := _basis(s, side)
						_box_at(w.geo(w.chunk_of(s), "prop"), bs, w.edge_point(s, side, 0.26), Vector3(0, 0.75, 0), Vector3(0.08, 0.55, 0.08), dark)
				"tunnel":
					_extrude(a, b, side, [[0.06, -0.05], [0.12, 0.35], [0.34, 0.35]], [Color(0.75, 0.62, 0.12) if k % 2 == 0 else dark, concrete], Vector2(0.12, 0.6))

## Dry-stone wall: two staggered courses of uneven blocks on a dark core, with a capstone.
func _stone_wall(a: float, b: float, side: float) -> void:
	_extrude(a, b, side, [[0.30, -0.2], [0.30, 1.05], [0.70, 1.05]], [Color(0.17, 0.15, 0.13)], NO_LIT)
	var st := b - a
	for row in 2:
		var s := a
		var shift := 0.0 if row == 0 else rng.randf_range(0.45, 0.8)
		while s < b - 0.05:
			var l := rng.randf_range(0.9, 1.9) if shift == 0.0 else shift
			shift = 0.0
			if b - s - l < 0.55:
				l = b - s
			var mid := s + l * 0.5
			var bs := _basis(mid, side)
			var tone := rng.randf_range(0.78, 1.12)
			var warm := rng.randf_range(-0.04, 0.05)
			var stone := Color((0.50 + warm) * tone, 0.45 * tone, (0.37 - warm) * tone)
			var hh := 0.50 if row == 0 else rng.randf_range(0.42, 0.56)
			var y := 0.21 if row == 0 else 0.51 + hh * 0.5
			var deep := rng.randf_range(0.22, 0.34)
			var turned := bs.rotated(Vector3.UP, rng.randf_range(-0.03, 0.03))
			_box_at(w.geo(w.chunk_of(mid), "prop"), turned, w.edge_point(mid, side, 0.14 + deep * 0.5 + rng.randf_range(0.0, 0.06)),
				Vector3(0, y, 0), Vector3(deep, hh - 0.05, l - 0.07), stone)
			s += l
	for i in 2:
		var s0 := a + i * st * 0.5
		_extrude(s0, s0 + st * 0.5 - 0.06, side, [[0.10, 1.04], [0.10, 1.20], [0.78, 1.20]],
			[Color(0.66, 0.61, 0.52), Color(0.56, 0.52, 0.45)], NO_LIT)

func _guard_rail(a: float, b: float, side: float, steel: Color) -> void:
	_extrude(a, b, side, [[0.14, 0.45], [0.08, 0.58], [0.14, 0.68], [0.08, 0.80], [0.14, 0.92], [0.22, 0.92]], [steel, steel.darkened(0.15)], Vector2(0.02, 0.35))
	for i in 2:
		var s := a + i * (b - a) * 0.5
		var bs := _basis(s, side)
		var g: Geo = w.geo(w.chunk_of(s), "prop")
		_box_at(g, bs, w.edge_point(s, side, 0.3), Vector3(0, 0.3, 0), Vector3(0.12, 1.2, 0.12), Color(0.2, 0.21, 0.24))
		_box_at(g, bs, w.edge_point(s, side, 0.12), Vector3(0, 0.68, 0), Vector3(0.04, 0.12, 0.3), Color(1.0, 0.45, 0.05), Vector2(1.6, 0.5))

func _ad_panel(a: float, st: float, side: float, row: int) -> void:
	var g: Geo = w.geo(w.chunk_of(a), "sign")
	var s0 := a
	var s1 := a + st
	# text must read left to right as seen from the road
	if side > 0.0:
		s0 = a + st
		s1 = a
	var v0 := row / 8.0
	var v1 := (row + 1) / 8.0
	var mid := (s0 + s1) * 0.5
	for seg: Array in [[s0, mid, 0.0, 0.5], [mid, s1, 0.5, 1.0]]:
		var p0: Vector3 = w.edge_point(seg[0], side, 0.05, 0.2)
		var p1: Vector3 = w.edge_point(seg[1], side, 0.05, 0.2)
		var up := Vector3(0, 0.74, 0)
		g.quad(p0, p1, p1 + up, p0 + up, Color.WHITE, Vector2.ZERO,
			Vector2(seg[2], v1), Vector2(seg[3], v1), Vector2(seg[3], v0), Vector2(seg[2], v0))

# ---------------------------------------------------------------- lamps, corner boards

func _lamps() -> void:
	var k := 0
	var s: float = w.LAMP_STEP * 0.5
	while s < t.length - 8.0:
		var side := 1.0 if k % 2 == 0 else -1.0
		var zn: String = t.zone_at(s)
		if zn != "tunnel" and s > 6.0:
			var bs := _basis(s, side)
			var p: Vector3 = w.edge_point(s, side, 0.9, -0.1)
			w.instance("lamp", Transform3D(bs, p))
		s += w.LAMP_STEP
		k += 1

func _corner_boards() -> void:
	var st := t.step_len()
	var last := -100.0
	for i in t.count:
		var s := i * st
		var c := t.curv[i]
		if absf(c) < 1.0 / 125.0 or s - last < 13.0 or t.zone_at(s) == "tunnel":
			continue
		last = s
		var turn := signf(c)
		var side := -turn
		var bs := _basis(s, side)
		# face the oncoming driver, angled toward the road
		var fwd := Vector3(t.tan[i].x, 0, t.tan[i].z).normalized()
		var rt: Vector3 = w.flat_right(s)
		var normal := (-fwd - rt * side * 0.8).normalized()
		var x := Vector3.UP.cross(normal).normalized()
		var fb := Basis(x, Vector3.UP, normal)
		var o: Vector3 = w.edge_point(s, side, 1.5, 1.95)
		var g: Geo = w.geo(w.chunk_of(s), "prop")
		g.box(Transform3D(fb, o), Vector3(2.3, 1.25, 0.14), Color(0.05, 0.05, 0.07))
		_box_at(g, bs, o, Vector3(0, -1.2, 0), Vector3(0.14, 1.4, 0.14), Color(0.2, 0.2, 0.22))
		# chevrons point to the turn: local +x of the board is the viewer's right
		var dir := turn
		for j in 2:
			var cx := (j - 0.5) * 0.95
			var tip := Vector3(cx + 0.38 * dir, 0, 0.09)
			var up := Vector3(cx - 0.12 * dir, 0.48, 0.09)
			var dn := Vector3(cx - 0.12 * dir, -0.48, 0.09)
			var up2 := up - Vector3(0.34 * dir, 0, 0)
			var dn2 := dn - Vector3(0.34 * dir, 0, 0)
			var tip2 := tip - Vector3(0.34 * dir, 0, 0)
			var col := Color(1.0, 0.72, 0.05)
			var e := Vector2(2.0, 0.5)
			for q: Array in [[up2, up, tip, tip2], [tip2, tip, dn, dn2]]:
				var pts := []
				for p: Vector3 in q:
					pts.append(o + fb * p)
				if dir > 0.0:
					pts.reverse()
				g.quad(pts[0], pts[1], pts[2], pts[3], col, e)

# ---------------------------------------------------------------- buildings

func _footprint_free(c: Vector2, r: float) -> bool:
	var k := Vector2i(floori(c.x / 40.0), floori(c.y / 40.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for o: Array in _occ.get(k + Vector2i(dx, dz), []):
				if c.distance_to(o[0]) < r + o[1]:
					return false
	return true

func _occupy(c: Vector2, r: float) -> void:
	var k := Vector2i(floori(c.x / 40.0), floori(c.y / 40.0))
	if not _occ.has(k):
		_occ[k] = []
	_occ[k].append([c, r])

## Whole footprint off the road, on land and not overlapping another building.
func _site_ok(center: Vector3, b: Basis, wid: float, dep: float, margin: float) -> bool:
	for fx: float in [-0.5, 0.0, 0.5]:
		for fz: float in [-0.5, 0.0, 0.5]:
			var p := center + b.x * fx * wid + b.z * fz * dep
			if not w.clear_of_road(p.x, p.z, margin) or w.is_water(p.x, p.z):
				return false
	var r := minf(wid, dep) * 0.46
	for fx: float in [-0.25, 0.25]:
		var p := center + b.x * fx * wid
		if not _footprint_free(Vector2(p.x, p.z), r * 0.8):
			return false
	for fx: float in [-0.25, 0.25]:
		var p := center + b.x * fx * wid
		_occupy(Vector2(p.x, p.z), r * 0.8)
	return true

## One wall: a = bottom-left, b = bottom-right seen from outside, window-unit UVs.
func _wall(g: Geo, a: Vector3, b: Vector3, y0: float, y1: float, base_y: float, tint: Color, style: int, seed_: float) -> void:
	var wid := Vector2(b.x - a.x, b.z - a.z).length()
	var nx := maxf(1.0, roundf(wid / 3.0))
	var v0 := -(y0 - base_y) / 3.2
	var v1 := -(y1 - base_y) / 3.2
	var p0 := Vector3(a.x, y0, a.z)
	var p1 := Vector3(b.x, y0, b.z)
	g.quad(p0, p1, Vector3(b.x, y1, b.z), Vector3(a.x, y1, a.z), tint, Vector2(style, seed_),
		Vector2(0, v0), Vector2(nx, v0), Vector2(nx, v1), Vector2(0, v1))

## b.z points from the building toward the road (its front).
func _building(key: Variant, center: Vector3, b: Basis, wid: float, dep: float, floors: int, opts := {}) -> void:
	var suffix: String = opts.get("suffix", "")
	var fg: Geo = w.geo(key, "facade" + suffix)
	var pg: Geo = w.geo(key, "prop" + suffix)
	var style: int = opts.get("style", rng.randi() % 3)
	var tint: Color = opts.get("tint", WALL_TINTS[rng.randi() % WALL_TINTS.size()])
	var seed_ := rng.randf()
	var height := floors * 3.2 + 0.4
	var y := center.y
	var shop: bool = opts.get("shop", false)
	var hx := b.x * wid * 0.5
	var hz := b.z * dep * 0.5
	var c := [center - hx + hz, center + hx + hz, center + hx - hz, center - hx - hz]  # front-left, front-right, back-right, back-left
	var front_y0 := y + 3.6 if shop else y - 3.0
	_wall(fg, c[0], c[1], front_y0, y + height, y, tint, style, seed_)
	_wall(fg, c[1], c[2], y - 3.0, y + height, y, tint, style, seed_ + 0.31)
	_wall(fg, c[3], c[0], y - 3.0, y + height, y, tint, style, seed_ + 0.62)
	if opts.get("back", true):
		_wall(fg, c[2], c[3], y - 3.0, y + height, y, tint, style, seed_ + 0.47)
	var top := Vector3(0, height, 0)
	if opts.get("pitched", false):
		var roof_col: Color = opts.get("roof", Color(0.55, 0.20, 0.12))
		var tile := roof_col.darkened(rng.randf() * 0.35 * (1.0 if roof_col.v < 0.8 else 0.25))
		var o := 1.08
		var e0: Vector3 = center - hx * o + hz * o + top
		var e1: Vector3 = center + hx * o + hz * o + top
		var e2: Vector3 = center + hx * o - hz * o + top
		var e3: Vector3 = center - hx * o - hz * o + top
		var r0 := center - hx * 0.6 + top + Vector3(0, dep * float(opts.get("roof_h", 0.26)), 0)
		var r1 := center + hx * 0.6 + top + Vector3(0, dep * float(opts.get("roof_h", 0.26)), 0)
		pg.quad(e0, e1, r1, r0, tile)
		pg.quad(e2, e3, r0, r1, tile.darkened(0.2))
		pg.tri(e1, e2, r1, tile.lightened(0.05))
		pg.tri(e3, e0, r0, tile.lightened(0.05))
	else:
		var roof := Color(0.20, 0.18, 0.19)
		pg.quad(c[0] + top, c[1] + top, c[2] + top, c[3] + top, roof)
		var trim: Color = tint.lightened(0.15)
		# cornice and parapet
		_box_at(pg, b, center, Vector3(0, height + 0.2, dep * 0.5), Vector3(wid + 0.5, 0.45, 0.6), trim)
		if opts.get("detail", true):
			for n in rng.randi_range(1, 3):
				_box_at(pg, b, center, Vector3(rng.randf_range(-0.35, 0.35) * wid, height + 0.6, rng.randf_range(-0.3, 0.25) * dep),
					Vector3(rng.randf_range(1.0, 2.6), rng.randf_range(0.8, 1.6), rng.randf_range(1.0, 2.0)), Color(0.45, 0.45, 0.48))
	if shop:
		var sg: Geo = w.geo(key, "shop")
		var n := maxi(1, int(roundf(wid / 8.0)))
		for i in n:
			var p0: Vector3 = c[0].lerp(c[1], float(i) / n)
			var p1: Vector3 = c[0].lerp(c[1], float(i + 1) / n)
			_shop_id = (_shop_id + 1 + rng.randi() % 3) % 8
			var id := _shop_id
			var u0 := (id % 2) * 0.5
			var v0 := (id / 2) * 0.25
			var up := Vector3(0, 3.65, 0)
			sg.quad(p0, p1, p1 + up, p0 + up, Color.WHITE, Vector2.ZERO,
				Vector2(u0, v0 + 0.25), Vector2(u0 + 0.5, v0 + 0.25), Vector2(u0 + 0.5, v0), Vector2(u0, v0))
			# pilaster between shops, awning slab
			pg.box(Transform3D(b, p0 + Vector3(0, 1.8, 0) + b.z * 0.1), Vector3(0.45, 3.7, 0.35), tint.darkened(0.25), NO_LIT)
			var aw: Color = [Color(0.6, 0.1, 0.08), Color(0.08, 0.25, 0.35), Color(0.55, 0.4, 0.1), Color(0.12, 0.3, 0.18)][id % 4]
			var q0 := p0 + Vector3(0, 2.95, 0) + b.x * 0.4
			var q1 := p1 + Vector3(0, 2.95, 0) - b.x * 0.4
			var out := b.z * 1.1 + Vector3(0, -0.45, 0)
			pg.quad(q0 + out, q1 + out, q1, q0, aw, Vector2(0.06, 0.8))
			pg.quad(q0, q1, q1 + out, q0 + out, aw.darkened(0.4), Vector2(0.25, 0.8))
		_box_at(pg, b, center, Vector3(0, 3.86, dep * 0.5 + 0.02), Vector3(wid + 0.2, 0.24, 0.22), tint.lightened(0.2))
	if opts.get("detail", true) and style != 3:
		# split-unit air conditioners beside some windows
		for k in rng.randi_range(1, 4):
			var ax := (floorf(rng.randf() * roundf(wid / 3.0)) + 0.88) * wid / maxf(1.0, roundf(wid / 3.0)) - wid * 0.5
			var ay := rng.randi_range(mini(2 if shop else 1, floors - 1), floors - 1) * 3.2 + 0.55
			_box_at(pg, b, center, Vector3(ax - 0.1, ay, dep * 0.5 + 0.16), Vector3(0.72, 0.5, 0.3), Color(0.66, 0.67, 0.68), NO_LIT, true)
			_box_at(pg, b, center, Vector3(ax - 0.22, ay, dep * 0.5 + 0.315), Vector3(0.34, 0.34, 0.02), Color(0.16, 0.17, 0.19))
	if style != 1 and style != 3 and opts.get("detail", true):
		for f in range(2 if shop else 1, floors):
			if rng.randf() < (0.55 if style == 2 else 0.22):
				var lx := rng.randf_range(-0.22, 0.22) * wid
				var bw := wid * rng.randf_range(0.35, 0.55)
				_box_at(pg, b, center, Vector3(lx, f * 3.2 + 0.1, dep * 0.5 + 0.55), Vector3(bw, 0.18, 1.1), tint.lightened(0.1), NO_LIT, true)
				_box_at(pg, b, center, Vector3(lx, f * 3.2 + 1.05, dep * 0.5 + 1.07), Vector3(bw, 0.07, 0.07), Color(0.12, 0.12, 0.13))
				for p in 4:
					_box_at(pg, b, center, Vector3(lx + (p / 3.0 - 0.5) * (bw - 0.1), f * 3.2 + 0.6, dep * 0.5 + 1.07), Vector3(0.05, 0.9, 0.05), Color(0.12, 0.12, 0.13))

## Vertical neon blade on a facade, or a rooftop billboard.
func _billboard(s: float, center: Vector3, b: Basis, height: float, wid: float, dep: float) -> void:
	var g: Geo = w.geo(w.chunk_of(s), "sign")
	var pg: Geo = w.geo(w.chunk_of(s), "prop")
	var row := 1 + rng.randi() % 7
	var bw := minf(wid - 1.0, 12.0)
	var o := center + b.z * (dep * 0.5 - 0.6) + Vector3(0, height + 1.6, 0)
	var hx := b.x * bw * 0.5
	var hy := Vector3(0, bw / 16.0 * 1.25, 0)
	g.quad(o - hx - hy, o + hx - hy, o + hx + hy, o - hx + hy, Color.WHITE, Vector2.ZERO,
		Vector2(0, (row + 1) / 8.0), Vector2(1, (row + 1) / 8.0), Vector2(1, row / 8.0), Vector2(0, row / 8.0))
	for sx: float in [-0.4, 0.4]:
		pg.box(Transform3D(b, o + b.x * sx * bw - b.z * 0.15 - Vector3(0, 1.0, 0)), Vector3(0.18, 2.0, 0.18), Color(0.12, 0.12, 0.14))

func _neon_blade(s: float, pos: Vector3, b: Basis) -> void:
	var pg: Geo = w.geo(w.chunk_of(s), "prop")
	var cols := [Color(1.0, 0.15, 0.55), Color(0.1, 0.85, 1.0), Color(1.0, 0.6, 0.05), Color(0.3, 1.0, 0.4), Color(0.65, 0.3, 1.0)]
	var col: Color = cols[rng.randi() % cols.size()]
	var h := rng.randf_range(3.5, 6.0)
	var o := pos + b.z * 0.7 + Vector3(0, 4.2 + h * 0.5, 0)
	pg.box(Transform3D(b, o), Vector3(0.14, h, 0.9), Color(0.04, 0.03, 0.06))
	for k in int(h / 0.75):
		pg.box(Transform3D(b, o + Vector3(0, -h * 0.5 + 0.45 + k * 0.75, 0)), Vector3(0.22, 0.42, rng.randf_range(0.35, 0.65)), col, Vector2(3.0, 0.5), false)
	for dz: float in [-0.47, 0.47]:
		pg.box(Transform3D(b, o + b.z * dz), Vector3(0.18, h, 0.06), col, Vector2(2.4, 0.5))

func _street_city() -> void:
	for rg: Array in _zone_range("city") + [[0.24 * t.length, 0.27 * t.length]]:
		for side: float in [-1.0, 1.0]:
			# front row: shops
			var s: float = rg[0]
			while s < rg[1]:
				var wid := rng.randf_range(11.0, 21.0)
				var mid := s + wid * 0.5
				var dep := 11.0
				var bs := _basis(mid, side)
				# front faces the road: z = toward road
				var front := Basis(bs.x.cross(Vector3.UP) * -1.0, Vector3.UP, -bs.x)
				front.x = Vector3.UP.cross(front.z)
				var off := 7.5 if side < 0.0 else 9.0
				var pos: Vector3 = w.edge_point(mid, side, off + dep * 0.5)
				var sea_gap := side > 0.0 and fmod(mid, 190.0) > 140.0
				if not sea_gap and _site_ok(pos, front, wid, dep, 5.0):
					var floors := rng.randi_range(3, 6) if side < 0.0 else rng.randi_range(2, 4)
					var pitched := floors <= 3 and rng.randf() < 0.6
					_building(w.chunk_of(mid), pos, front, wid, dep, floors, {"shop": true, "pitched": pitched})
					if rng.randf() < 0.45:
						_neon_blade(mid, pos + front.x * (wid * 0.5 - 1.0) + front.z * dep * 0.5, front)
					if not pitched and rng.randf() < 0.3:
						_billboard(mid, pos, front, floors * 3.2, wid, dep)
				elif sea_gap:
					var q: Vector3 = w.edge_point(mid, side, 9.0)
					if not w.is_water(q.x, q.z):
						w.instance("pine", _xf(q, rng.randf() * TAU, rng.randf_range(0.8, 1.1)))
				s += wid + (0.3 if rng.randf() < 0.85 else 4.0)
			# second row, taller, behind
			s = rg[0]
			while s < rg[1]:
				var wid := rng.randf_range(13.0, 22.0)
				var mid := s + wid * 0.5
				var bs := _basis(mid, side)
				var front := Basis(Vector3.UP.cross(-bs.x), Vector3.UP, -bs.x)
				if side < 0.0:
					var pos: Vector3 = w.edge_point(mid, side, 34.0 + rng.randf_range(-3.0, 8.0))
					pos.y = w.ground_height(pos.x, pos.z) if pos.distance_to(w.edge_point(mid, side, 0.0)) > 40.0 else pos.y
					pos.y = maxf(pos.y, w.edge_point(mid, side, 0.0).y - 0.5)
					if _site_ok(pos, front, wid, 12.0, 20.0):
						_building(w.chunk_of(mid), pos, front, wid, 12.0, rng.randi_range(5, 10), {"back": false})
				s += wid + rng.randf_range(1.0, 5.0)
			# plane trees and bushes on the pavement
			s = rg[0] + 6.0
			while s < rg[1]:
				var p: Vector3 = w.edge_point(s, side, 3.4)
				if fmod(s, 64.0) > 8.0:
					w.instance("plane", _xf(p, rng.randf() * TAU, rng.randf_range(0.85, 1.15)))
					w.geo(w.chunk_of(s), "prop").box(Transform3D(_basis(s, side), p + Vector3(0, 0.2, 0)), Vector3(1.4, 0.4, 1.4), Color(0.30, 0.27, 0.25), NO_LIT)
				s += rng.randf_range(17.0, 23.0)

# ---------------------------------------------------------------- hill and generic roadside

func _house(s: float, pos: Vector3, front: Basis) -> void:
	_building(w.chunk_of(s), pos, front, rng.randf_range(8.0, 12.0), rng.randf_range(7.0, 9.0), rng.randi_range(1, 3),
		{"style": 3, "pitched": true, "detail": false})

func _roadside_nature() -> void:
	var s := 0.0
	while s < t.length:
		var zn: String = t.zone_at(s)
		if zn == "hill" or zn == "":
			for side: float in [-1.0, 1.0]:
				for k in (5 if zn == "hill" else 6):
					var ss := s + rng.randf() * 8.0
					var p: Vector3 = w.edge_point(ss, side, rng.randf_range(3.0, 45.0) if k > 0 else rng.randf_range(2.0, 7.0))
					if w.is_water(p.x, p.z) or not w.clear_of_road(p.x, p.z, 2.4):
						continue
					var off := Vector2(p.x - w.edge_point(ss, side, 0.0).x, p.z - w.edge_point(ss, side, 0.0).z).length()
					var road_y: float = w.edge_point(ss, side, 0.0).y
					if off > 14.0:
						p.y = w.ground_height(p.x, p.z) - 0.4
					else:
						p.y = road_y - 0.3
					var roll := rng.randf()
					var type := "cypress" if roll < 0.42 else ("pine" if roll < 0.75 else "bush")
					if type == "pine" and off < t.half_width(ss) + 5.0:
						type = "cypress" if rng.randf() < 0.3 else "bush"
					w.instance(type, _xf(p, rng.randf() * TAU, rng.randf_range(0.8, 1.35)))
				if rng.randf() < (0.55 if zn == "hill" else 0.32):
					var p: Vector3 = w.edge_point(s, side, rng.randf_range(13.0, 40.0))
					var bs := _basis(s, side)
					var front := Basis(Vector3.UP.cross(-bs.x), Vector3.UP, -bs.x)
					p.y = minf(w.ground_height(p.x, p.z), w.edge_point(s, side, 0.0).y + 9.0)
					if side > 0.0 and w.is_water(p.x, p.z):
						continue
					if _site_ok(p, front, 11.0, 9.0, 9.0):
						p.y = maxf(p.y, w.edge_point(s, side, 0.0).y - 0.8)
						_house(s, p, front)
		s += 9.0

# ---------------------------------------------------------------- coast

func _coast() -> void:
	var ranges := _zone_range("coast")
	for rg: Array in ranges:
		var s: float = rg[0] + 5.0
		while s < rg[1]:
			# palms on the promenade and on the land side
			for side: float in [-1.0, 1.0]:
				var p: Vector3 = w.edge_point(s + (7.0 if side < 0.0 else 0.0), side, 5.4)
				w.instance("palm", _xf(p - Vector3(0, 0.1, 0), rng.randf() * TAU, rng.randf_range(0.85, 1.2)))
			s += 21.0
		# promenade globe lights and benches along the quay
		s = rg[0] + 3.0
		while s < rg[1]:
			var i := int(s / t.step_len()) % t.count
			var qd: float = w.shore[i] - 0.6
			var p: Vector3 = w.edge_point(s, 1.0, qd)
			var g: Geo = w.geo(w.chunk_of(s), "prop")
			g.box(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.55, 0)), Vector3(0.1, 1.1, 0.1), Color(0.1, 0.1, 0.12))
			g.box(Transform3D(Basis(Vector3.UP, 0.8), p + Vector3(0, 1.22, 0)), Vector3(0.28, 0.28, 0.28), Color(1.0, 0.75, 0.42), Vector2(4.0, 0.5), false)
			s += 9.0
		# moored boats
		s = rg[0] + 20.0
		while s < rg[1]:
			var i := int(s / t.step_len()) % t.count
			var dd: float = w.shore[i] + rng.randf_range(4.0, 7.0)
			var p: Vector3 = w.edge_point(s, 1.0, dd)
			p.y = -0.15
			if w.is_water(p.x, p.z):
				var f: Vector3 = t.frame(s).basis.z
				w.instance("boat", _xf(p, atan2(-f.z, f.x) + rng.randf_range(-0.12, 0.12), rng.randf_range(0.8, 1.25)))
			s += rng.randf_range(12.0, 34.0)
		# waterfront houses and cafés on the land side
		s = rg[0]
		while s < rg[1]:
			var wid := rng.randf_range(10.0, 17.0)
			var mid := s + wid * 0.5
			var bs := _basis(mid, -1.0)
			var front := Basis(Vector3.UP.cross(-bs.x), Vector3.UP, -bs.x)
			var pos: Vector3 = w.edge_point(mid, -1.0, 12.5)
			pos.y -= 0.2
			if rng.randf() < 0.75 and _site_ok(pos, front, wid, 9.0, 7.0):
				_building(w.chunk_of(mid), pos, front, wid, 9.0, rng.randi_range(2, 4),
					{"shop": rng.randf() < 0.6, "pitched": rng.randf() < 0.75, "style": [0, 2, 3][rng.randi() % 3]})
			var back: Vector3 = w.edge_point(mid, -1.0, rng.randf_range(30.0, 60.0))
			back.y = w.ground_height(back.x, back.z) - 0.3
			if _site_ok(back, front, wid, 10.0, 22.0):
				_building(w.chunk_of(mid), back, front, wid, 10.0, rng.randi_range(2, 4), {"pitched": true, "detail": false, "back": false, "style": 3})
			for k in 2:
				var tp: Vector3 = w.edge_point(mid, -1.0, rng.randf_range(18.0, 50.0))
				if w.clear_of_road(tp.x, tp.z, 8.0) and _footprint_free(Vector2(tp.x, tp.z), 2.0):
					tp.y = w.ground_height(tp.x, tp.z) - 0.3
					w.instance("cypress" if k == 0 else "pine", _xf(tp, rng.randf() * TAU, rng.randf_range(0.8, 1.2)))
			s += wid + rng.randf_range(1.0, 7.0)

# ---------------------------------------------------------------- bridge

func _bridge() -> void:
	var rg: Array = _zone_range("bridge")[0]
	var s0: float = rg[0]
	var s1: float = rg[1]
	var tower_s := []
	for tz: float in [-255.0, 45.0]:
		var best := s0
		var bd := INF
		var s := s0
		while s < s1:
			var d: float = absf(t.frame(s).origin.z - tz)
			if d < bd:
				bd = d
				best = s
			s += 2.0
		tower_s.append(best)
	var girder := Color(0.20, 0.22, 0.30)
	var tower_col := Color(0.56, 0.58, 0.68)
	for side: float in [-1.0, 1.0]:
		# deck fascia, girder underside and LED line
		_extrude(s0, s1, side, [[2.6, 0.02], [3.0, 0.02], [3.0, -0.7], [1.8, -2.6], [-3.0, -2.6]],
			[girder.lightened(0.2), girder, girder.darkened(0.2), girder.darkened(0.4)], Vector2(0.03, 0.7), "prop:far", 12.0)
		_led_line(s0, s1, side, 3.03, -0.45, 0.22, 0.0)
		# outer walkway railing
		_extrude(s0, s1, side, [[2.55, 1.05], [2.55, 1.15], [2.68, 1.15]], [Color(0.6, 0.62, 0.68)], Vector2(0, 0.4), "prop", 8.0)
		var s := s0
		while s < s1:
			var bs := _basis(s, side)
			_box_at(w.geo(w.chunk_of(s), "prop"), bs, w.edge_point(s, side, 2.6), Vector3(0, 0.55, 0), Vector3(0.1, 1.1, 0.1), Color(0.4, 0.42, 0.5))
			s += 4.0

	var pg: Geo = w.geo("bridge", "prop:far")
	var lg: Geo = w.geo("bridge", "led:far")
	const TOP := 68.0
	const CABLE_D := 1.5        # beyond the road edge
	for ti in 2:
		var s: float = tower_s[ti]
		var f := t.frame(s)
		var b := _basis(s, 1.0)
		var road_y := f.origin.y
		var hw := t.half_width(s)
		var centre := Vector3(f.origin.x, road_y, f.origin.z)
		for side: float in [-1.0, 1.0]:
			# tapered leg in three lifts, leaning slightly inward
			var lifts := [[-road_y - 4.0, 0.0, 4.0, 4.0], [0.0, 26.0, 3.4, 3.2], [26.0, 50.0, 2.9, 2.8], [50.0, TOP, 2.5, 2.4]]
			for l: Array in lifts:
				var y0: float = l[0]
				var y1: float = l[1]
				var x: float = side * (hw + 4.6 - maxf(y1, 0.0) * 0.03)
				_box_at(pg, b, centre, Vector3(x, (y0 + y1) * 0.5, 0), Vector3(l[2], y1 - y0, l[3] + 0.6), tower_col, Vector2(0.10, 0.6))
				_box_at(pg, b, centre, Vector3(x, y1, 0), Vector3(l[2] + 0.7, 0.8, l[3] + 1.2), tower_col.darkened(0.25))
				if y1 > 0.0:
					for dz: float in [-1.0, 1.0]:
						var lz: float = dz * (l[3] * 0.5 + 0.34)
						_box_at(lg, b, centre, Vector3(x - side * l[2] * 0.42, (y0 + y1) * 0.5, lz), Vector3(0.22, y1 - y0 - 1.0, 0.1), Color(0, 0, 0), Vector2(0.15 * ti, 0))
			_box_at(pg, b, centre, Vector3(side * (hw + 2.6), TOP + 1.2, 0), Vector3(0.8, 1.6, 0.8), Color(1.0, 0.05, 0.03), Vector2(6.0, 0.5))
		# cross beams and X braces well above the road
		for y: float in [17.0, 40.0, 63.0]:
			var half := hw + 4.6 - y * 0.03
			_box_at(pg, b, centre, Vector3(0, y, 0), Vector3(half * 2.0, 2.6, 2.0), tower_col, Vector2(0.09, 0.6), true)
			for dz: float in [-1.05, 1.05]:
				_box_at(lg, b, centre, Vector3(0, y - 1.25, dz), Vector3(half * 2.0 - 3.0, 0.2, 0.1), Color(0, 0, 0), Vector2(0.15 * ti + 0.1, 0))
		for pair: Array in [[18.5, 38.5], [41.5, 61.5]]:
			var xa: float = hw + 4.6 - pair[0] * 0.03 - 1.4
			var xb: float = hw + 4.6 - pair[1] * 0.03 - 1.4
			_beam(pg, centre + b * Vector3(-xa, pair[0], 0), centre + b * Vector3(xb, pair[1], 0), 0.9, tower_col.darkened(0.15), Vector2(0.06, 0.6))
			_beam(pg, centre + b * Vector3(xa, pair[0], 0), centre + b * Vector3(-xb, pair[1], 0), 0.9, tower_col.darkened(0.15), Vector2(0.06, 0.6))

	# main cables and hangers
	var a: float = s0 + 6.0
	var z: float = s1 - 6.0
	var spans := [[a, tower_s[0], 0], [tower_s[0], tower_s[1], 1], [tower_s[1], z, 2]]
	for side: float in [-1.0, 1.0]:
		for sp: Array in spans:
			var from: float = sp[0]
			var to: float = sp[1]
			var kind: int = sp[2]
			var n := int(ceil((to - from) / 6.0))
			var prev := Vector3.ZERO
			for i in n + 1:
				var u := float(i) / n
				var s := lerpf(from, to, u)
				var hgt: float
				if kind == 1:
					hgt = 8.5 + (TOP - 8.5) * pow(2.0 * u - 1.0, 2.0)
				elif kind == 0:
					hgt = lerpf(-1.6, TOP, pow(u, 1.25))
				else:
					hgt = lerpf(TOP, -1.6, 1.0 - pow(1.0 - u, 1.25))
				var f := t.frame(s)
				# the low ends swing outward into the anchorages, away from the driver's eye line
				var high := smoothstep(2.0, 22.0, hgt)
				var lat_d := lerpf(4.4, CABLE_D + 0.3, high)
				var p: Vector3 = w.edge_point(s, side, lat_d, 0.0)
				p.y = f.origin.y + hgt
				if i > 0:
					var th := lerpf(0.14, 0.3, high)
					_beam(pg, prev, p, th, Color(0.24, 0.26, 0.36), Vector2(0.06, 0.5))
					if hgt > 13.0:
						lg.box(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.28, 0)), Vector3(0.28, 0.28, 0.28), Color(0, 0, 0), Vector2((s - s0) / 320.0, 0), false)
				prev = p
				if i % 2 == 0 and i > 0 and i < n and hgt > 5.0:
					var foot: Vector3 = w.edge_point(s, side, lat_d - 0.1)
					_beam(pg, foot, p, 0.09, Color(0.48, 0.50, 0.62), Vector2(0.14, 0.5))
	# piers under the approaches and anchorage blocks
	var s := s0 + 2.0
	while s < s1:
		var f := t.frame(s)
		if not w.in_strait(f.origin.x, f.origin.z):
			var top := f.origin.y - 2.6
			var gy: float = w.ground_height(f.origin.x, f.origin.z) - 2.0
			_box_at(pg, _basis(s, 1.0), Vector3(f.origin.x, 0, f.origin.z), Vector3(0, (top + gy) * 0.5, 0), Vector3(9.0, top - gy, 3.0), Color(0.45, 0.43, 0.42))
		s += 34.0
	for es: float in [a, z]:
		var f := t.frame(es)
		for side: float in [-1.0, 1.0]:
			var p: Vector3 = w.edge_point(es, side, 4.6)
			_box_at(pg, _basis(es, side), Vector3(p.x, 0, p.z), Vector3(0, f.origin.y * 0.5 - 0.5, 0), Vector3(4.0, f.origin.y + 3.0, 9.0), Color(0.50, 0.47, 0.44), Vector2(0.04, 0.8))

func _led_line(s0: float, s1: float, side: float, d: float, dy: float, h: float, phase: float) -> void:
	var g: Geo = w.geo("bridge", "led:far")
	var s := s0
	while s < s1 - 0.1:
		var b := minf(s + 12.0, s1)
		var p0: Vector3 = w.edge_point(s, side, d, dy)
		var p1: Vector3 = w.edge_point(b, side, d, dy)
		var up := Vector3(0, h, 0)
		var e := Vector2((s - s0) / 320.0 + phase, 0)
		if side > 0.0:
			g.quad(p0, p1, p1 + up, p0 + up, Color(0, 0, 0), e)
		else:
			g.quad(p1, p0, p0 + up, p1 + up, Color(0, 0, 0), e)
		s = b

# ---------------------------------------------------------------- tunnel

## Cross-section from the left floor over the ceiling to the right floor: [lateral, height].
func _tunnel_profile(hw: float) -> Array:
	return [[-hw - 0.35, -0.2], [-hw - 0.35, 6.3], [-hw + 1.6, 7.3], [-hw * 0.35, 7.9], [0.0, 8.0],
		[hw * 0.35, 7.9], [hw - 1.6, 7.3], [hw + 0.35, 6.3], [hw + 0.35, -0.2]]

func _ring_point(s: float, lat: float, h: float) -> Vector3:
	var f := t.frame(s)
	var hw := t.half_width(s)
	var y := t.frame(s, clampf(lat, -hw, hw)).origin.y
	var p: Vector3 = f.origin + w.flat_right(s) * lat
	p.y = y + h
	return p

func _tunnel() -> void:
	var rg: Array = _zone_range("tunnel")[0]
	var s0: float = rg[0]
	var s1: float = rg[1]
	var n := int((s1 - s0) / 4.0)
	var concrete := Color(0.46, 0.43, 0.40)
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
			if j == pa.size() - 2:   # right wall: measure from the floor
				v0 = len_
				v1 = 0.0
			acc = v1
			var a0 := _ring_point(a, pa[j][0], pa[j][1])
			var a1 := _ring_point(a, pa[j + 1][0], pa[j + 1][1])
			var b0 := _ring_point(b, pb[j][0], pb[j][1])
			var b1 := _ring_point(b, pb[j + 1][0], pb[j + 1][1])
			g.quad(a0, b0, b1, a1, ceil_, Vector2.ZERO, Vector2(a, v0), Vector2(b, v0), Vector2(b, v1), Vector2(a, v1))
		# two rows of ceiling lamps and guide strips on the walls
		var pg: Geo = w.geo(ch, "prop")
		var mid := a + 2.0
		var hw := t.half_width(mid)
		for lat: float in [-4.0, 4.0]:
			if i % 3 != 2:
				pg.box(Transform3D(_basis(mid, 1.0), _ring_point(mid, lat, 7.45)), Vector3(0.55, 0.12, 2.6), Color(1.0, 0.84, 0.58), Vector2(4.5, 0.5), false)
		for side: float in [-1.0, 1.0]:
			pg.box(Transform3D(_basis(mid, 1.0), _ring_point(mid, side * (hw + 0.28), 4.95)), Vector3(0.08, 0.16, 4.1), Color(1.0, 0.45, 0.08), Vector2(1.8, 0.5), false)
			if i % 4 == 0:
				pg.box(Transform3D(_basis(a, 1.0), _ring_point(a, side * (hw + 0.26), 1.9)), Vector3(0.1, 0.35, 0.35), Color(0.1, 0.9, 1.0), Vector2(2.5, 0.5), false)

		# earth cover seen from outside
		var og: Geo = w.geo(ch, "prop:hill")
		var cover := func(s: float) -> Array:
			var h := t.half_width(s)
			var j := sin(s * 0.11) * 1.5 + sin(s * 0.047) * 2.0
			return [_ring_point(s, -h - 26.0, -3.0), _ring_point(s, -h - 13.0, 8.0 + j), _ring_point(s, -h - 2.0, 11.5 + j),
				_ring_point(s, 0.0, 12.5 + j * 0.6), _ring_point(s, h + 2.0, 11.5 - j * 0.4), _ring_point(s, h + 13.0, 8.0 - j), _ring_point(s, h + 26.0, -3.0)]
		var ca: Array = cover.call(a)
		var cb: Array = cover.call(b)
		for j in ca.size() - 1:
			var green := Color(0.12, 0.17, 0.09).darkened(0.1 * ((i + j) % 3))
			og.quad(ca[j], ca[j + 1], cb[j + 1], cb[j], green)
		if i % 3 == 0:
			for k in 3:
				var lat := rng.randf_range(-18.0, 18.0)
				var hh := 11.0 - maxf(absf(lat) - t.half_width(a), 0.0) * 0.3
				w.instance("pine" if k == 0 else "cypress", _xf(_ring_point(a, lat, hh - 0.8), rng.randf() * TAU, rng.randf_range(0.7, 1.1)))

	# portals: stone face around each opening
	for end: Array in [[s0, 1.0], [s1, -1.0]]:
		var s: float = end[0]
		var dir: float = end[1]
		var hw := t.half_width(s)
		var inner := _tunnel_profile(hw)
		var outer := [[-hw - 24.0, -3.0], [-hw - 24.0, 7.0], [-hw - 9.0, 13.5], [-hw * 0.35, 14.0], [0.0, 14.0],
			[hw * 0.35, 14.0], [hw + 9.0, 13.5], [hw + 24.0, 7.0], [hw + 24.0, -3.0]]
		var g: Geo = w.geo(w.chunk_of(s), "prop")
		for j in inner.size() - 1:
			var i0 := _ring_point(s, inner[j][0], inner[j][1])
			var i1 := _ring_point(s, inner[j + 1][0], inner[j + 1][1])
			var o0 := _ring_point(s, outer[j][0], outer[j][1])
			var o1 := _ring_point(s, outer[j + 1][0], outer[j + 1][1])
			var col := concrete.darkened(0.08 * (j % 2))
			if dir > 0.0:
				g.quad(o0, i0, i1, o1, col, Vector2(0.05, 0.9))
			else:
				g.quad(i0, o0, o1, i1, col, Vector2(0.05, 0.9))
			# glowing rim round the opening
			var back: Vector3 = -t.frame(s).basis.z * (-0.25 * dir)
			_beam(g, i0 + back, i1 + back, 0.22, Color(1.0, 0.55, 0.12), Vector2(2.2, 0.5))
			_beam(g, o0 + back, o1 + back, 0.8, concrete.lightened(0.1))

# ---------------------------------------------------------------- skyline

func _dome(g: Geo, c: Vector3, r: float, hgt: float, col: Color, e: Vector2, sides := 14) -> void:
	var rings := 5
	for j in rings:
		var a0 := PI * 0.5 * j / rings
		var a1 := PI * 0.5 * (j + 1) / rings
		g.prism(c + Vector3(0, sin(a0) * hgt, 0), cos(a0) * r, 0.0 if j == rings - 1 else cos(a1) * r, (sin(a1) - sin(a0)) * hgt, sides,
			col.darkened(0.04 * j), e)

func _minaret(g: Geo, base: Vector3, h: float, stone: Color) -> void:
	g.prism(base, 2.0, 1.6, h * 0.62, 8, stone, Vector2(0.45, 0.8))
	g.prism(base + Vector3(0, h * 0.62, 0), 1.25, 1.15, h * 0.2, 8, stone, Vector2(0.5, 0.8))
	for k: float in [0.6, 0.8]:
		g.prism(base + Vector3(0, h * k, 0), 1.7, 2.7, 1.2, 8, Color(1.0, 0.82, 0.5), Vector2(1.4, 0.8), true)
		g.prism(base + Vector3(0, h * k + 1.2, 0), 2.5, 2.5, 0.7, 8, stone, Vector2(0.3, 0.8), true)
	g.prism(base + Vector3(0, h * 0.82, 0), 1.3, 0.0, h * 0.22, 8, Color(0.30, 0.38, 0.50), Vector2(0.15, 0.6))
	g.box(Transform3D(Basis.IDENTITY, base + Vector3(0, h * 1.05, 0)), Vector3(0.3, 2.4, 0.3), Color(1.0, 0.8, 0.3), Vector2(2.0, 0.5))

func _mosque(name_: String, at: Vector2, scale: float, yaw: float, minarets: int) -> void:
	var g: Geo = w.geo("landmarks", "prop:far")
	var y: float = w.ground_height(at.x, at.y) - 1.0
	var o := Vector3(at.x, y, at.y)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
	var stone := Color(0.82, 0.72, 0.56)
	var lead := Color(0.34, 0.45, 0.58)
	var e := Vector2(0.34, 0.8)
	g.box(Transform3D(b, o + b * Vector3(0, 7, 0)), Vector3(38, 15, 38) * scale, stone.darkened(0.1), e)
	g.box(Transform3D(b, o + b * Vector3(0, 17, 0)), Vector3(28, 6, 28) * scale, stone, e)
	for k in 12:
		for side in 4:
			var bb := b * Basis(Vector3.UP, side * PI * 0.5)
			g.box(Transform3D(bb, o + bb * Vector3((k - 5.5) * 3.0, 9.0, 19.05)), Vector3(1.1, 3.4, 0.2) * scale, Color(1.0, 0.72, 0.36), Vector2(2.0, 0.5))
	g.prism(o + Vector3(0, 20, 0) * scale, 12.5 * scale, 12.0 * scale, 5.0 * scale, 16, stone, Vector2(0.55, 0.8), true)
	_dome(g, o + Vector3(0, 25, 0) * scale, 12.0 * scale, 11.0 * scale, lead, Vector2(0.22, 0.45), 16)
	g.box(Transform3D(Basis.IDENTITY, o + Vector3(0, 37.6, 0) * scale), Vector3(0.4, 3.4, 0.4) * scale, Color(1.0, 0.8, 0.3), Vector2(2.0, 0.5))
	for side in 4:
		var a := yaw + side * PI * 0.5
		var d := Vector3(sin(a), 0, cos(a))
		_dome(g, o + d * 13.0 * scale + Vector3(0, 20, 0) * scale, 7.0 * scale, 6.0 * scale, lead, Vector2(0.2, 0.45), 10)
		var cd := Vector3(sin(a + PI * 0.25), 0, cos(a + PI * 0.25))
		_dome(g, o + cd * 21.0 * scale + Vector3(0, 14.5, 0) * scale, 3.8 * scale, 3.4 * scale, lead, Vector2(0.18, 0.45), 8)
	var corners := [Vector3(23, 0, 23), Vector3(-23, 0, 23), Vector3(23, 0, -23), Vector3(-23, 0, -23)]
	for i in minarets:
		_minaret(g, o + b * corners[i], 62.0 * scale, stone)

func _stone_tower(at: Vector2) -> void:
	var g: Geo = w.geo("landmarks", "prop:far")
	var y: float = w.ground_height(at.x, at.y) - 2.0
	var o := Vector3(at.x, y, at.y)
	var stone := Color(0.72, 0.60, 0.45)
	g.prism(o, 10.5, 9.0, 44.0, 16, stone, Vector2(0.30, 0.85))
	for h: float in [12.0, 22.0, 32.0]:
		g.prism(o + Vector3(0, h, 0), 10.4, 10.4, 0.8, 16, stone.darkened(0.3), Vector2(0.15, 0.8), true)
		for k in 8:
			var a := TAU * k / 8.0 + h
			var d := Vector3(cos(a), 0, sin(a))
			g.box(Transform3D(Basis(Vector3.UP, -a + PI * 0.5), o + d * 9.7 + Vector3(0, h + 4.0, 0)), Vector3(1.2, 2.4, 0.6), Color(1.0, 0.7, 0.3), Vector2(2.2, 0.5))
	g.prism(o + Vector3(0, 44, 0), 9.2, 11.0, 1.6, 16, stone, Vector2(0.4, 0.8), true)
	g.prism(o + Vector3(0, 45.6, 0), 8.0, 8.0, 6.0, 16, Color(1.0, 0.75, 0.42), Vector2(1.3, 0.8))
	for k in 16:
		var a := TAU * k / 16.0
		g.box(Transform3D(Basis(Vector3.UP, -a), o + Vector3(cos(a) * 8.2, 48.6, sin(a) * 8.2)), Vector3(0.7, 6.0, 1.0), stone, Vector2(0.3, 0.8))
	g.prism(o + Vector3(0, 51.6, 0), 9.6, 9.6, 1.0, 16, stone.darkened(0.2), Vector2(0.2, 0.8), true)
	g.prism(o + Vector3(0, 52.6, 0), 9.0, 0.0, 19.0, 16, Color(0.24, 0.34, 0.44), Vector2(0.22, 0.5))
	g.box(Transform3D(Basis.IDENTITY, o + Vector3(0, 73, 0)), Vector3(0.5, 4.0, 0.5), Color(1.0, 0.8, 0.3), Vector2(2.5, 0.5))
	_occupy(at, 14.0)

func _skyline() -> void:
	_stone_tower(Vector2(-62, -505))
	_mosque("m_far1", Vector2(872, -150), 1.25, 0.2, 4)
	_mosque("m_far2", Vector2(905, 120), 0.85, -0.4, 2)
	_mosque("m_west", Vector2(-175, -110), 1.1, 0.0, 4)
	_mosque("m_south", Vector2(225, 790), 1.0, 0.5, 2)
	_mosque("m_north", Vector2(300, -800), 0.9, 0.1, 2)
	_mosque("m_sw", Vector2(-160, 520), 0.8, 0.7, 2)
	for at: Vector2 in [Vector2(872, -150), Vector2(905, 120), Vector2(-175, -110), Vector2(225, 790), Vector2(300, -800), Vector2(-160, 520)]:
		_occupy(at, 36.0)
	# hillside towns: clusters of small lit houses around the circuit
	var regions := [
		["far", Rect2(775, -720, 330, 1330), 660],
		["west", Rect2(-430, -720, 390, 1420), 400],
		["south", Rect2(-40, 670, 700, 260), 190],
		["north", Rect2(-40, -950, 800, 280), 230],
		["east", Rect2(500, -640, 270, 230), 80],
		["slope", Rect2(455, 185, 300, 150), 90],
		["cliff", Rect2(470, -500, 250, 130), 45],
	]
	for reg: Array in regions:
		var rc: Rect2 = reg[1]
		var placed := 0
		var tries := 0
		while placed < reg[2] and tries < reg[2] * 3:
			tries += 1
			var u := rng.randf()
			var p := Vector2(rc.position.x + rng.randf() * rc.size.x, rc.position.y + u * rc.size.y)
			# keep the shore row dense
			if reg[0] == "far" and placed % 4 == 0:
				p.x = 782.0 + rng.randf() * 45.0
			if w.is_water(p.x, p.y) or not w.clear_of_road(p.x, p.y, 26.0 if (reg[0] == "slope" or reg[0] == "cliff") else 45.0) or not _footprint_free(p, 7.0):
				continue
			_occupy(p, 6.0)
			placed += 1
			var y: float = w.ground_height(p.x, p.y) - 0.5
			var yaw := rng.randf_range(-0.5, 0.5) + (PI * 0.5 if reg[0] == "west" else (-PI * 0.5 if reg[0] == "far" else 0.0))
			var b := Basis(Vector3.UP, yaw)
			var key: String = "town_" + ("far" if reg[0] == "far" or reg[0] == "slope" else "land")
			_building(key, Vector3(p.x, y, p.y), b, rng.randf_range(8.0, 15.0), rng.randf_range(7.0, 10.0), rng.randi_range(2, 5),
				{"style": 3 if rng.randf() < 0.7 else 0, "pitched": rng.randf() < 0.7, "detail": false, "back": false, "suffix": ":far"})
			if rng.randf() < 0.35:
				var tp := Vector3(p.x + rng.randf_range(-9, 9), 0, p.y + rng.randf_range(8, 11))
				if not w.is_water(tp.x, tp.z):
					tp.y = w.ground_height(tp.x, tp.z) - 0.5
					w.geo(key, "prop:far").prism(tp, 2.2, 0.0, rng.randf_range(8.0, 13.0), 5, Color(0.08, 0.14, 0.11))
	# lit embankment along the far shore of the strait
	var qg: Geo = w.geo("landmarks", "prop:far")
	var z := -380.0
	while z < 180.0:
		var x: float = 700.0
		while x < 880.0 and w.is_water(x, z):
			x += 3.0
		var warm := Color(1.0, 0.68, 0.34) if rng.randf() < 0.85 else Color(0.5, 0.75, 1.0)
		qg.box(Transform3D(Basis.IDENTITY, Vector3(x + 2.0, 1.4, z)), Vector3(6.0, 3.0, 11.0), Color(0.40, 0.36, 0.34), Vector2(0.12, 0.9))
		qg.box(Transform3D(Basis.IDENTITY, Vector3(x - 1.2, 3.8, z)), Vector3(0.9, 0.9, 0.9), warm, Vector2(6.0, 0.5), false)
		z += 11.0
	# woods on the headland above the tunnel and strait
	var woods := 0
	var tries := 0
	while woods < 150 and tries < 900:
		tries += 1
		var p := Vector3(rng.randf_range(440.0, 720.0), 0, rng.randf_range(190.0, 600.0))
		if w.is_water(p.x, p.z) or not w.clear_of_road(p.x, p.z, 34.0) or not _footprint_free(Vector2(p.x, p.z), 3.0):
			continue
		woods += 1
		p.y = w.ground_height(p.x, p.z) - 0.6
		w.instance("cypress" if woods % 3 != 0 else "bush", _xf(p, rng.randf() * TAU, rng.randf_range(1.0, 1.7)))
	# mountain silhouettes closing the horizon
	var mg: Geo = w.geo("landmarks", "prop:far")
	var n := 72
	var ring := []
	for i in n:
		var a := TAU * i / n
		var r := 1750.0
		var h := 70.0 + 55.0 * (sin(a * 3.0) * 0.5 + sin(a * 7.0 + 1.3) * 0.3 + sin(a * 13.0 + 4.0) * 0.2 + 0.6)
		ring.append([Vector3(250 + cos(a) * r, -5, sin(a) * r), Vector3(250 + cos(a) * (r + 140.0), h, sin(a) * (r + 140.0))])
	for i in n:
		var p: Array = ring[i]
		var q: Array = ring[(i + 1) % n]
		mg.quad(p[0], q[0], q[1], p[1], Color(0.09, 0.09, 0.19), Vector2(0.0, 1.0))
