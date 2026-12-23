class_name HelmetPortrait
extends Control
## Bust of a helmeted driver for dialogues, rendered in its own small 3D world.
## setup(helmet, suit, accent, style 0..5); talk(true) while his line is being typed.

const BUST := "res://assets/cars/bust.glb"

var _view: SubViewport
var _rect: TextureRect
var _rig: Node3D
var _head: Node3D
var _cam: Camera3D
var _helmet_mat: ShaderMaterial
var _suit_mat: StandardMaterial3D
var _accent_mat: StandardMaterial3D
var _extra: Node3D
var _talking := false
var _talk := 0.0
var _time := 0.0
var _pending: Array = []
var _accent := Color(0.85, 0.08, 0.05)


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(200, 200)


func _ready() -> void:
	_build()
	if not _pending.is_empty():
		setup(_pending[0], _pending[1], _pending[2], _pending[3])
	resized.connect(_fit)
	_fit()


func setup(helmet: Color, suit: Color, accent: Color, style: int) -> void:
	_pending = [helmet, suit, accent, style]
	_accent = accent
	if _view == null:
		return
	style = posmod(style, 6)
	_helmet_mat.set_shader_parameter("base", helmet)
	_helmet_mat.set_shader_parameter("accent", accent)
	_helmet_mat.set_shader_parameter("style", style)
	_suit_mat.albedo_color = suit
	_suit_mat.emission = suit
	_accent_mat.albedo_color = accent
	_accent_mat.emission = accent
	_shape_extras(style)
	queue_redraw()


func talk(on: bool) -> void:
	_talking = on


func _build() -> void:
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.size = Vector2i(400, 400)
	add_child(_view)
	_rect = TextureRect.new()
	_rect.texture = _view.get_texture()
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.60, 0.80)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	for d: Array in [[Vector3(-35, 35, 0), Color(1.0, 0.92, 0.82), 1.5], [Vector3(-10, -70, 0), Color(0.5, 0.65, 1.0), 0.7], [Vector3(-25, 160, 0), Color(1.0, 0.6, 0.35), 0.9]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = d[0]
		l.light_color = d[1]
		l.light_energy = d[2]
		_view.add_child(l)
	_cam = Camera3D.new()
	_cam.fov = 24.0
	_view.add_child(_cam)
	_cam.position = Vector3(0.0, 0.52, -1.66)
	_cam.look_at(Vector3(0, 0.485, 0), Vector3.UP)

	_helmet_mat = ShaderMaterial.new()
	_helmet_mat.shader = preload("res://assets/cars/helmet.gdshader")
	_suit_mat = StandardMaterial3D.new()
	_suit_mat.roughness = 0.62
	_suit_mat.emission_enabled = true
	_suit_mat.emission_energy_multiplier = 0.10
	_accent_mat = _suit_mat.duplicate()

	_rig = Node3D.new()
	_view.add_child(_rig)
	var model := (load(BUST) as PackedScene).instantiate() as Node3D
	_rig.add_child(model)
	_head = model.get_node("helmet") as Node3D
	_head.scale = Vector3.ONE * 1.14
	_head.position.y += 0.012
	for mi: MeshInstance3D in [model.get_node("torso"), _head]:
		for i in mi.mesh.get_surface_count():
			var key := mi.mesh.surface_get_material(i).resource_name
			var mat: Material
			match key:
				"suit": mat = _suit_mat
				"suit2": mat = _accent_mat
				"helmet": mat = _helmet_mat
				"visor": mat = _visor()
				"chrome": mat = _trim_mat()
				_: mat = CarVisual._shared_mat(key)
			mi.set_surface_override_material(i, mat)
	_extra = Node3D.new()
	_head.add_child(_extra)


static func _trim_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.55, 0.58, 0.66)
	m.metallic = 0.4
	m.roughness = 0.3
	return m


static var _visor_mat: ShaderMaterial

## Mirror visor: a painted evening sky so it reads as glass even on a plain background.
static func _visor() -> ShaderMaterial:
	if _visor_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded;
void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 v = -normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 r = reflect(v, n);
	vec3 sky = mix(vec3(1.0, 0.48, 0.20), vec3(0.04, 0.10, 0.30), smoothstep(-0.02, 0.35, r.y));
	vec3 c = mix(vec3(0.015, 0.02, 0.035), sky, smoothstep(-0.10, 0.0, r.y));
	float glint = smoothstep(0.10, 0.0, abs(r.x * 0.8 + r.y - 0.42)) * 0.35;
	ALBEDO = c * 0.65 + vec3(glint);
}
"""
		_visor_mat = ShaderMaterial.new()
		_visor_mat.shader = sh
	return _visor_mat


## Every design has its own silhouette too.
func _shape_extras(style: int) -> void:
	for c in _extra.get_children():
		c.queue_free()
	match style:
		1:   # rear spoiler lip
			_piece(Vector3(0.17, 0.014, 0.075), Vector3(0, 0.055, 0.150), Vector3(12, 0, 0), _accent_mat)
		2:   # peak over the visor
			_piece(Vector3(0.15, 0.009, 0.055), Vector3(0, 0.077, -0.138), Vector3(-16, 0, 0), _accent_mat)
		3:   # crest along the crown
			_piece(Vector3(0.016, 0.032, 0.17), Vector3(0, 0.138, 0.02), Vector3(0, 0, 0), _accent_mat)
		4:   # round radio pods
			for s: float in [-1.0, 1.0]:
				var mi := MeshInstance3D.new()
				var m := CylinderMesh.new()
				m.top_radius = 0.034
				m.bottom_radius = 0.042
				m.height = 0.03
				mi.mesh = m
				mi.position = Vector3(s * 0.130, -0.02, 0.01)
				mi.rotation_degrees = Vector3(0, 0, -s * 90.0)
				mi.material_override = _accent_mat
				_extra.add_child(mi)
		5:   # twin fins
			for s: float in [-1.0, 1.0]:
				_piece(Vector3(0.010, 0.026, 0.095), Vector3(s * 0.058, 0.128, 0.050), Vector3(14, 0, -s * 22.0), _accent_mat)


func _piece(size: Vector3, at: Vector3, rot: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mi.mesh = m
	mi.position = at
	mi.rotation_degrees = rot
	mi.material_override = mat
	_extra.add_child(mi)


func _fit() -> void:
	if _view == null:
		return
	_rect.position = Vector2.ZERO
	_rect.size = size
	var side := int(clampf(minf(size.x, size.y), 128.0, 720.0))
	_view.size = Vector2i(side, side)
	queue_redraw()


func _draw() -> void:
	# soft disc of the driver's colour behind him
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.48
	draw_circle(c, r, Color(_accent.r, _accent.g, _accent.b, 0.13))
	draw_arc(c, r, 0.0, TAU, 72, Color(_accent.r, _accent.g, _accent.b, 0.55), 3.0, true)
	if _talk > 0.02:
		for i in 7:
			var h := (4.0 + 15.0 * absf(sin(_time * (9.0 + i * 1.7) + i))) * _talk
			draw_rect(Rect2(c.x - 40.0 + i * 12.0, c.y + r - 6.0 - h * 0.5, 7.0, h), _accent.lightened(0.3))


func _process(dt: float) -> void:
	if _view == null:
		return
	var seen := is_visible_in_tree()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if seen else SubViewport.UPDATE_DISABLED
	if not seen:
		return
	_time += dt
	_talk = move_toward(_talk, 1.0 if _talking else 0.0, dt * 5.0)
	_rig.rotation.y = 0.28 + sin(_time * 0.55) * 0.07
	_rig.position.y = sin(_time * 1.7) * 0.003
	_head.rotation.x = sin(_time * 8.5) * 0.045 * _talk + sin(_time * 0.9) * 0.012
	_head.rotation.y = sin(_time * 0.7) * 0.06 + sin(_time * 3.1) * 0.06 * _talk
	queue_redraw()
