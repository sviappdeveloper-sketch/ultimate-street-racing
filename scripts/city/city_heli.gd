class_name CityHeli
extends Node3D
## Police helicopter over a chase: circles above the player with a searchlight.
## It is built from simple shapes at run time, so it needs no model file.

const HEIGHT := 21.0
const RADIUS := 16.0
const LEAD := 72.0       # flies ahead of the car, so the driver sees it

var _rotor: Node3D
var _tail_rotor: Node3D
var _light: SpotLight3D
var _beacon: OmniLight3D
var _beacon_mats: Array[StandardMaterial3D] = []
var _angle := 0.0
var _t := 0.0
var _fwd := Vector3.FORWARD
var active := false
var sees := false

func _ready() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.05, 0.08, 0.22)
	body_mat.metallic = 0.4
	body_mat.roughness = 0.35
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.92, 0.95)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.04, 0.04, 0.05)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.25, 0.45, 0.6)
	glass.metallic = 0.6
	glass.roughness = 0.1
	var cabin := _part(_capsule(1.3, 5.2), body_mat, Vector3(0, 0, 0), Vector3(PI * 0.5, 0, 0))
	cabin.scale = Vector3(1.0, 1.0, 0.85)
	_part(_capsule(1.0, 2.0), glass, Vector3(0, 0.25, -1.9), Vector3(PI * 0.5, 0, 0))
	_part(_box(Vector3(0.45, 0.45, 5.4)), body_mat, Vector3(0, 0.35, 4.6), Vector3.ZERO)
	_part(_box(Vector3(0.12, 1.4, 0.9)), white, Vector3(0, 0.95, 7.1), Vector3.ZERO)
	_part(_box(Vector3(2.3, 0.1, 0.12)), white, Vector3(0, -0.2, 0.0), Vector3.ZERO)
	for x: float in [-1.0, 1.0]:
		_part(_box(Vector3(0.1, 0.1, 3.6)), dark, Vector3(x, -1.55, 0.0), Vector3.ZERO)
		_part(_box(Vector3(0.08, 0.6, 0.08)), dark, Vector3(x, -1.25, -0.9), Vector3.ZERO)
		_part(_box(Vector3(0.08, 0.6, 0.08)), dark, Vector3(x, -1.25, 0.9), Vector3.ZERO)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.45, 0)
	add_child(_rotor)
	for k in 2:
		var b := MeshInstance3D.new()
		b.mesh = _box(Vector3(11.0, 0.05, 0.32))
		b.material_override = dark
		b.rotation.y = k * PI * 0.5
		_rotor.add_child(b)
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.18, 0.95, 7.2)
	add_child(_tail_rotor)
	var tb := MeshInstance3D.new()
	tb.mesh = _box(Vector3(0.04, 2.0, 0.18))
	tb.material_override = dark
	_tail_rotor.add_child(tb)
	for c: Color in [Color(1.0, 0.05, 0.03), Color(0.05, 0.25, 1.0)]:
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 0.2
		_beacon_mats.append(m)
	_part(_box(Vector3(0.25, 0.15, 0.25)), _beacon_mats[0], Vector3(-0.35, 1.25, -0.6), Vector3.ZERO)
	_part(_box(Vector3(0.25, 0.15, 0.25)), _beacon_mats[1], Vector3(0.35, 1.25, -0.6), Vector3.ZERO)
	_light = SpotLight3D.new()
	_light.position = Vector3(0, -1.4, -1.6)
	_light.spot_range = 120.0
	_light.spot_angle = 15.0
	_light.spot_attenuation = 0.6
	_light.light_energy = 9.0
	_light.light_color = Color(0.95, 0.97, 1.0)
	_light.shadow_enabled = false
	add_child(_light)
	_beacon = OmniLight3D.new()
	_beacon.omni_range = 14.0
	_beacon.light_energy = 2.0
	add_child(_beacon)
	visible = false

func _part(mesh: Mesh, mat: Material, at: Vector3, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 4
	return c

## Fly in from the edge of view the first time.
func arrive(target: Vector3) -> void:
	active = true
	visible = true
	_angle = randf() * TAU
	global_position = target + Vector3(cos(_angle) * 260.0, HEIGHT + 30.0, sin(_angle) * 260.0)

func leave() -> void:
	active = false
	sees = false

func follow(target: Vector3, target_vel: Vector3, dt: float) -> void:
	_t += dt
	if not visible:
		return
	if not active:
		# flies off and disappears
		global_position += Vector3(0, 6.0, -40.0) * dt
		if _t > 0.0 and global_position.y > target.y + 160.0:
			visible = false
		global_position.y += 12.0 * dt
		return
	_angle += dt * 0.5
	var flat := Vector3(target_vel.x, 0.0, target_vel.z)
	if flat.length() > 4.0:
		_fwd = _fwd.lerp(flat.normalized(), 1.0 - exp(-dt * 0.8)).normalized()
	var want := target + _fwd * LEAD + Vector3(cos(_angle) * RADIUS, HEIGHT, sin(_angle) * RADIUS * 0.5)
	global_position = global_position.lerp(want, 1.0 - exp(-dt * 0.9))
	var to := target - global_position
	var yaw := atan2(-to.x, -to.z)
	rotation = Vector3(-0.12, lerp_angle(rotation.y, yaw, 1.0 - exp(-dt * 2.0)), sin(_t * 0.7) * 0.06)
	_light.look_at(target, Vector3.UP)
	_light.visible = sees
	_rotor.rotation.y += dt * 28.0
	_tail_rotor.rotation.x += dt * 40.0
	var red := fmod(_t, 0.8) < 0.4
	_beacon_mats[0].emission_energy_multiplier = 6.0 if red else 0.2
	_beacon_mats[1].emission_energy_multiplier = 0.2 if red else 6.0
	_beacon.light_color = Color(1.0, 0.1, 0.05) if red else Color(0.1, 0.3, 1.0)
