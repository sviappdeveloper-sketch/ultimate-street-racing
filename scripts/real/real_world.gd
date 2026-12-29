class_name RealWorld
extends TrackWorld
## Daylight motorway with the photo-like look: scanned asphalt and grass, median barrier, guard rail, sign gantries,
## trees built from leaf cards, a photographed sky that also mirrors in the paint.
## Themes: gercek_sehir (İstanbul, apartments), gercek_orman (forest, no buildings), gercek_kir (open country, no buildings).

const DIR := "res://assets/real/"
const CELL := 12.0              # terrain grid
const TREE_CHUNK := 90.0
const LEFT := -9.4              # inner edge of our carriageway
const RIGHT := 9.9
const EDGE := 10.9              # where the verge starts
const SUN_YAW := 3.12

const LOOKS := {
	"gercek_sehir": {"city": true, "median": 2.0, "dry": 0.22, "tint": Vector3(0.92, 0.98, 0.90), "amp": 9.0, "rise": 0.10, "trees": {"cinar": 3, "mese": 3, "genc": 4, "cam": 1}, "density": 0.17,
		"hill": Vector3(0.13, 0.16, 0.09), "town": 0.62, "far_h": 120.0, "signs": [0, 1], "haze": Color(0.74, 0.77, 0.82), "leaf": Vector3(1.0, 1.0, 1.0), "sun": Color(1.0, 0.90, 0.76)},
	"gercek_orman": {"city": false, "median": 5.0, "dry": 0.02, "tint": Vector3(0.78, 0.95, 0.76), "amp": 34.0, "rise": 0.24, "trees": {"cam": 6, "cam2": 5, "mese": 2, "cinar": 1}, "density": 0.95,
		"hill": Vector3(0.055, 0.095, 0.05), "town": 0.0, "far_h": 330.0, "signs": [2, 3], "haze": Color(0.70, 0.77, 0.83), "leaf": Vector3(0.92, 1.0, 0.92), "sun": Color(1.0, 0.94, 0.84)},
	"gercek_kir": {"city": false, "median": 5.0, "dry": 0.62, "tint": Vector3(1.05, 0.98, 0.80), "amp": 18.0, "rise": 0.09, "trees": {"cinar": 2, "mese": 5, "genc": 3}, "density": 0.13,
		"hill": Vector3(0.22, 0.20, 0.10), "town": 0.0, "far_h": 230.0, "signs": [4, 5], "haze": Color(0.80, 0.80, 0.78), "leaf": Vector3(1.05, 1.0, 0.85), "sun": Color(1.0, 0.89, 0.72)},
}

var look := {}
var _env_tex: Texture2D
var _rng := RandomNumberGenerator.new()
var _opp0 := -13.2              # our side and far side of the other carriageway
var _opp1 := -32.0
var _gw := 0
var _gh := 0
var _g0 := Vector2.ZERO
var _height := PackedFloat32Array()
var _side := PackedFloat32Array()   # signed distance beyond the verge edge, + outside our side
var _tree_meshes := {}
var _oncoming: Array = []        # [TrafficVisual, start, speed, lateral]
var _clock := 0.0
var _ranged: Array = []          # [node, metres] visibility that follows the quality setting
var _car_heading := 0.0


func build(t: TrackData) -> void:
	var t0 := Time.get_ticks_msec()
	track = t
	theme = {"id": "real", "zones": {}}
	look = LOOKS.get(t.theme, LOOKS.gercek_sehir)
	_rng.seed = hash(t.id)
	_noise.seed = 11
	_noise.frequency = 1.0
	_noise.fractal_octaves = 3
	_opp0 = LEFT - 0.9 - look.median - 0.9
	_opp1 = _opp0 - 18.8
	_nchunk = int(ceil(t.length / 145.0))
	_prepare()
	_make_materials()
	_make_environment()
	_make_ground()
	_build_road()
	_build_edges()
	_build_far()
	if look.city:
		_build_blocks()
	_plant()
	_build_posts()
	_build_gantries()
	_build_oncoming()
	for q: Array in GuideRail.join(GuideRail.bends(t, 330.0, 0.40)):
		GuideRail.along(self, t, q[0], q[1], q[2], (0.95 if q[0] > 0.0 else 0.65), false)
	_extras = Extras.new()
	add_child(_extras)
	_extras.setup(self)
	stunts = Stunts.new()
	add_child(stunts)
	stunts.build(self)
	_env_tex = load(DIR + "env.webp")
	build_ms = Time.get_ticks_msec() - t0

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("car_env_mix", 0.0)

func _enter_tree() -> void:
	super()
	RenderingServer.global_shader_parameter_set("car_env_tex", _env_tex)
	RenderingServer.global_shader_parameter_set("car_env_mix", 1.0)

## Always a clear afternoon.
func set_conditions(_w: String, _t: String) -> void:
	weather = "acik"
	tod = "gunduz"

func _process(dt: float) -> void:
	_clock += dt
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# the mirrored panorama turns with the road, so the lane lines stay where they belong
	var f := -cam.global_basis.z
	_car_heading = atan2(f.x, -f.z)
	RenderingServer.global_shader_parameter_set("car_env_shift", Vector3(_car_heading, 0, 0))
	var here := cam.global_position
	for q: Array in _oncoming:
		var v: TrafficVisual = q[0]
		var s: float = track.wrap_s(q[1] - q[2] * _clock)
		var fr := track.frame(s, q[3])
		v.visible = fr.origin.distance_squared_to(here) < 200000.0
		if v.visible:
			v.global_transform = Transform3D(fr.basis.rotated(fr.basis.y, PI), fr.origin)
			v.roll(q[2] * dt)

func _apply_quality() -> void:
	var q := Quality
	if q == null or env == null:
		return
	var l: int = q.level
	env.glow_enabled = l > 0
	sun.shadow_enabled = l > 0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if l < 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = [40.0, 75.0, 170.0][l]
	var k: float = [0.55, 0.8, 1.0][l]
	for r: Array in _ranged:
		var n: GeometryInstance3D = r[0]
		if r[2]:
			n.visible = l > 0
		n.visibility_range_end = r[1] * k

# ---------------------------------------------------------------- materials, light

func _mat(shader: String, tex := {}, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/real/%s.gdshader" % shader)
	for k: String in tex:
		m.set_shader_parameter(k, load(DIR + str(tex[k])))
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m

func _make_materials() -> void:
	mats.prop = _shader("vcolor")          # jump ramps, bottles and police props of the game
	mats.steel = _mat("prop")
	mats.road = _mat("road", {"road_d": "road_d.webp", "road_n": "road_n.webp", "road_m": "road_m.webp"})
	mats.road2 = _mat("road", {"road_d": "road_d.webp", "road_n": "road_n.webp", "road_m": "road_m.webp"})
	mats.ground = _mat("ground", {"grass": "grass_d.webp", "dry": "dry_d.webp", "mask": "road_m.webp", "stone": "road_d.webp"}, {"dryness": look.dry, "tint": look.tint})
	mats.concrete = _mat("tex", {"tex": "concrete_d.webp"})
	mats.roof = _mat("tex", {"tex": "roof_d.webp"})
	mats.bark = _mat("tex", {"tex": "bark.webp"})
	mats.sign = _mat("tex", {"tex": "signs.webp"}, {"rough": 0.45, "glow": 0.10})
	mats.facade = _mat("facade", {"tex": "facade.webp"})
	mats.fence = _mat("fence")
	mats.leaf_genis = _mat("leaf", {"tex": "leaf_genis.webp"}, {"tint": look.leaf})
	mats.leaf_koyu = _mat("leaf", {"tex": "leaf_koyu.webp"}, {"tint": look.leaf})
	mats.leaf_cam = _mat("leaf", {"tex": "leaf_cam.webp"}, {"tint": look.leaf, "cut": 0.3, "px": 512.0})
	mats.tuft = _mat("leaf", {"tex": "tuft.webp"}, {"sway": 0.25, "cut": 0.35, "tint": look.tint * (Vector3(1.0, 1.0, 1.0) if look.dry < 0.4 else Vector3(1.35, 1.05, 0.75))})
	mats.sky = _mat("sky", {"sky_tex": "sky.webp"}, {"yaw": SUN_YAW, "haze": Vector3(look.haze.r, look.haze.g, look.haze.b) * 1.05})
	mats.far = _mat("far", {}, {"hill": look.hill, "haze": Vector3(look.haze.r, look.haze.g, look.haze.b)})

func _make_environment() -> void:
	var sky := Sky.new()
	sky.sky_material = mats.sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00062
	env.fog_light_color = look.haze
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.12
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.3
	env.glow_intensity = 0.35
	env.glow_bloom = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	add_child(sun)
	var az := deg_to_rad(34.2) - SUN_YAW
	var dir := Vector3(sin(az) * cos(0.66), sin(0.66), -cos(az) * cos(0.66))      # a little lower than in the photo: longer shadows
	sun.basis = Basis.looking_at(-dir, Vector3.UP)
	sun.light_color = look.sun
	sun.light_energy = 1.9
	sun.shadow_enabled = true
	sun.shadow_blur = 1.0
	sun.shadow_opacity = 0.92
	sun.light_specular = 0.8
	sun.light_angular_distance = 0.6
	sun.directional_shadow_split_1 = 0.16
	sun.directional_shadow_fade_start = 0.75
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill = DirectionalLight3D.new()
	fill.visible = false
	add_child(fill)

# ---------------------------------------------------------------- mesh helper

class Strip:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var tg := PackedFloat32Array()
	var ix := PackedInt32Array()

	func vert(p: Vector3, nn: Vector3, uv: Vector2, col := Color.WHITE, uv2 := Vector2.ZERO, t := Vector3.RIGHT) -> void:
		v.push_back(p)
		n.push_back(nn)
		u.push_back(uv)
		c.push_back(col)
		u2.push_back(uv2)
		tg.push_back(t.x)
		tg.push_back(t.y)
		tg.push_back(t.z)
		tg.push_back(1.0)

	## Joins the last `rows` rows of `w` vertices; up = seen from above when lateral grows with the index.
	func grid(first: int, rows: int, w: int) -> void:
		for r in rows - 1:
			for k in w - 1:
				var a := first + r * w + k
				ix.append_array(PackedInt32Array([a, a + w, a + 1, a + 1, a + w, a + w + 1]))

	func mesh(m: Material) -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_TEX_UV2] = u2
		a[Mesh.ARRAY_TANGENT] = tg
		a[Mesh.ARRAY_INDEX] = ix
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(0, m)
		return out

func _ids(ch: int, step: int) -> Array:
	var per := int(ceil(track.count / float(_nchunk)))
	per -= per % 6
	per = maxi(per, 6)
	var a := ch * per
	var b := mini(a + per, track.count) if ch < _nchunk - 1 else track.count
	var out := []
	var i := a
	while i < b:
		out.append(i)
		i += step
	out.append(b)
	return out

func _flat(i: int) -> Vector3:
	var r := track.right[i % track.count]
	return Vector3(r.x, 0, r.z).normalized()

# ---------------------------------------------------------------- terrain

func _natural(x: float, z: float) -> float:
	var n1 := _noise.get_noise_2d(x * 0.0036, z * 0.0036)
	var n2 := _noise.get_noise_2d(x * 0.013 + 50.0, z * 0.013)
	return n1 * look.amp * 1.6 + n2 * look.amp * 0.35

## Height of the land e metres beyond the verge edge of sample i.
func _land_at(i: int, e: float, right_side: bool, x: float, z: float) -> float:
	var y := track.pos[i].y
	var lift: float = clampf((e - 12.0) * look.rise, 0.0, 60.0) * (1.0 if right_side else 0.55)
	var far := y * 0.4 + 6.0 + _natural(x, z) + lift
	if look.city and right_side:
		far += 3.0
	return lerpf(y - 0.55 - 0.35 * smoothstep(0.0, 3.0, e) + 0.35 * smoothstep(3.0, 7.0, e), far, smoothstep(5.0, 75.0, e))

func _make_ground() -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in track.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	lo -= Vector2(420, 420)
	hi += Vector2(420, 420)
	_g0 = lo
	_gw = int(ceil((hi.x - lo.x) / CELL)) + 1
	_gh = int(ceil((hi.y - lo.y) / CELL)) + 1
	var best := PackedFloat32Array()
	best.resize(_gw * _gh)
	best.fill(1e12)
	var near := PackedInt32Array()
	near.resize(_gw * _gh)
	const R := 34
	for i in range(0, track.count, 5):
		var p := track.pos[i]
		var cx := int((p.x - lo.x) / CELL)
		var cz := int((p.z - lo.y) / CELL)
		for gz in range(maxi(cz - R, 0), mini(cz + R, _gh)):
			var dz := lo.y + gz * CELL - p.z
			var row := gz * _gw
			for gx in range(maxi(cx - R, 0), mini(cx + R, _gw)):
				var dx := lo.x + gx * CELL - p.x
				var d := dx * dx + dz * dz
				if d < best[row + gx]:
					best[row + gx] = d
					near[row + gx] = i
	_height.resize(_gw * _gh)
	_side.resize(_gw * _gh)
	for gz in _gh:
		for gx in _gw:
			var k := gz * _gw + gx
			var x := lo.x + gx * CELL
			var z := lo.y + gz * CELL
			var i := near[k]
			var d := sqrt(best[k])
			if d > 1e5:
				_height[k] = _natural(x, z) + track.pos[0].y * 0.4 + 6.0 + 60.0 * minf(look.rise * 6.0, 1.0)
				_side[k] = 400.0
				continue
			var rt := _flat(i)
			var right_side := (x - track.pos[i].x) * rt.x + (z - track.pos[i].z) * rt.z > 0.0
			var e := d - (EDGE if right_side else -_opp1 + 1.6)
			_side[k] = e if right_side else -maxf(e, 0.0) - 0.001
			_height[k] = _land_at(i, maxf(e, 0.0), right_side, x, z) - 2.6 * (1.0 - smoothstep(20.0, 27.0, e))
	# one mesh per 24 x 24 cells
	const B := 24
	for bz in range(0, _gh - 1, B):
		for bx in range(0, _gw - 1, B):
			var s := Strip.new()
			var w := mini(B, _gw - 1 - bx) + 1
			var h := mini(B, _gh - 1 - bz) + 1
			for gz in h:
				for gx in w:
					var k := (bz + gz) * _gw + bx + gx
					var hx := _height[k + (1 if bx + gx < _gw - 1 else 0)] - _height[k - (1 if bx + gx > 0 else 0)]
					var hz := _height[k + (_gw if bz + gz < _gh - 1 else 0)] - _height[k - (_gw if bz + gz > 0 else 0)]
					s.vert(Vector3(lo.x + (bx + gx) * CELL, _height[k], lo.y + (bz + gz) * CELL), Vector3(-hx, CELL * 2.0, -hz).normalized(), Vector2.ZERO, Color(0, 0, 0))
			for gz in h - 1:
				for gx in w - 1:
					var a := gz * w + gx
					s.ix.append_array(PackedInt32Array([a, a + 1, a + w, a + 1, a + w + 1, a + w]))
			_add_mesh(s.mesh(mats.ground), 0.0, false)

func ground_height(x: float, z: float) -> float:
	var fx := clampf((x - _g0.x) / CELL, 0.0, _gw - 1.001)
	var fz := clampf((z - _g0.y) / CELL, 0.0, _gh - 1.001)
	var k := int(fz) * _gw + int(fx)
	var u := fx - floorf(fx)
	var v := fz - floorf(fz)
	return lerpf(lerpf(_height[k], _height[k + 1], u), lerpf(_height[k + _gw], _height[k + _gw + 1], u), v)

func _beyond(x: float, z: float) -> float:
	var k := int(clampf((z - _g0.y) / CELL + 0.5, 0, _gh - 1)) * _gw + int(clampf((x - _g0.x) / CELL + 0.5, 0, _gw - 1))
	return _side[k]

func is_water(_x: float, _z: float) -> bool:
	return false

# ---------------------------------------------------------------- road, barriers, verges

func _build_road() -> void:
	var st := track.step_len()
	var span := _opp0 - _opp1
	for ch in _nchunk:
		var ids := _ids(ch, 2)
		var a := Strip.new()
		var b := Strip.new()
		for k: int in ids:
			var i := k % track.count
			var up := track.up[i]
			var r := track.right[i]
			for j in 6:
				var x := lerpf(LEFT - 0.4, RIGHT + 0.4, j / 5.0)
				a.vert(track.pos[i] + r * x, up, Vector2(x, k * st), Color.WHITE, Vector2.ZERO, r)
			for j in 5:
				var f := j / 4.0
				# mirrored: their yellow line is next to the median
				b.vert(track.pos[i] + r * (_opp1 + span * f), up, Vector2(lerpf(RIGHT, LEFT + 0.4, f), -k * st), Color.WHITE, Vector2.ZERO, r)
		a.grid(0, ids.size(), 6)
		b.grid(0, ids.size(), 5)
		_add_mesh(a.mesh(mats.road), 0.0, false)
		_add_mesh(b.mesh(mats.road2), 900.0, false)

## A profile [[lateral, height, normal x, normal y, v], …] swept along the road.
func _sweep(ch: int, step: int, prof: Array, mat: Material, col: Color, uv_len: float, range_end: float, shadow := false, uv2 := Vector2.ZERO, flip := false) -> void:
	var ids := _ids(ch, step)
	var s := Strip.new()
	var st := track.step_len()
	for k: int in ids:
		var i := k % track.count
		var r := track.right[i]
		var up := track.up[i]
		for p: Array in prof:
			s.vert(track.pos[i] + r * p[0] + up * p[1], (r * p[2] + up * p[3]).normalized(), Vector2(k * st / uv_len, p[4]), col, uv2)
	s.grid(0, ids.size(), prof.size())
	if flip:
		var x := s.ix
		for q in range(0, x.size(), 3):
			var t := x[q + 1]
			x[q + 1] = x[q + 2]
			x[q + 2] = t
		s.ix = x
	_add_mesh(s.mesh(mat), range_end, shadow)

func _wall(x: float, w := 0.95) -> Array:
	# New Jersey barrier around lateral x - w/2, from left to right
	var h := 0.92
	var o := []
	var pts := [[-w, 0.0], [-w + 0.05, 0.09], [-w + 0.24, 0.34], [-w + 0.36, h], [-0.36, h], [-0.24, 0.34], [-0.05, 0.09], [0.0, 0.0]]
	var v := 0.0
	for k in pts.size() - 1:
		var a: Array = pts[k]
		var b: Array = pts[k + 1]
		var d := Vector2(b[0] - a[0], b[1] - a[1])
		var nn := Vector2(-d.y, d.x).normalized()
		o.append([x + a[0], a[1], nn.x, nn.y, v / 2.4])
		v += d.length()
		o.append([x + b[0], b[1], nn.x, nn.y, v / 2.4])
	return o

func _rail(x: float, side: float) -> Array:
	# W beam; side = which way it faces
	var o := []
	var pts := [[0.0, 0.46], [0.055, 0.50], [0.055, 0.545], [0.0, 0.60], [0.0, 0.625], [0.055, 0.68], [0.055, 0.725], [0.0, 0.77]]
	for k in pts.size() - 1:
		var a := Vector2(pts[k][0] * side, pts[k][1])
		var b := Vector2(pts[k + 1][0] * side, pts[k + 1][1])
		var d := b - a
		var nn := Vector2(d.y, -d.x).normalized() * side
		o.append([x + a.x, a.y, nn.x, nn.y, 0.0])
		o.append([x + b.x, b.y, nn.x, nn.y, 0.0])
	return o

func _build_edges() -> void:
	var steel := Color(0.52, 0.54, 0.55)
	var sm := Vector2(0.9, 0.42)
	for ch in _nchunk:
		if look.city:
			_sweep(ch, 2, _wall(LEFT), mats.concrete, Color(0.86, 0.85, 0.82), 2.4, 700.0, true)
			_sweep(ch, 2, _wall(_opp0 + 0.95), mats.concrete, Color(0.86, 0.85, 0.82), 2.4, 700.0)
			_sweep(ch, 2, [[LEFT - 0.475, 0.92, 1, 0, 0.0], [LEFT - 0.475, 2.42, 1, 0, 1.5]], mats.fence, Color.WHITE, 1.0, 260.0)
		else:
			_sweep(ch, 2, _rail(LEFT - 0.15, 1.0), mats.steel, steel, 1.0, 450.0, true, sm)
			_sweep(ch, 2, _rail(LEFT - 0.18, -1.0), mats.steel, steel * 0.8, 1.0, 200.0, false, sm, true)
			_sweep(ch, 2, _rail(_opp0 + 0.2, -1.0), mats.steel, steel, 1.0, 450.0, false, sm, true)
			_sweep(ch, 2, _rail(_opp0 + 0.23, 1.0), mats.steel, steel * 0.8, 1.0, 200.0, false, sm)
		_sweep(ch, 2, _rail(RIGHT + 0.35, -1.0), mats.steel, steel, 1.0, 600.0, true, sm, true)
		_sweep(ch, 2, _rail(RIGHT + 0.38, 1.0), mats.steel, steel * 0.75, 1.0, 200.0, false, sm)
		_sweep(ch, 2, _rail(_opp1 - 0.4, 1.0), mats.steel, steel, 1.0, 450.0, false, sm)
		_verges(ch)

func _verges(ch: int) -> void:
	var ids := _ids(ch, 3)
	var s := Strip.new()
	var st := track.step_len()
	# median bed
	for k: int in ids:
		var i := k % track.count
		var r := track.right[i]
		var up := track.up[i]
		for j in 5:
			var f := j / 4.0
			var hump := 0.0 if look.city else 0.18 * sin(PI * f)
			var g := 0.75 if look.city else (0.9 if j == 0 or j == 4 else 0.0)
			s.vert(track.pos[i] + r * lerpf(_opp0 + 0.3, LEFT - 0.2, f) + up * (hump - 0.03), up, Vector2(0, k * st), Color(g, 0.1, 0))
	s.grid(0, ids.size(), 5)
	const OFF := [0.0, 0.9, 2.2, 4.0, 7.0, 11.0, 17.0, 24.0, 31.0]
	for side in 2:
		var first := s.v.size()
		var right_side := side == 0
		var x0: float = EDGE - 0.7 if right_side else _opp1 - 0.2
		for k: int in ids:
			var i := k % track.count
			var fr := _flat(i)
			var base := track.pos[i] + track.right[i] * x0
			var row := []
			for o: float in OFF:
				var p := base + fr * (o if right_side else -o)
				var y := _land_at(i, o, right_side, p.x, p.z) - (0.9 if o > 30.0 else 0.0)
				p.y = lerpf(base.y - 0.03, y, smoothstep(0.4, 4.0, o))
				row.append(p)
			for j in OFF.size():
				var q := j if right_side else OFF.size() - 1 - j
				var a: Vector3 = row[maxi(q - 1, 0)]
				var b: Vector3 = row[mini(q + 1, OFF.size() - 1)]
				var nn := track.tan[i].cross(a - b).normalized()
				if nn.y < 0.0:
					nn = -nn
				s.vert(row[q], nn, Vector2(0, k * st), Color([1.0, 0.75, 0.12][q] if q < 3 else 0.0, 0.12 if q < 4 else 0.0, 0))
		s.grid(first, ids.size(), OFF.size())
	_add_mesh(s.mesh(mats.ground), 0.0, false)

# ---------------------------------------------------------------- distance

func _build_far() -> void:
	var mid := Vector3(_g0.x + _gw * CELL * 0.5, 0, _g0.y + _gh * CELL * 0.5)
	for ring in 3:
		var rad: float = [1500.0, 2300.0, 3400.0][ring] + _gw * 2.0
		var haze: float = [0.36, 0.60, 0.80][ring]
		var s := Strip.new()
		var n := 160
		for k in n + 1:
			var a := TAU * (k % n) / n
			var d := Vector3(cos(a), 0, sin(a))
			var h: float = look.far_h * (0.55 + ring * 0.42) * (0.5 + 0.75 * absf(_noise.get_noise_2d(d.x * 2.6 + ring * 9.0, d.z * 2.6)) * 1.9 + 0.10 * _noise.get_noise_2d(d.x * 22.0, d.z * 22.0 + ring))
			for j in 3:
				var f := j / 2.0
				s.vert(mid + d * (rad + f * h * 1.5) + Vector3(0, lerpf(-30.0, h, f), 0), Vector3.UP, Vector2(k * TAU * rad / n, lerpf(0.0, h * 1.2, f)), Color(look.town * (1.0 - ring * 0.22), 0, 0, haze - 0.06 * f))
		for r in n:
			for k in 2:
				var a := r * 3 + k
				s.ix.append_array(PackedInt32Array([a, a + 3, a + 1, a + 1, a + 3, a + 4]))
		_add_mesh(s.mesh(mats.far), 0.0, false)
	if look.city:
		_tower(track.frame(track.length * 0.13).origin + (-track.frame(0.0).basis.z).rotated(Vector3.UP, -0.10) * 1750.0)

## A slender broadcasting tower on the hill, our own simple shape.
func _tower(at: Vector3) -> void:
	at.y = 60.0
	var g := Geo.new()
	var c := Color(0.70, 0.73, 0.78)
	g.prism(at, 15.0, 9.0, 60.0, 16, c)
	g.prism(at + Vector3(0, 60, 0), 9.0, 17.0, 60.0, 16, c)
	g.prism(at + Vector3(0, 120, 0), 17.0, 7.0, 55.0, 16, c)
	g.prism(at + Vector3(0, 175, 0), 6.0, 3.5, 60.0, 12, c)
	g.prism(at + Vector3(0, 235, 0), 2.0, 0.6, 85.0, 8, c)
	_add_mesh(g.mesh(mats.steel), 0.0, false)

# ---------------------------------------------------------------- apartments

func _build_blocks() -> void:
	var tints := [Color(1.0, 0.98, 0.94), Color(0.96, 0.89, 0.76), Color(0.90, 0.90, 0.90), Color(0.93, 0.82, 0.68), Color(0.84, 0.88, 0.90), Color(0.86, 0.66, 0.54)]
	var s := 60.0
	var k := 0
	while s < track.length - 40.0:
		var right_side := k % 3 != 2
		var out := _rng.randf_range(44.0, 72.0) if k % 2 == 0 else _rng.randf_range(84.0, 135.0)
		var f := track.frame(s)
		var r := _flat(int(track.wrap_s(s) / track.step_len()))
		var p := f.origin + r * (EDGE + out if right_side else _opp1 - out * 0.9)
		s += _rng.randf_range(26.0, 48.0)
		k += 1
		if absf(_beyond(p.x, p.z)) < 30.0:
			continue
		p.y = ground_height(p.x, p.z) - 1.2
		var yaw := atan2(-r.x, -r.z) + _rng.randf_range(-0.35, 0.35) + (0.0 if right_side else PI)
		_block(Transform3D(Basis(Vector3.UP, yaw), p), _rng.randi_range(5, 8), _rng.randi_range(3, 4), _rng.randi_range(5, 10), tints[_rng.randi() % tints.size()], _rng.randf() < 0.75)

func _block(xf: Transform3D, nx: int, nz: int, floors: int, tint: Color, tiled: bool) -> void:
	var w := nx * 3.4
	var d := nz * 3.4
	var h := floors * 3.0
	var g := Geo.new()
	var t := Geo.new()
	var c := Geo.new()
	var u0 := float(_rng.randi() % 4) / 4.0
	var hw := w * 0.5
	var hd := d * 0.5
	var corner := [Vector3(-hw, 0, hd), Vector3(hw, 0, hd), Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd)]
	var base := 1.6
	var top := base + h
	for q in 4:
		var a: Vector3 = corner[q]
		var b: Vector3 = corner[(q + 1) % 4]
		var n := (nx if q % 2 == 0 else nz) / 4.0
		var uo := u0 + q * 0.25
		var up := Vector3(0, 1, 0)
		g.quad(xf * (a + up * base), xf * (b + up * base), xf * (b + up * top), xf * (a + up * top), tint, Vector2.ZERO, Vector2(uo, floors / 4.0), Vector2(uo + n, floors / 4.0), Vector2(uo + n, 0), Vector2(uo, 0))
		c.quad(xf * (a - up), xf * (b - up), xf * (b + up * base), xf * (a + up * base), Color(0.6, 0.57, 0.52), Vector2.ZERO, Vector2(0, 1), Vector2(n * 5.0, 1), Vector2(n * 5.0, 0), Vector2(0, 0))
	# balconies: a slab, a solid parapet and a deep shadow under it
	var ref := tint.lerp(Color(0.95, 0.94, 0.92), 0.5)
	var brick := Color(0.55, 0.27, 0.19)
	for q in [0, 2]:
		var sg := 1.0 if q == 0 else -1.0
		for col in range(1, nx - 1, 3):
			for fl in range(1, floors):
				var x := (-hw + (col + 0.5) * 3.4) * sg
				var y := base + fl * 3.0
				var o := Vector3(x, y, sg * (hd + 0.65))
				c.box(xf * Transform3D(Basis.IDENTITY, o), Vector3(3.3, 0.16, 1.3), ref, Vector2.ZERO, false)
				c.box(xf * Transform3D(Basis.IDENTITY, o + Vector3(0, 0.55, sg * 0.6)), Vector3(3.3, 0.95, 0.09), brick if tint.g > 0.95 else ref)
				for e: float in [-1.0, 1.0]:
					c.box(xf * Transform3D(Basis.IDENTITY, o + Vector3(e * 1.61, 0.55, 0.0)), Vector3(0.08, 0.95, 1.25), ref)
	if tiled:
		var o := 0.7
		var rh := 2.7
		var e := [Vector3(-hw - o, top, hd + o), Vector3(hw + o, top, hd + o), Vector3(hw + o, top, -hd - o), Vector3(-hw - o, top, -hd - o)]
		var r0 := Vector3(-hw + hd, top + rh, 0)
		var r1 := Vector3(hw - hd, top + rh, 0)
		var W := Color.WHITE
		t.quad(xf * e[0], xf * e[1], xf * r1, xf * r0, W, Vector2.ZERO, Vector2(0, d / 5.0), Vector2(w / 2.5, d / 5.0), Vector2(w / 2.5, 0), Vector2(0, 0))
		t.quad(xf * e[2], xf * e[3], xf * r0, xf * r1, W, Vector2.ZERO, Vector2(0, d / 5.0), Vector2(w / 2.5, d / 5.0), Vector2(w / 2.5, 0), Vector2(0, 0))
		t.tri(xf * e[1], xf * e[2], xf * r1, W, Vector2.ZERO, Vector2(0, d / 5.0), Vector2(d / 2.5, d / 5.0), Vector2(d / 5.0, 0))
		t.tri(xf * e[3], xf * e[0], xf * r0, W, Vector2.ZERO, Vector2(0, d / 5.0), Vector2(d / 2.5, d / 5.0), Vector2(d / 5.0, 0))
		c.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, top + 0.02, 0)), Vector3(w + 1.4, 0.18, d + 1.4), Color(0.8, 0.78, 0.74), Vector2.ZERO, false)
		c.box(xf * Transform3D(Basis.IDENTITY, Vector3(hw * 0.4, top + 2.2, 1.6)), Vector3(0.9, 2.2, 0.7), Color(0.75, 0.42, 0.32))
	else:
		c.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, top + 0.25, 0)), Vector3(w + 0.5, 0.6, d + 0.5), Color(0.82, 0.80, 0.76), Vector2.ZERO, false)
		c.box(xf * Transform3D(Basis.IDENTITY, Vector3(-hw * 0.3, top + 1.6, 0)), Vector3(4.2, 2.6, 3.6), ref)
	_add_mesh(g.mesh(mats.facade), 0.0, true)
	_add_mesh(c.mesh(mats.concrete), 520.0, true)
	if not t.empty():
		_add_mesh(t.mesh(mats.roof), 0.0, true)

# ---------------------------------------------------------------- plants

func _tree_mesh(n: String) -> ArrayMesh:
	if _tree_meshes.is_empty():
		var sc := (load(DIR + "trees.glb") as PackedScene).instantiate()
		for c in sc.get_children():
			var mi := c as MeshInstance3D
			var src := mi.mesh as ArrayMesh
			var m := ArrayMesh.new()
			for i in src.get_surface_count():
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(i))
				m.surface_set_material(i, mats[str(src.surface_get_material(i).resource_name)])
			_tree_meshes[str(mi.name)] = m
		sc.free()
	return _tree_meshes[n]

func _many(m: Mesh, xs: Array, from: float, to: float, shadow: bool, detail := false) -> void:
	if xs.is_empty():
		return
	var c := Vector3.ZERO
	for x: Transform3D in xs:
		c += x.origin
	c /= xs.size()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = m
	mm.instance_count = xs.size()
	for i in xs.size():
		var x: Transform3D = xs[i]
		x.origin -= c
		mm.set_instance_transform(i, x)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	add_child(mi)
	if to > 0.0 and (detail or from > 0.0):
		_ranged.append([mi, to, detail])

func _place(x: float, z: float, scale_ := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(scale_, scale_ * _rng.randf_range(0.9, 1.12), scale_)), Vector3(x, 0, z))

func _plant() -> void:
	var cells := {}
	var bag := []
	for k: String in look.trees:
		for i in int(look.trees[k]):
			bag.append(k)
	var put := func(kind: String, xf: Transform3D) -> void:
		var key := "%s|%d|%d" % [kind, floori(xf.origin.x / TREE_CHUNK), floori(xf.origin.z / TREE_CHUNK)]
		if not cells.has(key):
			cells[key] = []
		cells[key].append(xf)
	var step := 6.5
	for gz in int(_gh * CELL / step):
		for gx in int(_gw * CELL / step):
			var x := _g0.x + (gx + _rng.randf()) * step
			var z := _g0.y + (gz + _rng.randf()) * step
			var e := absf(_beyond(x, z))
			if e < 5.0 or e > (230.0 if look.density > 0.5 else 330.0):
				continue
			var clump := _noise.get_noise_2d(x * 0.016 + 200.0, z * 0.016)
			var p: float = look.density * (0.35 + 2.4 * smoothstep(-0.05, 0.35, clump)) * (1.0 if e < 60.0 else (0.62 if e < 150.0 else 0.36))
			if look.city and e > 34.0 and e < 150.0:
				p *= 0.35
			if _rng.randf() > p * 0.55:
				continue
			if e < 40.0:
				# the grid is coarse near the road: measure exactly
				var q := nearest_xz(x, z, 75.0)
				var i: int = q[1]
				if i >= 0:
					var r := _flat(i)
					var lat := (x - track.pos[i].x) * r.x + (z - track.pos[i].z) * r.z
					if lat > _opp1 - 8.0 and lat < EDGE + (9.5 if look.city else 6.5):
						continue
			var t := _place(x, z, _rng.randf_range(0.75, 1.25))
			t.origin.y = _surface(x, z) - 0.15
			put.call(bag[_rng.randi() % bag.size()], t)
	# bushes: a clipped hedge behind the rail (city), loose shrubs elsewhere, and in the median
	var s := 0.0
	while s < track.length:
		var i := int(s / track.step_len()) % track.count
		var r := _flat(i)
		var o := track.pos[i]
		if look.city:
			if _noise.get_noise_1d(s * 0.004 + 40.0) > -0.12:
				for q in 2:
					var p := o + r * (EDGE + 5.2 + q * 1.1) + track.tan[i] * _rng.randf_range(-0.4, 0.4)
					var t := _place(p.x, p.z, 1.05)
					t.origin.y = _surface(p.x, p.z) - 0.1
					put.call("cit", t)
		elif _rng.randf() < 0.30:
			var p := o + r * (EDGE + _rng.randf_range(4.0, 11.0))
			var t := _place(p.x, p.z, _rng.randf_range(0.7, 1.5))
			t.origin.y = _surface(p.x, p.z) - 0.1
			put.call("cali", t)
		if not look.city and _rng.randf() < 0.42:
			var p := o + track.right[i] * (lerpf(_opp0, LEFT, 0.5) + _rng.randf_range(-0.6, 0.6))
			var t := _place(p.x, p.z, _rng.randf_range(0.7, 1.05))
			t.origin.y = p.y + 0.05
			put.call("cit" if look.dry < 0.4 else "cali", t)
		s += 1.5 if look.city else 2.6
	for key: String in cells:
		var kind := key.get_slice("|", 0)
		if kind in ["cit", "cali"]:
			_many(_tree_mesh(kind), cells[key], 0.0, 240.0, true)
		else:
			_many(_tree_mesh(kind), cells[key], 0.0, 95.0, true)
			_many(_tree_mesh(kind + "_u"), cells[key], 95.0, 800.0, false)
	_grass()

## Height on the verge strips near the road, on the terrain grid farther out.
func _surface(x: float, z: float) -> float:
	var q := nearest_xz(x, z, 60.0)
	if q[1] < 0:
		return ground_height(x, z)
	var i: int = q[1]
	var r := _flat(i)
	var lat := (x - track.pos[i].x) * r.x + (z - track.pos[i].z) * r.z
	var right_side := lat > 0.0
	var x0: float = EDGE - 0.7 if right_side else _opp1 - 0.2
	var o := lat - x0 if right_side else x0 - lat
	if o > 26.0:
		return ground_height(x, z)
	var base := track.pos[i].y + track.right[i].y * x0
	return lerpf(base - 0.03, _land_at(i, o, right_side, x, z), smoothstep(0.4, 4.0, o))

func _tuft_mesh(flower: bool) -> ArrayMesh:
	var s := Strip.new()
	var u := 0.5 if flower else 0.0
	for k in 3:
		var a := k * PI / 3.0
		var d := Vector3(cos(a), 0, sin(a)) * 0.42
		var c := Color(0.62, 0.62, 0.62)
		var t := Color(0.85, 0.85, 0.85)
		var b := s.v.size()
		s.vert(-d, Vector3.UP, Vector2(u, 1), c)
		s.vert(d, Vector3.UP, Vector2(u + 0.5, 1), c)
		s.vert(d + Vector3(0, 0.5, 0), Vector3.UP, Vector2(u + 0.5, 0), t)
		s.vert(-d + Vector3(0, 0.5, 0), Vector3.UP, Vector2(u, 0), t)
		s.ix.append_array(PackedInt32Array([b, b + 1, b + 2, b, b + 2, b + 3]))
	return s.mesh(mats.tuft)

func _grass() -> void:
	var plain := _tuft_mesh(false)
	var flower := _tuft_mesh(true)
	var len_ := 26.0
	for c in int(track.length / len_):
		var a := []
		var f := []
		for k in 150:
			var s := (c + _rng.randf()) * len_
			var i := int(s / track.step_len()) % track.count
			var r := _flat(i)
			var o: float = 0.9 + pow(_rng.randf(), 1.6) * 9.0
			var p := track.frame(s).origin + r * (EDGE - 0.7 + o)
			var t := _place(p.x, p.z, _rng.randf_range(0.55, 1.2))
			t.origin.y = _surface(p.x, p.z) - 0.04
			var bed: bool = look.city and o > 3.0 and o < 5.2
			if bed or _rng.randf() < (0.06 if look.dry < 0.4 else 0.02):
				f.append(t)
			else:
				a.append(t)
		if not look.city:
			for k in 34:
				var s := (c + _rng.randf()) * len_
				var i := int(s / track.step_len()) % track.count
				var p := track.frame(s, lerpf(_opp0 + 0.5, LEFT - 0.6, _rng.randf())).origin
				var t := _place(p.x, p.z, _rng.randf_range(0.5, 1.0))
				t.origin.y = p.y + 0.02
				a.append(t)
		_many(plain, a, 0.0, 75.0, false, true)
		_many(flower, f, 0.0, 95.0, false, true)

# ---------------------------------------------------------------- posts, lamps, signs

func _build_posts() -> void:
	var zinc := Color(0.50, 0.52, 0.53)
	var z2 := Vector2(0.8, 0.45)
	var post := Geo.new()
	post.box(Transform3D(Basis.IDENTITY, Vector3(0.10, 0.36, 0)), Vector3(0.10, 0.92, 0.06), zinc * 0.85, z2)
	post.box(Transform3D(Basis.IDENTITY, Vector3(0.03, 0.62, 0)), Vector3(0.07, 0.24, 0.12), zinc * 0.7, z2)
	var pm := post.mesh(mats.steel)
	var fp := Geo.new()
	fp.box(Transform3D(Basis.IDENTITY, Vector3(0, 1.67, 0)), Vector3(0.07, 1.55, 0.07), zinc, z2)
	var fm := fp.mesh(mats.steel)
	# white marker post with a black band and a red reflector
	var mk := Geo.new()
	mk.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), Vector3(0.12, 1.1, 0.05), Color(0.82, 0.83, 0.82), Vector2(0, 0.6))
	mk.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.80, 0)), Vector3(0.125, 0.20, 0.055), Color(0.03, 0.03, 0.03), Vector2(0, 0.6))
	mk.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.80, 0.03)), Vector3(0.05, 0.14, 0.02), Color(0.85, 0.06, 0.03), Vector2(0, 0.3))
	var mm := mk.mesh(mats.steel)
	var lamp := Geo.new()
	lamp.prism(Vector3(0, -0.2, 0), 0.13, 0.065, 11.0, 10, zinc, z2)
	lamp.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.25, 0)), Vector3(0.42, 0.9, 0.42), Color(0.62, 0.61, 0.58), Vector2(0, 0.9))
	for sg: float in [-1.0, 1.0]:
		var p0 := Vector3(0, 10.5, 0)
		for k in 4:
			var f := (k + 1) / 4.0
			var p1 := Vector3(sg * 2.9 * f, 10.5 + 1.0 * sin(f * PI * 0.5), 0)
			var d := p1 - p0
			var ang := atan2(d.y, d.x)
			lamp.box(Transform3D(Basis(Vector3.BACK, ang), (p0 + p1) * 0.5), Vector3(d.length() + 0.02, 0.07, 0.07), zinc, z2, false)
			p0 = p1
		lamp.box(Transform3D(Basis(Vector3.BACK, sg * 0.08), p0 + Vector3(sg * 0.35, 0.0, 0)), Vector3(0.85, 0.11, 0.26), Color(0.36, 0.37, 0.39), Vector2(0.5, 0.4), false)
		lamp.box(Transform3D(Basis(Vector3.BACK, sg * 0.08), p0 + Vector3(sg * 0.40, -0.06, 0)), Vector3(0.6, 0.03, 0.2), Color(0.85, 0.86, 0.84), Vector2(0, 0.2), false)
	var lm := lamp.mesh(mats.steel)
	var lamps := []
	var chunk := 58.0
	for c in int(ceil(track.length / chunk)):
		var rails := []
		var fence := []
		var marks := []
		var s := c * chunk
		var end := minf((c + 1) * chunk, track.length)
		while s < end - 0.5:
			var f := track.frame(s)
			var turned := f.basis.rotated(f.basis.y, PI)
			rails.append(Transform3D(f.basis, f * Vector3(RIGHT + 0.36, 0, 0)))
			if not look.city:
				rails.append(Transform3D(turned, f * Vector3(LEFT - 0.17, 0, 0)))
				rails.append(Transform3D(f.basis, f * Vector3(_opp0 + 0.2, 0, 0)))
			else:
				fence.append(Transform3D(f.basis, f * Vector3(LEFT - 0.475, 0, 0)))
			if int(round(s / 3.9)) % 13 == 5:
				marks.append(Transform3D(f.basis, f * Vector3(RIGHT + 0.95, 0, 0)))
			s += 3.9
		_many(pm, rails, 0.0, 260.0, true)
		_many(fm, fence, 0.0, 300.0, false)
		_many(mm, marks, 0.0, 240.0, false)
	if look.city:
		var s := 14.0
		while s < track.length:
			var f := track.frame(s)
			lamps.append(Transform3D(Basis(Vector3.UP, atan2(f.basis.x.x, f.basis.x.z) - PI * 0.5), f * Vector3(lerpf(_opp0 + 0.95, LEFT - 0.95, 0.5), 0, 0)))
			s += 37.0
			if lamps.size() == 6:
				_many(lm, lamps, 0.0, 950.0, true)
				lamps = []
		_many(lm, lamps, 0.0, 950.0, true)

func _truss(g: Geo, a: Vector3, b: Vector3, side: Vector3, up: Vector3, size: float, bay: float) -> void:
	# square lattice beam from a to b
	var zinc := Color(0.58, 0.60, 0.61)
	var u := Vector2(0.8, 0.45)
	var d := (b - a)
	var n := maxi(int(round(d.length() / bay)), 1)
	var ax := d.normalized()
	var bar := func(p: Vector3, q: Vector3, w: float) -> void:
		var e := q - p
		var y := e.normalized()
		var x := y.cross(side if absf(y.dot(side)) < 0.9 else up).normalized()
		g.box(Transform3D(Basis(x, y, x.cross(y)), (p + q) * 0.5), Vector3(w, e.length(), w), zinc, u, false)
	var o := [side + up, -side + up, -side - up, side - up]
	for c: Vector3 in o:
		bar.call(a + c * size * 0.5, b + c * size * 0.5, 0.11)
	for k in n:
		var p := a + ax * d.length() * k / n
		var q := a + ax * d.length() * (k + 1) / n
		for e in 4:
			var c0: Vector3 = o[e] * size * 0.5
			var c1: Vector3 = o[(e + 1) % 4] * size * 0.5
			bar.call(p + c0, p + c1, 0.05)
			if k % 2 == 0:
				bar.call(p + c0, q + c1, 0.05)
			else:
				bar.call(p + c1, q + c0, 0.05)

func _panel(s: Geo, back: Geo, f: Transform3D, c: Vector3, size: Vector2, k: int) -> void:
	# picture k of the 3 x 2 sheet, facing the driver (+Z)
	var x := Vector3(size.x * 0.5, 0, 0)
	var y := Vector3(0, size.y * 0.5, 0)
	var u0 := (k % 3) * 682.0 / 2048.0 + 0.0008
	var u1 := u0 + 680.0 / 2048.0
	var v0 := (k / 3) * 0.5 + 0.001
	var v1 := v0 + 0.498
	s.quad(f * (c - x - y), f * (c + x - y), f * (c + x + y), f * (c - x + y), Color.WHITE, Vector2.ZERO, Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0), Vector2(u0, v0))
	back.box(Transform3D(f.basis, f * (c - Vector3(0, 0, 0.07))), Vector3(size.x + 0.04, size.y + 0.04, 0.12), Color(0.42, 0.44, 0.45), Vector2(0.6, 0.5), false)

func _build_gantries() -> void:
	var at := [0.0, 330.0]
	var s := 330.0 + (620.0 if look.city else 980.0)
	while s < track.length - 250.0:
		at.append(s)
		s += 620.0 if look.city else 980.0
	for k in at.size():
		var f := track.frame(at[k])
		var g := Geo.new()
		var p := Geo.new()
		var x0: float = LEFT - 0.95 - look.median * 0.5
		var x1 := RIGHT + 2.0
		var h := 8.3
		var up := f.basis.y
		for x: float in [x0, x1]:
			_truss(g, f * Vector3(x, -0.6, 0), f * Vector3(x, h + 0.55, 0), f.basis.x, f.basis.z, 0.85, 1.05)
			g.box(Transform3D(f.basis, f * Vector3(x, 0.1, 0)), Vector3(1.3, 1.1, 1.3), Color(0.60, 0.59, 0.56), Vector2(0, 0.9))
		_truss(g, f * Vector3(x0, h, 0), f * Vector3(x1, h, 0), up, f.basis.z, 1.05, 1.15)
		if k == 0:
			_start_lights(f, g, h)
		else:
			_panel(p, g, f, Vector3(-1.9, h + 0.55, 0.78), Vector2(6.3, 4.7), look.signs[0])
			_panel(p, g, f, Vector3(5.7, h + 0.15, 0.78), Vector2(6.3, 4.4), look.signs[1])
			for x: float in [-3.4, -0.4, 4.4, 7.0]:
				g.box(Transform3D(f.basis, f * Vector3(x, h - 2.35, 1.5)), Vector3(0.7, 0.16, 0.34), Color(0.05, 0.05, 0.055), Vector2(0, 0.5), false)
				g.box(Transform3D(f.basis, f * Vector3(x, h - 2.1, 1.1)), Vector3(0.05, 0.05, 0.9), Color(0.5, 0.52, 0.53), Vector2(0.7, 0.5), false)
			_add_mesh(p.mesh(mats.sign), 900.0, true)
		_add_mesh(g.mesh(mats.steel), 900.0, true)

func _start_lights(f: Transform3D, g: Geo, h: float) -> void:
	_start_mat = _shader("startlight")
	var l := Geo.new()
	for k in 3:
		var x := (k - 1) * 1.8 - 0.9
		g.box(Transform3D(f.basis, f * Vector3(x, h - 1.25, 0.35)), Vector3(1.5, 1.3, 0.3), Color(0.03, 0.03, 0.035), Vector2(0, 0.4), false)
		for seg in 20:
			var a0 := TAU * seg / 20.0
			var a1 := TAU * (seg + 1) / 20.0
			var o := Vector3(x, h - 1.25, 0.52)
			l.tri(f * o, f * (o + Vector3(cos(a0), sin(a0), 0) * 0.5), f * (o + Vector3(cos(a1), sin(a1), 0) * 0.5), Color.WHITE, Vector2(k, 0), Vector2(0.5, 0.5),
				Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5))
	_add_mesh(l.mesh(_start_mat), 0.0, false)
	# start line
	var s := Geo.new()
	for i in 24:
		for j in 2:
			var x := lerpf(LEFT + 0.6, RIGHT - 0.2, i / 24.0)
			var w := (RIGHT - LEFT - 0.8) / 24.0
			var z := -j * 0.75
			s.quad(f * Vector3(x, 0.012, z), f * Vector3(x + w, 0.012, z), f * Vector3(x + w, 0.012, z - 0.75), f * Vector3(x, 0.012, z - 0.75), Color(0.75, 0.75, 0.72) if (i + j) % 2 == 0 else Color(0.03, 0.03, 0.03), Vector2(0, 0.7))
	_add_mesh(s.mesh(mats.steel), 300.0, false)

# ---------------------------------------------------------------- the other direction

func _build_oncoming() -> void:
	var cols := [Color(0.82, 0.83, 0.84), Color(0.10, 0.11, 0.13), Color(0.45, 0.05, 0.05), Color(0.06, 0.13, 0.32), Color(0.40, 0.42, 0.44)]
	var n := 14 if look.city else 8
	var w := (_opp0 - _opp1) / 5.0
	for i in n:
		var v := TrafficVisual.new()
		add_child(v)
		var lane := _rng.randi() % 4
		v.setup([3, 1, 0, 2, 1, 4, 3, 5][i % 8], cols[_rng.randi() % cols.size()])
		_oncoming.append([v, track.length * (i + _rng.randf() * 0.6) / n, 24.0 + lane * 2.0, _opp1 + 1.6 + w * (lane + 0.5)])
