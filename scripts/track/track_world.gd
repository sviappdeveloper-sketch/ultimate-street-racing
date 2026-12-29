class_name TrackWorld
extends Node3D
## Visual world for a TrackData: sky, lights, road, barriers, terrain, sea, scenery, start gantry.
## Theme "bogaz" keeps its hand made scenery; every other theme is dressed from Themes data.
## Everything is built in code as merged meshes per ~200 m chunk plus MultiMeshes for repeats.

const Geo := preload("res://scripts/track/geo.gd")
const Scenery := preload("res://scripts/track/scenery.gd")
const Stunts := preload("res://scripts/track/stunts.gd")
const Weather := preload("res://scripts/track/weather.gd")
const Dresser := preload("res://scripts/track/dresser.gd")
const Land := preload("res://scripts/track/land.gd")
const Extras := preload("res://scripts/track/race_props.gd")

const CHUNK := 290.0
const LOD_AT := 180.0            # scattered props switch to their low versions here
const LAMP_STEP := 32.0          # must match shaders/lamps.gdshaderinc
const SUN_DIR := Vector3(-0.93, 0.07, -0.36)

var track: TrackData
var zone_of: Array[String] = []  # zone name per sample
var shore := PackedFloat32Array() # inner side: distance beyond the road edge to the quay
var poly := PackedVector2Array()
var mats := {}
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var stunts: Stunts
var weather := "acik"
var tod := "aksam"
var _sky_fx: Weather
var build_ms := 0
var theme := {}                  # Themes.get_theme(track.theme)
var land: Land                   # null on Boğaz (which keeps its own terrain)
var lamp_weight := PackedFloat32Array()   # street-lamp light on the road per sample
var used_props := {}             # library prop names that were placed
var _extras: Extras

var _hash := {}                  # Vector2i cell -> PackedInt32Array of sample ids
var _chunks: Array = []          # per chunk: {name -> Geo}
var _multi := {}                 # [type, cell] -> Array[Transform3D]
var _noise := FastNoiseLite.new()
var _start_mat: ShaderMaterial
var _nchunk := 1
const HCELL := 40.0

func build(t: TrackData) -> void:
	var t0 := Time.get_ticks_msec()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	track = t
	theme = Themes.get_theme(t.theme)
	land = null
	_noise.seed = 11
	_noise.frequency = 1.0
	_noise.fractal_octaves = 3
	_nchunk = int(ceil(t.length / CHUNK))
	_chunks.clear()
	for i in _nchunk:
		_chunks.append({})
	_multi.clear()
	_prepare()
	_make_materials()
	_make_environment()
	_build_road()
	used_props = {}
	if theme.id == "bogaz":
		_build_apron()
		var sc := Scenery.new()
		sc.build(self)
		_build_terrain()
		_build_water()
		if not t.open_world:
			_build_gantry()
		_commit_chunks()
		sc.commit_multi(_multi)
	else:
		land = Land.new()
		land.build(self, theme)
		var dr := Dresser.new()
		dr.setup(self, theme, land)
		dr.dress()
		land.build_mesh(mats.land)
		if theme.get("sea") != null:
			_build_water()
		if not t.open_world:
			_build_gantry()
		_commit_chunks()
		dr.commit_multi(_multi)
		used_props = dr.used
	for q: Array in GuideRail.join(GuideRail.bends(t)):
		if not t.zone_at(q[1]) in ["tunnel", "bridge"] and not t.zone_at(q[2]) in ["tunnel", "bridge"]:
			GuideRail.along(self, t, q[0], q[1], q[2], 0.30, false)
	_extras = Extras.new()
	add_child(_extras)
	_extras.setup(self)
	stunts = Stunts.new()
	add_child(stunts)
	stunts.build(self)
	_sky_fx = Weather.new()
	add_child(_sky_fx)
	_sky_fx.setup(self)
	_sky_fx.apply(weather, tod)
	_apply_quality()
	build_ms = Time.get_ticks_msec() - t0

## Worlds are built on a worker thread, so the quality signal is joined when the world enters the scene.
func _enter_tree() -> void:
	if not Quality.changed.is_connected(_apply_quality):
		Quality.changed.connect(_apply_quality)
	_apply_quality()

func set_start_lights(n: int) -> void:
	if _start_mat:
		_start_mat.set_shader_parameter("state", clampi(n, 0, 4))

## weather "acik" | "yagmur" | "kar" | "sis" | "firtina", tod "gunduz" | "aksam" | "gece".
## Cheap: parameters only.
func set_conditions(weather_: String, tod_: String) -> void:
	weather = weather_ if weather_ in ["acik", "yagmur", "kar", "sis", "firtina"] else "acik"
	tod = tod_ if tod_ in ["gunduz", "aksam", "gece"] else "aksam"
	if is_instance_valid(_sky_fx):
		_sky_fx.apply(weather, tod)

## Animates the nitro canisters; call every frame with the race clock.
func update_bottles(race_time: float, _player_progress := 0.0) -> void:
	if is_instance_valid(stunts):
		stunts.update(race_time)

func hide_bottle(i: int, seconds: float) -> void:
	if is_instance_valid(stunts):
		stunts.hide_bottle(i, seconds)

## Police barriers across the road: [{s, lat}].
func set_roadblocks(list: Array) -> void:
	_extras.set_roadblocks(list)

## Spike strips: [{s, lat}].
func set_strips(list: Array) -> void:
	_extras.set_strips(list)

## Speed-camera gantries at these distances along the lap.
func set_speed_cams(list: Array) -> void:
	_extras.set_speed_cams(list)

func flash_cam(i: int) -> void:
	_extras.flash_cam(i)

func _apply_quality() -> void:
	var q := Quality
	if q == null or env == null:
		return
	q.configure_environment(env)
	q.configure_sun(sun)
	if is_instance_valid(_sky_fx):
		_sky_fx.apply(weather, tod)

# ---------------------------------------------------------------- track queries

func _prepare() -> void:
	var t := track
	zone_of.clear()
	_hash.clear()
	poly.clear()
	var raw := PackedFloat32Array()
	for i in t.count:
		var z := t.zone_at(i * t.step_len())
		zone_of.append(z)
		var w := 200.0
		match z:
			"city":
				w = 40.0
			"coast":
				w = 11.0 if theme.id == "bogaz" else 200.0
			"":
				w = 30.0 if i * t.step_len() < t.length * 0.5 else 11.0
		raw.append(w)
		var k := Vector2i(floori(t.pos[i].x / HCELL), floori(t.pos[i].z / HCELL))
		if not _hash.has(k):
			_hash[k] = PackedInt32Array()
		_hash[k].append(i)
		if i % 6 == 0:
			poly.append(Vector2(t.pos[i].x, t.pos[i].z))
	shore = t._smooth(raw, 18)

## [horizontal distance to the nearest centre-line sample, sample index] within `reach`, else [1e9, -1].
func nearest_xz(x: float, z: float, reach: float) -> Array:
	var r := int(ceil(reach / HCELL))
	var cx := floori(x / HCELL)
	var cz := floori(z / HCELL)
	var best := reach * reach
	var bi := -1
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var k := Vector2i(cx + dx, cz + dz)
			if not _hash.has(k):
				continue
			for i: int in _hash[k]:
				var p := track.pos[i]
				var d := (p.x - x) * (p.x - x) + (p.z - z) * (p.z - z)
				if d < best:
					best = d
					bi = i
	return [sqrt(best) if bi >= 0 else 1e9, bi]

## True if every point stays at least `margin` metres outside the drivable road.
func clear_of_road(x: float, z: float, margin: float) -> bool:
	var q := nearest_xz(x, z, margin + 10.0)
	return q[1] < 0 or q[0] >= track.hw[q[1]] + margin

func in_strait(x: float, z: float) -> bool:
	var far := 770.0 + _noise.get_noise_2d(z * 0.006, 3.0) * 90.0
	return x > 300.0 and x < far and z > -385.0 and z < 185.0 + _noise.get_noise_2d(x * 0.008, 9.0) * 40.0

func is_water(x: float, z: float) -> bool:
	if land != null:
		return land.water(x, z)
	var q := nearest_xz(x, z, 70.0)
	var i: int = q[1]
	if i >= 0:
		var d: float = q[0]
		var zn := zone_of[i]
		if zn == "bridge":
			if in_strait(x, z):
				return true
		else:
			var rt := track.right[i]
			var side := (x - track.pos[i].x) * rt.x + (z - track.pos[i].z) * rt.z
			if side > 0.0 and d > track.hw[i] + shore[i] - 11.0 and shore[i] < 60.0:
				return true
			if d < track.hw[i] + 45.0:
				return false
	if in_strait(x, z):
		return true
	return Geometry2D.is_point_in_polygon(Vector2(x, z), poly) and not (x > 432.0 and z > 215.0)

func ground_height(x: float, z: float) -> float:
	if land != null:
		return land.height(x, z)
	var q := nearest_xz(x, z, 110.0)
	var i: int = q[1]
	var d: float = q[0]
	var n1 := _noise.get_noise_2d(x * 0.0045, z * 0.0045)
	var n2 := _noise.get_noise_2d(x * 0.014 + 50.0, z * 0.014)
	# how far outside the circuit's bounding box
	var out := Vector2(maxf(maxf(-x - 40.0, x - 700.0), 0.0), maxf(maxf(-z - 640.0, z - 680.0), 0.0)).length()
	var natural := 6.0 + n1 * 16.0 + n2 * 5.0 + out * 0.17 * (1.0 + n1)
	if x > 720.0 and z < 250.0:          # far shore across the strait
		natural = 3.0 + minf((x - 720.0) * 0.22, 62.0) * (1.0 + n1 * 0.7) + n2 * 7.0
	if x < -30.0:                         # city hills west
		natural = maxf(natural, 4.0 + minf((-x - 40.0) * 0.14, 48.0) * (1.0 + n1 * 0.8))
	if x > 455.0 and z > 180.0 and z < 640.0:   # hillside above the tunnel
		natural = maxf(natural, 26.0 + n1 * 16.0 + minf((x - 455.0) * 0.06, 25.0))
	natural = clampf(natural, 2.0, 110.0)
	if i < 0:
		return natural
	var zn := zone_of[i]
	var low := track.pos[i].y - 1.7
	if zn == "bridge":
		low = minf(low, natural)
	var reach := 100.0
	if zn == "city" or zn == "coast":
		reach = 130.0
	return lerpf(low, natural, smoothstep(track.hw[i] + 20.0, track.hw[i] + reach, d))

# ---------------------------------------------------------------- chunk helpers

func chunk_of(s: float) -> int:
	return clampi(int(track.wrap_s(s) / CHUNK), 0, _nchunk - 1)

func geo(chunk: Variant, kind: String) -> Geo:
	var d: Dictionary
	if chunk is int:
		d = _chunks[chunk]
	else:
		while _chunks.size() <= _nchunk + 63:
			_chunks.append({})
		d = _chunks[_nchunk + posmod(hash(chunk), 64)]
	if not d.has(kind):
		d[kind] = Geo.new()
	return d[kind]

func instance(type: String, xf: Transform3D) -> void:
	var k := "%s|%d|%d" % [type, floori(xf.origin.x / 380.0), floori(xf.origin.z / 380.0)]
	if not _multi.has(k):
		_multi[k] = []
	_multi[k].append(xf)

## Horizontal unit vector to the right of the road at s.
func flat_right(s: float) -> Vector3:
	var r := track.frame(s).basis.x
	return Vector3(r.x, 0, r.z).normalized()

## Point `d` metres beyond the road edge on side (+1 right / -1 left), dy above the edge.
func edge_point(s: float, side: float, d: float, dy := 0.0) -> Vector3:
	var p := track.frame(s, side * track.half_width(s)).origin
	return p + flat_right(s) * side * d + Vector3(0, dy, 0)

# ---------------------------------------------------------------- materials and sky

func _shader(shader_name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % shader_name)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _make_materials() -> void:
	var noise: Texture2D = load("res://assets/tex/road_noise.png")
	var nrm: Texture2D = load("res://assets/tex/asphalt_n.png")
	var walks := PackedFloat32Array([96.0, 344.0, 610.0, 2780.0, 3190.0])
	if theme.id != "bogaz":
		walks.fill(-1000.0)
		if theme.get("crosswalks", false):
			var k := 0
			var s := 90.0
			while s < track.length - 60.0 and k < 5:
				if track.zone_at(s) in ["city", "downtown", "neon"]:
					walks[k] = s
					k += 1
					s += 260.0
				s += 40.0
	mats.road = _shader("road", {"noise_tex": noise, "normal_tex": nrm, "track_len": track.length, "crosswalks": walks})
	mats.road.set_shader_parameter("base_mul", theme.get("road", Vector3.ONE))
	mats.road.set_shader_parameter("patches", theme.get("patches", 0.0))
	if theme.has("kerb_a"):
		mats.road.set_shader_parameter("kerb_a", theme.kerb_a)
	if theme.has("kerb_b"):
		mats.road.set_shader_parameter("kerb_b", theme.kerb_b)
	mats.ground = _shader("ground", {"noise_tex": noise})
	mats.prop = _shader("vcolor")
	mats.foliage = _shader("foliage", {"atlas": load("res://assets/tex/leaves.png")})
	mats.facade = _shader("facade", {"atlas": load("res://assets/tex/facade.png"), "interior": load("res://assets/tex/interior.png")})
	mats.shop = _shader("shop", {"atlas": load("res://assets/tex/shops.png")})
	mats.sign = _shader("sign", {"atlas": load("res://assets/tex/signs.png")})
	mats.led = _shader("bridge_light")
	mats.tunnel = _shader("tunnel")
	mats.terrain = _shader("terrain", {"noise_tex": noise})
	mats.water = _shader("water", {"sky_noise": noise, "normal_tex": nrm, "sun_dir": SUN_DIR})
	mats.sky = _shader("sky", {"sky_noise": noise, "sun_dir": SUN_DIR})
	var bands := PackedVector3Array()
	for c: Color in theme.get("strata", []):
		bands.append(Vector3(c.r, c.g, c.b))
	var n_bands := bands.size()
	bands.resize(5)
	mats.land = _shader("land", {"noise_tex": noise, "bands": bands, "n_bands": n_bands})
	if theme.id != "bogaz":
		if theme.get("sea") != null:
			mats.water.set_shader_parameter("bridge", Vector4(0, 0, 0, -100))
			mats.water.set_shader_parameter("deep_col", theme.get("water", Vector3(0.004, 0.035, 0.075)))
		if theme.has("leaf_tint"):
			var lt: Color = theme.leaf_tint
			mats.foliage.set_shader_parameter("leaf_mul", Vector3(lt.r, lt.g, lt.b))

func _make_environment() -> void:
	var sky := Sky.new()
	sky.sky_material = mats.sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.53, 0.80)
	env.ambient_light_energy = 1.05
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00075
	env.fog_light_color = Color(0.36, 0.22, 0.36)
	env.fog_light_energy = 0.9
	env.fog_sun_scatter = 0.25
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	env.adjustment_brightness = 1.02
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	add_child(sun)
	# warm low key from the west-south-west, a bit higher than the visible sun so the road catches it
	sun.basis = Basis.looking_at(-Vector3(-0.72, 0.42, 0.45).normalized(), Vector3.UP)
	sun.light_color = Color(1.0, 0.60, 0.34)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.light_specular = 0.3
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill = DirectionalLight3D.new()
	add_child(fill)
	fill.basis = Basis.looking_at(-Vector3(0.7, 0.55, 0.3).normalized(), Vector3.UP)
	fill.light_color = Color(0.40, 0.52, 1.0)
	fill.light_energy = 0.35
	fill.light_specular = 0.3
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY

# ---------------------------------------------------------------- road and pavements

func _samples_of(chunk: int) -> Array:
	var st := track.step_len()
	var a := int(ceil(chunk * CHUNK / st))
	var b := mini(int(ceil((chunk + 1) * CHUNK / st)), track.count)
	var out := []
	for i in range(a, b + 1):
		out.append(i)
	return out

func _zone_weight(zone: String) -> PackedFloat32Array:
	var a := PackedFloat32Array()
	for i in track.count:
		a.append(1.0 if zone_of[i] == zone else 0.0)
	return track._smooth(a, 4)

func _build_road() -> void:
	var tun := _zone_weight("tunnel")
	var bri := _zone_weight("bridge")
	var kerb := PackedFloat32Array()
	for i in track.count:
		kerb.append(signf(track.curv[i]) if absf(track.curv[i]) > 1.0 / 140.0 else 0.0)
	var st := track.step_len()
	lamp_weight = PackedFloat32Array()
	for i in track.count:
		var v := 1.0
		if theme.id != "bogaz":
			var kind: String = theme.zones.get(zone_of[i], theme.zones.open).lamp
			v = {"street": 1.0, "modern": 1.0, "lantern": 0.55, "flood": 0.75}.get(kind, 0.0)
		lamp_weight.append(v)
	if theme.id != "bogaz":
		lamp_weight = track._smooth(lamp_weight, 8)
	const LAT := [-1.0, -0.5, 0.0, 0.5, 1.0]
	for ch in _nchunk:
		var g := geo(ch, "road")
		var ids := _samples_of(ch)
		var rows := []
		for k: int in ids:
			var i := k % track.count
			var row := []
			var hw := track.hw[i]
			var col := Color((1.0 - tun[i]) * lamp_weight[i], tun[i], bri[i])
			for l: float in LAT:
				var lat := l * hw
				row.append([track.pos[i] + track.right[i] * lat, track.up[i], col,
					Vector2(lat, k * st), Vector2(hw, kerb[i]), track.right[i]])
			rows.append(row)
		for r in rows.size() - 1:
			for j in LAT.size() - 1:
				var a: Array = rows[r][j]
				var b: Array = rows[r][j + 1]
				var c: Array = rows[r + 1][j + 1]
				var d: Array = rows[r + 1][j]
				for p: Array in [a, c, b, a, d, c]:
					g.v.push_back(p[0])
					g.n.push_back(p[1])
					g.c.push_back(p[2])
					g.uv.push_back(p[3])
					g.uv2.push_back(p[4])
					var tn: Vector3 = p[5]
					g.tg.append_array(PackedFloat32Array([tn.x, tn.y, tn.z, 1.0]))

func _apron_profile(i: int, side: float) -> Array:
	# list of [distance beyond edge, dy, colour (a = paving)]
	var z := zone_of[i % track.count]
	var pave := Color(0.40, 0.37, 0.36, 1.0)
	var grass := Color(0.24, 0.31, 0.16, 0.0)
	var gravel := Color(0.34, 0.29, 0.26, 0.15)
	if z == "bridge":
		return [[0.0, 0.0, Color(0.22, 0.23, 0.27, 0.6)], [2.6, 0.02, Color(0.22, 0.23, 0.27, 0.6)]]
	if z == "tunnel":
		return [[0.0, 0.0, gravel], [0.6, 0.0, gravel]]
	var base := pave if (z == "city" or z == "coast") else (grass if z == "hill" else gravel)
	var w := shore[i % track.count]
	if side > 0.0 and w < 60.0:
		return [[0.0, 0.0, base], [w * 0.5, 0.0, base], [w, 0.0, base]]
	if z == "city":
		return [[0.0, 0.0, pave], [8.0, 0.0, pave], [20.0, -0.1, pave], [23.0, -2.2, grass]]
	var near := pave if z == "coast" else gravel
	return [[0.0, 0.0, near], [4.0, 0.0, near if z == "coast" else base], [14.0, -0.4, grass], [22.0, -2.6, grass]]

func _build_apron() -> void:
	var st := track.step_len()
	var lamps := _zone_weight("tunnel")
	for ch in _nchunk:
		var g := geo(ch, "ground")
		var ids := _samples_of(ch)
		var sel := []
		for k in ids.size():
			if k % 2 == 0 or k == ids.size() - 1:
				sel.append(ids[k])
		for r in sel.size() - 1:
			var i0: int = sel[r]
			var i1: int = sel[r + 1]
			var s0 := i0 * st
			var s1 := i1 * st
			for side: float in [-1.0, 1.0]:
				var p0 := _apron_profile(i0, side)
				var p1 := _apron_profile(i1, side)
				var steps := maxi(p0.size(), p1.size())
				for j in steps - 1:
					var a0: Array = p0[mini(j, p0.size() - 1)]
					var a1: Array = p0[mini(j + 1, p0.size() - 1)]
					var b0: Array = p1[mini(j, p1.size() - 1)]
					var b1: Array = p1[mini(j + 1, p1.size() - 1)]
					var v00 := edge_point(s0, side, a0[0], a0[1])
					var v01 := edge_point(s0, side, a1[0], a1[1])
					var v10 := edge_point(s1, side, b0[0], b0[1])
					var v11 := edge_point(s1, side, b1[0], b1[1])
					var hw0 := track.hw[i0 % track.count]
					var hw1 := track.hw[i1 % track.count]
					var u00 := Vector2(side * (hw0 + a0[0]), s0)
					var u01 := Vector2(side * (hw0 + a1[0]), s0)
					var u10 := Vector2(side * (hw1 + b0[0]), s1)
					var u11 := Vector2(side * (hw1 + b1[0]), s1)
					var e := Vector2(hw0, 1.0 - lamps[i0 % track.count])
					var col: Color = a1[2]
					# wind so the face points up on either side
					var quadp := [[v00, u00], [v01, u01], [v11, u11], [v10, u10]] if side > 0.0 else [[v01, u01], [v00, u00], [v10, u10], [v11, u11]]
					g.quad(quadp[0][0], quadp[1][0], quadp[2][0], quadp[3][0], col, e, quadp[0][1], quadp[1][1], quadp[2][1], quadp[3][1])
				# quay wall down into the sea
				if side > 0.0 and p0.size() == 3 and zone_of[i0 % track.count] != "bridge":
					var w0 := edge_point(s0, side, p0[2][0])
					var w1 := edge_point(s1, side, p1[p1.size() - 1][0])
					var pg := geo(ch, "prop")
					var down0 := Vector3(w0.x, -1.5, w0.z)
					var down1 := Vector3(w1.x, -1.5, w1.z)
					pg.quad(down0, down1, w1, w0, Color(0.30, 0.27, 0.25), Vector2(0, 0.9))
					var up := Vector3(0, 0.28, 0)
					pg.quad(w1, w0, w0 + up, w1 + up, Color(0.62, 0.58, 0.52), Vector2(0.03, 0.8))

# ---------------------------------------------------------------- terrain and sea

func _build_terrain() -> void:
	const CELL := 13.0
	const TILE := 58
	var x0 := -560.0
	var z0 := -1090.0
	var nx := 141
	var nz := 164
	var h := PackedFloat32Array()
	var wet := PackedByteArray()
	var col := PackedColorArray()
	var urban := PackedFloat32Array()
	h.resize((nx + 1) * (nz + 1))
	wet.resize(h.size())
	col.resize(h.size())
	urban.resize(h.size())
	for iz in nz + 1:
		for ix in nx + 1:
			var x := x0 + ix * CELL
			var z := z0 + iz * CELL
			var k := iz * (nx + 1) + ix
			var w := is_water(x, z)
			wet[k] = 1 if w else 0
			var y := -5.0 if w else ground_height(x, z)
			h[k] = y
			var rock := smoothstep(0.2, 0.6, _noise.get_noise_2d(x * 0.02, z * 0.02 + 40.0))
			var c := Color(0.17, 0.23, 0.17).lerp(Color(0.33, 0.29, 0.28), rock)
			if y < 3.0:
				c = Color(0.18, 0.16, 0.15)
			col[k] = c
			var u := 1.0
			if x > 450.0 and x < 700.0 and z > 180.0 and z < 640.0:
				u = 0.55
			urban[k] = u
	var normals := PackedVector3Array()
	normals.resize(h.size())
	for iz in nz + 1:
		for ix in nx + 1:
			var k := iz * (nx + 1) + ix
			var hl := h[k - 1] if ix > 0 else h[k]
			var hr := h[k + 1] if ix < nx else h[k]
			var hu := h[k - nx - 1] if iz > 0 else h[k]
			var hd := h[k + nx + 1] if iz < nz else h[k]
			normals[k] = Vector3(hl - hr, 2.0 * CELL, hu - hd).normalized()
	for tz in range(0, nz, TILE):
		for tx in range(0, nx, TILE):
			var g := Geo.new()
			for iz in range(tz, mini(tz + TILE, nz)):
				for ix in range(tx, mini(tx + TILE, nx)):
					var k := iz * (nx + 1) + ix
					var q := [k, k + 1, k + nx + 2, k + nx + 1]
					if wet[q[0]] + wet[q[1]] + wet[q[2]] + wet[q[3]] == 4:
						continue
					for j: int in [0, 1, 2, 0, 2, 3]:
						var p: int = q[j]
						g.v.push_back(Vector3(x0 + (p % (nx + 1)) * CELL, h[p], z0 + (p / (nx + 1)) * CELL))
						g.n.push_back(normals[p])
						g.c.push_back(col[p])
						g.uv.push_back(Vector2(urban[p], 0))
						g.uv2.push_back(Vector2.ZERO)
			if not g.empty():
				_add_mesh(g.mesh(mats.terrain), 0.0, false)

func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(5000, 5000)
	pm.material = mats.water
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.position = Vector3(250, 0, 0) if land == null else Vector3(land.centre.x, land.sea, land.centre.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func _add_mesh(m: Mesh, range_end: float, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if range_end > 0.0:
		mi.visibility_range_end = range_end
	add_child(mi)
	return mi

## Fewer draw calls on the dressed tracks: the skyline pieces become one mesh per material, and road,
## pavement and the plain far scenery are joined over two chunks.
func _merge_chunks() -> void:
	for ch in _chunks.size():
		var d: Dictionary = _chunks[ch]
		for kind: String in d.keys():
			var to := ch
			if kind.ends_with(":far"):
				to = 0
			elif ch < _nchunk and (kind == "road" or kind == "ground" or kind.ends_with(":mid")):
				to = ch - ch % 2
			if to == ch:
				continue
			var g: Geo = d[kind]
			var into := geo(to, kind) if to < _nchunk else (_chunks[to][kind] as Geo)
			into.v.append_array(g.v)
			into.n.append_array(g.n)
			into.c.append_array(g.c)
			into.uv.append_array(g.uv)
			into.uv2.append_array(g.uv2)
			into.tg.append_array(g.tg)
			d.erase(kind)

func _commit_chunks() -> void:
	if theme.id != "bogaz":
		_merge_chunks()
	for ch in _chunks.size():
		var d: Dictionary = _chunks[ch]
		for kind: String in d:
			var g: Geo = d[kind]
			if g.empty():
				continue
			var rng_end := 0.0
			var shadows := false
			var base := kind.get_slice(":", 0)
			match base:
				"road", "ground":
					rng_end = 1100.0 if theme.id == "bogaz" else 800.0
				"land":
					rng_end = 1300.0
				"foliage":
					rng_end = 420.0
					shadows = true
				"prop":
					rng_end = 650.0 if theme.id == "bogaz" else 440.0
					shadows = true
				"facade":
					rng_end = 800.0
					shadows = true
				"shop", "sign":
					rng_end = 450.0
				"tunnel":
					rng_end = 500.0
			var begin := 0.0
			if kind.ends_with(":lod0"):
				rng_end = LOD_AT
			if kind.ends_with(":lod1"):
				begin = LOD_AT
				rng_end = 800.0
				shadows = false
			if kind.ends_with(":mid"):
				rng_end = 620.0
				shadows = false
			if kind.ends_with(":far"):
				rng_end = 0.0
				shadows = false
			var mat: Material = mats[base]
			_add_mesh(g.mesh(mat), rng_end, shadows).visibility_range_begin = begin
	_chunks.clear()

# ---------------------------------------------------------------- start gantry

func _build_gantry() -> void:
	var f := track.frame(0.0)
	var hw := track.half_width(0.0)
	var g := Geo.new()
	var steel := Color(0.16, 0.17, 0.22)
	var at := func(x: float, y: float, z: float) -> Transform3D:
		return Transform3D(f.basis, f * Vector3(x, y, z))
	for side: float in [-1.0, 1.0]:
		var x := side * (hw + 0.9)
		for dz: float in [-0.5, 0.5]:
			g.box(at.call(x, 4.6, dz), Vector3(0.28, 9.4, 0.28), steel, Vector2(0, 0.4))
		for k in 8:
			g.box(at.call(x, 0.8 + k * 1.1, 0.0), Vector3(0.18, 0.12, 1.1), steel, Vector2(0, 0.4))
		g.box(at.call(x, 4.6, 0.62), Vector3(0.1, 8.8, 0.06), Color(1.0, 0.42, 0.1), Vector2(2.2, 0.5))
		g.box(at.call(x, 0.5, 0.0), Vector3(1.1, 1.0, 1.7), Color(0.09, 0.09, 0.12))
	var span := hw * 2.0 + 2.2
	g.box(at.call(0.0, 9.45, 0.0), Vector3(span, 0.3, 1.3), steel, Vector2(0, 0.4), false)
	g.box(at.call(0.0, 7.15, 0.0), Vector3(span, 0.3, 1.3), steel, Vector2(0, 0.4), false)
	g.box(at.call(0.0, 8.3, 0.0), Vector3(span - 0.6, 2.0, 0.7), Color(0.03, 0.035, 0.08))
	for dz: float in [0.66, -0.66]:
		g.box(at.call(0.0, 7.0, dz), Vector3(span, 0.07, 0.07), Color(0.2, 0.75, 1.0), Vector2(3.0, 0.5))
		g.box(at.call(0.0, 9.63, dz), Vector3(span, 0.07, 0.07), Color(1.0, 0.45, 0.1), Vector2(3.0, 0.5))
	_add_mesh(g.mesh(mats.prop), 0.0, true)

	var s := Geo.new()
	var half := 7.6
	for face: float in [1.0, -1.0]:
		var z := 0.37 * face
		var a: Vector3 = f * Vector3(-half * face, 7.35, z)
		var b: Vector3 = f * Vector3(half * face, 7.35, z)
		var c: Vector3 = f * Vector3(half * face, 9.25, z)
		var d: Vector3 = f * Vector3(-half * face, 9.25, z)
		s.quad(a, b, c, d, Color.WHITE, Vector2.ZERO, Vector2(0, 0.125), Vector2(1, 0.125), Vector2(1, 0), Vector2(0, 0))
	_add_mesh(s.mesh(mats.sign), 0.0, false)

	_start_mat = _shader("startlight")
	var l := Geo.new()
	var hous := Geo.new()
	for k in 3:
		var x := (k - 1) * 1.8
		hous.box(at.call(x, 6.62, 0.25), Vector3(1.6, 1.12, 0.3), Color(0.03, 0.03, 0.04), Vector2(0, 0.4), false)
		for seg in 16:
			var a0 := TAU * seg / 16.0
			var a1 := TAU * (seg + 1) / 16.0
			var o := Vector3(x, 6.58, 0.42)
			var p0: Vector3 = f * o
			var p1: Vector3 = f * (o + Vector3(cos(a0), sin(a0), 0) * 0.48)
			var p2: Vector3 = f * (o + Vector3(cos(a1), sin(a1), 0) * 0.48)
			l.tri(p0, p1, p2, Color.WHITE, Vector2(k, 0), Vector2(0.5, 0.5),
				Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5))
	_add_mesh(hous.mesh(mats.prop), 0.0, false)
	_add_mesh(l.mesh(_start_mat), 0.0, false)
