class_name Studio
extends Node3D
## The garage: a dark showroom far away from the track with a glossy floor, a lit turntable,
## soft boxes overhead and side panels. The car stands on the turntable at the origin.

const AT := Vector3(20000, 0, 0)     # far from every track, outside any visibility range

var env: Environment
var table: Node3D

func _ready() -> void:
	position = AT
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.014, 0.022)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.72)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_hdr_threshold = 1.3
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	_floor()
	_lights()

func _mat(col: Color, rough: float, emit := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = 0.25
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	return m

func _mesh(mesh: Mesh, mat: Material, xf: Transform3D, parent: Node3D = self) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _floor() -> void:
	var f := PlaneMesh.new()
	f.size = Vector2(80, 80)
	var fm := ShaderMaterial.new()
	var sh := Shader.new()
	# dark polished concrete with a soft pool of light under the car and fading edges
	sh.code = """
shader_type spatial;
void fragment() {
	vec2 p = (UV - 0.5) * 80.0;
	float d = length(p);
	float pool = exp(-d * d / 60.0);
	float tiles = step(0.985, fract(p.x / 4.0)) + step(0.985, fract(p.y / 4.0));
	vec3 c = vec3(0.06, 0.065, 0.08) + vec3(0.22, 0.23, 0.27) * pool;
	c *= 1.0 - 0.35 * clamp(tiles, 0.0, 1.0) * (1.0 - pool);
	ALBEDO = c * (1.0 - smoothstep(14.0, 34.0, d));
	ROUGHNESS = 0.22;
	METALLIC = 0.3;
	SPECULAR = 0.7;
}
"""
	fm.shader = sh
	_mesh(f, fm, Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)))
	# the turntable: a low disc with a glowing edge
	table = Node3D.new()
	add_child(table)
	var disc := CylinderMesh.new()
	disc.top_radius = 3.3
	disc.bottom_radius = 3.35
	disc.height = 0.06
	disc.radial_segments = 96
	_mesh(disc, _mat(Color(0.05, 0.055, 0.07), 0.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), table)
	var ring := TorusMesh.new()
	ring.inner_radius = 3.3
	ring.outer_radius = 3.4
	ring.ring_segments = 8
	ring.rings = 96
	ring.inner_radius = 3.32
	ring.outer_radius = 3.37
	_mesh(ring, _mat(Color(1, 0.7, 0.1), 0.5, Color(1.0, 0.62, 0.08), 1.4), Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), table)
	# soft contact shadow under the car, so it stands on the floor
	var shadow := PlaneMesh.new()
	shadow.size = Vector2(2.9, 5.6)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.85))
	g.set_color(1, Color(0, 0, 0, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 0.0)
	sm.albedo_texture = gt
	_mesh(shadow, sm, Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0)), table)
	# tall light panels around the back of the room
	for k in 4:
		var a := -2.2 + k * 1.47
		var q := BoxMesh.new()
		q.size = Vector3(0.5, 5.0, 0.06)
		var at := Vector3(sin(a), 0, cos(a)) * 16.0 + Vector3(0, 2.4, 0)
		var col := Color(1.0, 0.78, 0.55) if k % 2 == 0 else Color(0.65, 0.78, 1.0)
		var xf := Transform3D(Basis(Vector3.UP, a), at)
		_mesh(q, _mat(col, 1.0, col, 1.1), xf)

func _lights() -> void:
	var key := SpotLight3D.new()
	key.position = Vector3(0, 6.5, 0)
	key.rotation_degrees = Vector3(-90, 0, 0)
	key.spot_range = 12.0
	key.spot_angle = 42.0
	key.light_energy = 9.0
	key.light_color = Color(0.95, 0.97, 1.0)
	key.shadow_enabled = true
	add_child(key)
	for d: Array in [[Vector3(5.5, 2.2, 4.0), Color(1.0, 0.85, 0.7), 6.0], [Vector3(-5.5, 2.4, -4.0), Color(0.7, 0.8, 1.0), 6.0],
			[Vector3(0, 1.4, -6.5), Color(1, 1, 1), 3.5], [Vector3(-4.5, 1.2, 5.5), Color(1, 1, 1), 3.5], [Vector3(4.5, 1.2, -5.5), Color(1, 1, 1), 3.0]]:
		var o := OmniLight3D.new()
		o.position = d[0]
		o.light_color = d[1]
		o.light_energy = d[2]
		o.omni_range = 11.0
		add_child(o)
