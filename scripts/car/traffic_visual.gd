class_name TrafficVisual
extends Node3D
## One civilian vehicle. The caller moves the node (origin on the road, forward -Z) and calls roll().
## types: 0 hatch, 1 sedan, 2 van, 3 taxi, 4 kamyon (truck), 5 otobus (bus)

const NAMES := ["hatch", "sedan", "van", "taxi", "kamyon", "otobus"]
## width, length (m) for the caller's collision and spacing
const SIZES := [Vector2(1.80, 3.84), Vector2(1.84, 4.44), Vector2(2.00, 4.80), Vector2(1.84, 4.44), Vector2(2.34, 6.60), Vector2(2.48, 8.40)]
const TAXI_YELLOW := Color(0.95, 0.66, 0.02)
const PIVOT := "res://assets/cars/trafik_%s.glb"

static var _paints: Dictionary = {}
static var _mats: Dictionary = {}

var type := -1
var _model: Node3D
var _wheels: Array[Node3D] = []
var _radius := 0.33
var _angle := 0.0
var _body: MeshInstance3D
var _indicator := 0
var _brake := false
var _time := 0.0
var _surface := {}          # material name -> surface index


func setup(kind: int, paint: Color) -> void:
	kind = posmod(kind, NAMES.size())
	if kind != type:
		type = kind
		if _model:
			remove_child(_model)
			_model.queue_free()
		_wheels.clear()
		_surface.clear()
		_model = (load(PIVOT % NAMES[kind]) as PackedScene).instantiate() as Node3D
		add_child(_model)
		_body = _model.get_node("body") as MeshInstance3D
		for i in _body.mesh.get_surface_count():
			var nm: String = _body.mesh.surface_get_material(i).resource_name
			_body.set_surface_override_material(i, _paint_material(paint) if nm == "paint" else _material(nm))
		MeshBaker.bake(_body, [_material("light_brake"), _material("ind_l"), _material("ind_r")])
		for i in _body.mesh.get_surface_count():
			_surface[_body.mesh.surface_get_material(i).resource_name] = i
		for n: String in ["fl", "fr", "rl", "rr"]:
			var w := _model.get_node("wheel_" + n) as MeshInstance3D
			_wheels.append(w)
			_radius = w.position.y
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in w.mesh.get_surface_count():
				w.set_surface_override_material(i, _material(w.mesh.surface_get_material(i).resource_name))
			MeshBaker.bake(w)
			w.visibility_range_end = 130.0
		_add_shadow(SIZES[kind])
	var col := TAXI_YELLOW if type == 3 else paint
	for key: String in _surface:
		if key == "baked":
			continue
		var mat: Material = _paint_material(col) if key == "paint" else _material(key)
		_body.set_surface_override_material(_surface[key], mat)
	set_process(false)


## Turns the wheels for a travelled distance in metres.
func roll(dist: float) -> void:
	_angle = wrapf(_angle - dist / _radius, -PI, PI)
	for w in _wheels:
		w.rotation.x = _angle


## -1 left, 0 off, 1 right
func set_indicator(side: int) -> void:
	if side == _indicator:
		return
	_indicator = side
	_time = 0.0
	set_process(side != 0)
	_light("ind_l", _material("ind_l"))
	_light("ind_r", _material("ind_r"))


func set_brake(on: bool) -> void:
	if on == _brake:
		return
	_brake = on
	_light("light_brake", _material("brake_on" if on else "light_brake"))


func _process(dt: float) -> void:
	_time += dt
	var lit := fmod(_time, 0.7) < 0.35
	var key := "ind_l" if _indicator < 0 else "ind_r"
	_light(key, _material("ind_on" if lit else key))


func _light(key: String, m: Material) -> void:
	if _surface.has(key):
		_body.set_surface_override_material(_surface[key], m)


func _add_shadow(size: Vector2) -> void:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size + Vector2(0.35, 0.4)
	mi.mesh = q
	mi.material_override = _material("shadow")
	mi.position.y = 0.022
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(mi)


static func _paint_material(c: Color) -> ShaderMaterial:
	var key := c.to_html()
	if not _paints.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/cars/car_paint.gdshader")
		m.set_shader_parameter("paint", c)
		_paints[key] = m
	return _paints[key]


static func _material(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"shadow":
			var s := StandardMaterial3D.new()
			s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			s.albedo_texture = CarVisual._blob()
			s.render_priority = -1
			m = s
		"glass", "glass_dark":
			m = CarVisual._dark_glass_mat()
		"light_front":
			m = CarVisual._make_emissive(Color(0.8, 0.85, 0.9), Color(0.85, 0.9, 1.0), 1.6)
		"light_brake":
			m = CarVisual._make_emissive(Color(0.28, 0.005, 0.005), Color(1.0, 0.03, 0.01), 0.4)
		"brake_on":
			m = CarVisual._make_emissive(Color(0.5, 0.01, 0.01), Color(1.0, 0.04, 0.02), 5.0)
		"ind_l", "ind_r":
			m = CarVisual._make_emissive(Color(0.6, 0.28, 0.02), Color(1.0, 0.45, 0.02), 0.15)
		"ind_on":
			m = CarVisual._make_emissive(Color(1.0, 0.55, 0.05), Color(1.0, 0.5, 0.03), 5.0)
		"sign":
			m = CarVisual._make_emissive(Color(0.95, 0.72, 0.05), Color(1.0, 0.7, 0.05), 0.8)
		_:
			m = CarVisual._shared_mat(key)
	_mats[key] = m
	return m
