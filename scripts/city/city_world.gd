class_name CityWorld
extends Node3D
## Draws the open city from a CityMap: roads with junctions, pavements, street lamps, buildings,
## the strait and the Golden Horn, Boğaziçi Köprüsü, the Haliç bridges, Dolmabahçe Tüneli and
## the landmarks. Shares the race tracks' shaders and sky, and the Boğaz track's building code.

const Geo := preload("res://scripts/track/geo.gd")
const Scenery := preload("res://scripts/track/scenery.gd")
const Weather := preload("res://scripts/track/weather.gd")
const Foliage := preload("res://scripts/track/foliage.gd")

const SUN_DIR := Vector3(-0.93, 0.07, -0.36)
const LAMP_STEP := 32.0
const BLOCK := 330.0              # mesh cell size
const NO_LIT := Vector2(0, 0.85)
const LIT := Vector2(2.2, 0.5)
const SPECIAL := ["bridge", "tunnel", "lowbridge", "trench"]
const Stunts := preload("res://scripts/track/stunts.gd")
const Extras := preload("res://scripts/track/race_props.gd")

var map: CityMap
var mats := {}
var env: Environment
var sun: DirectionalLight3D
var fill: DirectionalLight3D
var theme := {}
var weather := "acik"
var tod := "gece"
var track: TrackData = null       # Weather asks; the city has none
var zone_of: Array[String] = []
var build_ms := 0
var stats := {}

var _sky_fx: Weather
var _geos := {}                   # key -> {kind -> Geo}
var _jr := PackedFloat32Array()   # junction radius per node
var _rng := RandomNumberGenerator.new()
var _sc: Scenery
var _lamp_tmpl: Geo
var _rail_lamp_tmpl: Geo
var _trees := {}                  # type|variant -> Array[Transform3D]
var stunts: Stunts                # race on a city route: nitro canisters
var _extras: Extras               # roadblocks, spike strips, speed cameras
var _start_mat: ShaderMaterial

func _enter_tree() -> void:
	if not Quality.changed.is_connected(_apply_quality):
		Quality.changed.connect(_apply_quality)
	_apply_quality()

func build(m: CityMap, tod_: String = "gece", weather_: String = "acik") -> void:
	var t0 := Time.get_ticks_msec()
	map = m
	tod = tod_
	weather = weather_
	theme = Themes.get_theme("istanbul_gunduz")
	_rng.seed = 90210
	_make_materials()
	_make_environment()
	_sc = Scenery.new()
	_sc.w = self
	_sc.rng.seed = 5150
	_templates()
	_junction_radii()
	var t1 := Time.get_ticks_msec()
	_roads()
	_junctions()
	if map.country:
		_measure_land()
	_terrain()
	_water()
	_bridge_dress()
	_tunnel_dress()
	var t2 := Time.get_ticks_msec()
	if map.country:
		_countryside()
	else:
		_landmarks()
		_buildings()
		_far_city()
	_dead_end_barriers()
	_street_guides()
	var t3 := Time.get_ticks_msec()
	_commit()
	_commit_trees()
	_sky_fx = Weather.new()
	add_child(_sky_fx)
	_sky_fx.setup(self)
	_apply_sky()
	_apply_quality()
	build_ms = Time.get_ticks_msec() - t0
	stats["roads_ms"] = t2 - t1
	stats["buildings_ms"] = t3 - t2
	stats["commit_ms"] = Time.get_ticks_msec() - t3

func set_conditions(weather_: String, tod_: String) -> void:
	weather = weather_ if weather_ in ["acik", "yagmur", "kar", "sis", "firtina"] else "acik"
	tod = tod_ if tod_ in ["gunduz", "aksam", "gece"] else "gece"
	_apply_sky()

func _apply_sky() -> void:
	if not is_instance_valid(_sky_fx):
		return
	_sky_fx.apply(weather, tod)
	env.fog_density = maxf(env.fog_density, 0.0011)

func _apply_quality() -> void:
	var q := Quality
	if q == null or env == null:
		return
	q.configure_environment(env)
	q.configure_sun(sun)
	_apply_sky()

# ---------------------------------------------------------------- what Scenery and Weather ask

func geo(key: Variant, kind: String) -> Geo:
	if not _geos.has(key):
		_geos[key] = {}
	var d: Dictionary = _geos[key]
	if not d.has(kind):
		d[kind] = Geo.new()
	return d[kind]

func cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / BLOCK), floori(p.z / BLOCK))

func clear_of_road(x: float, z: float, margin: float) -> bool:
	return map.clear_of_road(x, z, margin)

func is_water(x: float, z: float) -> bool:
	return CityMap.shore(x, z) < 6.0

func ground_height(_x: float, _z: float) -> float:
	return 0.0

func nearest_xz(_x: float, _z: float, _reach: float) -> Array:
	return [1.0e9, -1]

func chunk_of(_s: float) -> int:
	return 0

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
	# every road piece that starts at a junction starts at s = 500: a zebra crossing there
	var walks := PackedFloat32Array([504.0, -1000.0, -1000.0, -1000.0, -1000.0])
	mats.road = _shader("road", {"noise_tex": noise, "normal_tex": nrm, "track_len": 1.0e7, "crosswalks": walks})
	mats.road.set_shader_parameter("base_mul", theme.get("road", Vector3.ONE))
	mats.road.set_shader_parameter("patches", 0.35)
	mats.ground = _shader("ground", {"noise_tex": noise})
	mats.prop = _shader("vcolor")
	mats.lamp = mats.prop
	mats.foliage = _shader("foliage", {"atlas": load("res://assets/tex/leaves.png")})
	mats.facade = _shader("facade", {"atlas": load("res://assets/tex/facade.png"), "interior": load("res://assets/tex/interior.png")})
	mats.shop = _shader("shop", {"atlas": load("res://assets/tex/shops.png")})
	mats.sign = _shader("sign", {"atlas": load("res://assets/tex/signs.png")})
	mats.led = _shader("bridge_light")
	mats.tunnel = _shader("tunnel")
	mats.terrain = _shader("terrain", {"noise_tex": noise})
	mats.water = _shader("water", {"sky_noise": noise, "normal_tex": nrm, "sun_dir": SUN_DIR})
	mats.water.set_shader_parameter("bridge", Vector4(0, 0, 0, -100))
	mats.water.set_shader_parameter("towers", Vector2(1.0e5, 1.0e5))
	mats.water.set_shader_parameter("deep_col", Vector3(0.004, 0.028, 0.060))
	mats.sky = _shader("sky", {"sky_noise": noise, "sun_dir": SUN_DIR})
	var bands := PackedVector3Array()
	bands.resize(5)
	mats.land = _shader("land", {"noise_tex": noise, "bands": bands, "n_bands": 0})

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
	env.tonemap_white = 5.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.0008
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	add_child(sun)
	sun.look_at_from_position(Vector3.ZERO, -Vector3(-0.72, 0.42, 0.45).normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.shadow_blur = 1.2
	sun.light_specular = 0.3
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	fill = DirectionalLight3D.new()
	add_child(fill)
	fill.look_at_from_position(Vector3.ZERO, -Vector3(0.7, 0.55, 0.3).normalized(), Vector3.UP)
	fill.light_specular = 0.3
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY

func _templates() -> void:
	var steel := Color(0.22, 0.23, 0.26)
	# street lamp standing on the pavement, its arm reaching over the kerb lane
	var g := Geo.new()
	g.prism(Vector3.ZERO, 0.16, 0.11, 8.2, 6, steel, Vector2(0, 0.5))
	g.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 8.1, -2.4)), Vector3(0.12, 0.12, 4.9), steel, Vector2(0, 0.5))
	g.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 7.95, -4.8)), Vector3(0.45, 0.22, 0.9), steel, Vector2(0, 0.5))
	g.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 7.83, -4.8)), Vector3(0.36, 0.05, 0.75), Color(1.0, 0.78, 0.45), LIT)
	g.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.35, 0.0)), Vector3(0.42, 0.7, 0.42), steel, Vector2(0, 0.5))
	_lamp_tmpl = g
	# lamp on a bridge parapet: shorter arm
	var r := Geo.new()
	r.prism(Vector3.ZERO, 0.13, 0.1, 7.6, 6, Color(0.75, 0.76, 0.78), Vector2(0, 0.5))
	r.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 7.5, -1.3)), Vector3(0.1, 0.1, 2.7), Color(0.75, 0.76, 0.78), Vector2(0, 0.5))
	r.box(Transform3D(Basis.IDENTITY, Vector3(0.0, 7.38, -2.6)), Vector3(0.34, 0.05, 0.7), Color(1.0, 0.82, 0.55), LIT)
	_rail_lamp_tmpl = r

# ---------------------------------------------------------------- roads

func _dir(e: int, from_a: bool) -> Vector3:
	var a := map.nodes[map.ea[e]]
	var b := map.nodes[map.eb[e]]
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	return d if from_a else -d

## How far each road stops short of its junction so neighbours do not overlap.
func _junction_radii() -> void:
	_jr.resize(map.nodes.size())
	for i in map.nodes.size():
		var es: Array = map.adj[i]
		if es.size() < 2:
			_jr[i] = 0.0
			continue
		if es.size() == 2 and map.nodes[i].y > 0.5:
			_jr[i] = 0.0     # a bend on a raised road
			continue
		var angs := []
		for e: int in es:
			var d := _dir(e, map.ea[e] == i)
			angs.append([atan2(d.z, d.x), map.ehw[e]])
		angs.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var r := 0.6
		for k in angs.size():
			var p: Array = angs[k]
			var q: Array = angs[(k + 1) % angs.size()]
			var gap: float = fposmod(q[0] - p[0], TAU)
			if gap < PI - 0.02:
				r = maxf(r, (p[1] + q[1]) * 0.5 / tan(gap * 0.5) + 0.8)
		if es.size() >= 3:
			r = maxf(r, _max_hw(i) + 3.5)
		_jr[i] = minf(r, 42.0)

func _max_hw(i: int) -> float:
	var h := 0.0
	for e: int in map.adj[i]:
		h = maxf(h, map.ehw[e])
	return h

func _roads() -> void:
	for e in map.ea.size():
		var a := map.ea[e]
		var b := map.eb[e]
		var L := map.edge_len(e)
		var ra := _jr[a]
		var rb := _jr[b]
		if L - ra - rb < 1.0:
			continue
		var mid := ra + (L - ra - rb) * 0.5
		_half(e, true, ra, mid)
		_half(e, false, rb, L - mid)

## One half of a road, drawn outwards from its junction: from distance d0 to d1 along it.
func _half(e: int, from_a: bool, d0: float, d1: float) -> void:
	var kind: String = map.ekind[e]
	var node := map.ea[e] if from_a else map.eb[e]
	var start := map.nodes[node]
	var fwd := _dir(e, from_a)
	var right := Vector3(-fwd.z, 0.0, fwd.x)
	var hw: float = map.ehw[e]
	var L := map.edge_len(e)
	var junction: bool = map.adj[node].size() >= 3 and kind not in SPECIAL
	var s0 := 500.0 if junction else 1500.0
	var tunnel := kind == "tunnel"
	var bridge := kind in ["bridge", "lowbridge"]
	var lamps := 0.0 if tunnel else 1.0
	var flags := Color(lamps, 1.0 if tunnel else 0.0, 1.0 if bridge else 0.0)
	var raised := map.nodes[map.ea[e]].y != map.nodes[map.eb[e]].y or map.nodes[map.ea[e]].y > 0.5
	var step := 8.0 if raised else maxf(d1 - d0, 1.0)
	var n := maxi(1, int(ceil((d1 - d0) / step)))
	var rows := []
	for k in n + 1:
		var d := lerpf(d0, d1, float(k) / n)
		var t := d / L if from_a else 1.0 - d / L
		var p := Vector3(start.x, 0.0, start.z) + fwd * d
		p.y = map.height_at(e, t)
		rows.append([p, s0 + d - d0])
	var g := geo(cell(rows[0][0].lerp(rows[-1][0], 0.5)), "road")
	const LAT := [-1.0, -0.5, 0.0, 0.5, 1.0]
	for r in rows.size() - 1:
		var p0: Vector3 = rows[r][0]
		var p1: Vector3 = rows[r + 1][0]
		var up := (p1 - p0).cross(right).normalized() * -1.0
		if up.y < 0.0:
			up = -up
		for j in LAT.size() - 1:
			var quad := [
				[p0 + right * LAT[j] * hw, Vector2(LAT[j] * hw, rows[r][1])],
				[p0 + right * LAT[j + 1] * hw, Vector2(LAT[j + 1] * hw, rows[r][1])],
				[p1 + right * LAT[j + 1] * hw, Vector2(LAT[j + 1] * hw, rows[r + 1][1])],
				[p1 + right * LAT[j] * hw, Vector2(LAT[j] * hw, rows[r + 1][1])]]
			for idx: int in [0, 2, 1, 0, 3, 2]:
				var q: Array = quad[idx]
				g.v.push_back(q[0])
				g.n.push_back(up)
				g.c.push_back(flags)
				g.uv.push_back(q[1])
				g.uv2.push_back(Vector2(hw, 0.0))
				g.tg.append_array(PackedFloat32Array([right.x, right.y, right.z, 1.0]))
	if kind in SPECIAL or raised or kind in CityMap.RAILED:
		_deck_sides(e, rows, right, hw, kind)
	elif kind != "alley":
		_pavements(rows, right, hw)
	if not tunnel and kind != "alley" and kind != "trench":
		_lamp_e = e
		_lamps_along(rows, right, hw, kind in SPECIAL or raised or kind in CityMap.RAILED)

func _pavements(rows: Array, right: Vector3, hw: float) -> void:
	var w := CityMap.WALK
	var p0: Vector3 = rows[0][0]
	var p1: Vector3 = rows[-1][0]
	var s0: float = rows[0][1]
	var s1: float = rows[-1][1]
	var g := geo(cell(p0.lerp(p1, 0.5)), "ground")
	var pg := geo(cell(p0.lerp(p1, 0.5)), "prop")
	var col := Color(0.62, 0.60, 0.57, 1.0)
	var kerb := Color(0.55, 0.55, 0.55)
	const UP := 0.16
	for side: float in [-1.0, 1.0]:
		var a0 := p0 + right * side * hw
		var a1 := p1 + right * side * hw
		var b0 := p0 + right * side * (hw + w)
		var b1 := p1 + right * side * (hw + w)
		var lift := Vector3(0, UP, 0)
		var pts := [[a0 + lift, Vector2(side * hw, s0)], [b0 + lift, Vector2(side * (hw + w), s0)],
			[b1 + lift, Vector2(side * (hw + w), s1)], [a1 + lift, Vector2(side * hw, s1)]]
		var order := [0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]
		for idx: int in order:
			g.v.push_back(pts[idx][0])
			g.n.push_back(Vector3.UP)
			g.c.push_back(col)
			g.uv.push_back(pts[idx][1])
			g.uv2.push_back(Vector2(hw, 1.0))
		# kerb face
		if side > 0.0:
			pg.quad(a1, a0, a0 + lift, a1 + lift, kerb, NO_LIT)
		else:
			pg.quad(a0, a1, a1 + lift, a0 + lift, kerb, NO_LIT)

## Concrete parapets and the slab edge on bridges and ramps, the walls in the tunnel.
func _deck_sides(e: int, rows: Array, right: Vector3, hw: float, kind: String) -> void:
	var mid: Vector3 = rows[0][0].lerp(rows[-1][0], 0.5)
	var pg := geo(cell(mid), "prop")
	var concrete := Color(0.66, 0.65, 0.62)
	var under := Color(0.40, 0.40, 0.42)
	if kind == "tunnel":
		return
	if kind == "trench":
		# open ramp down to a tunnel: concrete walls up to the ground on both sides
		for r in rows.size() - 1:
			var p0: Vector3 = rows[r][0]
			var p1: Vector3 = rows[r + 1][0]
			for side: float in [-1.0, 1.0]:
				var a0 := p0 + right * side * (hw + 0.3)
				var a1 := p1 + right * side * (hw + 0.3)
				var t0 := Vector3(a0.x, 0.9, a0.z)
				var t1 := Vector3(a1.x, 0.9, a1.z)
				if side > 0.0:
					pg.quad(a1, a0, t0, t1, concrete, NO_LIT)
				else:
					pg.quad(a0, a1, t1, t0, concrete, NO_LIT)
				var o0 := t0 + right * side * 0.6
				var o1 := t1 + right * side * 0.6
				if side < 0.0:
					pg.quad(t0, t1, o1, o0, concrete.lightened(0.1), NO_LIT)
				else:
					pg.quad(o0, o1, t1, t0, concrete.lightened(0.1), NO_LIT)
		return
	if kind == "country" and rows[0][0].y < 0.3 and rows[-1][0].y < 0.3:
		_guard_rail(pg, rows[0][0], rows[-1][0], right, hw)
		return
	for r in rows.size() - 1:
		var p0: Vector3 = rows[r][0]
		var p1: Vector3 = rows[r + 1][0]
		for side: float in [-1.0, 1.0]:
			var a0 := p0 + right * side * (hw + 0.1)
			var a1 := p1 + right * side * (hw + 0.1)
			var o0 := p0 + right * side * (hw + 0.6)
			var o1 := p1 + right * side * (hw + 0.6)
			var h := Vector3(0, 1.05, 0)
			if side > 0.0:
				pg.quad(a1, a0, a0 + h, a1 + h, concrete, NO_LIT)
				pg.quad(o0, o1, o1 + h, o0 + h, concrete.darkened(0.1), NO_LIT)
			else:
				pg.quad(a0, a1, a1 + h, a0 + h, concrete, NO_LIT)
				pg.quad(o1, o0, o0 + h, o1 + h, concrete.darkened(0.1), NO_LIT)
			if side < 0.0:
				pg.quad(a0 + h, a1 + h, o1 + h, o0 + h, concrete.lightened(0.1), NO_LIT)
			else:
				pg.quad(o0 + h, o1 + h, a1 + h, a0 + h, concrete.lightened(0.1), NO_LIT)
			if p0.y < 0.3 and p1.y < 0.3:
				continue
			# slab edge below the parapet
			var dn := Vector3(0, -1.4, 0)
			if side > 0.0:
				pg.quad(o0 + dn, o1 + dn, o1, o0, under, NO_LIT)
			else:
				pg.quad(o1 + dn, o0 + dn, o0, o1, under, NO_LIT)
		if p0.y < 0.3 and p1.y < 0.3:
			continue
		# underside
		var l0 := p0 - right * (hw + 0.6) + Vector3(0, -1.4, 0)
		var r0 := p0 + right * (hw + 0.6) + Vector3(0, -1.4, 0)
		var l1 := p1 - right * (hw + 0.6) + Vector3(0, -1.4, 0)
		var r1 := p1 + right * (hw + 0.6) + Vector3(0, -1.4, 0)
		pg.quad(l0, r0, r1, l1, under.darkened(0.2), NO_LIT)
	# piers under raised parts, down to the ground or into the water
	var span := 0.0
	for r in rows.size() - 1:
		span += rows[r][0].distance_to(rows[r + 1][0])
		var p: Vector3 = rows[r][0]
		if span > (34.0 if kind == "lowbridge" else 46.0) and (p.y > 3.0 or kind == "lowbridge"):
			span = 0.0
			var floor_y := CityMap.SEA - 4.0 if CityMap.shore(p.x, p.z) < 8.0 else -0.3
			var top := p.y - 1.4
			var hgt := top - floor_y
			if hgt > 0.5:
				var b := Basis(Vector3.UP, atan2(right.x, right.z))
				pg.box(Transform3D(b, Vector3(p.x, floor_y + hgt * 0.5, p.z)), Vector3(hw * 1.3, hgt, 2.2), under, NO_LIT)

## Steel guard rail of the country roads: a folded beam on posts, open below so the land shows.
func _guard_rail(pg: Geo, p0: Vector3, p1: Vector3, right: Vector3, hw: float) -> void:
	var steel := Color(0.60, 0.62, 0.65)
	var e := Vector2(0, 0.35)
	var L := p0.distance_to(p1)
	var f := (p1 - p0) / maxf(L, 0.01)
	for side: float in [-1.0, 1.0]:
		var out := right * side
		var a := p0 + out * (hw + 0.25)
		var b := p1 + out * (hw + 0.25)
		for y: Array in [[0.44, 0.60, 0.00, 0.10, 1.0], [0.60, 0.68, 0.10, 0.10, 0.62], [0.68, 0.86, 0.10, 0.00, 0.95]]:
			var a0: Vector3 = a + out * y[2] + Vector3.UP * y[0]
			var a1: Vector3 = b + out * y[2] + Vector3.UP * y[0]
			var b0: Vector3 = a + out * y[3] + Vector3.UP * y[1]
			var b1: Vector3 = b + out * y[3] + Vector3.UP * y[1]
			if side > 0.0:
				pg.quad(a1, a0, b0, b1, steel * y[4], e)
			else:
				pg.quad(a0, a1, b1, b0, steel * y[4], e)
		# seen from outside
		var o0 := a + out * 0.14
		var o1 := b + out * 0.14
		if side > 0.0:
			pg.quad(o0 + Vector3.UP * 0.44, o1 + Vector3.UP * 0.44, o1 + Vector3.UP * 0.86, o0 + Vector3.UP * 0.86, steel * 0.7, e)
		else:
			pg.quad(o1 + Vector3.UP * 0.44, o0 + Vector3.UP * 0.44, o0 + Vector3.UP * 0.86, o1 + Vector3.UP * 0.86, steel * 0.7, e)
		var n := maxi(1, int(L / 6.0))
		var bs := Basis(Vector3.UP, atan2(f.x, f.z))
		for k in n:
			var at := a.lerp(b, (k + 0.5) / n) + out * 0.2
			pg.box(Transform3D(bs, at + Vector3.UP * 0.38), Vector3(0.12, 0.92, 0.12), steel * 0.75, e)
			if k % 4 == 1:
				pg.box(Transform3D(bs, at + Vector3.UP * 0.95 - out * 0.12), Vector3(0.10, 0.10, 0.10), Color(1.0, 0.55, 0.08), Vector2(2.2, 0.5))

var _lamp_e := 0

func _lamps_along(rows: Array, right: Vector3, hw: float, rail: bool) -> void:
	var p0: Vector3 = rows[0][0]
	var p1: Vector3 = rows[-1][0]
	var s0: float = rows[0][1]
	var s1: float = rows[-1][1]
	var fwd := (Vector3(p1.x, 0, p1.z) - Vector3(p0.x, 0, p0.z)).normalized()
	var length := s1 - s0
	if length < 6.0:
		return
	for side: float in [1.0, -1.0]:
		var off := 16.0 if side > 0.0 else 48.0
		var s := off + ceilf((s0 + 5.0 - off) / 64.0) * 64.0
		while s < s1 - 2.0:
			var t := (s - s0) / length
			var base := _row_at(rows, t)
			var post := base + right * side * (hw + (0.35 if rail else 2.6))
			if rail:
				post.y += 1.05 if map.ekind[_lamp_e] != "country" else 0.0
			var b := Basis.looking_at(right * side, Vector3.UP)   # arm points back over the road
			geo(cell(post), "lamp").add(_rail_lamp_tmpl if rail else _lamp_tmpl, Transform3D(b, post))
			s += 64.0
		if fwd == Vector3.ZERO:
			break

func _row_at(rows: Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (rows.size() - 1)
	var i := mini(int(f), rows.size() - 2)
	return (rows[i][0] as Vector3).lerp(rows[i + 1][0], f - i)

## Plain asphalt where roads meet: corners of every road end, fanned around the junction.
func _junctions() -> void:
	for i in map.nodes.size():
		var es: Array = map.adj[i]
		var c := map.nodes[i]
		if _jr[i] <= 0.0 and es.size() != 1:
			continue
		var pts := []
		if es.size() == 1:
			# dead end: a round cap
			var e: int = es[0]
			var d := _dir(e, map.ea[e] == i)
			var hw: float = map.ehw[e]
			for k in 9:
				var a := atan2(d.z, d.x) + PI * 0.5 + PI * k / 8.0
				pts.append(c + Vector3(cos(a), 0, sin(a)) * hw)
		else:
			for e: int in es:
				var d := _dir(e, map.ea[e] == i)
				var right := Vector3(-d.z, 0, d.x)
				var hw: float = map.ehw[e]
				var t := _jr[i] / map.edge_len(e)
				var y := map.height_at(e, t if map.ea[e] == i else 1.0 - t)
				var at := c + d * _jr[i]
				at.y = y
				pts.append(at + right * hw)
				pts.append(at - right * hw)
			for q: Array in _gaps(i):
				if q[2] > PI + 0.04:
					for k in range(0, int(ceil((q[2] - PI) / 0.2)) + 1):
						var a: float = q[3] + PI * 0.5 + (q[2] - PI) * k / ceil((q[2] - PI) / 0.2)
						pts.append(c + Vector3(cos(a), 0, sin(a)) * lerpf(map.ehw[q[0]], map.ehw[q[1]], k / ceil((q[2] - PI) / 0.2)))
		pts.sort_custom(func(p: Vector3, q: Vector3) -> bool: return atan2(p.z - c.z, p.x - c.x) < atan2(q.z - c.z, q.x - c.x))
		var g := geo(cell(c), "road")
		var flags := Color(1.0, 0.0, 0.0)
		for k in pts.size():
			var p: Vector3 = pts[k]
			var q: Vector3 = pts[(k + 1) % pts.size()]
			if es.size() == 1 and k == pts.size() - 1:
				break
			# sorted by angle = clockwise seen from above, which is Godot's front face
			for v: Vector3 in [c, p, q]:
				g.v.push_back(v)
				g.n.push_back(Vector3.UP)
				g.c.push_back(flags)
				g.uv.push_back(Vector2(0.0, 3000.0))
				g.uv2.push_back(Vector2(60.0, 0.0))
				g.tg.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 1.0]))

# ---------------------------------------------------------------- land and sea

func _terrain() -> void:
	const STEP := 30.0
	const EXT := 3150.0
	var n := int(EXT * 2.0 / STEP)
	var trenches := []
	for e in map.ea.size():
		if map.ekind[e] == "trench":
			trenches.append(e)
	var ys := PackedFloat32Array()
	var cols := PackedColorArray()
	ys.resize((n + 1) * (n + 1))
	cols.resize(ys.size())
	for iz in n + 1:
		for ix in n + 1:
			var x := -EXT + ix * STEP
			var z := -EXT + iz * STEP
			var sh := CityMap.shore(x, z)
			var k := iz * (n + 1) + ix
			ys[k] = -0.3 if sh > 4.0 else lerpf(-0.3, -7.0, clampf((4.0 - sh) / 16.0, 0.0, 1.0))
			for te: int in trenches:
				var ta := Vector2(map.nodes[map.ea[te]].x, map.nodes[map.ea[te]].z)
				var tb := Vector2(map.nodes[map.eb[te]].x, map.nodes[map.eb[te]].z)
				var ab := tb - ta
				var u := clampf((Vector2(x, z) - ta).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var dd := Vector2(x, z).distance_to(ta + ab * u)
				if dd < 40.0:
					ys[k] = minf(ys[k], lerpf(map.height_at(te, u) - 0.5, -0.3, smoothstep(8.0, 40.0, dd)))
			if map.country and sh > 4.0:
				ys[k] += _hill_at(x, z)
			var park := 0.0 if map.country else _park_at(x, z)
			# the outskirts are greener, the north is forest
			var wild := smoothstep(CityMap.HALF, CityMap.HALF + 500.0, maxf(absf(x), absf(z)))
			if map.country:
				park = 0.62 + 0.38 * _noise.get_noise_2d(x * 2.0, z * 2.0 + 400.0)
			park = maxf(park, wild * (0.9 if z < -CityMap.HALF else 0.45))
			var base := Color(0.50, 0.48, 0.44).lerp(Color(0.34, 0.44, 0.24), park)
			if sh < 10.0:
				base = Color(0.48, 0.46, 0.42)
			cols[k] = base
	for cz in range(0, n, 24):
		for cx in range(0, n, 24):
			var g := Geo.new()
			for iz in range(cz, mini(cz + 24, n)):
				for ix in range(cx, mini(cx + 24, n)):
					var p := []
					for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
						var k := (iz + o.y) * (n + 1) + ix + o.x
						p.append([Vector3(-EXT + (ix + o.x) * STEP, ys[k], -EXT + (iz + o.y) * STEP), cols[k]])
					if p[0][0].y < -6.9 and p[1][0].y < -6.9 and p[2][0].y < -6.9 and p[3][0].y < -6.9:
						continue
					for tri: Array in [[0, 1, 2], [0, 2, 3]]:
						var a: Vector3 = p[tri[0]][0]
						var b: Vector3 = p[tri[1]][0]
						var c: Vector3 = p[tri[2]][0]
						var nn := (c - a).cross(b - a).normalized()
						if nn.y < 0.0:
							nn = -nn
						for j: int in tri:
							g.v.push_back(p[j][0])
							g.n.push_back(nn)
							g.c.push_back(p[j][1])
							g.uv.push_back(Vector2(0.0 if map.country else 1.0, 0.0))
							g.uv2.push_back(Vector2.ZERO)
			if g.empty():
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = g.mesh(mats.terrain)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 1400.0       # chunks are 720 m across: only the near ones are drawn
			add_child(mi)

## Green squares: around the big mosques and on Çamlıca hill.
func _park_at(x: float, z: float) -> float:
	var v := 0.0
	for p: Vector3 in _parks():
		v = maxf(v, 1.0 - smoothstep(p.z * 0.75, p.z, Vector2(x, z).distance_to(Vector2(p.x, p.y))))
	return v

func _parks() -> Array:
	return [Vector3(-330, 640, 90), Vector3(1010, -60, 160), Vector3(-760, 690, 60), Vector3(870, 830, 70)]

## Water only over the sea and the strait, so a road below sea level on land stays dry.
func _water() -> void:
	const STEP := 60.0
	const EXT := 3600.0
	var n := int(EXT * 2.0 / STEP)
	var wet := PackedByteArray()
	wet.resize((n + 1) * (n + 1))
	for iz in n + 1:
		for ix in n + 1:
			wet[iz * (n + 1) + ix] = 1 if CityMap.shore(-EXT + ix * STEP, -EXT + iz * STEP) < 8.0 else 0
	for cz in range(0, n, 20):
		for cx in range(0, n, 20):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var any := false
			for iz in range(cz, mini(cz + 20, n)):
				for ix in range(cx, mini(cx + 20, n)):
					var k := iz * (n + 1) + ix
					if wet[k] + wet[k + 1] + wet[k + n + 1] + wet[k + n + 2] == 0:
						continue
					any = true
					var x0 := -EXT + ix * STEP
					var z0 := -EXT + iz * STEP
					var q := [Vector3(x0, 0, z0), Vector3(x0 + STEP, 0, z0), Vector3(x0 + STEP, 0, z0 + STEP), Vector3(x0, 0, z0 + STEP)]
					for idx: int in [0, 1, 2, 0, 2, 3]:
						st.set_normal(Vector3.UP)
						st.add_vertex(q[idx])
			if not any:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = mats.water
			mi.position = Vector3(0, CityMap.SEA, 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 2200.0
			add_child(mi)
	# the open sea beyond the map to the south, and plain land out to the horizon elsewhere
	var far := PlaneMesh.new()
	far.size = Vector2(24000, 11800)
	var south := MeshInstance3D.new()
	south.mesh = far
	south.material_override = mats.water
	south.position = Vector3(0, CityMap.SEA - 0.03, 1150.0 + 5900.0)
	south.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(south)
	const LAND := 3140.0
	var land := StandardMaterial3D.new()
	land.albedo_color = Color(0.30, 0.38, 0.22)
	land.roughness = 1.0
	for r: Rect2 in [Rect2(-12000, -12000, 12000 - LAND, 13150), Rect2(LAND, -12000, 12000 - LAND, 13150), Rect2(-LAND, -12000, LAND * 2.0, 12000 - LAND)]:
		var pm := PlaneMesh.new()
		pm.size = r.size
		var g := MeshInstance3D.new()
		g.mesh = pm
		g.material_override = land
		g.position = Vector3(r.get_center().x, -0.32, r.get_center().y)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(g)

# ---------------------------------------------------------------- bridge and tunnel

func _bridge_dress() -> void:
	# the suspension towers and cables of Boğaziçi Köprüsü over its main span
	for e in map.ea.size():
		if map.ekind[e] == "bridge" and map.nodes[map.ea[e]].y > 10.0 and map.nodes[map.eb[e]].y > 10.0:
			_suspension(e)

func _suspension(span: int) -> void:
	var a := map.nodes[map.ea[span]]
	var b := map.nodes[map.eb[span]]
	var fwd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var hw: float = map.ehw[span] + 1.6
	var g := geo("bridge%d" % span, "prop:far")
	var deck_y := a.y
	var steel := Color(0.82, 0.82, 0.80)
	var L := Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))
	var towers := [a + fwd * 40.0, b - fwd * 40.0]
	var top := deck_y + 62.0
	var yb := atan2(fwd.x, fwd.z)
	for t: Vector3 in towers:
		for side: float in [-1.0, 1.0]:
			var leg := t + right * side * hw
			var h := top - CityMap.SEA + 4.0
			g.box(Transform3D(Basis(Vector3.UP, yb), Vector3(leg.x, CityMap.SEA - 4.0 + h * 0.5, leg.z)), Vector3(3.2, h, 4.2), steel, Vector2(0, 0.5))
		for hgt: float in [deck_y - 3.0, deck_y + 30.0, top - 2.0]:
			g.box(Transform3D(Basis(Vector3.UP, yb), Vector3(t.x, hgt, t.z)), Vector3(hw * 2.0 + 2.0, 2.6, 3.0), steel, Vector2(0, 0.5))
		# red aircraft lights
		for side: float in [-1.0, 1.0]:
			var lp := t + right * side * hw
			g.box(Transform3D(Basis.IDENTITY, Vector3(lp.x, top + 0.8, lp.z)), Vector3(0.8, 0.8, 0.8), Color(1.0, 0.15, 0.1), Vector2(4.0, 0.5))
	# main cables: sag between the towers, run down to the anchorages beyond
	var t0: Vector3 = towers[0]
	var t1: Vector3 = towers[1]
	var dist := Vector2(t0.x, t0.z).distance_to(Vector2(t1.x, t1.z))
	for side: float in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		const N := 40
		for k in N + 1:
			var u := float(k) / N
			var p := t0.lerp(t1, u) + right * side * hw
			p.y = top - 1.0 - 58.0 * 4.0 * u * (1.0 - u)
			if k > 0:
				_beam(g, prev, p, 0.55, steel)
				# hangers down to the deck
				var deck := Vector3(p.x, deck_y + 1.2, p.z)
				if p.y - deck.y > 2.0:
					_beam(g, p, deck, 0.12, steel)
			prev = p
		for end: int in 2:
			var tw: Vector3 = towers[end]
			var away := -fwd if end == 0 else fwd
			var anchor := tw + away * 150.0 + right * side * hw
			anchor.y = deck_y - 2.0
			var from := tw + right * side * hw
			from.y = top - 1.0
			_beam(g, from, anchor, 0.55, steel)
	stats["bridge_span"] = L
	stats["bridge_towers"] = dist

func _beam(g: Geo, a: Vector3, b: Vector3, th: float, col: Color) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.01:
		return
	var z := d / l
	var x := z.cross(Vector3.UP)
	if x.length() < 0.01:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := x.cross(z).normalized()
	g.box(Transform3D(Basis(x, y, z), (a + b) * 0.5), Vector3(th, th, l), col, Vector2(0, 0.5))

## A portal where the tunnel meets an open road; a seam where it goes on as tunnel.
func _tunnel_goes_on(node: int) -> bool:
	for f: int in map.adj[node]:
		if map.ekind[f] != "tunnel":
			return false
	return map.adj[node].size() == 2

func _tunnel_dress() -> void:
	for e in map.ea.size():
		if map.ekind[e] != "tunnel":
			continue
		var a := map.nodes[map.ea[e]]
		var b := map.nodes[map.eb[e]]
		var fwd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		var hw: float = map.ehw[e] + 0.4
		var L := map.edge_len(e)
		var on_a := _tunnel_goes_on(map.ea[e])
		var on_b := _tunnel_goes_on(map.eb[e])
		var d0 := 0.0 if on_a else _jr[map.ea[e]] + 6.0
		var d1 := L if on_b else L - _jr[map.eb[e]] - 6.0
		var tg := geo(cell(a.lerp(b, 0.5)), "tunnel")
		var pg := geo(cell(a.lerp(b, 0.5)), "prop")
		const H := 6.2
		var n := maxi(1, int((d1 - d0) / 6.0))
		var at := func(d: float) -> Vector3:
			return a.lerp(b, d / L)
		for k in n:
			var s0 := lerpf(d0, d1, float(k) / n)
			var s1 := lerpf(d0, d1, float(k + 1) / n)
			var p0: Vector3 = at.call(s0)
			var p1: Vector3 = at.call(s1)
			for side: float in [-1.0, 1.0]:
				var w0 := p0 + right * side * hw
				var w1 := p1 + right * side * hw
				var up := Vector3(0, H, 0)
				var c := Color(0.0, 0.0, 0.0)
				if side > 0.0:
					tg.quad(w1, w0, w0 + up, w1 + up, c, Vector2.ZERO, Vector2(s1, 0), Vector2(s0, 0), Vector2(s0, H), Vector2(s1, H))
				else:
					tg.quad(w0, w1, w1 + up, w0 + up, c, Vector2.ZERO, Vector2(s0, 0), Vector2(s1, 0), Vector2(s1, H), Vector2(s0, H))
			var cl := p0 - right * hw + Vector3(0, H, 0)
			var cr := p0 + right * hw + Vector3(0, H, 0)
			var dl := p1 - right * hw + Vector3(0, H, 0)
			var dr := p1 + right * hw + Vector3(0, H, 0)
			tg.quad(cr, cl, dl, dr, Color(1.0, 0, 0), Vector2.ZERO, Vector2(s0, H), Vector2(s0, H + hw * 2.0), Vector2(s1, H + hw * 2.0), Vector2(s1, H))
			# two rows of lights under the roof
			for side: float in [-0.55, 0.55]:
				var lp := p0.lerp(p1, 0.5) + right * side * hw + Vector3(0, H - 0.12, 0)
				pg.box(Transform3D(Basis(Vector3.UP, atan2(fwd.x, fwd.z)), lp), Vector3(0.35, 0.1, 2.6), Color(1.0, 0.86, 0.62), Vector2(3.0, 0.5))
			# a covered road at street level carries a park on top; a deep tunnel is out of sight
			if p0.y > -1.0:
				var roof := Color(0.30, 0.42, 0.22)
				var o0 := p0 + Vector3(0, H + 0.5, 0)
				var o1 := p1 + Vector3(0, H + 0.5, 0)
				pg.quad(o1 - right * (hw + 14.0), o1 + right * (hw + 14.0), o0 + right * (hw + 14.0), o0 - right * (hw + 14.0), roof, NO_LIT)
				if k % 3 == 1:
					for side: float in [-1.0, 1.0]:
						_tree_at("plane", o0 + right * side * (hw * 0.5 + _rng.randf_range(0.0, 10.0)), _rng.randf_range(0.8, 1.15))
		# the portals
		for end: int in 2:
			if (on_a if end == 0 else on_b):
				continue
			var p: Vector3 = at.call(d0 if end == 0 else d1)
			var face := -fwd if end == 0 else fwd
			var b2 := Basis(Vector3.UP, atan2(face.x, face.z))
			var top := maxf(H + 1.6, 1.2 - p.y)
			pg.box(Transform3D(b2, p + Vector3(0, H + (top - H) * 0.5, 0) + face * 0.6), Vector3(hw * 2.0 + 3.0, top - H + 1.6, 1.4), Color(0.62, 0.60, 0.56), NO_LIT)
			for side: float in [-1.0, 1.0]:
				pg.box(Transform3D(b2, p + right * side * (hw + 0.9) + Vector3(0, H * 0.5, 0) + face * 0.6), Vector3(1.8, H + 1.0, 1.4), Color(0.62, 0.60, 0.56), NO_LIT)
		# side walls of a covered road at street level
		if a.y > -1.0 and b.y > -1.0:
			for side: float in [-1.0, 1.0]:
				var m0 := a + fwd * d0 + right * side * (hw + 7.5)
				var m1 := a + fwd * d1 + right * side * (hw + 7.5)
				var b3 := Basis(Vector3.UP, atan2(fwd.x, fwd.z))
				pg.box(Transform3D(b3, (m0 + m1) * 0.5 + Vector3(0, (H + 0.5) * 0.5, 0)), Vector3(14.0, H + 0.5, d1 - d0), Color(0.56, 0.54, 0.50), NO_LIT)

# ---------------------------------------------------------------- landmarks

## A clear spot near `at` with room for radius r, or Vector2.INF.
func _free_site(at: Vector2, r: float) -> Vector2:
	for ring in 10:
		for k in 12:
			var a := TAU * k / 12.0 + ring
			var p := at + Vector2(cos(a), sin(a)) * ring * 18.0
			var ok := not is_water(p.x, p.y)
			for j in 8:
				var q := p + Vector2(cos(TAU * j / 8.0), sin(TAU * j / 8.0)) * r
				if not clear_of_road(q.x, q.y, 1.0) or is_water(q.x, q.y):
					ok = false
					break
			if ok and clear_of_road(p.x, p.y, r * 0.5):
				return p
	return Vector2.INF

func _landmarks() -> void:
	var placed := {}
	for m: Array in [["Sultanahmet Camii", Vector2(-300, 700), 1.0, 0.15, 4], ["Ayasofya", Vector2(-170, 590), 1.05, 0.6, 4],
			["Süleymaniye", Vector2(-760, 600), 1.15, 0.0, 4], ["Mihrimah", Vector2(560, 120), 0.7, 0.3, 2],
			["Ortaköy Camii", Vector2(-90, -760), 0.5, 0.0, 2]]:
		var site := _free_site(m[1], 36.0 * m[2])
		if site == Vector2.INF:
			continue
		_sc._mosque(m[0], site, m[2], m[3], m[4])
		_sc._occupy(site, 36.0 * m[2])
		placed[m[0]] = site
	var galata := _free_site(Vector2(-360, 140), 15.0)
	if galata != Vector2.INF:
		_sc._stone_tower(galata)
		placed["Galata Kulesi"] = galata
	# Kız Kulesi on its rock off Üsküdar
	var kz := 260.0
	var kx := CityMap.strait_x(kz) + CityMap.strait_hw(kz) * 0.55
	var g := geo("landmarks", "prop:far")
	var stone := Color(0.86, 0.82, 0.74)
	g.prism(Vector3(kx, CityMap.SEA - 2.0, kz), 16.0, 14.0, 3.6, 14, Color(0.40, 0.38, 0.34), NO_LIT, true)
	g.box(Transform3D(Basis.IDENTITY, Vector3(kx, CityMap.SEA + 5.5, kz)), Vector3(18.0, 7.0, 12.0), stone, Vector2(0.3, 0.8))
	g.prism(Vector3(kx + 3.0, CityMap.SEA + 9.0, kz), 3.4, 3.0, 13.0, 10, stone, Vector2(0.3, 0.8), true)
	g.prism(Vector3(kx + 3.0, CityMap.SEA + 22.0, kz), 3.8, 3.8, 3.0, 10, Color(1.0, 0.82, 0.5), Vector2(1.2, 0.8), true)
	g.prism(Vector3(kx + 3.0, CityMap.SEA + 25.0, kz), 3.6, 0.0, 6.0, 10, Color(0.30, 0.38, 0.50), Vector2(0.15, 0.6))
	# Çamlıca TV tower on the hill, seen from everywhere
	var tv := Vector3(1010, -0.3, -60)
	g.prism(tv, 9.0, 3.2, 150.0, 12, Color(0.86, 0.87, 0.88), Vector2(0, 0.6))
	g.prism(tv + Vector3(0, 120, 0), 9.0, 9.0, 12.0, 16, Color(0.30, 0.44, 0.58), Vector2(0.9, 0.3), true)
	g.prism(tv + Vector3(0, 150, 0), 2.0, 0.4, 70.0, 8, Color(0.9, 0.9, 0.9), Vector2(0, 0.6))
	g.box(Transform3D(Basis.IDENTITY, tv + Vector3(0, 221, 0)), Vector3(1.2, 1.2, 1.2), Color(1.0, 0.15, 0.1), Vector2(4.0, 0.5))
	_sc._occupy(Vector2(tv.x, tv.z), 14.0)
	# ferries waiting at the piers
	for fp: Vector2 in [Vector2(CityMap.strait_x(820) + CityMap.strait_hw(820) - 30.0, 820), Vector2(CityMap.strait_x(-200) - CityMap.strait_hw(-200) + 30.0, -200),
			Vector2(-60, CityMap.horn_z(-60) + 20.0), Vector2(CityMap.strait_x(-1000), -1000)]:
		_ferry(g, Vector3(fp.x, CityMap.SEA, fp.y), _rng.randf_range(0.0, TAU))
	# park trees
	for p: Vector3 in _parks():
		for k in int(p.z * 0.45):
			var a := _rng.randf() * TAU
			var r := sqrt(_rng.randf()) * p.z * 0.85
			var q := Vector2(p.x, p.y) + Vector2(cos(a), sin(a)) * r
			if not clear_of_road(q.x, q.y, 2.0) or is_water(q.x, q.y) or not _sc._footprint_free(q, 4.0):
				continue
			_tree_at(["plane", "cypress", "pine"][_rng.randi() % 3], Vector3(q.x, -0.3, q.y), _rng.randf_range(0.8, 1.3))
			_sc._occupy(q, 3.0)
	stats["landmarks"] = placed.keys()

func _ferry(g: Geo, at: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	g.box(Transform3D(b, at + b * Vector3(0, 1.2, 0)), Vector3(9.0, 2.6, 34.0), Color(0.92, 0.92, 0.9), NO_LIT, false)
	g.box(Transform3D(b, at + b * Vector3(0, 3.6, 0)), Vector3(8.0, 2.4, 22.0), Color(0.95, 0.95, 0.93), NO_LIT)
	for k in 8:
		for side: float in [-1.0, 1.0]:
			g.box(Transform3D(b, at + b * Vector3(side * 4.02, 3.7, -9.0 + k * 2.6)), Vector3(0.06, 1.0, 1.6), Color(1.0, 0.86, 0.55), Vector2(1.6, 0.5))
	g.prism(at + Vector3(0, 4.8, 0), 1.1, 1.0, 3.4, 8, Color(0.12, 0.13, 0.15), NO_LIT, true)

func _tree_at(type: String, p: Vector3, scale: float) -> void:
	var v := _rng.randi() % int(Foliage.VARIANTS.get(type, 1))
	var key := "%s|%d" % [type, v]
	if not _trees.has(key):
		_trees[key] = []
	_trees[key].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * scale), p))

func _commit_trees() -> void:
	# one multimesh per kind of tree and per 400 m square, so far trees are not drawn at all
	var count := 0
	for key: String in _trees:
		var type := key.get_slice("|", 0)
		var v := int(key.get_slice("|", 1))
		var mesh: ArrayMesh = (Foliage.make(type, v, false) as Geo).mesh(mats.foliage)
		var cells := {}
		for xf: Transform3D in _trees[key]:
			var c := Vector2i(floori(xf.origin.x / 400.0), floori(xf.origin.z / 400.0))
			if not cells.has(c):
				cells[c] = []
			cells[c].append(xf)
		for c: Vector2i in cells:
			var list: Array = cells[c]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, list[i])
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.visibility_range_end = 620.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			count += list.size()
	stats["trees"] = count

# ---------------------------------------------------------------- buildings

func _style(d: String) -> Dictionary:
	match d:
		"Sultanahmet":
			return {"floors": Vector2i(2, 4), "wid": Vector2(9, 14), "shop": 0.6, "pitched": 0.6, "styles": [0, 2, 3]}
		"Fatih":
			return {"floors": Vector2i(3, 5), "wid": Vector2(10, 15), "shop": 0.45, "pitched": 0.4, "styles": [0, 2, 3]}
		"Karaköy":
			return {"floors": Vector2i(4, 7), "wid": Vector2(11, 16), "shop": 0.6, "pitched": 0.1, "styles": [0, 2]}
		"Beyoğlu":
			return {"floors": Vector2i(4, 7), "wid": Vector2(10, 15), "shop": 0.55, "pitched": 0.1, "styles": [0, 2]}
		"Taksim":
			return {"floors": Vector2i(5, 9), "wid": Vector2(13, 19), "shop": 0.7, "pitched": 0.0, "styles": [0, 2, 1]}
		"Beşiktaş":
			return {"floors": Vector2i(5, 8), "wid": Vector2(12, 18), "shop": 0.5, "pitched": 0.0, "styles": [0, 2]}
		"Levent":
			return {"floors": Vector2i(8, 14), "wid": Vector2(16, 24), "shop": 0.2, "pitched": 0.0, "styles": [1], "tower": 0.45}
		"Ortaköy":
			return {"floors": Vector2i(2, 4), "wid": Vector2(9, 14), "shop": 0.5, "pitched": 0.5, "styles": [0, 2, 3]}
		"Beylerbeyi":
			return {"floors": Vector2i(2, 3), "wid": Vector2(9, 13), "shop": 0.15, "pitched": 0.8, "styles": [0, 3]}
		"Üsküdar":
			return {"floors": Vector2i(3, 6), "wid": Vector2(10, 15), "shop": 0.4, "pitched": 0.3, "styles": [0, 2, 3]}
		"Çamlıca":
			return {"floors": Vector2i(2, 4), "wid": Vector2(10, 14), "shop": 0.1, "pitched": 0.6, "styles": [0, 3]}
		"Sarıyer", "Beykoz":
			return {"floors": Vector2i(2, 3), "wid": Vector2(10, 14), "shop": 0.05, "pitched": 0.85, "styles": [0, 3], "sparse": 3.0}
		"Esenler", "Ataşehir":
			return {"floors": Vector2i(6, 11), "wid": Vector2(14, 20), "shop": 0.25, "pitched": 0.0, "styles": [0, 1, 2], "sparse": 1.6, "tower": 0.15}
		"Bakırköy", "Maltepe":
			return {"floors": Vector2i(4, 7), "wid": Vector2(12, 17), "shop": 0.4, "pitched": 0.2, "styles": [0, 2], "sparse": 1.8}
		_:
			return {"floors": Vector2i(4, 8), "wid": Vector2(11, 17), "shop": 0.7, "pitched": 0.1, "styles": [0, 2]}

func _buildings() -> void:
	var walls: Array = theme.get("walls", Scenery.WALL_TINTS)
	var towers: Array = [Color(0.55, 0.66, 0.78), Color(0.45, 0.55, 0.62), Color(0.70, 0.76, 0.82), Color(0.38, 0.46, 0.56)]
	var count := 0
	for e in map.ea.size():
		if map.ekind[e] in SPECIAL or map.ekind[e] in ["alley", "highway"]:
			if map.ekind[e] == "highway":
				_road_trees(e, 0.35)
			continue
		var a := map.nodes[map.ea[e]]
		var b := map.nodes[map.eb[e]]
		if a.y > 0.5 or b.y > 0.5:
			continue
		var outer := CityMap.district_of((a.x + b.x) * 0.5, (a.z + b.z) * 0.5) in CityMap.OUTSKIRTS
		if outer:
			_road_trees(e, 0.5)
		var L := map.edge_len(e)
		var fwd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		var hw: float = map.ehw[e]
		var avenue: bool = map.ekind[e] != "street"
		for side: float in [-1.0, 1.0]:
			var d := _jr[map.ea[e]] + CityMap.WALK + 3.0
			var stop := L - _jr[map.eb[e]] - CityMap.WALK - 3.0
			while d < stop - 6.0:
				var p := a + fwd * d
				var dist := CityMap.district_of(p.x, p.z)
				var st := _style(dist)
				var wid := _rng.randf_range(st.wid.x, st.wid.y)
				var dep := _rng.randf_range(11.0, 16.0)
				var floors := _rng.randi_range(st.floors.x, st.floors.y)
				var opts := {"style": st.styles[_rng.randi() % st.styles.size()], "tint": walls[_rng.randi() % walls.size()],
					"detail": false, "back": false}
				var tower: bool = _rng.randf() < float(st.get("tower", 0.0))
				if tower:
					floors = _rng.randi_range(18, 40)
					wid = _rng.randf_range(16.0, 22.0)
					dep = wid
					opts.tint = towers[_rng.randi() % towers.size()]
					opts.back = true
				elif _rng.randf() < st.shop * (1.25 if avenue else 0.8):
					opts.shop = true
					opts.style = [0, 2][_rng.randi() % 2]
				elif _rng.randf() < st.pitched:
					opts.pitched = true
					opts.roof = Color(0.62, 0.24, 0.14).lerp(Color(0.45, 0.20, 0.12), _rng.randf())
				if opts.style == 1 and not tower:
					opts.tint = towers[_rng.randi() % towers.size()]
				var w2 := minf(wid, stop - d)
				if w2 < 7.0:
					break
				var sparse := float(st.get("sparse", 0.0))
				if sparse > 0.0 and _rng.randf() > 1.0 / sparse:
					d += w2 * 1.5 + _rng.randf_range(4.0, 12.0)
					continue
				var centre := p + fwd * w2 * 0.5 + right * side * (hw + CityMap.WALK + 1.4 + dep * 0.5)
				centre.y = 0.0
				var front := -right * side
				var basis := Basis(Vector3.UP.cross(front), Vector3.UP, front)
				if _sc._site_ok(centre, basis, w2, dep, 0.8):
					opts.detail = avenue and count % 5 == 0
					_sc._building(cell(centre), centre, basis, w2, dep, floors, opts)
					count += 1
					if sparse > 0.0:
						d += w2 + _rng.randf_range(6.0, 14.0)
						continue
					# a second, plainer row behind
					var dep2 := _rng.randf_range(10.0, 15.0)
					var c2 := centre - front * (dep * 0.5 + 2.5 + dep2 * 0.5)
					var w3 := w2 * _rng.randf_range(0.8, 1.0)
					if not tower and _sc._site_ok(c2, basis, w3, dep2, 0.8):
						_sc._building(cell(c2), c2, basis, w3, dep2, maxi(2, floors + _rng.randi_range(-1, 2)),
							{"style": opts.style if opts.style != 1 else 0, "tint": walls[_rng.randi() % walls.size()], "detail": false,
							"back": true, "pitched": opts.get("pitched", false), "roof": opts.get("roof", Color(0.6, 0.24, 0.14))})
						count += 1
				d += w2 + _rng.randf_range(0.6, 3.0)
	stats["buildings"] = count

## Trees beside an outskirts road or a highway, every so often, clear of the road.
func _road_trees(e: int, chance: float) -> void:
	var a := map.nodes[map.ea[e]]
	var b := map.nodes[map.eb[e]]
	var L := map.edge_len(e)
	var fwd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
	var right := Vector3(-fwd.z, 0, fwd.x)
	var hw: float = map.ehw[e]
	var d := 20.0
	while d < L - 20.0:
		for side: float in [-1.0, 1.0]:
			if _rng.randf() < chance:
				var p := a + fwd * d + right * side * (hw + 6.0 + _rng.randf_range(0.0, 14.0))
				p.y = -0.3
				if map.clear_of_road(p.x, p.z, 1.5) and not CityMap.is_water_at(p.x, p.z):
					_tree_at(["plane", "pine"][_rng.randi() % 2] if p.z < -CityMap.HALF else "plane", p, _rng.randf_range(0.8, 1.3))
		d += 26.0

## The city goes on past the last streets: plain blocks out to the horizon on every shore.
func _far_city() -> void:
	var walls: Array = theme.get("walls", Scenery.WALL_TINTS)
	var n := 0
	const STEP := 46.0
	var lim := CityMap.HALF - 25.0
	var x := -1750.0
	while x < 1750.0:
		var z := -1750.0
		while z < 1750.0:
			var p := Vector2(x + _rng.randf_range(-9.0, 9.0), z + _rng.randf_range(-9.0, 9.0))
			z += STEP
			if absf(p.x) < lim and absf(p.y) < lim:
				continue
			if CityMap.shore(p.x, p.y) < 18.0 or not clear_of_road(p.x, p.y, 6.0):
				continue
			var far := maxf(absf(p.x), absf(p.y)) - lim
			var floors := _rng.randi_range(3, 7) + int(far / 120.0)
			if CityMap.district_of(p.x, p.y) == "Levent" and _rng.randf() < 0.35:
				floors = _rng.randi_range(16, 34)
			var w := _rng.randf_range(20.0, 34.0)
			var d := _rng.randf_range(20.0, 34.0)
			var b := Basis(Vector3.UP, _rng.randf_range(-0.2, 0.2) + (0.16 if CityMap.europe(p.x, p.y) else -0.23))
			var c := Vector3(p.x, 0.0, p.y)
			# one far mesh per side of the map: always drawn, few draw calls
			var key := "far%d%d" % [int(p.x > 0.0), int(p.y > 0.0)]
			_sc._building(key, c, b, w, d, floors, {"style": [0, 2][_rng.randi() % 2], "tint": walls[_rng.randi() % walls.size()],
				"detail": false, "back": true, "suffix": ":far"})
			n += 1
		x += STEP
	stats["far_blocks"] = n

## The openings between neighbouring roads of a junction: [edge, next edge clockwise, angle, start angle].
func _gaps(i: int) -> Array:
	var l := []
	for e: int in map.adj[i]:
		var d := _dir(e, map.ea[e] == i)
		l.append([atan2(d.z, d.x), e])
	l.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var out := []
	for k in l.size():
		var q: Array = l[(k + 1) % l.size()]
		var g := fposmod(float(q[0]) - float(l[k][0]), TAU)
		out.append([l[k][1], q[1], g if g > 0.001 else TAU, l[k][0]])
	return out

## Everywhere the open streets end in front of the driver: across T junctions and round the outside of bends
## stands one unbroken ribbon. Corners between two roads get a plain parapet where the roads have rails.
func _street_guides() -> void:
	var batch := GuideRail.Batch.new()
	var n := 0
	for i in map.nodes.size():
		var es: Array = map.adj[i]
		if es.size() < 2 or map.nodes[i].y > 0.5 or map.nodes[i].y < -0.5:
			continue
		if es.any(func(e: int) -> bool: return map.ekind[e] in SPECIAL):
			continue
		var c := map.nodes[i]
		for q: Array in _gaps(i):
			var ea_: int = q[0]
			var eb_: int = q[1]
			var g: float = q[2]
			var bend := g > PI + (0.14 if map.country and es.size() == 2 else 0.21)
			var tee := es.size() >= 3 and g > PI - 0.35
			var railed: bool = map.ekind[ea_] in CityMap.RAILED and map.ekind[eb_] in CityMap.RAILED
			if not bend and not tee and not (railed and es.size() >= 3):
				continue
			var da := _dir(ea_, map.ea[ea_] == i)
			var db := _dir(eb_, map.ea[eb_] == i)
			var na := Vector3(-da.z, 0, da.x)          # towards the gap, seen from road a
			var nb := Vector3(db.z, 0, -db.x)
			var oa: float = map.ehw[ea_] + (0.45 if map.ekind[ea_] in CityMap.RAILED else CityMap.WALK - 0.45)
			var ob: float = map.ehw[eb_] + (0.45 if map.ekind[eb_] in CityMap.RAILED else CityMap.WALK - 0.45)
			var pts := PackedVector3Array()
			if not bend and not tee:
				# the inner corner: a short rounded parapet closes the opening
				var p0 := c + da * _jr[i] + na * oa
				var p2 := c + db * _jr[i] + nb * ob
				var p1 := p0.lerp(p2, 0.5).lerp(c, 0.22)
				for k in 6:
					var u := k / 5.0
					pts.push_back(p0.lerp(p1, u).lerp(p1.lerp(p2, u), u))
				_parapet(pts)
				continue
			var turn := absf(g - PI)
			var ext := 9.0 + (0.0 if bend else 12.0)
			var la := minf(_jr[i] + ext, map.edge_len(ea_) * 0.5)
			var lb := minf(_jr[i] + ext, map.edge_len(eb_) * 0.5)
			if es.size() == 2 and turn < 0.6:
				# one bend of a long curve: meet the next ribbon half way
				la = map.edge_len(ea_) * 0.5
				lb = map.edge_len(eb_) * 0.5
			for k in range(int(ceil(la / 2.5)), 0, -1):
				pts.push_back(c + da * minf(k * 2.5, la) + na * oa)
			var steps := maxi(1, int(ceil(maxf(g - PI, 0.0) / 0.16)))
			for k in steps + 1:
				var a: float = q[3] + PI * 0.5 + maxf(g - PI, 0.0) * k / steps
				if g <= PI:
					pts.push_back((c + na * oa).lerp(c + nb * ob, float(k) / steps))
				else:
					pts.push_back(c + Vector3(cos(a), 0, sin(a)) * lerpf(oa, ob, float(k) / steps))
			for k in range(1, int(ceil(lb / 2.5)) + 1):
				pts.push_back(c + db * minf(k * 2.5, lb) + nb * ob)
			# the road lies on the right hand when walking from a to b clockwise
			batch.add(pts, 1.0, not railed)
			n += 1
	_street_node = Node3D.new()
	add_child(_street_node)
	batch.commit(_street_node)
	stats["street_guides"] = n

func _parapet(pts: PackedVector3Array) -> void:
	var col := Color(0.66, 0.65, 0.62)
	var g := geo(cell(pts[0]), "prop")
	for k in pts.size() - 1:
		var d := pts[k + 1] - pts[k]
		var l := d.length()
		if l < 0.05:
			continue
		g.box(Transform3D(Basis(Vector3.UP.cross(d / l), Vector3.UP, d / l), (pts[k] + pts[k + 1]) * 0.5 + Vector3(0, 0.52, 0)), Vector3(0.5, 1.05, l + 0.1), col, NO_LIT)

var _hill := PackedFloat32Array()      # country: metres to the nearest road, per terrain point

## Rolling land beside the country roads: flat near a road or the water, hills farther away.
func _hill_at(x: float, z: float) -> float:
	if _hill.is_empty():
		return 0.0
	const STEP := 30.0
	const EXT := 3150.0
	var n := int(EXT * 2.0 / STEP) + 1
	var ix := clampi(int((x + EXT) / STEP + 0.5), 0, n - 1)
	var iz := clampi(int((z + EXT) / STEP + 0.5), 0, n - 1)
	var d := minf(_hill[iz * n + ix], CityMap.shore(x, z))
	var a := 0.5 + 0.5 * _noise.get_noise_2d(x, z)
	return smoothstep(48.0, 260.0, d) * (6.0 + 46.0 * a * a)

func _measure_land() -> void:
	const STEP := 30.0
	const EXT := 3150.0
	var n := int(EXT * 2.0 / STEP) + 1
	_noise.seed = 21
	_noise.frequency = 0.0024
	_noise.fractal_octaves = 3
	_hill.resize(n * n)
	_hill.fill(9999.0)
	for e in map.ea.size():
		var a := map.nodes[map.ea[e]]
		var b := map.nodes[map.eb[e]]
		var m := maxi(1, int(a.distance_to(b) / 15.0))
		for k in m + 1:
			var p := a.lerp(b, float(k) / m)
			var cx := int((p.x + EXT) / STEP + 0.5)
			var cz := int((p.z + EXT) / STEP + 0.5)
			for oz in [-1, 0, 1]:
				for ox in [-1, 0, 1]:
					var i: int = clampi(cz + oz, 0, n - 1) * n + clampi(cx + ox, 0, n - 1)
					_hill[i] = minf(_hill[i], Vector2(ox, oz).length() * STEP)
	for pass_ in 2:
		var r := range(n) if pass_ == 0 else range(n - 1, -1, -1)
		var s := -1 if pass_ == 0 else 1
		for iz: int in r:
			for ix: int in r:
				var i := iz * n + ix
				var v := _hill[i]
				if iz + s >= 0 and iz + s < n:
					v = minf(v, _hill[i + s * n] + STEP)
					if ix + s >= 0 and ix + s < n:
						v = minf(v, _hill[i + s * n + s] + STEP * 1.41)
				if ix + s >= 0 and ix + s < n:
					v = minf(v, _hill[i + s] + STEP)
				_hill[i] = v

var _noise := FastNoiseLite.new()

## Woods, single trees and a few farmhouses along the long roads.
func _countryside() -> void:
	var houses := 0
	var walls: Array = theme.get("walls", Scenery.WALL_TINTS)
	for e in map.ea.size():
		if map.ekind[e] in SPECIAL:
			continue
		var a := map.nodes[map.ea[e]]
		var b := map.nodes[map.eb[e]]
		if a.y > 0.5 or b.y > 0.5:
			continue
		var L := map.edge_len(e)
		var fwd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		var hw: float = map.ehw[e]
		var d := 6.0
		while d < L:
			for side: float in [-1.0, 1.0]:
				for row in 3:
					var off := hw + 5.0 + row * 13.0 + _rng.randf_range(0.0, 9.0)
					var p := a + fwd * (d + _rng.randf_range(-5.0, 5.0)) + right * side * off
					var wood := smoothstep(-0.05, 0.25, _noise.get_noise_2d(p.x * 1.7 + 900.0, p.z * 1.7)) * 0.62 + 0.07
					if p.z < -900.0:
						wood = minf(wood + 0.18, 0.8)
					if _rng.randf() > wood or CityMap.shore(p.x, p.z) < 6.0 or not map.clear_of_road(p.x, p.z, 0.5):
						continue
					p.y = -0.35 + _hill_at(p.x, p.z)
					_tree_at("pine" if _rng.randf() < (0.7 if p.z < -600.0 else 0.25) else ("cypress" if _rng.randf() < 0.15 else "plane"), p, _rng.randf_range(0.8, 1.45))
			d += 15.0
		if _rng.randf() < 0.045 and L > 40.0:
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			var c := a.lerp(b, 0.5) + right * side * (hw + 17.0)
			c.y = 0.0
			var front := -right * side
			var basis := Basis(Vector3.UP.cross(front), Vector3.UP, front)
			if CityMap.shore(c.x, c.z) > 20.0 and _sc._site_ok(c, basis, 11.0, 10.0, 0.8):
				_sc._building(cell(c), c, basis, 11.0, 10.0, 2, {"style": 0, "tint": walls[_rng.randi() % walls.size()], "detail": false, "back": false, "pitched": true, "roof": Color(0.58, 0.24, 0.15)})
				houses += 1
	stats["buildings"] = houses
	stats["landmarks"] = []

## Barrier and a no-entry sign where a road stops: there is no way on from here.
func _dead_end_barriers() -> void:
	var n := 0
	for i in map.nodes.size():
		if map.adj[i].size() != 1:
			continue
		var e: int = map.adj[i][0]
		var d := _dir(e, map.ea[e] == i)
		var right := Vector3(-d.z, 0, d.x)
		var hw: float = map.ehw[e] + CityMap.WALK
		var at := map.nodes[i] + d * 0.6
		var g := geo(cell(at), "prop")
		var b := Basis(right, Vector3.UP, -d)
		# the ribbon runs from the middle out to both kerbs: turn round
		for sd: float in [-1.0, 1.0]:
			var pts := PackedVector3Array()
			for k in 7:
				pts.push_back(at + right * sd * hw * k / 6.0)
			GuideRail.place(self, GuideRail.ribbon(pts, -sd))
		# "no entry": red disc with a white bar, on a post at the kerb
		for side: float in [-1.0, 1.0]:
			var post := at + right * side * (hw - 0.6) + d * 0.4
			g.box(Transform3D(b, post + Vector3(0, 1.3, 0)), Vector3(0.1, 2.6, 0.1), Color(0.5, 0.5, 0.52), NO_LIT)
			var c := post + Vector3(0, 2.6, 0) + d * 0.08
			for k in 16:
				var a0 := TAU * k / 16.0
				var a1 := TAU * (k + 1) / 16.0
				var p0 := c + (right * cos(a0) + Vector3.UP * sin(a0)) * 0.45
				var p1 := c + (right * cos(a1) + Vector3.UP * sin(a1)) * 0.45
				g.tri(c, p1, p0, Color(0.85, 0.05, 0.05), Vector2(0.6, 0.6))
			g.box(Transform3D(b, c + d * 0.03), Vector3(0.62, 0.14, 0.02), Color(1, 1, 1), Vector2(0.6, 0.6))
		n += 1
	stats["dead_ends"] = n


var guide_spans := []
var _street_node: Node3D      # the guides of the open streets; a race course has its own

# ---------------------------------------------------------------- meshes

func _commit() -> void:
	var tris := {}
	for key: Variant in _geos:
		var d: Dictionary = _geos[key]
		for kind: String in d:
			var g: Geo = d[kind]
			if g.empty():
				continue
			var base := kind.get_slice(":", 0)
			var range_end := 0.0
			var shadows := false
			# short ranges and no building shadows: the city has to stay smooth on phones
			match base:
				"road":
					range_end = 760.0
				"ground":
					range_end = 380.0
				"facade":
					range_end = 660.0
				"prop":
					range_end = 360.0
				"lamp":
					range_end = 240.0
				"shop", "sign":
					range_end = 240.0
				"tunnel":
					range_end = 420.0
			if kind.ends_with(":far"):
				range_end = 0.0
				shadows = false
			var mi := MeshInstance3D.new()
			mi.mesh = g.mesh(mats[base])
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if range_end > 0.0:
				mi.visibility_range_end = range_end
				mi.visibility_range_end_margin = 40.0
			add_child(mi)
			tris[base] = tris.get(base, 0) + g.v.size() / 3
	_geos.clear()
	stats["tris"] = tris

# ---------------------------------------------------------------- a race on a city route

## Where the racing line passes the mouth of a barred street: [[side, from s, to s]].
func _mouth(c: Vector3, d: Vector3, off: float, hw: float) -> Array:
	var at := c + d * off
	var right := Vector3(-d.z, 0, d.x)
	var q := track.project(at, -1)
	var side := 1.0 if q[1] >= 0.0 else -1.0
	var s0: float = q[0]
	var out := [side, s0, s0]
	for dir: float in [-1.0, 1.0]:
		var k := 0.0
		while k < 60.0:
			var p := track.frame(s0 + dir * k, side * (track.half_width(s0 + dir * k) + 0.55)).origin
			if absf((p - at).dot(right)) > hw + 3.0:
				break
			k += 1.0
		out[1 if dir < 0.0 else 2] = s0 + dir * k
	return [out]

## One unbroken guide past every closed side street and round the outside of the sharp bends.
func _guides(spans: Array) -> void:
	guide_spans = GuideRail.join(spans + GuideRail.bends(track))
	for q: Array in guide_spans:
		GuideRail.along(self, track, q[0], q[1], q[2])
	stats["guides"] = guide_spans.size()

## Turn part of the city into a closed race course: the route's side streets are barred,
## a start gantry, a chequered line and checkpoint arches go up, nitro canisters along the lap.
func setup_route(t: TrackData, def: Dictionary) -> void:
	track = t
	if _street_node:
		remove_child(_street_node)
		_street_node.free()
		_street_node = null
	var on := {}
	for e in def.get("edges", []):
		on[int(e)] = true
	var g := Geo.new()
	var spans := []
	var bars := 0
	for nf in def.get("junctions", []):
		var i := int(nf)
		if map.adj[i].size() < 3:
			continue
		var c := map.nodes[i]
		for e: int in map.adj[i]:
			if on.has(e):
				continue
			var d := _dir(e, map.ea[e] == i)
			spans.append_array(_mouth(c, d, _jr[i] + 1.2, map.ehw[e] + CityMap.WALK))
			bars += 1
	_guides(spans)
	_gantry(g)
	_start_line(g)
	_checkpoints(g, int(def.get("checkpoints", 3)))
	_turn_signs(g)
	var mi := MeshInstance3D.new()
	mi.mesh = g.mesh(mats.prop)
	add_child(mi)
	stunts = Stunts.new()
	add_child(stunts)
	stunts.build(self)
	_extras = Extras.new()
	add_child(_extras)
	_extras.setup(self)
	stats["barred_streets"] = bars

func _gantry(g: Geo) -> void:
	var f := track.frame(0.0)
	var hw := track.half_width(0.0)
	var steel := Color(0.16, 0.17, 0.22)
	var at := func(x: float, y: float, z: float) -> Transform3D:
		return Transform3D(f.basis, f * Vector3(x, y, z))
	for side: float in [-1.0, 1.0]:
		var x := side * (hw + 0.9)
		for dz: float in [-0.5, 0.5]:
			g.box(at.call(x, 4.6, dz), Vector3(0.28, 9.4, 0.28), steel, Vector2(0, 0.4))
		g.box(at.call(x, 4.6, 0.62), Vector3(0.1, 8.8, 0.06), Color(1.0, 0.42, 0.1), Vector2(2.2, 0.5))
		g.box(at.call(x, 0.5, 0.0), Vector3(1.1, 1.0, 1.7), Color(0.09, 0.09, 0.12))
	var span := hw * 2.0 + 2.2
	g.box(at.call(0.0, 9.45, 0.0), Vector3(span, 0.3, 1.3), steel, Vector2(0, 0.4), false)
	g.box(at.call(0.0, 7.15, 0.0), Vector3(span, 0.3, 1.3), steel, Vector2(0, 0.4), false)
	g.box(at.call(0.0, 8.3, 0.0), Vector3(span - 0.6, 2.0, 0.7), Color(0.03, 0.035, 0.08))
	for dz: float in [0.66, -0.66]:
		g.box(at.call(0.0, 7.0, dz), Vector3(span, 0.07, 0.07), Color(0.2, 0.75, 1.0), Vector2(3.0, 0.5))
		g.box(at.call(0.0, 9.63, dz), Vector3(span, 0.07, 0.07), Color(1.0, 0.45, 0.1), Vector2(3.0, 0.5))
	var sg := Geo.new()
	var half := 7.6
	for face: float in [1.0, -1.0]:
		var z := 0.37 * face
		sg.quad(f * Vector3(-half * face, 7.35, z), f * Vector3(half * face, 7.35, z), f * Vector3(half * face, 9.25, z), f * Vector3(-half * face, 9.25, z),
			Color.WHITE, Vector2.ZERO, Vector2(0, 0.125), Vector2(1, 0.125), Vector2(1, 0), Vector2(0, 0))
	var smi := MeshInstance3D.new()
	smi.mesh = sg.mesh(mats.sign)
	add_child(smi)
	_start_mat = _shader("startlight")
	var l := Geo.new()
	for k in 3:
		var x := (k - 1) * 1.8
		g.box(at.call(x, 6.62, 0.25), Vector3(1.6, 1.12, 0.3), Color(0.03, 0.03, 0.04), Vector2(0, 0.4), false)
		for seg in 16:
			var a0 := TAU * seg / 16.0
			var a1 := TAU * (seg + 1) / 16.0
			var o := Vector3(x, 6.58, 0.42)
			l.tri(f * o, f * (o + Vector3(cos(a0), sin(a0), 0) * 0.48), f * (o + Vector3(cos(a1), sin(a1), 0) * 0.48), Color.WHITE, Vector2(k, 0), Vector2(0.5, 0.5),
				Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5))
	var lmi := MeshInstance3D.new()
	lmi.mesh = l.mesh(_start_mat)
	add_child(lmi)

## Chequered start line and grid boxes painted on the street.
func _start_line(g: Geo) -> void:
	var hw := track.half_width(0.0) - 0.6
	var n := int(hw * 2.0 / 0.75)
	for row in 2:
		for k in n:
			var col := Color(0.04, 0.04, 0.045) if (k + row) % 2 == 0 else Color(0.85, 0.85, 0.82)
			var lat := -hw + (k + 0.5) * (hw * 2.0 / n)
			var f := track.frame(track.wrap_s(-0.375 + row * 0.75), lat)
			g.box(Transform3D(f.basis, f.origin + f.basis.y * 0.04), Vector3(hw * 2.0 / n, 0.04, 0.75), col, Vector2(0, 0.6), true)
	for slot in 6:
		var s := track.wrap_s(-8.0 - slot * 9.0)
		var lat := -3.2 if slot % 2 == 0 else 3.2
		var f := track.frame(s, lat)
		g.box(Transform3D(f.basis, f.origin + f.basis.y * 0.04), Vector3(2.8, 0.03, 0.18), Color(0.85, 0.85, 0.82), Vector2(0, 0.6))

## Light arches over the road at even distances: the checkpoints of the lap.
func _checkpoints(g: Geo, n: int) -> void:
	for k in range(1, n + 1):
		var s := track.length * k / (n + 1.0)
		var f := track.frame(s)
		var hw := track.half_width(s) + 0.6
		var glow := Color(1.0, 0.62, 0.1)
		var post := Color(0.12, 0.13, 0.16)
		for side: float in [-1.0, 1.0]:
			g.box(Transform3D(f.basis, f * Vector3(side * hw, 3.2, 0)), Vector3(0.5, 6.4, 0.5), post, Vector2(0, 0.5))
			g.box(Transform3D(f.basis, f * Vector3(side * hw, 3.2, 0.27)), Vector3(0.14, 6.0, 0.05), glow, Vector2(3.0, 0.5))
			g.box(Transform3D(f.basis, f * Vector3(side * hw, 3.2, -0.27)), Vector3(0.14, 6.0, 0.05), glow, Vector2(3.0, 0.5))
		g.box(Transform3D(f.basis, f * Vector3(0, 6.6, 0)), Vector3(hw * 2.0 + 0.5, 0.7, 0.6), post, Vector2(0, 0.5))
		for dz: float in [0.31, -0.31]:
			g.box(Transform3D(f.basis, f * Vector3(0, 6.6, dz)), Vector3(hw * 2.0, 0.18, 0.04), glow, Vector2(3.0, 0.5))

## The bends of a lap: [start s, end s, +1 right / -1 left, total angle].
static func corners(t: TrackData) -> Array:
	var out := []
	var st := t.step_len()
	var i := 0
	while i < t.count:
		if absf(t.curv[i]) < 1.0 / 60.0:
			i += 1
			continue
		var sgn := signf(t.curv[i])
		var j := i
		var ang := 0.0
		while j < i + t.count and absf(t.curv[j % t.count]) >= 1.0 / 90.0 and signf(t.curv[j % t.count]) == sgn:
			ang += t.curv[j % t.count] * st
			j += 1
		if absf(ang) > 0.5:
			out.append([i * st, j * st, sgn, absf(ang)])
		i = j + 1
	return out

## An arrow painted on the street before it.
func _turn_signs(g: Geo) -> void:
	var white := Color(0.88, 0.88, 0.86)
	var n := 0
	for c: Array in corners(track):
		var s0: float = c[0]
		var s1: float = c[1]
		var sgn: float = c[2]
		# arrow on the road before the bend
		var sa := track.wrap_s(s0 - 32.0)
		var fa := track.frame(sa, 0.0)
		var up := fa.basis.y * 0.035
		var fwd := -fa.basis.z
		var rt := fa.basis.x
		g.box(Transform3D(fa.basis, fa.origin + up), Vector3(0.45, 0.02, 4.0), white, Vector2(0, 0.6))
		var tip := fa.origin + fwd * 2.0 + up
		var bend := Basis(fa.basis.y, -sgn * 0.8) * fa.basis
		g.box(Transform3D(bend, tip + rt * sgn * 0.7 + fwd * 0.2), Vector3(0.45, 0.02, 2.0), white, Vector2(0, 0.6))
		var head := tip + rt * sgn * 1.45 + fwd * 0.85
		for half: float in [-1.0, 1.0]:
			var hb := Basis(fa.basis.y, -sgn * 0.8 + half * 0.7) * fa.basis
			g.box(Transform3D(hb, head - (hb.z * -1.0) * 0.55), Vector3(0.4, 0.02, 1.2), white, Vector2(0, 0.6))
		n += 1
	stats["corners"] = n

func set_start_lights(n: int) -> void:
	if _start_mat:
		_start_mat.set_shader_parameter("state", clampi(n, 0, 4))

func update_bottles(race_time: float, _player_progress := 0.0) -> void:
	if is_instance_valid(stunts):
		stunts.update(race_time)

func hide_bottle(i: int, seconds: float) -> void:
	if is_instance_valid(stunts):
		stunts.hide_bottle(i, seconds)

func set_roadblocks(list: Array) -> void:
	if is_instance_valid(_extras):
		_extras.set_roadblocks(list)

func set_strips(list: Array) -> void:
	if is_instance_valid(_extras):
		_extras.set_strips(list)

func set_speed_cams(list: Array) -> void:
	if is_instance_valid(_extras):
		_extras.set_speed_cams(list)

func flash_cam(i: int) -> void:
	if is_instance_valid(_extras):
		_extras.flash_cam(i)
