extends Node3D
## Things the race places at run time: police roadblocks, spike strips, speed-camera gantries.
## Uses the urban prop library when it has them, else simple models of its own.

const Geo := preload("res://scripts/track/geo.gd")
const URBAN := "res://scripts/track/props_urban.gd"

var w: Node3D
var _lib: Script
var _names := {}
var _blocks: Array[MeshInstance3D] = []     # pooled, never freed
var _strips: Array[MeshInstance3D] = []
var _cams := []             # pooled [gantry MeshInstance3D, flash MeshInstance3D, OmniLight3D, Tween]
var _meshes := {}           # "name:variant" -> ArrayMesh, built once
var _cam_list := []

func setup(world: Node3D) -> void:
	w = world
	if ResourceLoader.exists(URBAN):
		var s: Script = load(URBAN)
		if s != null and s.can_instantiate():
			_lib = s
			_names = s.get_script_constant_map().get("NAMES", {})
	# build the meshes now, so nothing is generated during a race
	for v in 3:
		_block_mesh(v)
	for v in 2:
		_strip_mesh(v)

func _prop(name_: String, variant: int) -> Geo:
	if _names.has(name_):
		var g: Geo = _lib.call("make", name_, variant, false)
		if g != null and not g.empty():
			return g
	return null

func _instance(mesh: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)
	return mi

## Frame on the road at s: +Z faces the oncoming driver.
func _at(s: float, lat: float) -> Transform3D:
	var f: Transform3D = w.track.frame(s, lat)
	f.origin.y += w.track.ramp_height(s, lat)
	return f

func _block_mesh(v: int) -> ArrayMesh:
	var key := "block:%d" % v
	if not _meshes.has(key):
		var g := _prop("police_barrier", v)
		if g == null:
			g = Geo.new()
			for x: float in [-0.9, 0.9]:
				g.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.45, 0)), Vector3(0.12, 0.9, 0.6), Color(0.15, 0.15, 0.18))
			for k in 6:
				g.box(Transform3D(Basis.IDENTITY, Vector3(-1.0 + k * 0.4, 0.85, 0)), Vector3(0.4, 0.34, 0.12), Color(0.06, 0.12, 0.55) if k % 2 == 0 else Color(0.95, 0.96, 1.0), Vector2(0.4, 0.5), false)
			g.box(Transform3D(Basis.IDENTITY, Vector3(-0.9, 1.14, 0)), Vector3(0.22, 0.2, 0.22), Color(1.0, 0.05, 0.03), Vector2(5.0, 0.4), false)
			g.box(Transform3D(Basis.IDENTITY, Vector3(0.9, 1.14, 0)), Vector3(0.22, 0.2, 0.22), Color(0.05, 0.2, 1.0), Vector2(5.0, 0.4), false)
		_meshes[key] = g.mesh(w.mats.prop)
	return _meshes[key]

func _strip_mesh(v: int) -> ArrayMesh:
	var key := "strip:%d" % v
	if not _meshes.has(key):
		var g := _prop("spike_strip", v)
		if g == null:
			g = Geo.new()
			g.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), Vector3(3.2, 0.05, 0.45), Color(0.06, 0.06, 0.07))
			for k in 16:
				g.prism(Vector3(-1.5 + k * 0.2, 0.05, (k % 2) * 0.2 - 0.1), 0.05, 0.0, 0.14, 4, Color(0.85, 0.87, 0.92), Vector2(0.15, 0.3))
			for x: float in [-1.6, 1.6]:
				g.box(Transform3D(Basis.IDENTITY, Vector3(x, 0.08, 0)), Vector3(0.18, 0.12, 0.5), Color(1.0, 0.75, 0.05), Vector2(1.5, 0.4))
		_meshes[key] = g.mesh(w.mats.prop)
	return _meshes[key]

func _place(pool: Array[MeshInstance3D], list: Array, mesh_of: Callable, variants: int) -> void:
	for i in list.size():
		if i >= pool.size():
			pool.append(_instance(mesh_of.call(i % variants)))
		pool[i].transform = _at(list[i].s, list[i].lat)
		pool[i].visible = true
	for i in range(list.size(), pool.size()):
		pool[i].visible = false

func set_roadblocks(list: Array) -> void:
	_place(_blocks, list, _block_mesh, 3)

func set_strips(list: Array) -> void:
	_place(_strips, list, _strip_mesh, 2)

## Gantry for a road of half width hw, in the local space of the road frame.
func _gantry_mesh(hw: float, v: int) -> ArrayMesh:
	var key := "cam:%d:%d" % [roundi(hw * 10.0), v]
	if not _meshes.has(key):
		var g := Geo.new()
		var steel := Color(0.55, 0.58, 0.66)
		for side: float in [-1.0, 1.0]:
			g.box(Transform3D(Basis.IDENTITY, Vector3(side * (hw + 1.0), 3.4, 0)), Vector3(0.28, 7.4, 0.28), steel, Vector2(0, 0.4))
		g.box(Transform3D(Basis.IDENTITY, Vector3(0, 7.05, 0)), Vector3(hw * 2.0 + 2.3, 0.22, 0.5), steel, Vector2(0, 0.4), false)
		for x: float in [-hw * 0.5, hw * 0.5]:
			g.box(Transform3D(Basis.IDENTITY, Vector3(x, 6.62, 0.1)), Vector3(0.75, 0.5, 0.6), Color(0.95, 0.75, 0.05), Vector2(0.3, 0.4), false)
			g.box(Transform3D(Basis.IDENTITY, Vector3(x, 6.62, 0.43)), Vector3(0.28, 0.28, 0.08), Color(0.05, 0.08, 0.12), Vector2(0, 0.1), false)
		for k in 9:
			g.box(Transform3D(Basis.IDENTITY, Vector3((k - 4) * 0.55, 7.45, 0)), Vector3(0.55, 0.55, 0.12), Color(0.95, 0.96, 1.0) if k % 2 == 0 else Color(0.05, 0.05, 0.07), Vector2(0.5 if k % 2 == 0 else 0.0, 0.5), false)
		var side_cam := _prop("speed_camera", v)
		if side_cam != null:
			g.add(side_cam, Transform3D(Basis.IDENTITY, Vector3(hw + 2.2, -0.1, 3.0)))
		_meshes[key] = g.mesh(w.mats.prop)
	return _meshes[key]

func _flash_mesh(hw: float) -> ArrayMesh:
	var key := "flash:%d" % roundi(hw * 10.0)
	if not _meshes.has(key):
		var g := Geo.new()
		for x: float in [-hw * 0.5, hw * 0.5]:
			g.box(Transform3D(Basis.IDENTITY, Vector3(x + 0.6, 6.62, 0.45)), Vector3(0.42, 0.42, 0.08), Color(1, 1, 1), Vector2(12.0, 0.4), false)
		_meshes[key] = g.mesh(w.mats.prop)
	return _meshes[key]

func set_speed_cams(list: Array) -> void:
	for i in _cams.size():
		_dark(i)
		_cams[i][0].visible = i < list.size()
	if list == _cam_list:
		return
	_cam_list = list.duplicate()
	for i in list.size():
		var s: float = list[i]
		var f: Transform3D = w.track.frame(s)
		var hw: float = w.track.half_width(s)
		if i >= _cams.size():
			var light := OmniLight3D.new()
			light.light_color = Color(0.9, 0.95, 1.0)
			light.omni_range = 28.0
			light.visible = false
			add_child(light)
			_cams.append([_instance(_gantry_mesh(hw, i % 2)), _instance(_flash_mesh(hw)), light, null])
			_cams[i][1].visible = false
		var c: Array = _cams[i]
		c[0].mesh = _gantry_mesh(hw, i % 2)
		c[0].transform = f
		c[0].visible = true
		c[1].mesh = _flash_mesh(hw)
		c[1].transform = f
		c[2].position = f * Vector3(0, 5.0, 2.0)

func _dark(i: int) -> void:
	if _cams[i][3] != null:
		_cams[i][3].kill()
		_cams[i][3] = null
	_cams[i][1].visible = false
	_cams[i][2].visible = false

func flash_cam(i: int) -> void:
	if i < 0 or i >= _cam_list.size():
		return
	_dark(i)
	var c: Array = _cams[i]
	c[1].visible = true
	c[2].visible = true
	c[2].light_energy = 9.0
	var tw := create_tween()
	tw.tween_property(c[2], "light_energy", 0.0, 0.35)
	tw.tween_callback(func() -> void:
		c[1].visible = false
		c[2].visible = false)
	c[3] = tw

## Spike strips and barriers placed by world transform, for the open city (no track frame).
func place_xf(kind: String, xfs: Array) -> void:
	var pool: Array[MeshInstance3D] = _strips if kind == "strip" else _blocks
	var mesh_of: Callable = _strip_mesh if kind == "strip" else _block_mesh
	for i in xfs.size():
		if i >= pool.size():
			pool.append(_instance(mesh_of.call(i % 2)))
		pool[i].transform = xfs[i]
		pool[i].visible = true
	for i in range(xfs.size(), pool.size()):
		pool[i].visible = false
