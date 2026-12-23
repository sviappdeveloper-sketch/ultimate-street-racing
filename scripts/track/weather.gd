extends Node3D
## Sky, light and weather for gunduz/aksam/gece x acik/yagmur/kar/sis/firtina on any theme.
## Only sets parameters, so switching is instant; rain, snow and sand are one mesh each.
## Boğaz in its four original conditions keeps its own hand tuned table.

const DROPS := 1400
const BOX := Vector3(30.0, 16.0, 34.0)
const MOON_DIR := Vector3(-0.27, 0.24, -0.93)
const SKY_KEYS := ["hor_a", "hor_b", "low_a", "low_b", "mid_col", "top_col", "sun_glow", "sun_core", "lit_a", "lit_b",
	"cloud_dark", "ground_col", "night_lo", "night_mid", "night_top", "town_glow"]
const EXTRA_KEYS := ["stars", "cloud_bias", "oc_lo", "oc_hi", "oc_warm", "aurora"]

var world: Node3D
var raining := false
var _rain: MeshInstance3D
var _mat: ShaderMaterial
var _last := Vector3.ZERO
var _vel := Vector3.ZERO
var _cover := 1.0
var _flake: MeshInstance3D
var _flake_mat: ShaderMaterial

func setup(w: Node3D) -> void:
	world = w
	set_process(false)

func apply(weather: String, tod: String) -> void:
	if world.theme.id == "bogaz" and weather in ["acik", "yagmur"] and tod in ["aksam", "gece"]:
		_reset_extras()
		_apply_bogaz(weather, tod)
		_set_flakes("")
	else:
		_apply_theme(weather, tod)

## Undo what the generic path set, so the Boğaz look comes back exactly.
func _reset_extras() -> void:
	var mats: Dictionary = world.mats
	for k: String in ["sky", "water"]:
		for u: String in SKY_KEYS + EXTRA_KEYS:
			mats[k].set_shader_parameter(u, null)
		mats[k].set_shader_parameter("sun_dir", world.SUN_DIR)
	for k: String in ["road", "ground", "foliage", "land"]:
		for u: String in ["lamp_on", "dry_rough", "dry", "snow", "drift_amt", "glow_scale", "wetness"]:
			if k != "road" or u != "wetness":
				mats[k].set_shader_parameter(u, null)
	mats.water.set_shader_parameter("shore_lights", null)
	mats.facade.set_shader_parameter("base_glow", null)
	mats.prop.set_shader_parameter("emit_scale", null)
	mats.sign.set_shader_parameter("energy", null)
	world.env.adjustment_contrast = 1.04

func _apply_theme(weather: String, tod: String) -> void:
	var th: Dictionary = world.theme
	var p: Dictionary = Themes.conditions(th.id, tod)
	var night := tod == "gece"
	var day := tod == "gunduz"
	var mats: Dictionary = world.mats
	var env: Environment = world.env
	var sun: DirectionalLight3D = world.sun
	var fill: DirectionalLight3D = world.fill
	var bad := weather != "acik"
	var sun_col: Color = p.sun
	var sun_e: float = p.sun_e
	var amb: Color = p.amb
	var amb_e: float = p.amb_e
	var fog: Color = p.fog
	var fog_d: float = p.fog_d
	var sat: float = p.sat
	var exp_: float = p.exp
	var oc_lo := Vector3(0.26, 0.23, 0.29)
	var oc_hi := Vector3(0.085, 0.095, 0.150)
	var oc_warm := Vector3(0.22, 0.07, 0.0)
	if day:
		oc_lo = Vector3(0.38, 0.44, 0.52)
		oc_hi = Vector3(0.09, 0.13, 0.21)
		oc_warm = Vector3.ZERO
	var lum := func(c: Color, mul: float) -> Color:
		var v := c.get_luminance()
		return Color(v * mul, v * mul, v * mul * 1.06)
	match weather:
		"yagmur":
			sun_e *= 0.45
			sun_col = sun_col.lerp(Color(0.8, 0.84, 0.95), 0.7)
			amb = amb.lerp(Color(0.56, 0.62, 0.76), 0.6)
			amb_e *= 1.1
			fog = fog.lerp(Color(0.40, 0.46, 0.55) if day else lum.call(fog, 1.0), 0.75)
			fog_d = maxf(fog_d * 2.2, 0.0028)
			sat *= 0.92
		"kar":
			sun_e *= 0.55
			sun_col = sun_col.lerp(Color(0.85, 0.9, 1.0), 0.8)
			amb = amb.lerp(Color(0.66, 0.74, 0.92), 0.6)
			fog = Color(0.64, 0.70, 0.80) if day else (Color(0.40, 0.38, 0.48) if not night else Color(0.09, 0.12, 0.21))
			fog_d = 0.0036
			sat *= 0.94
			oc_lo = Vector3(0.62, 0.66, 0.74) if day else oc_lo * 1.2
		"sis":
			sun_e *= 0.45
			amb_e *= 1.08
			fog = Color(0.62, 0.66, 0.70) if day else (Color(0.40, 0.30, 0.34) if not night else Color(0.075, 0.095, 0.15))
			fog_d = 0.0095
			sat *= 0.9
			oc_lo = Vector3(fog.r, fog.g, fog.b) * Vector3(fog.r, fog.g, fog.b) * 1.3
			oc_hi = oc_lo * 0.75
		"firtina":
			var sand := Color(0.80, 0.55, 0.28) if not night else Color(0.20, 0.13, 0.09)
			sun_col = Color(1.0, 0.72, 0.42) if not night else sun_col
			sun_e *= 0.7
			amb = amb.lerp(Color(0.85, 0.62, 0.42), 0.65) if not night else amb
			fog = sand
			fog_d = 0.0040
			oc_lo = Vector3(0.62, 0.34, 0.13) if not night else Vector3(0.05, 0.035, 0.025)
			oc_hi = Vector3(0.34, 0.19, 0.09) if not night else Vector3(0.02, 0.015, 0.012)
			oc_warm = Vector3.ZERO
	var key_dir: Vector3 = p.key
	sun.look_at_from_position(Vector3.ZERO, -key_dir.normalized(), Vector3.UP)
	sun.light_color = sun_col
	sun.light_energy = sun_e
	fill.light_color = p.fill
	fill.light_energy = p.fill_e
	env.ambient_light_color = amb
	env.ambient_light_energy = amb_e
	env.fog_light_color = fog
	env.fog_light_energy = 1.0 if day else 0.9
	env.fog_density = fog_d
	env.fog_sun_scatter = 0.0 if bad else float(p.scatter)
	env.adjustment_saturation = sat
	env.adjustment_contrast = p.con
	env.tonemap_exposure = exp_

	var n := 1.0 if night else 0.0
	var overcast := 1.0 if bad else 0.0
	for k: String in ["sky", "water"]:
		var m: ShaderMaterial = mats[k]
		for u: String in SKY_KEYS:
			m.set_shader_parameter(u, p.get(u))
		m.set_shader_parameter("sun_dir", p.sun_dir)
		m.set_shader_parameter("night", n)
		m.set_shader_parameter("overcast", overcast)
		m.set_shader_parameter("moon_dir", MOON_DIR.normalized())
		m.set_shader_parameter("stars", 0.0 if day else 1.0)
		m.set_shader_parameter("cloud_bias", 0.06 if day else 0.0)
		m.set_shader_parameter("oc_lo", oc_lo)
		m.set_shader_parameter("oc_hi", oc_hi)
		m.set_shader_parameter("oc_warm", oc_warm)
		m.set_shader_parameter("aurora", float(th.get("aurora", 0.0)) if night and not bad else 0.0)
	mats.water.set_shader_parameter("shore_lights", 0.0 if day else 1.0)

	var wet := 1.0 if weather == "yagmur" else (0.3 if weather == "kar" else 0.0)
	var lamp_on := 0.0 if day else 1.0
	if day and bad:
		lamp_on = 0.25
	var wsnow := 1.0 if weather == "kar" and th.get("snow", 0.0) < 0.5 else 0.0
	mats.road.set_shader_parameter("wetness", wet)
	mats.road.set_shader_parameter("night", n)
	mats.road.set_shader_parameter("lamp_on", lamp_on)
	mats.road.set_shader_parameter("dry_rough", 0.68 if day else 0.46)
	# only rain leaves the road glossy: matt by day, a little sheen at dusk, more at night
	var dry := 0.0 if weather == "yagmur" else (0.55 if weather == "kar" else (1.0 if day else (0.45 if night else 0.75)))
	mats.road.set_shader_parameter("dry", dry)
	var drift: Color = th.get("drift", Color(0.5, 0.4, 0.3))
	var drift_amt: float = th.get("drift_amt", 0.0)
	if th.get("snow", 0.0) > 0.5:
		drift = Color(0.86, 0.90, 0.98)
		drift_amt = 0.8
	mats.road.set_shader_parameter("drift_col", Vector3(pow(drift.r, 2.2), pow(drift.g, 2.2), pow(drift.b, 2.2)))
	mats.road.set_shader_parameter("drift_amt", maxf(drift_amt, 0.9) if weather == "firtina" else drift_amt)
	mats.road.set_shader_parameter("snow", wsnow * 0.75)
	mats.ground.set_shader_parameter("wetness", wet)
	mats.ground.set_shader_parameter("lamp_boost", 1.35 if night else 1.0)
	mats.ground.set_shader_parameter("lamp_on", lamp_on)
	mats.ground.set_shader_parameter("snow", wsnow)
	mats.land.set_shader_parameter("wetness", wet * 0.6)
	mats.land.set_shader_parameter("snow", wsnow)
	mats.land.set_shader_parameter("town_boost", 0.0 if day else (1.6 if night else 0.8))
	mats.facade.set_shader_parameter("lit_ratio", 0.56 if night else (0.07 if day else 0.38))
	mats.facade.set_shader_parameter("energy", 1.35 if night else (0.25 if day else 1.1))
	mats.facade.set_shader_parameter("base_glow", 0.0 if day else 1.0)
	mats.shop.set_shader_parameter("energy", 1.15 if night else (0.2 if day else 0.9))
	mats.sign.set_shader_parameter("energy", 0.3 if day else 0.9)
	mats.prop.set_shader_parameter("emit_scale", (0.55 if bad else 0.3) if day else 1.0)
	mats.foliage.set_shader_parameter("glow_scale", 0.0 if day else (1.0 if night else 0.45))
	mats.foliage.set_shader_parameter("snow", 1.0 if weather == "kar" or th.get("snow", 0.0) > 0.5 else 0.0)
	raining = weather == "yagmur"
	_set_rain(n)
	_set_flakes(weather if weather in ["kar", "firtina"] else "")

# ---------------------------------------------------------------- snow and sand

func _set_flakes(kind: String) -> void:
	if kind != "" and _flake == null:
		if _rain == null:
			var was := raining
			_make_rain()
			_rain.visible = was
		var m: ArrayMesh = (_rain.mesh as ArrayMesh).duplicate()
		_flake_mat = ShaderMaterial.new()
		_flake_mat.shader = load("res://shaders/flakes.gdshader")
		m.surface_set_material(0, _flake_mat)
		_flake = MeshInstance3D.new()
		_flake.mesh = m
		_flake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flake.custom_aabb = _rain.custom_aabb
		add_child(_flake)
	if _flake == null:
		return
	_flake.visible = kind != ""
	if kind == "":
		return
	var sand := kind == "firtina"
	var night: bool = world.tod == "gece"
	var q := get_node_or_null("/root/Quality")
	var density: float = q.particle_density() if q else 0.7
	var u := {"box": Vector3(30.0, 9.0, 34.0) if sand else Vector3(28.0, 14.0, 32.0),
		"wind": Vector3(17.0, -0.8, 5.0) if sand else Vector3(0.9, -2.3, 0.4),
		"stretch": 1.1 if sand else 0.0, "size": 0.02 if sand else 0.032, "swirl": 0.3 if sand else 0.7,
		"tint": (Vector3(0.62, 0.38, 0.16) if sand else Vector3(0.92, 0.95, 1.0)) * (0.3 if night else 1.0),
		"alpha": 0.55 if sand else 0.9, "density": density}
	for k: String in u:
		_flake_mat.set_shader_parameter(k, u[k])
	set_process(true)

func _apply_bogaz(weather: String, tod: String) -> void:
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
	if _flake_mat:
		_flake_mat.set_shader_parameter("open_sky", _cover)
