extends Node3D
## Sky, light and rain for the four conditions (aksam/gece x acik/yagmur).
## Only sets parameters, so switching is instant; rain is one mesh of thin falling quads.

const DROPS := 1400
const BOX := Vector3(30.0, 16.0, 34.0)
const MOON_DIR := Vector3(-0.27, 0.24, -0.93)

var world: Node3D
var raining := false
var _rain: MeshInstance3D
var _mat: ShaderMaterial
var _last := Vector3.ZERO
var _vel := Vector3.ZERO
var _cover := 1.0

func setup(w: Node3D) -> void:
	world = w
	set_process(false)

func apply(weather: String, tod: String) -> void:
	var night := tod == "gece"
	raining = weather == "yagmur"
	var n := 1.0 if night else 0.0
	var r := 1.0 if raining else 0.0
	var mats: Dictionary = world.mats
	for k: String in ["sky", "water"]:
		mats[k].set_shader_parameter("night", n)
		mats[k].set_shader_parameter("overcast", r)
		mats[k].set_shader_parameter("moon_dir", MOON_DIR.normalized())
	mats.road.set_shader_parameter("wetness", r)
	mats.road.set_shader_parameter("night", n)
	mats.ground.set_shader_parameter("wetness", r)
	mats.ground.set_shader_parameter("lamp_boost", 1.35 if night else 1.0)
	mats.facade.set_shader_parameter("lit_ratio", 0.56 if night else (0.46 if raining else 0.40))
	mats.facade.set_shader_parameter("energy", 1.35 if night else 1.15)
	mats.shop.set_shader_parameter("energy", 1.15 if night else 0.9)
	mats.terrain.set_shader_parameter("town_boost", 1.7 if night else 1.0)

	var env: Environment = world.env
	var sun: DirectionalLight3D = world.sun
	var fill: DirectionalLight3D = world.fill
	var key_dir := Vector3(-0.72, 0.42, 0.45)
	var p := {}
	match [night, raining]:
		[false, false]:
			p = {"sun": Color(1.0, 0.60, 0.34), "sun_e": 1.35, "amb": Color(0.52, 0.53, 0.80), "amb_e": 1.05,
				"fill": Color(0.40, 0.52, 1.0), "fill_e": 0.35, "fog": Color(0.36, 0.22, 0.36), "fog_d": 0.00075,
				"scatter": 0.25, "sat": 1.12, "exp": 1.0}
		[false, true]:
			p = {"sun": Color(0.95, 0.74, 0.66), "sun_e": 0.5, "amb": Color(0.56, 0.60, 0.74), "amb_e": 1.15,
				"fill": Color(0.55, 0.62, 0.85), "fill_e": 0.3, "fog": Color(0.27, 0.25, 0.31), "fog_d": 0.0030,
				"scatter": 0.05, "sat": 1.0, "exp": 1.02}
		[true, false]:
			key_dir = Vector3(-0.42, 0.62, -0.55)
			p = {"sun": Color(0.45, 0.60, 1.0), "sun_e": 0.62, "amb": Color(0.27, 0.34, 0.68), "amb_e": 0.95,
				"fill": Color(0.75, 0.45, 0.85), "fill_e": 0.16, "fog": Color(0.035, 0.055, 0.135), "fog_d": 0.00085,
				"scatter": 0.0, "sat": 1.12, "exp": 1.06}
		_:
			key_dir = Vector3(-0.42, 0.62, -0.55)
			p = {"sun": Color(0.55, 0.66, 0.95), "sun_e": 0.3, "amb": Color(0.34, 0.40, 0.64), "amb_e": 1.05,
				"fill": Color(0.65, 0.52, 0.85), "fill_e": 0.18, "fog": Color(0.075, 0.09, 0.155), "fog_d": 0.0030,
				"scatter": 0.0, "sat": 1.04, "exp": 1.1}
	sun.look_at_from_position(Vector3.ZERO, -key_dir.normalized(), Vector3.UP)
	sun.light_color = p.sun
	sun.light_energy = p.sun_e
	fill.light_color = p.fill
	fill.light_energy = p.fill_e
	env.ambient_light_color = p.amb
	env.ambient_light_energy = p.amb_e
	env.fog_light_color = p.fog
	env.fog_density = p.fog_d
	env.fog_sun_scatter = p.scatter
	env.adjustment_saturation = p.sat
	env.tonemap_exposure = p.exp
	_set_rain(n)

# ---------------------------------------------------------------- rain

func _set_rain(night: float) -> void:
	if raining and _rain == null:
		_make_rain()
	if _rain:
		_rain.visible = raining
		_mat.set_shader_parameter("tint", Vector3(0.42, 0.50, 0.66).lerp(Vector3(0.30, 0.40, 0.66), night))
		var q := get_node_or_null("/root/Quality")
		var density: float = q.particle_density() if q else 0.7
		_mat.set_shader_parameter("density", density)
	_vel = Vector3.ZERO
	set_process(raining)

func _make_rain() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in DROPS:
		var seed_ := Vector3(rng.randf(), rng.randf(), rng.randf())
		var rank := Vector2(float(i) / DROPS, rng.randf())
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			v.push_back(seed_)
			uv.push_back(c)
			uv2.push_back(rank)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/rain.gdshader")
	_mat.set_shader_parameter("box", BOX)
	m.surface_set_material(0, _mat)
	_rain = MeshInstance3D.new()
	_rain.mesh = m
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.custom_aabb = AABB(Vector3.ONE * -5000.0, Vector3.ONE * 10000.0)
	add_child(_rain)

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _mat == null or dt <= 0.0:
		return
	var p := cam.global_position
	var v := (p - _last) / dt
	_last = p
	if v.length() > 140.0:       # camera cut
		v = Vector3.ZERO
	_vel = _vel.lerp(v, minf(1.0, dt * 6.0))
	_mat.set_shader_parameter("cam_vel", _vel)
	# no rain under the tunnel roof
	var open := 1.0
	var q: Array = world.nearest_xz(p.x, p.z, 24.0)
	var i: int = q[1]
	if i >= 0 and world.zone_of[i] == "tunnel" and p.y < world.track.pos[i].y + 9.0:
		open = 0.0
	_cover = move_toward(_cover, open, dt * 5.0)
	_mat.set_shader_parameter("open_sky", _cover)
