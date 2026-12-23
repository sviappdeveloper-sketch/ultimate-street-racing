class_name CarVisual
extends Node3D
## Visual side of a car: Falkon GT model, materials, wheel motion, body lean and effects.
## The caller places this node; sync() animates everything relative to it.
## Tree: self / _trick (rolls and spins about TRICK_Y) / _rig / body lean + four wheels.
## Events (ev_*) are read even when dt is 0; reading the same tick twice is harmless.

const MODEL := "res://assets/cars/falkon.glb"
const MODEL_LOD1 := "res://assets/cars/falkon_lod1.glb"
const WHEELS := ["fl", "fr", "rl", "rr"]
const EXHAUSTS := [Vector3(-0.215, 0.452, 2.21), Vector3(0.215, 0.452, 2.21)]
const REAR_CONTACT := [Vector3(-0.818, 0.0, 1.35), Vector3(0.818, 0.0, 1.35)]
const PIVOT_Y := 0.42
const SKID_STEP := 0.55
const SKID_WIDTH := 0.29
const TRICK_Y := 0.55
const FADE_TIME := 0.9
const RING_TIME := 0.5
## per nitro level (index 0 unused): flame colours from nozzle to tip, size, brightness, light
const FLAME := [
	{},
	{"core": Color(1.0, 0.78, 0.40), "mid": Color(1.0, 0.36, 0.02), "tip": Color(0.05, 0.22, 1.0), "len": 1.0, "wid": 1.0, "energy": 1.8, "diamonds": 0.0, "light": Color(1.0, 0.5, 0.2)},
	{"core": Color(0.75, 1.0, 1.0), "mid": Color(0.0, 0.72, 1.0), "tip": Color(0.0, 0.22, 0.75), "len": 1.45, "wid": 1.12, "energy": 1.9, "diamonds": 0.35, "light": Color(0.1, 0.8, 1.0)},
	{"core": Color(0.92, 0.80, 1.0), "mid": Color(0.45, 0.08, 1.0), "tip": Color(0.22, 0.0, 0.75), "len": 1.75, "wid": 1.25, "energy": 1.5, "diamonds": 1.0, "light": Color(0.65, 0.35, 1.0)},
]

const FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 core : source_color = vec4(0.75, 0.9, 1.0, 1.0);
uniform vec4 mid : source_color = vec4(0.1, 0.35, 1.0, 1.0);
uniform vec4 tip : source_color = vec4(0.55, 0.1, 1.0, 1.0);
uniform float energy = 3.0;
uniform float seed = 0.0;
uniform float diamonds = 0.0;
varying float along;
void vertex() {
	along = clamp(VERTEX.z, 0.0, 1.0);
	float w = sin(TIME * 47.0 + seed + along * 11.0) * 0.5 + sin(TIME * 83.0 + seed * 3.0 - along * 23.0) * 0.5;
	VERTEX.xy *= 1.0 + w * 0.22 * along;
}
void fragment() {
	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float flick = 0.85 + 0.15 * sin(TIME * 61.0 + seed + along * 30.0);
	vec3 col = mix(core.rgb, mid.rgb, smoothstep(0.02, 0.35, along));
	col = mix(col, tip.rgb, smoothstep(0.45, 0.95, along));
	float shock = pow(max(sin(along * 26.0 - TIME * 34.0 + seed), 0.0), 5.0);
	ALBEDO = mix(col, core.rgb, shock * diamonds) * energy * flick * (1.0 + shock * diamonds * 1.5);
	ALPHA = pow(rim, 1.6) * (1.0 - smoothstep(0.35, 1.0, along));
}
"""

const RING_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(0.7, 0.45, 1.0, 1.0);
uniform float fade = 1.0;
uniform float thickness = 0.12;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float ring = smoothstep(1.0 - thickness * 2.0, 1.0 - thickness, d) * (1.0 - smoothstep(1.0 - thickness, 1.0, d));
	float haze = (1.0 - smoothstep(0.0, 1.0, d)) * step(0.5, thickness);
	ALBEDO = color.rgb * 2.6;
	ALPHA = (ring + haze * 0.6) * fade * 0.7;
}
"""

const GHOST_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_always, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.5, 0.7, 1.0);
uniform float alpha = 0.35;
void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(tint, vec3(0.85, 0.95, 1.0), rim * rim);
	ALPHA = alpha * (0.6 + 1.2 * rim * rim);
}
"""

static var _ring_shader: Shader
static var _ghost_shader: Shader
static var _shared: Dictionary = {}
static var _flame_mesh: ArrayMesh
static var _flame_shader: Shader
static var _soft_tex: GradientTexture2D
static var _blob_tex: ImageTexture

var is_player := false
var _paint: ShaderMaterial
var _brake_mat: StandardMaterial3D
var _front_mat: StandardMaterial3D
var _lean: Node3D
var _steer_nodes: Array[Node3D] = []
var _wheel_nodes: Array[Node3D] = []
var _radius := PackedFloat32Array()
var _spin := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _flames: Array[Node3D] = []
var _nitro_light: OmniLight3D
var _smoke: Array[GPUParticles3D] = []
var _sparks: GPUParticles3D
var _skid: MultiMeshInstance3D
var _skid_cap := 0
var _skid_next := 0
var _skid_used := 0
var _skid_prev := [Vector3.ZERO, Vector3.ZERO]
var _skid_on := false
var _shadow: MeshInstance3D
var _spots: Array[SpotLight3D] = []
var _showroom := false
var _headlights := false
var _last_speed := 0.0
var _accel := 0.0
var _roll := 0.0
var _pitch := 0.0
var _bounce := 0.0
var _bounce_v := 0.0
var _nitro_k := 0.0
var _time := 0.0
var _built := false
var _trick: Node3D
var _rig: Node3D
var _meshes: Array[MeshInstance3D] = []
var _ghost: ShaderMaterial
var _ghost_forced := false
var _ghost_applied := false
var _wreck_smoke: GPUParticles3D
var _rings: Array[MeshInstance3D] = []
var _ring_t := PackedFloat32Array([-1.0, -1.0])
var _ring_from := PackedFloat32Array([0.6, 0.6])
var _ring_to := PackedFloat32Array([6.0, 6.0])
var _level := 0              # level the flames are coloured for
var _boost := 0.0            # short flare after starting or upgrading nitro
var _wrecked := false
var _spark_cool := 0.0
var _land_cool := 0.0
var _out_t := 0.0


func setup(paint: Color, player: bool) -> void:
	is_player = player
	if not _built:
		_build()
		_built = true
	set_paint(paint)


func set_paint(c: Color) -> void:
	if _paint == null:
		return
	_paint.set_shader_parameter("paint", c)
	_ghost.set_shader_parameter("tint", c.lerp(Color(0.55, 0.75, 1.0), 0.55))


## Rotates body and wheels for tricks: x = roll about the nose, y = yaw (CarSim.trick_angles()).
func set_trick(a: Vector2) -> void:
	if not _built:
		return
	_trick.basis = Basis(Vector3.UP, a.y) * Basis(Vector3.FORWARD, a.x)
	_shadow.rotation.y = a.y


## Holds the car translucent (ghost lap, disconnected player).
func set_ghost(on: bool) -> void:
	_ghost_forced = on
	_apply_ghost(on, 0.34)


func set_headlights(on: bool) -> void:
	_headlights = on
	if _front_mat:
		_front_mat.emission_energy_multiplier = 5.0 if on else 1.8
	for s in _spots:
		s.visible = on


func set_showroom(on: bool) -> void:
	_showroom = on
	if not on:
		return
	set_trick(Vector2.ZERO)
	_reset_effects()
	for f in _flames:
		f.visible = false
	for p in _smoke:
		p.emitting = false
	if _nitro_light:
		_nitro_light.visible = false
	_clear_skids()
	if _lean:
		_lean.transform = Transform3D(Basis.IDENTITY, Vector3(0, PIVOT_Y, 0))


func sync(sim: CarSim, inp: CarInput, dt: float) -> void:
	if not _built:
		return
	if not _showroom:
		_events(sim)
	if dt <= 0.0:
		return
	_time += dt
	_spark_cool -= dt
	_land_cool -= dt
	var v := sim.speed()
	var av := absf(v)

	# wheels
	var steer_ang := -sim.steer * lerpf(0.50, 0.14, clampf(av / 60.0, 0.0, 1.0))
	if sim.drifting:
		steer_ang = sim.steer * 0.12 - sim.drift_dir * 0.22
	for i in 4:
		var rate := v / _radius[i]
		# above ~8 rev/s the spokes would alias backwards, so cap the visual rate
		rate = clampf(rate, -52.0, 52.0)
		if i >= 2 and inp.brake > 0.8 and sim.drifting:
			rate *= 0.3
		_spin[i] = wrapf(_spin[i] - rate * dt, -PI, PI)
		_wheel_nodes[i].rotation.x = _spin[i]
		if i < 2:
			_steer_nodes[i].rotation.y = steer_ang

	# body lean
	var a := (v - _last_speed) / dt
	_last_speed = v
	_accel = lerpf(_accel, clampf(a, -40.0, 30.0), 1.0 - exp(-7.0 * dt))
	var turn := sim.steer * clampf(av / 35.0, 0.0, 1.0) * (1.4 if sim.drifting else 1.0)
	_roll = lerpf(_roll, turn * 0.040, 1.0 - exp(-6.0 * dt))
	_pitch = lerpf(_pitch, clampf(_accel * 0.0011, -0.032, 0.022), 1.0 - exp(-8.0 * dt))
	if sim.ev_shift:
		_pitch -= 0.006
	_bounce_v += (-_bounce * 190.0 - _bounce_v * 15.0) * dt
	_bounce = clampf(_bounce + _bounce_v * dt, -0.07, 0.05)
	var buzz := sin(_time * 71.0) * 0.0018 * clampf(av / 70.0, 0.0, 1.0)
	_lean.position.y = PIVOT_Y + _bounce + buzz
	_lean.rotation = Vector3(_pitch, 0.0, _roll)

	# lamps
	var braking := inp.brake > 0.05 and v > 1.0
	_brake_mat.emission_energy_multiplier = 5.0 if braking else 0.5
	_front_mat.emission_energy_multiplier = 5.0 if _headlights else 1.8

	_update_presence(sim, dt)
	_shadow.visible = not sim.airborne and _trick.visible
	if _showroom:
		return

	# nitro flames
	var burning := sim.nitro_on and not sim.out and sim.wreck_t <= 0.0
	_nitro_k = move_toward(_nitro_k, 1.0 if burning else 0.0, dt * (7.0 if burning else 5.0))
	_boost = move_toward(_boost, 0.0, dt * 2.6)
	var show_flame := _nitro_k > 0.02 and _level > 0
	var look: Dictionary = FLAME[maxi(_level, 1)]
	for i in _flames.size():
		var f := _flames[i]
		f.visible = show_flame
		if show_flame:
			var flick := 1.0 + 0.14 * sin(_time * 53.0 + i * 2.1) + 0.08 * sin(_time * 131.0 + i)
			var w: float = (0.55 + 0.45 * _nitro_k + 0.35 * _boost) * look.wid
			f.scale = Vector3(w, w, (0.25 + 0.9 * _nitro_k + 0.5 * _boost) * look.len * flick)
	if _nitro_light:
		_nitro_light.visible = show_flame
		_nitro_light.light_energy = (1.3 + 0.25 * _level + 3.0 * _boost) * _nitro_k * (1.0 + 0.2 * sin(_time * 47.0))
	_update_rings(dt)

	# wreck: smoke, repeated sparks, stuttering lamps
	var wreck := sim.wreck_t > 0.0 and not sim.out
	if _wreck_smoke.emitting != wreck:
		_wreck_smoke.emitting = wreck
	if wreck:
		var on := sin(_time * 47.0) + sin(_time * 29.0) > 0.2
		_brake_mat.emission_energy_multiplier = 5.0 if on else 0.05
		_front_mat.emission_energy_multiplier = 4.0 if on else 0.05
		if _spark_cool <= 0.0:
			_spark(Vector3(0.9 * signf(sin(_time * 19.0)), 0.35, sin(_time * 7.0) * 1.4))

	# smoke and skid marks
	var live := not sim.airborne and not sim.out
	var slide := live and ((sim.drifting and av > 8.0) or (braking and inp.brake > 0.6 and v > 18.0) or (wreck and sim.vel.length() > 8.0))
	var smoking := live and ((sim.drifting and av > 12.0) or sim.spin_t > 0.0)
	for p in _smoke:
		if p.emitting != smoking:
			p.emitting = smoking
	_update_skids(slide)


# ---------------------------------------------------------------- events and states

## One-tick flags and level changes. Safe to run more than once for the same tick.
func _events(sim: CarSim) -> void:
	if sim.out:
		return
	var level := sim.nitro_level
	if level > 0 and level != _level:
		_set_flame_level(level)
		_boost = 1.0 if level > 1 else 0.6
		if level == 3:
			_ring(0, Color(0.55, 0.22, 1.0), 0.8, 8.0, 0.055)
			_ring(1, Color(0.85, 0.7, 1.0), 0.3, 4.5, 0.035)
		elif level == 2:
			_ring(1, Color(0.2, 0.85, 1.0), 0.5, 2.6, 0.08)
	elif level == 0 and _nitro_k <= 0.02:
		_level = 0
	if sim.ev_nitro_up == 3:
		_ring(0, Color(0.55, 0.22, 1.0), 0.8, 8.0, 0.055)
	var wreck := sim.wreck_t > 0.0
	if wreck and not _wrecked:
		_ring(0, Color(1.0, 0.45, 0.12), 0.8, 5.0, 0.6)
		_spark(Vector3(0, 0.6, -0.5))
	_wrecked = wreck
	if sim.ev_hit > 1.5 and _spark_cool <= 0.0:
		_spark(Vector3(sim.ev_hit_side * 1.0, 0.45, -0.3))
	if sim.ev_land > 0.5 and _land_cool <= 0.0:
		_land_cool = 0.1
		_bounce_v -= minf(sim.ev_land * 0.09, 1.1)


func _spark(at: Vector3) -> void:
	_spark_cool = 0.15
	_sparks.position = at
	_sparks.restart()


func _set_flame_level(level: int) -> void:
	_level = level
	var look: Dictionary = FLAME[level]
	for root in _flames:
		for j in root.get_child_count():
			var sm := (root.get_child(j) as MeshInstance3D).material_override as ShaderMaterial
			sm.set_shader_parameter("core", look.core)
			sm.set_shader_parameter("mid", look.core if j == 1 else look.mid)
			sm.set_shader_parameter("tip", look.mid if j == 1 else look.tip)
			sm.set_shader_parameter("energy", look.energy * (1.5 if j == 1 else 1.0))
			sm.set_shader_parameter("diamonds", look.diamonds)
	if _nitro_light:
		_nitro_light.light_color = look.light


func _ring(i: int, color: Color, from: float, to: float, thickness: float) -> void:
	if _ring_t[i] >= 0.0 and _ring_t[i] < 0.6:
		return
	_ring_t[i] = 0.0
	_ring_from[i] = from
	_ring_to[i] = to
	var sm := _rings[i].material_override as ShaderMaterial
	sm.set_shader_parameter("color", color)
	sm.set_shader_parameter("thickness", thickness)
	sm.set_shader_parameter("fade", 0.0)
	_rings[i].scale = Vector3.ONE * from
	_rings[i].visible = true


func _update_rings(dt: float) -> void:
	for i in 2:
		if _ring_t[i] < 0.0:
			continue
		_ring_t[i] += dt / RING_TIME
		var u := _ring_t[i]
		if u >= 1.0:
			_ring_t[i] = -1.0
			_rings[i].visible = false
			continue
		var e := 1.0 - (1.0 - u) * (1.0 - u)
		_rings[i].scale = Vector3.ONE * lerpf(_ring_from[i], _ring_to[i], e)
		_rings[i].position.z = 2.45 + e * 0.9
		(_rings[i].material_override as ShaderMaterial).set_shader_parameter("fade", (1.0 - u) * (1.0 - u))


## Blinking after a respawn, fading away once eliminated.
func _update_presence(sim: CarSim, dt: float) -> void:
	if sim.out:
		_out_t += dt
		var left := 1.0 - _out_t / FADE_TIME
		_apply_ghost(left > 0.0, 0.6 * left)
		_trick.visible = left > 0.0
		return
	_out_t = 0.0
	_trick.visible = true
	if _ghost_forced:
		_apply_ghost(true, 0.34)
	else:
		_apply_ghost(sim.ghost_t > 0.0 and fmod(_time, 0.16) < 0.085, 0.22)


func _apply_ghost(on: bool, alpha: float) -> void:
	if not _built:
		return
	if on:
		_ghost.set_shader_parameter("alpha", alpha)
	if on == _ghost_applied:
		return
	_ghost_applied = on
	for mi in _meshes:
		mi.material_override = _ghost if on else null


func _reset_effects() -> void:
	_nitro_k = 0.0
	_level = 0
	_boost = 0.0
	_wrecked = false
	_out_t = 0.0
	for i in 2:
		_ring_t[i] = -1.0
		if i < _rings.size():
			_rings[i].visible = false
	if _built:
		_trick.visible = true
		_wreck_smoke.emitting = false
		_apply_ghost(_ghost_forced, 0.34)


# ---------------------------------------------------------------- construction

func _build() -> void:
	_trick = Node3D.new()
	_trick.position.y = TRICK_Y
	add_child(_trick)
	_rig = Node3D.new()
	_rig.position.y = -TRICK_Y
	_trick.add_child(_rig)
	_lean = Node3D.new()
	_lean.position.y = PIVOT_Y
	_rig.add_child(_lean)
	if _ghost_shader == null:
		_ghost_shader = Shader.new()
		_ghost_shader.code = GHOST_SHADER
	_ghost = ShaderMaterial.new()
	_ghost.shader = _ghost_shader

	_paint = ShaderMaterial.new()
	_paint.shader = preload("res://assets/cars/car_paint.gdshader")
	_brake_mat = _make_emissive(Color(0.28, 0.005, 0.005), Color(1.0, 0.03, 0.01), 0.5)
	_front_mat = _make_emissive(Color(0.8, 0.85, 0.9), Color(0.8, 0.9, 1.0), 1.8)

	var scene: PackedScene = load(MODEL if is_player else MODEL_LOD1)
	var model := scene.instantiate() as Node3D

	var body := model.get_node("body") as MeshInstance3D
	model.remove_child(body)
	body.owner = null
	body.position = Vector3(0, -PIVOT_Y, 0)
	_lean.add_child(body)
	_apply_materials(body)
	_meshes.append(body)

	_radius = PackedFloat32Array([0.35, 0.35, 0.362, 0.362])
	for n: String in WHEELS:
		var wheel := model.get_node("wheel_" + n) as MeshInstance3D
		var cal := model.get_node("caliper_" + n) as MeshInstance3D
		var pivot := Node3D.new()
		pivot.position = wheel.position
		_rig.add_child(pivot)
		for node: MeshInstance3D in [wheel, cal]:
			model.remove_child(node)
			node.owner = null
			node.position = Vector3.ZERO
			pivot.add_child(node)
			_apply_materials(node)
			_meshes.append(node)
			if not is_player:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_steer_nodes.append(pivot)
		_wheel_nodes.append(wheel)
	model.free()

	_build_shadow()
	_build_flames()
	_build_skids()
	_build_smoke()
	_build_wreck_smoke()
	_build_sparks()
	_build_rings()
	if is_player:
		_build_spots()
	set_headlights(_headlights)


func _apply_materials(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var key: String = src.resource_name if src else "black"
		var mat: Material
		match key:
			"paint": mat = _paint
			"glass": mat = _glass_mat()
			"light_brake": mat = _brake_mat
			"light_front": mat = _front_mat
			_: mat = _shared_mat(key)
		mi.set_surface_override_material(i, mat)


static var _glass: ShaderMaterial

static func _glass_mat() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://assets/cars/car_glass.gdshader")
	return _glass


static func _make_emissive(albedo: Color, emit: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = energy
	return m


static func _shared_mat(key: String) -> StandardMaterial3D:
	if _shared.has(key):
		return _shared[key]
	var m := StandardMaterial3D.new()
	match key:
		"glass":
			m.albedo_color = Color(0.015, 0.022, 0.034, 0.86)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.55
			m.metallic_specular = 0.9
			m.roughness = 0.02
			m.clearcoat_enabled = true
			m.clearcoat = 1.0
			m.clearcoat_roughness = 0.0
		"carbon":
			m.albedo_color = Color(0.018, 0.019, 0.023)
			m.metallic = 0.25
			m.roughness = 0.46
			m.metallic_specular = 0.3
		"black":
			m.albedo_color = Color(0.008, 0.008, 0.009)
			m.roughness = 0.75
			m.metallic_specular = 0.15
		"chrome":
			m.albedo_color = Color(0.72, 0.74, 0.78)
			m.metallic = 1.0
			m.roughness = 0.2
		"rim":
			m.albedo_color = Color(0.66, 0.68, 0.74)
			m.metallic = 0.75
			m.roughness = 0.28
			m.emission_enabled = true
			m.emission = Color(0.30, 0.33, 0.42)
			m.emission_energy_multiplier = 0.07
		"tyre":
			m.albedo_color = Color(0.018, 0.018, 0.019)
			m.roughness = 0.82
			m.metallic_specular = 0.25
		"mesh":
			m.albedo_color = Color(0.34, 0.36, 0.40)
			m.metallic = 0.35
			m.roughness = 0.45
			m.emission_enabled = true
			m.emission = Color(0.20, 0.23, 0.30)
			m.emission_energy_multiplier = 0.22
		"plate":
			# a little self light so the letters stay readable at dusk and at night
			m.albedo_color = Color(0.62, 0.64, 0.62)
			m.roughness = 0.5
			m.emission_enabled = true
			m.emission = Color(0.62, 0.66, 0.70)
			m.emission_energy_multiplier = 0.2
		"caliper":
			m.albedo_color = Color(0.95, 0.52, 0.02)
			m.metallic = 0.3
			m.roughness = 0.3
		"light_rear":
			m = _make_emissive(Color(0.45, 0.005, 0.005), Color(1.0, 0.025, 0.015), 2.4)
		"interior":
			m.albedo_color = Color(0.06, 0.056, 0.058)
			m.roughness = 0.7
		_:
			m.albedo_color = Color(0.01, 0.01, 0.01)
	_shared[key] = m
	return m


static func _soft() -> GradientTexture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.0)])
		_soft_tex = GradientTexture2D.new()
		_soft_tex.gradient = g
		_soft_tex.fill = GradientTexture2D.FILL_RADIAL
		_soft_tex.fill_from = Vector2(0.5, 0.5)
		_soft_tex.fill_to = Vector2(1.0, 0.5)
		_soft_tex.width = 64
		_soft_tex.height = 64
	return _soft_tex


static func _blob() -> ImageTexture:
	if _blob_tex == null:
		# soft rounded rectangle, darkest between the wheels
		var img := Image.create(64, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			for x in 64:
				var px := (x + 0.5) / 64.0 * 2.0 - 1.0
				var py := (y + 0.5) / 128.0 * 2.0 - 1.0
				var d := pow(pow(absf(px), 4.0) + pow(absf(py), 5.0), 0.25)
				var al := (1.0 - smoothstep(0.55, 1.0, d)) * 0.82
				img.set_pixel(x, y, Color(0, 0, 0, al))
		_blob_tex = ImageTexture.create_from_image(img)
	return _blob_tex


func _build_shadow() -> void:
	_shadow = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(2.45, 5.0)
	_shadow.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _blob()
	m.render_priority = -1
	_shadow.material_override = m
	_shadow.position.y = 0.022
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


## Cone along +Z, unit length, radius 1 at the nozzle.
static func _cone() -> ArrayMesh:
	if _flame_mesh:
		return _flame_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [[0.0, 0.8], [0.08, 1.0], [0.22, 0.95], [0.45, 0.70], [0.72, 0.38], [1.0, 0.02]]
	var seg := 10
	for i in rings.size() - 1:
		for k in seg:
			for c: Array in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]:
				var ang: float = TAU * c[1] / seg
				var ring: Array = rings[c[0]]
				st.set_normal(Vector3(cos(ang), sin(ang), 0.25).normalized())
				st.add_vertex(Vector3(cos(ang) * ring[1], sin(ang) * ring[1], ring[0]))
	_flame_mesh = st.commit()
	return _flame_mesh


func _build_flames() -> void:
	if _flame_shader == null:
		_flame_shader = Shader.new()
		_flame_shader.code = FLAME_SHADER
	for i in EXHAUSTS.size():
		var root := Node3D.new()
		root.position = EXHAUSTS[i] - Vector3(0, PIVOT_Y, 0)
		root.visible = false
		_lean.add_child(root)
		# outer glow plus a short white-hot core (rivals only get the outer layer)
		var layers := [[0.115, 1.0, 2.2, Color(0.25, 0.45, 1.0)], [0.062, 0.55, 3.5, Color(0.9, 0.97, 1.0)]]
		for j in (2 if is_player else 1):
			var mi := MeshInstance3D.new()
			mi.mesh = _cone()
			mi.scale = Vector3(layers[j][0], layers[j][0], layers[j][1])
			var sm := ShaderMaterial.new()
			sm.shader = _flame_shader
			sm.set_shader_parameter("energy", layers[j][2])
			sm.set_shader_parameter("core", layers[j][3])
			sm.set_shader_parameter("seed", i * 3.7 + j)
			mi.material_override = sm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		_flames.append(root)
	if is_player:
		_nitro_light = OmniLight3D.new()
		_nitro_light.light_color = Color(0.3, 0.4, 1.0)
		_nitro_light.omni_range = 4.5
		_nitro_light.position = Vector3(0, 0.5 - PIVOT_Y, 2.9)
		_nitro_light.visible = false
		_lean.add_child(_nitro_light)


func _build_skids() -> void:
	_skid_cap = 320 if is_player else 90
	var quad := PlaneMesh.new()
	quad.size = Vector2(1, 1)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = quad
	mm.instance_count = _skid_cap
	mm.visible_instance_count = 0
	_skid = MultiMeshInstance3D.new()
	_skid.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.004, 0.004, 0.005, 0.55)
	_skid.material_override = m
	_skid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skid.custom_aabb = AABB(Vector3(-5000, -500, -5000), Vector3(10000, 1000, 10000))
	_skid.top_level = true
	add_child(_skid)


func _clear_skids() -> void:
	_skid_next = 0
	_skid_used = 0
	_skid_on = false
	if _skid:
		_skid.multimesh.visible_instance_count = 0


func _update_skids(on: bool) -> void:
	if not on:
		_skid_on = false
		return
	var xf := global_transform
	var up := xf.basis.y.normalized()
	var p0: Vector3 = xf * REAR_CONTACT[0] + up * 0.015
	var p1: Vector3 = xf * REAR_CONTACT[1] + up * 0.015
	if not _skid_on:
		_skid_on = true
		_skid_prev[0] = p0
		_skid_prev[1] = p1
		return
	var dist: float = p0.distance_to(_skid_prev[0])
	if dist < SKID_STEP:
		return
	if dist < 8.0:  # a respawn must not draw a stripe across the map
		_add_segment(_skid_prev[0], p0, up)
		_add_segment(_skid_prev[1], p1, up)
	_skid_prev[0] = p0
	_skid_prev[1] = p1


func _add_segment(a: Vector3, b: Vector3, up: Vector3) -> void:
	var along := b - a
	var side := up.cross(along).normalized() * SKID_WIDTH
	_skid.multimesh.set_instance_transform(_skid_next, Transform3D(Basis(side, up, along), (a + b) * 0.5))
	_skid_next = (_skid_next + 1) % _skid_cap
	if _skid_used < _skid_cap:
		_skid_used += 1
		_skid.multimesh.visible_instance_count = _skid_used


func _particle_quad(mat: StandardMaterial3D, size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	q.material = mat
	return q


func _build_smoke() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.particles_anim_h_frames = 1
	mat.particles_anim_v_frames = 1
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft()

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.3
	pm.direction = Vector3(0, 0.5, 1)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0, 0.9, 0)
	pm.damping_min = 0.8
	pm.damping_max = 1.6
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.8
	pm.scale_max = 1.3
	var sc := Curve.new()
	sc.max_value = 3.0
	sc.add_point(Vector2(0.0, 0.45))
	sc.add_point(Vector2(1.0, 2.4))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 1.0])
	g.colors = PackedColorArray([Color(0.55, 0.56, 0.6, 0.0), Color(0.52, 0.53, 0.57, 0.14), Color(0.42, 0.42, 0.45, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt

	var quad := _particle_quad(mat, Vector2(0.95, 0.95))
	var density: float = _density()
	for i in 2:
		var p := GPUParticles3D.new()
		p.amount = maxi(6, int((44 if is_player else 16) * density))
		p.lifetime = 0.9
		p.local_coords = false
		p.fixed_fps = 0  # emit every rendered frame, no clumping at speed
		p.emitting = false
		p.process_material = pm
		p.draw_pass_1 = quad
		p.position = REAR_CONTACT[i] + Vector3(signf(REAR_CONTACT[i].x) * 0.08, 0.24, 0.42)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(Vector3(-12, -3, -12), Vector3(24, 8, 24))
		add_child(p)
		_smoke.append(p)


func _density() -> float:
	var tree := Engine.get_main_loop() as SceneTree
	var q: Node = tree.root.get_node_or_null("Quality") if tree else null
	if q == null:
		return 1.0
	return [0.5, 0.8, 1.0][clampi(q.level, 0, 2)]


func _build_sparks() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(5.0, 2.8, 0.9)
	mat.albedo_texture = _soft()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var q := _particle_quad(mat, Vector2(0.035, 0.22))
	var pm := ParticleProcessMaterial.new()
	pm.particle_flag_align_y = true
	pm.direction = Vector3(0, 0.55, 1)
	pm.spread = 40.0
	pm.initial_velocity_min = 4.0
	pm.initial_velocity_max = 11.0
	pm.gravity = Vector3(0, -16, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	_sparks = GPUParticles3D.new()
	_sparks.amount = maxi(10, int(36 * _density()))
	_sparks.lifetime = 0.45
	_sparks.one_shot = true
	_sparks.explosiveness = 0.85
	_sparks.emitting = false
	_sparks.local_coords = true
	_sparks.process_material = pm
	_sparks.draw_pass_1 = q
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.visibility_aabb = AABB(Vector3(-6, -4, -6), Vector3(12, 8, 12))
	add_child(_sparks)


func _build_wreck_smoke() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft()
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.6, 0.1, 0.8)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.6
	pm.gravity = Vector3(0, 1.4, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var sc := Curve.new()
	sc.max_value = 3.0
	sc.add_point(Vector2(0.0, 0.5))
	sc.add_point(Vector2(1.0, 2.2))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.45, 0.08, 0.8), Color(0.50, 0.18, 0.05, 0.9), Color(0.05, 0.045, 0.05, 0.85), Color(0.11, 0.10, 0.12, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	_wreck_smoke = GPUParticles3D.new()
	_wreck_smoke.amount = maxi(8, int((60 if is_player else 26) * _density()))
	_wreck_smoke.lifetime = 1.0
	_wreck_smoke.local_coords = false
	_wreck_smoke.fixed_fps = 0
	_wreck_smoke.emitting = false
	_wreck_smoke.process_material = pm
	_wreck_smoke.draw_pass_1 = _particle_quad(mat, Vector2(0.9, 0.9))
	_wreck_smoke.position = Vector3(0, 0.75, 0.9)
	_wreck_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wreck_smoke.visibility_aabb = AABB(Vector3(-14, -3, -14), Vector3(28, 10, 28))
	add_child(_wreck_smoke)


func _build_rings() -> void:
	if _ring_shader == null:
		_ring_shader = Shader.new()
		_ring_shader.code = RING_SHADER
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	for i in 2:
		var mi := MeshInstance3D.new()
		mi.mesh = q
		var sm := ShaderMaterial.new()
		sm.shader = _ring_shader
		sm.render_priority = 2
		mi.material_override = sm
		mi.position = Vector3(0, 0.6, 2.45)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		_rig.add_child(mi)
		_rings.append(mi)


func _build_spots() -> void:
	for x: float in [-0.68, 0.68]:
		var s := SpotLight3D.new()
		s.position = Vector3(x, 0.66, -2.15)
		s.rotation.x = -0.07
		s.spot_range = 38.0
		s.spot_angle = 26.0
		s.light_energy = 5.0
		s.light_color = Color(0.85, 0.92, 1.0)
		s.visible = false
		add_child(s)
		_spots.append(s)
