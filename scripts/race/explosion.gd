class_name Explosion
extends Node3D
## A patrol car blowing up: flash, fireball, flying debris, then smoke and a small fire that burns out.
## Frees itself when it is over.

const LIFE := 8.0

static var _mats := {}

func _ready() -> void:
	var lots: bool = Quality.level >= 1
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.18)
	light.light_energy = 9.0
	light.omni_range = 22.0
	light.position = Vector3(0, 1.5, 0)
	add_child(light)
	var tw := create_tween()
	tw.tween_property(light, "light_energy", 2.2, 0.35)
	tw.tween_property(light, "light_energy", 0.0, 3.5)
	# the burst
	_burst("fire", 50 if lots else 26, 1.15, 1.6, Vector2(4.0, 10.0), 2.0, Vector2(3.2, 6.5), -2.5, true)
	_burst("spark", 40 if lots else 18, 1.4, 0.6, Vector2(10.0, 22.0), 0.18, Vector2(0.12, 0.3), 9.8, true)
	_burst("debris", 14 if lots else 8, 2.2, 0.8, Vector2(7.0, 15.0), 0.45, Vector2(0.3, 0.6), 12.0, true)
	_burst("smoke", 26 if lots else 12, 3.5, 1.8, Vector2(1.5, 4.0), 2.6, Vector2(3.5, 7.0), -1.2, true)
	# what is left of the car keeps burning for a while
	var fire := _burst("fire", 16 if lots else 8, 0.9, 1.0, Vector2(1.5, 3.5), 1.1, Vector2(1.4, 2.8), -2.5, false)
	fire.emitting = true
	var smoke := _burst("smoke", 10 if lots else 5, 3.0, 1.2, Vector2(1.0, 2.5), 2.0, Vector2(1.8, 3.8), -0.8, false)
	smoke.emitting = true
	get_tree().create_timer(LIFE - 3.2, false).timeout.connect(func() -> void:
		# the scene may be gone already (back to the menu)
		if is_instance_valid(fire):
			fire.emitting = false
		if is_instance_valid(smoke):
			smoke.emitting = false)
	get_tree().create_timer(LIFE, false).timeout.connect(func() -> void:
		if is_instance_valid(self):
			queue_free())

func _burst(kind: String, amount: int, life: float, spread: float, speed: Vector2, size: float, size_range: Vector2,
		gravity: float, once: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = once
	p.explosiveness = 0.92 if once else 0.0
	p.randomness = 0.6
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.direction = Vector3.UP
	p.spread = 80.0 if kind != "smoke" else 35.0
	p.initial_velocity_min = speed.x
	p.initial_velocity_max = speed.y
	p.gravity = Vector3(0, -gravity, 0)
	p.damping_min = 2.0 if kind in ["fire", "smoke"] else 0.0
	p.damping_max = 4.0 if kind in ["fire", "smoke"] else 0.5
	p.scale_amount_min = size_range.x
	p.scale_amount_max = size_range.y
	p.position = Vector3(0, 0.9, 0)
	var curve := Curve.new()
	if kind == "smoke":
		curve.add_point(Vector2(0, 0.4))
		curve.add_point(Vector2(1, 1.6))
	elif kind == "fire":
		curve.add_point(Vector2(0, 0.6))
		curve.add_point(Vector2(0.3, 1.0))
		curve.add_point(Vector2(1, 0.1))
	else:
		curve.add_point(Vector2(0, 1))
		curve.add_point(Vector2(1, 0.4))
	p.scale_amount_curve = curve
	var g := Gradient.new()
	match kind:
		"fire":
			g.set_color(0, Color(1.0, 0.95, 0.6, 1.0))
			g.set_color(1, Color(0.6, 0.08, 0.02, 0.0))
			g.add_point(0.35, Color(1.0, 0.45, 0.08, 0.9))
		"spark":
			g.set_color(0, Color(1.0, 0.9, 0.5, 1.0))
			g.set_color(1, Color(1.0, 0.35, 0.05, 0.0))
		"debris":
			g.set_color(0, Color(0.12, 0.12, 0.14, 1.0))
			g.set_color(1, Color(0.05, 0.05, 0.06, 1.0))
		_:
			g.set_color(0, Color(0.2, 0.18, 0.17, 0.75))
			g.set_color(1, Color(0.08, 0.08, 0.09, 0.0))
	p.color_ramp = g
	p.mesh = _mesh(kind)
	add_child(p)
	p.emitting = once
	return p

func _mesh(kind: String) -> Mesh:
	if kind == "debris":
		var b := BoxMesh.new()
		b.size = Vector3(1, 0.5, 0.7)
		b.material = _mat(kind)
		return b
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.material = _mat(kind)
	return q

func _mat(kind: String) -> StandardMaterial3D:
	if _mats.has(kind):
		return _mats[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	if kind == "debris":
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	else:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = _puff()
		if kind != "smoke":
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mats[kind] = m
	return m

static func _puff() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 64
	t.height = 64
	return t
