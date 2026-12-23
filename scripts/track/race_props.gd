extends Node3D
## Things the race places at run time: police roadblocks, spike strips, speed-camera gantries.
## Uses the urban prop library when it has them, else simple models of its own.

const Geo := preload("res://scripts/track/geo.gd")
const URBAN := "res://scripts/track/props_urban.gd"

var w: Node3D
var _lib: Script
var _names := {}
var _blocks: Node3D
var _strips: Node3D
var _cams: Node3D
var _flashes := []          # per camera [MeshInstance3D, OmniLight3D]

func setup(world: Node3D) -> void:
	w = world
	if ResourceLoader.exists(URBAN):
		var s: Script = load(URBAN)
		if s != null and s.can_instantiate():
			_lib = s
			_names = s.get_script_constant_map().get("NAMES", {})

func _group(old: Node3D) -> Node3D:
	if old != null:
		remove_child(old)
		old.queue_free()
	var n := Node3D.new()
	add_child(n)
	return n

func _prop(name_: String, variant: int) -> Geo:
	if _names.has(name_):
		var g: Geo = _lib.call("make", name_, variant, false)
		if g != null and not g.empty():
			return g
	return null

func _emit(parent: Node3D, g: Geo) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh(w.mats.prop)
	parent.add_child(mi)
	return mi

## Frame on the road at s: +Z faces the oncoming driver.
func _at(s: float, lat: float) -> Transform3D:
	var f: Transform3D = w.track.frame(s, lat)
	f.origin.y += w.track.ramp_height(s, lat)
	return f

func set_roadblocks(list: Array) -> void:
	_blocks = _group(_blocks)
	if list.is_empty():
		return
	var g := Geo.new()
	for i in list.size():
		var xf := _at(list[i].s, list[i].lat)
		var p := _prop("police_barrier", i % 3)
		if p != null:
			g.add(p, xf)
			continue
		for x: float in [-0.9, 0.9]:
			g.box(Transform3D(xf.basis, xf * Vector3(x, 0.45, 0)), Vector3(0.12, 0.9, 0.6), Color(0.15, 0.15, 0.18))
		for k in 6:
			g.box(Transform3D(xf.basis, xf * Vector3(-1.0 + k * 0.4, 0.85, 0)), Vector3(0.4, 0.34, 0.12), Color(0.06, 0.12, 0.55) if k % 2 == 0 else Color(0.95, 0.96, 1.0), Vector2(0.4, 0.5), false)
		g.box(Transform3D(xf.basis, xf * Vector3(-0.9, 1.14, 0)), Vector3(0.22, 0.2, 0.22), Color(1.0, 0.05, 0.03), Vector2(5.0, 0.4), false)
		g.box(Transform3D(xf.basis, xf * Vector3(0.9, 1.14, 0)), Vector3(0.22, 0.2, 0.22), Color(0.05, 0.2, 1.0), Vector2(5.0, 0.4), false)
	_emit(_blocks, g)

func set_strips(list: Array) -> void:
	_strips = _group(_strips)
	if list.is_empty():
		return
	var g := Geo.new()
	for i in list.size():
		var xf := _at(list[i].s, list[i].lat)
		var p := _prop("spike_strip", i % 2)
		if p != null:
			g.add(p, xf)
			continue
		g.box(Transform3D(xf.basis, xf * Vector3(0, 0.03, 0)), Vector3(3.2, 0.05, 0.45), Color(0.06, 0.06, 0.07))
		for k in 16:
			var b := xf * Vector3(-1.5 + k * 0.2, 0.05, (k % 2) * 0.2 - 0.1)
			g.prism(b, 0.05, 0.0, 0.14, 4, Color(0.85, 0.87, 0.92), Vector2(0.15, 0.3))
		for x: float in [-1.6, 1.6]:
			g.box(Transform3D(xf.basis, xf * Vector3(x, 0.08, 0)), Vector3(0.18, 0.12, 0.5), Color(1.0, 0.75, 0.05), Vector2(1.5, 0.4))
	_emit(_strips, g)

func set_speed_cams(list: Array) -> void:
	_cams = _group(_cams)
	_flashes.clear()
	for i in list.size():
		var s: float = list[i]
		var f: Transform3D = w.track.frame(s)
		var hw: float = w.track.half_width(s)
		var g := Geo.new()
		var steel := Color(0.55, 0.58, 0.66)
		for side: float in [-1.0, 1.0]:
			g.box(Transform3D(f.basis, f * Vector3(side * (hw + 1.0), 3.4, 0)), Vector3(0.28, 7.4, 0.28), steel, Vector2(0, 0.4))
		g.box(Transform3D(f.basis, f * Vector3(0, 7.05, 0)), Vector3(hw * 2.0 + 2.3, 0.22, 0.5), steel, Vector2(0, 0.4), false)
		for x: float in [-hw * 0.5, hw * 0.5]:
			g.box(Transform3D(f.basis, f * Vector3(x, 6.62, 0.1)), Vector3(0.75, 0.5, 0.6), Color(0.95, 0.75, 0.05), Vector2(0.3, 0.4), false)
			g.box(Transform3D(f.basis, f * Vector3(x, 6.62, 0.43)), Vector3(0.28, 0.28, 0.08), Color(0.05, 0.08, 0.12), Vector2(0, 0.1), false)
		for k in 9:
			g.box(Transform3D(f.basis, f * Vector3((k - 4) * 0.55, 7.45, 0)), Vector3(0.55, 0.55, 0.12), Color(0.95, 0.96, 1.0) if k % 2 == 0 else Color(0.05, 0.05, 0.07), Vector2(0.5 if k % 2 == 0 else 0.0, 0.5), false)
		var side_cam := _prop("speed_camera", i % 2)
		if side_cam != null:
			g.add(side_cam, Transform3D(f.basis, f * Vector3(hw + 2.2, -0.1, 3.0)))
		_emit(_cams, g)
		var fg := Geo.new()
		for x: float in [-hw * 0.5, hw * 0.5]:
			fg.box(Transform3D(f.basis, f * Vector3(x + 0.6, 6.62, 0.45)), Vector3(0.42, 0.42, 0.08), Color(1, 1, 1), Vector2(12.0, 0.4), false)
		var mi := _emit(_cams, fg)
		mi.visible = false
		var light := OmniLight3D.new()
		light.light_color = Color(0.9, 0.95, 1.0)
		light.omni_range = 28.0
		light.light_energy = 0.0
		light.visible = false
		light.position = f * Vector3(0, 5.0, 2.0)
		_cams.add_child(light)
		_flashes.append([mi, light])

func flash_cam(i: int) -> void:
	if i < 0 or i >= _flashes.size():
		return
	var mi: MeshInstance3D = _flashes[i][0]
	var light: OmniLight3D = _flashes[i][1]
	mi.visible = true
	light.visible = true
	light.light_energy = 9.0
	var tw := mi.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		mi.visible = false
		light.visible = false)
