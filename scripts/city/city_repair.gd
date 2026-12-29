class_name CityRepair
extends Node3D
## Repair stops across the open city: a lit canopy over the road. Drive through slowly and
## the car is mended in two seconds (body and punctured tyres).

const COUNT := 12
const SLOW := 16.0          # m/s: drive through under this to get fixed
const RATE := 0.45          # hp per second
const HALF_LEN := 7.0

var map: CityMap
## [position, direction (unit, horizontal), half width, edge]
var spots: Array = []
var _mat_glow: StandardMaterial3D
var _was_in := -1
var _fixing := false

func setup(m: CityMap) -> void:
	map = m
	_pick()
	for s: Array in spots:
		_build(s)

## Spread the stops out over the city: on long plain roads and highways, far from each other.
func _pick() -> void:
	var cands: Array = []
	for e in map.ea.size():
		var k: String = map.ekind[e]
		if not k in ["road", "highway", "country"]:
			continue
		if map.edge_len(e) < (70.0 if not map.country else 50.0):
			continue
		var a := map.nodes[map.ea[e]]
		var b := map.nodes[map.eb[e]]
		if absf(a.y - b.y) > 2.0:
			continue
		cands.append(e)
	if cands.is_empty():
		return
	var mid := func(e: int) -> Vector3:
		return map.nodes[map.ea[e]].lerp(map.nodes[map.eb[e]], 0.5)
	# start near the middle of the old city, then always take the one farthest from all chosen
	var chosen: Array = []
	var best := -1
	var bd := 1.0e12
	for e: int in cands:
		var p: Vector3 = mid.call(e)
		var d := Vector2(p.x, p.z).length()
		if d < bd:
			bd = d
			best = e
	chosen.append(best)
	var mind := {}
	for e: int in cands:
		mind[e] = 1.0e12
	while chosen.size() < COUNT:
		var last: Vector3 = mid.call(chosen[-1])
		var far := -1
		var fd := -1.0
		for e: int in cands:
			var p: Vector3 = mid.call(e)
			mind[e] = minf(float(mind[e]), Vector2(p.x - last.x, p.z - last.z).length())
			if float(mind[e]) > fd:
				fd = float(mind[e])
				far = e
		if far < 0 or fd < 120.0:
			break
		chosen.append(far)
	for e: int in chosen:
		var a := map.nodes[map.ea[e]]
		var b := map.nodes[map.eb[e]]
		var d := b - a
		d.y = 0.0
		var p := a.lerp(b, 0.5)
		p.y = map.height_at(e, 0.5)
		spots.append([p, d.normalized(), float(map.ehw[e]), e])

func _build(s: Array) -> void:
	var p: Vector3 = s[0]
	var d: Vector3 = s[1]
	var hw: float = s[2] + 0.8
	var right := Vector3(-d.z, 0, d.x)
	var root := Node3D.new()
	root.transform = Transform3D(Basis(right, Vector3.UP, -d), p)
	add_child(root)
	var steel := _mat(Color(0.86, 0.87, 0.9), 0.0)
	var green := _mat(Color(0.1, 0.95, 0.45), 2.4)
	var dark := _mat(Color(0.05, 0.06, 0.09), 0.0)
	# four posts and a roof across the road
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(root, Vector3(sx * hw, 2.7, sz * (HALF_LEN - 0.6)), Vector3(0.35, 5.4, 0.35), steel)
	_box(root, Vector3(0, 5.55, 0), Vector3(hw * 2.0 + 0.8, 0.35, HALF_LEN * 2.0), dark)
	# glowing edges under the roof and a green strip on the road
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(0, 5.3, sz * HALF_LEN), Vector3(hw * 2.0 + 0.8, 0.12, 0.12), green)
	for sx: float in [-1.0, 1.0]:
		_box(root, Vector3(sx * (hw - 0.4), 0.03, 0), Vector3(0.3, 0.04, HALF_LEN * 2.0), green)
	# fascia boards with the name, front and back
	for sz: float in [-1.0, 1.0]:
		_box(root, Vector3(0, 6.35, sz * (HALF_LEN + 0.05)), Vector3(minf(hw * 2.0, 9.0), 1.3, 0.12), _mat(Color(0.06, 0.55, 0.28), 0.6))
		var l := Label3D.new()
		l.text = "+ TAMİR +"
		l.font = load("res://assets/fonts/usr_condensed_800.ttf")
		l.font_size = 96
		l.pixel_size = 0.009
		l.outline_size = 0
		l.modulate = Color(1, 1, 1)
		l.shaded = false
		l.position = Vector3(0, 6.35, sz * (HALF_LEN + 0.13))
		l.rotation = Vector3(0, 0.0 if sz > 0.0 else PI, 0)
		l.visibility_range_end = 500.0
		root.add_child(l)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.4, 1.0, 0.6)
	lamp.light_energy = 1.6
	lamp.omni_range = 11.0
	lamp.position = Vector3(0, 4.6, 0)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 110.0
	lamp.distance_fade_length = 40.0
	root.add_child(lamp)

func _box(parent: Node3D, at: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 520.0
	parent.add_child(mi)

func _mat(c: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	m.roughness = 0.6
	return m

## Which stop the car is under, or -1.
func spot_at(pos: Vector3) -> int:
	for i in spots.size():
		var s: Array = spots[i]
		var p: Vector3 = s[0]
		var d: Vector3 = s[1]
		var v := pos - p
		if absf(v.y) > 4.0:
			continue
		var along := v.x * d.x + v.z * d.z
		var lat := v.x * -d.z + v.z * d.x
		if absf(along) < HALF_LEN + 1.0 and absf(lat) < float(s[2]) + 1.0:
			return i
	return -1

## Mends the car once it rolls slowly under a canopy: the repair, once started, runs to the end
## in about two seconds even if the car drives on. Returns "start", "done", "slow" or "".
func step(car: CarSim, dt: float) -> String:
	var i := spot_at(car.pos)
	var hurt := car.hp < 0.999 or car.tire_t > 0.0
	var ev := ""
	if not _fixing and i >= 0 and hurt:
		if car.vel.length() < SLOW:
			_fixing = true
			ev = "start"
		elif _was_in != i:
			ev = "slow"
	if _fixing:
		car.hp = minf(1.0, car.hp + RATE * dt)
		car.tire_t = 0.0
		car.wreck_t = 0.0
		if car.hp >= 0.999:
			_fixing = false
			ev = "done"
	_was_in = i
	return ev

func positions() -> Array:
	var out: Array = []
	for s: Array in spots:
		out.append(s[0])
	return out
