class_name CarHd
extends RefCounted
## Materials of the high detail car (surfaces named hd_* in falkon.glb, made by tools/car_hero.py).

const DIR := "res://assets/cars/hd/"
static var _mats := {}

static func material(key: String) -> ShaderMaterial:
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load(DIR + ("trim" if key == "hd_trim" else "tex") + ".gdshader")
	m.set_shader_parameter("ao_tex", load(DIR + "ao.webp"))
	match key:
		"hd_side":
			m.set_shader_parameter("albedo_tex", load(DIR + "tyre_side.webp"))
			m.set_shader_parameter("normal_tex", load(DIR + "tyre_side_n.png"))
			m.set_shader_parameter("rough", 0.62)
		"hd_tread":
			m.set_shader_parameter("tint", Color(0.10, 0.10, 0.105))
			m.set_shader_parameter("normal_tex", load(DIR + "tyre_tread_n.png"))
			m.set_shader_parameter("uv_scale", Vector2(1, 4))
			m.set_shader_parameter("uv_offset", Vector2(0, 1.5))
			m.set_shader_parameter("rough", 0.75)
		"hd_disc":
			m.set_shader_parameter("tint", Color(0.55, 0.55, 0.57))
			m.set_shader_parameter("rough", 0.35)
			m.set_shader_parameter("metal", 0.8)
		"hd_plate":
			m.set_shader_parameter("albedo_tex", load(DIR + "plate.png"))
			m.set_shader_parameter("rough", 0.4)
			m.set_shader_parameter("glow", 0.12)
	_mats[key] = m
	return m
