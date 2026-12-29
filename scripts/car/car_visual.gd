class_name CarVisual
extends Node3D
## Visual side of a car: model, materials, driver, wheel motion, body lean and effects.
## The caller places this node; sync() animates everything relative to it.
## Tree: self / _trick (rolls and spins about TRICK_Y) / _rig / body lean + four wheels.
## A look is {body, paint: Color, rim: 0..4, stripe: 0..5, wing: 0..2, helmet: Color, police: bool},
## optional stripe_color: Color and helmet_style: 0..5.
## Events (ev_*) are read even when dt is 0; reading the same tick twice is harmless.

const DIR := "res://assets/cars/"
const BODIES := ["poyraz", "yagiz", "doruk", "kivilcim", "karayel", "falkon", "golge", "atmaca", "yildirim", "zirve", "devriye"]
const WHEELS := ["fl", "fr", "rl", "rr"]
const POLICE_PAINT := Color(0.012, 0.035, 0.16)
const RIM_W := 0.30          # nominal size of the after-market wheels in wheels.glb
const RIM_R := 0.355
const ARM_UPPER := 0.27
const ARM_FORE := 0.27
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

const BUBBLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float fade = 1.0;
varying vec3 p;
void vertex() {
	p = VERTEX;
}
void fragment() {
	float rim = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float wave = pow(0.5 + 0.5 * sin(p.y * 22.0 - TIME * 7.0), 6.0);
	float cell = pow(abs(sin(p.x * 14.0 + TIME) * sin(p.z * 14.0 - TIME * 0.7)), 8.0);
	ALBEDO = vec3(0.12, 0.58, 1.0) * 1.15;
	ALPHA = (pow(rim, 3.0) * 0.60 + wave * 0.06 + cell * 0.10) * fade;
}
"""

static var _bubble_shader: Shader
static var _ring_shader: Shader
static var _ghost_shader: Shader
static var _shared: Dictionary = {}
static var _flame_mesh: ArrayMesh
static var _flame_shader: Shader
static var _soft_tex: GradientTexture2D
static var _blob_tex: ImageTexture

var is_player := false
var _paint: ShaderMaterial
var _look := {"body": "falkon", "paint": Color(0.02, 0.3, 1.0), "rim": 0, "stripe": 0, "wing": 0, "helmet": Color(0.85, 0.86, 0.9), "police": false}
var _body_name := ""
var _model_root: Array[Node] = []        # everything that is rebuilt when the body changes
var _wings: Array[MeshInstance3D] = [null, null, null]
var _wheel_mesh: Array[MeshInstance3D] = []
var _stock_wheel: Array[Mesh] = []
var _wheel_size := PackedVector2Array()  # radius, width
var _helmet_mat: ShaderMaterial
var _suit2_mat: StandardMaterial3D
var _seat := Vector3(-0.36, 0.42, 0.2)
var _driver: Node3D
var _helmet: Node3D
var _swheel: Node3D
var _arms: Array = []                    # [upper, fore, glove] per side
var _exhausts: Array[Vector3] = [Vector3(-0.45, 0.37, 2.2), Vector3(0.45, 0.37, 2.2)]
var _rear_contact: Array[Vector3] = [Vector3(-0.82, 0.0, 1.35), Vector3(0.82, 0.0, 1.35)]
var _lamps: Array[Vector3] = [Vector3(-0.68, 0.66, -2.15), Vector3(0.68, 0.66, -2.15)]
var _hood := Vector3(0.0, 0.8, -1.4)
var _tail_z := 2.25
var _siren := false
var _siren_t := 0.0
var _siren_mats: Array[StandardMaterial3D] = []
var _siren_light: OmniLight3D
var _damage := 0.0
var _brake_idle := 0.5          # tail lamps when not braking
var _damage_smoke: GPUParticles3D
var _bubble: MeshInstance3D
var _wave: MeshInstance3D
var _wave_t := -1.0
var _emp_cool := 0.0
var _emp := false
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
var _wear_spark := 0.0
var _land_cool := 0.0
var _out_t := 0.0


## Old entry point: the Falkon in one colour.
func setup(paint: Color, player: bool) -> void:
	setup_car({"body": "falkon", "paint": paint}, player)


func setup_car(look: Dictionary, player: bool) -> void:
	if _built and player != is_player:
		_body_name = ""
	is_player = player
	if not _built:
		_build()
		_built = true
	set_look(look)


## Changes the car live (garage). Missing keys keep their value.
func set_look(look: Dictionary) -> void:
	_look.merge(look, true)
	if not _built:
		return
	var body := String(_look.body)
	if bool(_look.police):
		body = String(_look.get("police_body", "devriye"))
	if not BODIES.has(body):
		body = "falkon"
	if body != _body_name:
		_load_body(body)
	_apply_look()


func set_paint(c: Color) -> void:
	_look.paint = c
	if _paint == null:
		return
	var col: Color = POLICE_PAINT if _body_name == "devriye" or bool(_look.police) else c
	_paint.set_shader_parameter("paint", col)
	_ghost.set_shader_parameter("tint", col.lerp(Color(0.55, 0.75, 1.0), 0.55))
	var lum := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	var second: Color = _look.get("stripe_color", Color(0.02, 0.022, 0.03) if lum > 0.42 else Color(0.88, 0.89, 0.92))
	_paint.set_shader_parameter("paint2", second)


## Police light bar and its flashing light on the road.
func set_siren(on: bool) -> void:
	_siren = on
	if on and _siren_light == null and _built:
		_siren_light = OmniLight3D.new()
		_siren_light.omni_range = 9.0
		_siren_light.omni_attenuation = 1.4
		_siren_light.position = Vector3(0, 1.9, 0.3)
		add_child(_siren_light)
	if _siren_light:
		_siren_light.visible = on
	if not on:
		for m in _siren_mats:
			m.emission_energy_multiplier = 0.15
	set_process(on)


func _process(dt: float) -> void:
	if not _siren:
		set_process(false)
		return
	_siren_t = fmod(_siren_t + dt, 0.72)
	var red := _siren_t < 0.36
	# double flash per side
	var on := fmod(_siren_t, 0.18) < 0.11
	for i in _siren_mats.size():
		var mine := (i == 0) == red
		_siren_mats[i].emission_energy_multiplier = (7.0 if on else 1.2) if mine else 0.1
	if _siren_light:
		_siren_light.light_color = Color(1.0, 0.05, 0.03) if red else Color(0.05, 0.2, 1.0)
		_siren_light.light_energy = 3.2 if on else 0.8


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


## Garage studio reflections on the paint.
func set_studio(on: bool) -> void:
	if _paint:
		_paint.set_shader_parameter("studio", 1.0 if on else 0.0)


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
	if _damage_smoke:
		_damage_smoke.emitting = false
		_bubble.visible = false
		_wave.visible = false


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
	_brake_mat.emission_energy_multiplier = 5.0 if braking else _brake_idle
	_front_mat.emission_energy_multiplier = 5.0 if _headlights else 1.8

	_update_driver(sim, dt)
	_update_states(sim, dt)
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
	if wreck and not _wreck_smoke.emitting:
		_wreck_smoke.emitting = true
	elif not wreck and _wreck_smoke.emitting and _damage <= 0.7:
		_wreck_smoke.emitting = false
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
	_rest_effects()


# ---------------------------------------------------------------- driver, damage and skills

## Values that only some simulations have (hp, shield_t, emp_t, ev_ability).
## Effects that are not running cost nothing: idle particle systems are hidden.
func _rest_effects() -> void:
	for c in get_children():
		if c is GPUParticles3D:
			if c.emitting:
				c.set_meta("until", _time + c.lifetime)
				c.visible = true
			elif c.visible and _time > float(c.get_meta("until", 0.0)):
				c.visible = false


func _sim(sim: CarSim, key: String, fallback: Variant) -> Variant:
	var v: Variant = sim.get(key)
	return fallback if v == null else v


func _update_driver(sim: CarSim, dt: float) -> void:
	if _helmet == null:
		return
	var turn := clampf(sim.steer, -1.0, 1.0)
	var k := 1.0 - exp(-6.0 * dt)
	_helmet.rotation.y = lerpf(_helmet.rotation.y, -turn * 0.28, k)
	_helmet.rotation.z = lerpf(_helmet.rotation.z, -turn * 0.07, k)
	if _swheel:
		_pose_arms(turn)


func _pose_arms(turn: float) -> void:
	var centre := _swheel.position
	var rot := -turn * 1.5
	_swheel.basis = Basis(Vector3.BACK, rot)
	for i in _arms.size():
		var side := -1.0 if i == 0 else 1.0
		var ang := (PI - 0.12 if i == 0 else 0.12) + rot
		var hand := centre + Vector3(cos(ang) * 0.135, sin(ang) * 0.124, 0.012)
		var shoulder := _seat + Vector3(side * 0.20, 0.40, 0.085)
		var to := hand - shoulder
		var d := clampf(to.length(), 0.1, ARM_UPPER + ARM_FORE - 0.005)
		var dir := to.normalized()
		var a := (ARM_UPPER * ARM_UPPER - ARM_FORE * ARM_FORE + d * d) / (2.0 * d)
		var h := sqrt(maxf(ARM_UPPER * ARM_UPPER - a * a, 0.0))
		var pole := Vector3(side * 0.8, -1.0, 0.0)
		pole = (pole - dir * pole.dot(dir)).normalized()
		var elbow := shoulder + dir * a + pole * h
		var seg: Array = _arms[i]
		_bone(seg[0], shoulder, elbow)
		_bone(seg[1], elbow, hand)
		(seg[2] as Node3D).transform = Transform3D(Basis(Vector3.BACK, ang - (0.0 if i == 1 else PI)), hand)


## Stretches a unit segment (along -z) from a to b.
func _bone(n: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var basis := Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)
	n.transform = Transform3D(basis * Basis.from_scale(Vector3(1, 1, d.length())), a)


func _update_states(sim: CarSim, dt: float) -> void:
	var damage := clampf(1.0 - float(_sim(sim, "hp", 1.0)), 0.0, 1.0)
	if absf(damage - _damage) > 0.01 or (damage == 0.0 and _damage != 0.0):
		_damage = damage
		_paint.set_shader_parameter("damage", damage)
	# wear: smoke after the first hard hit, sparks after the second, flames before it gives out
	var smoking := damage > 0.22 and not sim.out and not _showroom
	if _damage_smoke.emitting != smoking:
		_damage_smoke.emitting = smoking
	var burning := damage > 0.7 and not sim.out and not _showroom
	if burning and not _wreck_smoke.emitting:
		_wreck_smoke.emitting = true
	elif not burning and _wreck_smoke.emitting and float(_sim(sim, "wreck_t", 0.0)) <= 0.0:
		_wreck_smoke.emitting = false
	if damage > 0.5 and not sim.out and not _showroom:
		_wear_spark -= dt
		if _wear_spark <= 0.0:
			_wear_spark = 0.5 if damage < 0.7 else 0.22
			_spark_cool = 0.0
			_spark(Vector3(0.85 * signf(sin(_time * 17.0)), 0.4, 1.6 * sin(_time * 5.0)))
	var shield: float = float(_sim(sim, "shield_t", 0.0))
	_bubble.visible = shield > 0.0 and not sim.out
	if _bubble.visible:
		var blink := 1.0 if shield > 1.0 or fmod(_time, 0.2) < 0.12 else 0.25
		(_bubble.material_override as ShaderMaterial).set_shader_parameter("fade", blink)
	_emp = float(_sim(sim, "emp_t", 0.0)) > 0.0
	if _emp:
		_emp_cool -= dt
		if _emp_cool <= 0.0:
			_emp_cool = 0.11
			_spark_cool = 0.0
			_spark(Vector3(sin(_time * 37.0) * 0.95, 0.45 + 0.4 * absf(sin(_time * 23.0)), sin(_time * 13.0) * 1.9))
		var on := sin(_time * 53.0) + sin(_time * 31.0) > 0.4
		_brake_mat.emission_energy_multiplier = 3.0 if on else 0.02
		_front_mat.emission_energy_multiplier = 3.0 if on else 0.02
	if _wave_t >= 0.0:
		_wave_t += dt / 0.55
		if _wave_t >= 1.0:
			_wave_t = -1.0
			_wave.visible = false
		else:
			var e := 1.0 - (1.0 - _wave_t) * (1.0 - _wave_t)
			_wave.scale = Vector3.ONE * lerpf(2.0, 22.0, e)
			(_wave.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0 - _wave_t)


# ---------------------------------------------------------------- events and states

## One-tick flags and level changes. Safe to run more than once for the same tick.
func _events(sim: CarSim) -> void:
	if sim.out:
		return
	var level := sim.nitro_level
	if String(_sim(sim, "ev_ability", "")) == "sok" and (_wave_t < 0.0 or _wave_t > 0.5):
		_wave_t = 0.0
		_wave.visible = true
		(_wave.material_override as ShaderMaterial).set_shader_parameter("fade", 1.0)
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
		_rings[i].position.z = _tail_z + 0.2 + e * 0.9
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


## Shows every effect once behind the loading screen, so the phone prepares them before the race starts.
func warm_up(on: bool) -> void:
	if not _built:
		return
	for f in _flames:
		f.visible = on
	for p: GPUParticles3D in _smoke + [_sparks, _wreck_smoke, _damage_smoke]:
		p.visible = on
		p.emitting = on
	for r in _rings:
		r.visible = on
	_bubble.visible = on
	_wave.visible = on
	if _nitro_light:
		_nitro_light.visible = on
	if not on:
		_reset_effects()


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
	_helmet_mat = ShaderMaterial.new()
	_helmet_mat.shader = preload("res://assets/cars/helmet.gdshader")
	_suit2_mat = StandardMaterial3D.new()
	_suit2_mat.roughness = 0.6
	for c: Color in [Color(1.0, 0.04, 0.02), Color(0.04, 0.2, 1.0)]:
		_siren_mats.append(_make_emissive(c.darkened(0.45), c, 0.15))

	_build_shadow()
	_build_flames()
	_build_skids()
	_build_smoke()
	_build_wreck_smoke()
	_build_damage_smoke()
	_build_sparks()
	_build_rings()
	_build_bubble()
	if is_player:
		_build_spots()
	set_headlights(_headlights)
	set_process(false)


func _mesh_child(model: Node, n: String) -> MeshInstance3D:
	var mi := model.get_node_or_null(n) as MeshInstance3D
	if mi:
		model.remove_child(mi)
		mi.owner = null
		mi.position = Vector3.ZERO
	return mi


func _adopt(mi: MeshInstance3D, parent: Node3D, shadow: bool) -> void:
	parent.add_child(mi)
	_model_root.append(mi)
	_meshes.append(mi)
	_apply_materials(mi)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _point(model: Node, n: String, fallback: Vector3) -> Vector3:
	var p := model.get_node_or_null(n) as Node3D
	return p.position if p else fallback


## Roof light bar for a police car on an ordinary body (the patrol body has its own).
func _light_bar(low: Node3D, box: AABB) -> void:
	var bar := Node3D.new()
	bar.position = Vector3(0.0, box.end.y + 0.07, box.get_center().z + box.size.z * 0.06)
	low.add_child(bar)
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.25, 0.08, 0.3)
	base.mesh = bm
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	base.material_override = dark
	bar.add_child(base)
	for i in 2:
		var lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.52, 0.13, 0.26)
		lamp.mesh = lm
		lamp.material_override = _siren_mats[i]
		lamp.position = Vector3(-0.3 if i == 0 else 0.3, 0.1, 0.0)
		bar.add_child(lamp)

func _load_body(body_name: String) -> void:
	for n in _model_root:
		n.get_parent().remove_child(n)
		n.queue_free()
	_model_root.clear()
	_meshes.clear()
	_steer_nodes.clear()
	_wheel_nodes.clear()
	_wheel_mesh.clear()
	_stock_wheel.clear()
	_wheel_size.clear()
	_arms.clear()
	_swheel = null
	_ghost_applied = false
	_body_name = body_name
	_radius = PackedFloat32Array()

	var suffix := "" if is_player else "_lod1"
	var model := (load(DIR + body_name + suffix + ".glb") as PackedScene).instantiate() as Node3D
	var low := Node3D.new()      # body parts hang below the lean pivot
	low.position.y = -PIVOT_Y
	_lean.add_child(low)
	_model_root.append(low)
	var body := _mesh_child(model, "body")
	_adopt(body, low, true)
	var box := body.mesh.get_aabb()
	for i in 3:
		_wings[i] = _mesh_child(model, "wing%d" % i)
		if _wings[i]:
			_adopt(_wings[i], low, true)

	for i in 4:
		var n: String = WHEELS[i]
		var at := _point(model, "wheel_" + n, Vector3.ZERO)
		var wheel := _mesh_child(model, "wheel_" + n)
		var cal := _mesh_child(model, "caliper_" + n)
		var pivot := Node3D.new()
		pivot.position = at
		_rig.add_child(pivot)
		_model_root.append(pivot)
		var spin := Node3D.new()
		pivot.add_child(spin)
		_adopt(wheel, spin, is_player)
		_adopt(cal, pivot, is_player)
		_steer_nodes.append(pivot)
		_wheel_nodes.append(spin)
		_wheel_mesh.append(wheel)
		_stock_wheel.append(wheel.mesh)
		var size := wheel.mesh.get_aabb().size
		_radius.append(at.y)
		_wheel_size.append(Vector2(at.y, size.x))
		if i >= 2:
			_rear_contact[i - 2] = Vector3(at.x, 0.0, at.z)

	_brake_idle = 1.6 if body_name == "falkon" and is_player else 0.5
	_brake_mat.emission_energy_multiplier = _brake_idle
	_seat = _point(model, "seat", Vector3(-0.36, 0.42, 0.2))
	_exhausts = [_point(model, "ex_0", Vector3(-0.4, 0.37, 2.2)), _point(model, "ex_1", Vector3(0.4, 0.37, 2.2))]
	_lamps = [_point(model, "lamp_l", Vector3(-0.65, 0.66, -2.15)), _point(model, "lamp_r", Vector3(0.65, 0.66, -2.15))]
	_hood = _point(model, "hood", Vector3(0.0, 0.8, -1.4))
	_tail_z = box.end.z
	if bool(_look.police) and body_name != "devriye":
		_light_bar(low, box)
	model.free()
	_build_driver(low, suffix)

	# move the effects to where this car has them
	for i in _flames.size():
		_flames[i].position = _exhausts[i] - Vector3(0, PIVOT_Y, 0)
	for i in _smoke.size():
		_smoke[i].position = _rear_contact[i] + Vector3(signf(_rear_contact[i].x) * 0.08, 0.24, 0.42)
	for i in _spots.size():
		_spots[i].position = _lamps[i]
	if _nitro_light:
		_nitro_light.position = Vector3(0, 0.5 - PIVOT_Y, _tail_z + 0.6)
	for r in _rings:
		r.position = Vector3(0, 0.6, _tail_z + 0.2)
	_damage_smoke.position = _hood
	(_shadow.mesh as PlaneMesh).size = Vector2(box.size.x + 0.35, box.size.z + 0.45)


func _build_driver(parent: Node3D, suffix: String) -> void:
	var model := (load(DIR + "driver" + suffix + ".glb") as PackedScene).instantiate() as Node3D
	_driver = Node3D.new()
	parent.add_child(_driver)
	_model_root.append(_driver)
	var torso := _mesh_child(model, "torso")
	_adopt(torso, _driver, false)
	torso.position = _seat
	var helmet := _mesh_child(model, "helmet")
	var head := _point(model, "helmet", Vector3(0, 0.61, 0.115))
	_helmet = helmet
	_adopt(helmet, _driver, false)
	helmet.position = _seat + (head if head != Vector3.ZERO else Vector3(0, 0.61, 0.115))
	var upper := _mesh_child(model, "upper")
	if upper:
		var fore := _mesh_child(model, "fore")
		var glove := _mesh_child(model, "glove")
		var wheel := _mesh_child(model, "swheel")
		for side in 2:
			var parts: Array = []
			for src: MeshInstance3D in [upper, fore, glove]:
				var mi := MeshInstance3D.new()
				mi.mesh = src.mesh
				_adopt(mi, _driver, false)
				parts.append(mi)
			_arms.append(parts)
		_adopt(wheel, _driver, false)
		wheel.position = _seat + Vector3(0, 0.29, -0.42)
		_swheel = wheel
		for src: MeshInstance3D in [upper, fore, glove]:
			src.queue_free()
		_pose_arms(0.0)
	model.free()


func _apply_look() -> void:
	set_paint(_look.paint)
	_paint.set_shader_parameter("stripe", 0 if _body_name == "devriye" or bool(_look.police) else clampi(int(_look.stripe), 0, 5))
	_paint.set_shader_parameter("damage", _damage)
	var helmet: Color = _look.helmet
	var accent := Color(0.75, 0.05, 0.04) if helmet.s < 0.35 or helmet.h > 0.12 and helmet.h < 0.9 else Color(0.92, 0.93, 0.95)
	_helmet_mat.set_shader_parameter("base", helmet)
	_helmet_mat.set_shader_parameter("accent", accent)
	_helmet_mat.set_shader_parameter("style", int(_look.get("helmet_style", 0)))
	_suit2_mat.albedo_color = helmet
	# wing choice; cars without a stock wing have no wing0
	var wing := clampi(int(_look.wing), 0, 2)
	for i in 3:
		if _wings[i]:
			_wings[i].visible = i == wing
	# wheels
	var rim := clampi(int(_look.rim), 0, 4)
	var options: Node = null
	if rim > 0:
		options = (load(DIR + ("wheels" if is_player else "wheels_lod1") + ".glb") as PackedScene).instantiate()
	for i in _wheel_mesh.size():
		var wm := _wheel_mesh[i]
		for s in wm.get_surface_override_material_count():
			wm.set_surface_override_material(s, null)
		if rim == 0:
			wm.mesh = _stock_wheel[i]
			wm.transform = Transform3D.IDENTITY
		else:
			wm.mesh = (options.get_node("r%d" % rim) as MeshInstance3D).mesh
			var size := _wheel_size[i]
			var basis := Basis.from_scale(Vector3(size.y / RIM_W, size.x / RIM_R, size.x / RIM_R))
			wm.transform = Transform3D(Basis(Vector3.UP, PI) * basis if i % 2 == 0 else basis, Vector3.ZERO)
		_apply_materials(wm)
	if options:
		options.free()
	set_headlights(_headlights)


func _apply_materials(mi: MeshInstance3D) -> void:
	for i in mi.mesh.get_surface_count():
		var src := mi.mesh.surface_get_material(i)
		var key: String = src.resource_name if src else "black"
		var mat: Material
		match key:
			"paint": mat = _paint
			"glass_dark": mat = _dark_glass_mat()
			"helmet": mat = _helmet_mat
			"suit2": mat = _suit2_mat
			"siren_red": mat = _siren_mats[0]
			"siren_blue": mat = _siren_mats[1]
			"glass": mat = _glass_mat()
			"baked": mat = MeshBaker.material()      # already merged (stock wheels)
			"light_brake": mat = _brake_mat
			"light_front": mat = _front_mat
			_: mat = CarHd.material(key) if key.begins_with("hd_") else _shared_mat(key)
		mi.set_surface_override_material(i, mat)
	MeshBaker.bake(mi, [_suit2_mat, _brake_mat, _front_mat] + _siren_mats)


static var _glass: ShaderMaterial
static var _dark_glass: ShaderMaterial

static func _dark_glass_mat() -> ShaderMaterial:
	if _dark_glass == null:
		_dark_glass = ShaderMaterial.new()
		_dark_glass.shader = preload("res://assets/cars/car_glass_dark.gdshader")
	return _dark_glass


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
			m = _make_emissive(Color(0.30, 0.0, 0.004), Color(1.0, 0.0, 0.01), 0.75)
		"livery":
			m.albedo_color = Color(0.78, 0.80, 0.83)
			m.metallic = 0.3
			m.roughness = 0.25
			m.emission_enabled = true
			m.emission = Color(0.55, 0.58, 0.68)
			m.emission_energy_multiplier = 0.10
		"rim_dark":
			m.albedo_color = Color(0.27, 0.285, 0.325)
			m.metallic = 0.55
			m.roughness = 0.30
			m.emission_enabled = true
			m.emission = Color(0.12, 0.13, 0.165)
			m.emission_energy_multiplier = 0.18
		"rim_gold":
			m.albedo_color = Color(0.72, 0.50, 0.17)
			m.metallic = 0.85
			m.roughness = 0.28
			m.emission_enabled = true
			m.emission = Color(0.35, 0.22, 0.05)
			m.emission_energy_multiplier = 0.12
		"rim_white":
			m.albedo_color = Color(0.80, 0.82, 0.85)
			m.metallic = 0.25
			m.roughness = 0.35
		"accent":
			m.albedo_color = Color(0.82, 0.04, 0.03)
			m.metallic = 0.3
			m.roughness = 0.3
			m.emission_enabled = true
			m.emission = Color(0.5, 0.02, 0.01)
			m.emission_energy_multiplier = 0.25
		"glow":
			m = _make_emissive(Color(0.1, 0.5, 0.6), Color(0.15, 0.85, 1.0), 2.6)
		"light_amber":
			m = _make_emissive(Color(0.7, 0.3, 0.02), Color(1.0, 0.45, 0.02), 0.8)
		"suit":
			m.albedo_color = Color(0.15, 0.17, 0.23)
			m.emission_enabled = true
			m.emission = Color(0.15, 0.17, 0.25)
			m.emission_energy_multiplier = 0.12
			m.roughness = 0.75
		"visor":
			m.albedo_color = Color(0.02, 0.03, 0.05)
			m.metallic = 0.9
			m.metallic_specular = 0.9
			m.roughness = 0.06
		"glove":
			m.albedo_color = Color(0.015, 0.015, 0.018)
			m.roughness = 0.55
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
	for i in _exhausts.size():
		var root := Node3D.new()
		root.position = _exhausts[i] - Vector3(0, PIVOT_Y, 0)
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
	var p0: Vector3 = xf * _rear_contact[0] + up * 0.015
	var p1: Vector3 = xf * _rear_contact[1] + up * 0.015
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
		p.position = _rear_contact[i] + Vector3(signf(_rear_contact[i].x) * 0.08, 0.24, 0.42)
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


func _build_damage_smoke() -> void:
	_damage_smoke = _wreck_smoke.duplicate() as GPUParticles3D
	var pm := (_wreck_smoke.process_material as ParticleProcessMaterial).duplicate() as ParticleProcessMaterial
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	g.colors = PackedColorArray([Color(0.3, 0.3, 0.32, 0.0), Color(0.22, 0.22, 0.24, 0.45), Color(0.3, 0.3, 0.33, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	pm.emission_box_extents = Vector3(0.3, 0.05, 0.3)
	_damage_smoke.process_material = pm
	_damage_smoke.amount = maxi(8, int((30 if is_player else 14) * _density()))
	_damage_smoke.lifetime = 1.1
	_damage_smoke.emitting = false
	add_child(_damage_smoke)


func _build_bubble() -> void:
	if _bubble_shader == null:
		_bubble_shader = Shader.new()
		_bubble_shader.code = BUBBLE_SHADER
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_bubble = MeshInstance3D.new()
	_bubble.mesh = sphere
	_bubble.scale = Vector3(1.55, 1.25, 2.9)
	_bubble.position = Vector3(0, 0.45, 0)
	var sm := ShaderMaterial.new()
	sm.shader = _bubble_shader
	_bubble.material_override = sm
	_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bubble.visible = false
	_rig.add_child(_bubble)
	# shock wave skill: a ring racing out over the road
	_wave = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1, 1)
	_wave.mesh = q
	var wm := ShaderMaterial.new()
	wm.shader = _ring_shader
	wm.set_shader_parameter("color", Color(0.3, 0.75, 1.0))
	wm.set_shader_parameter("thickness", 0.09)
	_wave.material_override = wm
	_wave.position.y = 0.45
	_wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wave.visible = false
	add_child(_wave)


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
