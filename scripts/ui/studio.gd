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
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 4.0
	env.glow_enabled = true
	env.glow_intensity = 0.3
	env.glow_hdr_threshold = 1.5
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.04
	env.adjustment_contrast = 1.05
	_walls()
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

## Brushed dark metal: lighter in the middle, so that the tyres stand out against it.
func _table_mat() -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode specular_disabled;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	float d = length(p.xz);
	float brushed = 0.96 + 0.04 * sin(d * 220.0) * clamp(1.0 - fwidth(d) * 90.0, 0.0, 1.0);
	float aa = fwidth(d) + 0.004;
	float line = 1.0 - smoothstep(0.012, 0.012 + aa, abs(d - 2.95));
	vec3 c = mix(vec3(0.21, 0.225, 0.27), vec3(0.075, 0.082, 0.105), smoothstep(0.4, 3.2, d)) * brushed;
	ALBEDO = c * 0.8;
	EMISSION = c * 0.16 + vec3(1.0, 0.6, 0.12) * line * 0.10;
	ROUGHNESS = 0.8;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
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
render_mode specular_disabled;
void fragment() {
	vec2 p = (UV - 0.5) * 80.0;
	float d = length(p);
	float pool = exp(-d * d / 55.0);
	vec2 g = abs(fract(p / 4.0) - 0.5) * 4.0;
	vec2 w = fwidth(p) + 0.012;
	float joint = max(smoothstep(2.0 - w.x, 2.0, g.x), smoothstep(2.0 - w.y, 2.0, g.y));
	vec3 c = mix(vec3(0.020, 0.023, 0.031), vec3(0.085, 0.092, 0.115), pool);
	c *= 1.0 - 0.45 * joint * exp(-d / 14.0);
	ALBEDO = c * 0.55;
	// long soft streaks of the wall lights on the polished floor, fading towards the camera
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float graze = pow(1.0 - clamp(v.y, 0.0, 1.0), 4.0);
	float ring = smoothstep(4.0, 15.0, d) * (1.0 - smoothstep(15.0, 17.0, d));
	EMISSION = c * 0.35 + vec3(0.16, 0.21, 0.33) * graze * ring * 0.55;
	ROUGHNESS = 0.8;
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
	_mesh(disc, _table_mat(), Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0)), table)
	var ring := TorusMesh.new()
	ring.inner_radius = 3.3
	ring.outer_radius = 3.4
	ring.ring_segments = 8
	ring.rings = 96
	ring.inner_radius = 3.32
	ring.outer_radius = 3.37
	_mesh(ring, _mat(Color(1, 0.7, 0.1), 0.5, Color(1.0, 0.55, 0.05), 0.85), Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), table)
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

## The room: a dark round wall with fine ribs and two calm lines of light. Lit by itself, costs one draw.
func _walls() -> void:
	var c := CylinderMesh.new()
	c.top_radius = 17.0
	c.bottom_radius = 17.0
	c.height = 14.0
	c.cap_bottom = false
	c.cap_top = false
	c.radial_segments = 96
	c.rings = 1
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
varying float h;
void vertex() { h = VERTEX.y + 7.0; }
void fragment() {
	float a = UV.x * 6.28318;
	float ribs = abs(fract(UV.x * 120.0) - 0.5) * 2.0;
	float aa = fwidth(h);
	vec3 c = mix(vec3(0.030, 0.036, 0.055), vec3(0.008, 0.010, 0.016), smoothstep(0.0, 8.0, h));
	c *= 0.72 + 0.28 * smoothstep(0.1, 0.35, ribs);
	float cool = smoothstep(-0.2, 0.6, sin(a * 2.0));
	vec3 tint = mix(vec3(1.0, 0.62, 0.26), vec3(0.45, 0.68, 1.0), cool);
	// wall washed by the line lights
	c += tint * (exp(-abs(h - 4.4) * 1.1) * 0.10 + exp(-h * 1.6) * 0.05);
	float gap = smoothstep(0.02, 0.03, abs(fract(UV.x * 12.0) - 0.5));
	c += tint * (1.0 - smoothstep(0.045, 0.045 + aa, abs(h - 4.4))) * gap * 1.5;
	ALBEDO = c;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	_mesh(c, m, Transform3D(Basis.IDENTITY, Vector3(0, 7.0 - 0.02, 0)))

func _lights() -> void:
	var key := SpotLight3D.new()
	key.position = Vector3(0, 6.5, 0)
	key.rotation_degrees = Vector3(-90, 0, 0)
	key.spot_range = 12.0
	key.spot_angle = 42.0
	key.light_energy = 3.4
	key.light_specular = 0.3
	key.light_color = Color(0.95, 0.97, 1.0)
	key.shadow_enabled = true
	add_child(key)
	for d: Array in [[Vector3(5.5, 2.2, 4.0), Color(1.0, 0.85, 0.7), 6.0], [Vector3(-5.5, 2.4, -4.0), Color(0.7, 0.8, 1.0), 6.0],
			[Vector3(0, 1.4, -6.5), Color(1, 1, 1), 3.5], [Vector3(-4.5, 1.2, 5.5), Color(1, 1, 1), 3.5], [Vector3(4.5, 1.2, -5.5), Color(1, 1, 1), 3.0]]:
		var o := OmniLight3D.new()
		o.position = d[0]
		o.light_color = d[1]
		o.light_energy = d[2] * 0.32
		o.light_specular = 0.3
		o.omni_range = 11.0
		add_child(o)
