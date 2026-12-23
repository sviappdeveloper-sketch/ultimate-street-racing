extends Node3D
## Jump ramps and floating nitro canisters for TrackWorld (all original designs).

const Geo := preload("res://scripts/track/geo.gd")

const DECK_LIFT := 0.012          # keeps the deck from z-fighting with the road at its foot
const MARKER_H := 6.6             # floating jump marker, above everything that drives under it
const ORANGE := Color(1.0, 0.46, 0.04)
const VIOLET := Color(0.72, 0.16, 1.0)
const CYAN := Color(0.08, 0.85, 1.0)

var track: TrackData
var decks: Array[MeshInstance3D] = []
var _cans: MultiMeshInstance3D
var _halos: MultiMeshInstance3D
var _base: Array[Transform3D] = []
var _until := PackedFloat32Array()
var _time := 0.0

func build(world: Node3D) -> void:
	track = world.track
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ramp.gdshader")
	decks.clear()
	for r: Dictionary in track.ramps:
		_ramp(r, mat, world.mats.prop)
	_canisters(world.mats.prop)

# ---------------------------------------------------------------- ramps

## Point on the ramp surface, u 0..1 along it, x -1..1 across it.
func deck_point(r: Dictionary, u: float, x: float, dy := 0.0) -> Vector3:
	var s: float = r.s + r.len * u
	var lat: float = r.lat + x * r.width * 0.5
	var p := track.frame(s, lat).origin
	p.y += r.h * pow(u, 1.6) + DECK_LIFT + dy
	return p

func _ramp(r: Dictionary, mat: Material, prop: Material) -> void:
	var g := Geo.new()
	var slices := int(ceil(r.len))
	var roll: int = r.roll
	var kind := Color(1, 0, 0) if roll == 0 else Color(0, 1, 0)
	var info := Vector2(r.len, roll)
	for i in slices:
		var u0 := float(i) / slices
		var u1 := float(i + 1) / slices
		for j in 4:
			var x0 := -1.0 + j * 0.5
			var x1 := x0 + 0.5
			g.quad(deck_point(r, u0, x0), deck_point(r, u0, x1), deck_point(r, u1, x1), deck_point(r, u1, x0), kind, info,
				Vector2(x0, u0 * r.len), Vector2(x1, u0 * r.len), Vector2(x1, u1 * r.len), Vector2(x0, u1 * r.len))
		# side skirts (UV.x = 2 marks a wall, UV.y = metres along)
		for side: float in [-1.0, 1.0]:
			var a := deck_point(r, u0, side)
			var b := deck_point(r, u1, side)
			var a0 := track.frame(r.s + r.len * u0, r.lat + side * r.width * 0.5).origin
			var b0 := track.frame(r.s + r.len * u1, r.lat + side * r.width * 0.5).origin
			var ua := [Vector2(2.0 + a0.y - a.y, u0 * r.len), Vector2(2.0 + b0.y - b.y, u1 * r.len), Vector2(2.0, u1 * r.len), Vector2(2.0, u0 * r.len)]
			if side > 0.0:
				g.quad(a0, b0, b, a, kind, info, ua[0], ua[1], ua[2], ua[3])
			else:
				g.quad(b0, a0, a, b, kind, info, ua[1], ua[0], ua[3], ua[2])
	# face under the lip
	for j in 4:
		var x0 := -1.0 + j * 0.5
		var a := deck_point(r, 1.0, x0)
		var b := deck_point(r, 1.0, x0 + 0.5)
		var a0 := track.frame(r.s + r.len, r.lat + x0 * r.width * 0.5).origin
		var b0 := track.frame(r.s + r.len, r.lat + (x0 + 0.5) * r.width * 0.5).origin
		g.quad(b0, a0, a, b, kind, info, Vector2(3.5, x0), Vector2(3.0, x0), Vector2(3.0, x0), Vector2(3.5, x0))
	var deck := _mesh(g.mesh(mat), 450.0)
	decks.append(deck)

	var pg := Geo.new()
	var col := ORANGE if roll == 0 else VIOLET
	# edge lamps
	for i in 6:
		var u := i / 5.0
		for side: float in [-1.0, 1.0]:
			var p := deck_point(r, u, side * 0.97, 0.07)
			pg.box(Transform3D(track.frame(r.s + r.len * u).basis, p), Vector3(0.16, 0.14, 0.34), col.lerp(Color.WHITE, 0.25), Vector2(5.0, 0.4))
	# lip bar
	var la := deck_point(r, 1.0, -1.0, 0.03)
	var lb := deck_point(r, 1.0, 1.0, 0.03)
	var fr := track.frame(r.s + r.len)
	pg.box(Transform3D(fr.basis, (la + lb) * 0.5), Vector3(r.width, 0.1, 0.16), col.lerp(Color.WHITE, 0.6), Vector2(4.0, 0.4))
	# twisted fin of a roll ramp: rises on the side that lifts the car, curling inwards
	if roll != 0:
		var side := -float(roll)
		var n := 12
		var rows := []
		for i in n + 1:
			var u := float(i) / n
			var foot := deck_point(r, u, side * 0.98)
			var across := track.frame(r.s + r.len * u).basis.x
			var twist := u * u * 1.15
			var hgt := 0.2 + 1.9 * u
			var up := Vector3(0, cos(twist), 0) - across * side * sin(twist)
			rows.append([foot, foot + up * hgt * 0.6, foot + up * hgt])
		for i in n:
			var a: Array = rows[i]
			var b: Array = rows[i + 1]
			for band in 2:
				var c := Color(0.16, 0.05, 0.3) if band == 0 else CYAN
				var e := Vector2(0.25, 0.4) if band == 0 else Vector2(1.5, 0.4)
				if band == 0 and i % 2 == 1:
					c = VIOLET
					e = Vector2(1.3, 0.4)
				pg.quad(a[band], b[band], b[band + 1], a[band + 1], c, e)
				pg.quad(b[band], a[band], a[band + 1], b[band + 1], c, e)
		# bright end rib, so the fin reads even when seen edge-on
		var tip: Array = rows[n]
		var rib: Vector3 = tip[2] - tip[0]
		var y := rib.normalized()
		var x := track.frame(r.s + r.len).basis.z.cross(y).normalized()
		pg.box(Transform3D(Basis(x, y, x.cross(y)), (tip[0] + tip[2]) * 0.5), Vector3(0.14, rib.length(), 0.14), CYAN.lerp(Color.WHITE, 0.3), Vector2(4.0, 0.4), false)
	# floating marker over the lip, readable from far down the road
	var centre := track.frame(r.s + r.len, r.lat).origin + Vector3(0, MARKER_H, 0)
	var flat := Basis(fr.basis.x, Vector3.UP, fr.basis.x.cross(Vector3.UP))
	var bs := flat.scaled_local(Vector3.ONE * 1.35)
	pg.box(Transform3D(bs, centre + Vector3(0, 1.15, 0)), Vector3(2.5, 0.16, 0.3), Color(0.1, 0.1, 0.14), Vector2(0, 0.4), false)
	for k in 2:
		var y := k * 0.66 - 0.55
		var pts: Array
		if roll == 0:
			pts = [Vector2(-1.2, y), Vector2(0.0, y + 0.55), Vector2(1.2, y)]
		else:        # sideways arrows show which way the car will turn over
			var cx := (k - 0.5) * 1.0
			pts = [Vector2(cx - 0.3 * roll, 0.6), Vector2(cx + 0.3 * roll, 0.0), Vector2(cx - 0.3 * roll, -0.6)]
		for i in 2:
			var a: Vector2 = pts[i]
			var b: Vector2 = pts[i + 1]
			var d := b - a
			var xf := Transform3D(bs * Basis(Vector3.BACK, d.angle()), centre + bs * Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0))
			pg.box(xf, Vector3(d.length() + 0.14, 0.24, 0.16), col, Vector2(3.6, 0.4), false)
	for side: float in [-1.25, 1.25]:
		pg.box(Transform3D(bs, centre + bs.x * side + Vector3(0, 1.15, 0)), Vector3(0.3, 0.34, 0.4), CYAN if roll != 0 else ORANGE, Vector2(4.0, 0.4), false)
	_mesh(pg.mesh(prop), 450.0)

func _mesh(m: Mesh, range_end: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = range_end
	add_child(mi)
	return mi

# ---------------------------------------------------------------- nitro canisters

## A faceted glass flask with a glowing core, dark collars and a tilted orbit ring.
func _canister_geo() -> Geo:
	var g := Geo.new()
	var metal := Color(0.13, 0.14, 0.20)
	var m := Vector2(0.05, 0.25)
	var sides := 8
	g.prism(Vector3(0, -0.30, 0), 0.24, 0.24, 0.52, sides, CYAN, Vector2(2.2, 0.2))
	g.prism(Vector3(0, -0.04, 0), 0.265, 0.265, 0.09, sides, Color(0.9, 1.0, 1.0), Vector2(2.6, 0.2))
	for y: float in [-0.44, 0.22]:
		g.prism(Vector3(0, y, 0), 0.29, 0.29, 0.14, sides, metal, m, true)
	g.prism(Vector3(0, -0.55, 0), 0.12, 0.29, 0.11, sides, metal, m)
	g.prism(Vector3(0, 0.36, 0), 0.27, 0.12, 0.13, sides, metal, m)
	g.prism(Vector3(0, 0.49, 0), 0.09, 0.09, 0.1, sides, Color(1.0, 0.5, 0.05), Vector2(3.0, 0.3), true)
	for k in 4:
		var b := Basis(Vector3.UP, TAU * k / 4.0 + PI / 8.0)
		g.box(Transform3D(b, b * Vector3(0.265, -0.04, 0)), Vector3(0.05, 0.56, 0.07), metal, m, false)
	var tilt := Basis(Vector3.RIGHT, 0.42)
	var n := 20
	for i in n:
		var a := TAU * i / n
		var b := tilt * Basis(Vector3.UP, a)
		g.box(Transform3D(b, b * Vector3(0.52, 0, 0)), Vector3(0.045, 0.045, 0.17), Color(1.0, 0.55, 0.08) if i % 5 < 3 else CYAN, Vector2(2.4, 0.3), false)
	return g

func _canisters(prop: Material) -> void:
	_base.clear()
	_until = PackedFloat32Array()
	_cans = null
	_halos = null
	if track.bottles.is_empty():
		return
	var halo := QuadMesh.new()
	halo.size = Vector2(2.6, 2.6)
	halo.orientation = PlaneMesh.FACE_Y
	var hm := ShaderMaterial.new()
	hm.shader = load("res://shaders/halo.gdshader")
	halo.material = hm
	_cans = _multi(_canister_geo().mesh(prop))
	_halos = _multi(halo)
	for b: Dictionary in track.bottles:
		var f := track.frame(b.s, b.lat)
		f.origin.y += track.ramp_height(b.s, b.lat)
		_base.append(f)
	_until.resize(_base.size())
	_until.fill(-1.0)
	for i in _base.size():
		var f := _base[i]
		_halos.multimesh.set_instance_transform(i, Transform3D(f.basis, f.origin + f.basis.y * 0.04))
	update(0.0)

func _multi(mesh: Mesh) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = track.bottles.size()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# instances move every frame: give a fixed box round the whole circuit
	var box := AABB(track.pos[0], Vector3.ZERO)
	for p in track.pos:
		box = box.expand(p)
	mi.custom_aabb = box.grow(6.0)
	add_child(mi)
	return mi

func update(time: float) -> void:
	if _cans == null:
		return
	if time < _time - 0.5:       # a new race restarted the clock
		_until.fill(-1.0)
	_time = time
	for i in _base.size():
		var f := _base[i]
		var shown := time >= _until[i]
		var b := Basis(Vector3.UP, time * 2.4 + i * 0.9)
		var p := f.origin + Vector3(0, 1.0 + sin(time * 2.6 + i * 1.7) * 0.09, 0)
		_cans.multimesh.set_instance_transform(i, Transform3D(b if shown else b.scaled(Vector3.ZERO), p))
		_halos.multimesh.set_instance_transform(i, Transform3D(f.basis if shown else f.basis.scaled(Vector3.ZERO), f.origin + f.basis.y * 0.04))

func hide_bottle(i: int, seconds: float) -> void:
	if i >= 0 and i < _until.size():
		_until[i] = _time + seconds
		update(_time)

func visible_bottle(i: int) -> bool:
	return _time >= _until[i]
