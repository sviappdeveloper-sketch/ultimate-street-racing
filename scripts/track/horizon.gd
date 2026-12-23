extends RefCounted
## The distant ring that closes every view: mountains, hills, dunes, mesas, islands, rock
## chimneys or a city. Cheap lit geometry; the fog gives the aerial perspective.

const Geo := preload("res://scripts/track/geo.gd")

var d: RefCounted          # the Dresser
var w: Node3D
var noise := FastNoiseLite.new()
var rng := RandomNumberGenerator.new()

func build(dresser: RefCounted) -> void:
	d = dresser
	w = d.w
	var th: Dictionary = d.th
	var hz: Dictionary = th.get("horizon", {})
	noise.seed = hash(th.id) & 0xffff
	noise.frequency = 1.0
	noise.fractal_octaves = 3
	rng.seed = hash(th.id) & 0x7fffffff
	var land: RefCounted = d.land
	var R: float = maxf(land.half.x, land.half.y) + 640.0
	var base: float = land.edge_y - 14.0
	if land.sea > -1.0e8:
		base = land.sea - 6.0
	var g: Geo = w.geo("landmarks", "prop:far")
	var col: Color = hz.get("col", Color(0.3, 0.3, 0.36))
	var H: float = hz.get("h", 100.0)
	match hz.get("kind", "mountains"):
		"mountains", "hills", "dunes":
			var sharp: bool = hz.get("sharp", false)
			var cone: bool = hz.get("cone", false)
			var smooth_: float = 1.6 if hz.kind == "mountains" else 1.0
			_ridge(g, R, base, H * 0.55, col.darkened(0.12), null, 0.0, sharp, smooth_)
			_ridge(g, R + 460.0, base, H, col.lightened(0.10), hz.get("cap"), 40.0, sharp, smooth_)
			if cone:
				_peak(g, R + 420.0, -1.9, base, H * 1.9, H * 2.6, col.lightened(0.14), Color(0.90, 0.86, 0.90))
		"mesa":
			_mesa(g, R, base, H * 0.7, col)
			_mesa(g, R + 420.0, base, H, col.lightened(0.14))
		"islands":
			_islands(g, R + 120.0, base, H, col)
			_islands(g, R + 560.0, base, H * 1.3, col.lightened(0.18))
		"chimneys":
			_ridge(g, R + 260.0, base, H * 0.6, col.darkened(0.05), null, 7.0, false, 0.7)
			for i in 150:
				var a := rng.randf() * TAU
				var r := R + rng.randf_range(-60.0, 220.0)
				var p := _at(a, r, base)
				var hh := H * rng.randf_range(0.35, 1.0)
				var rad := hh * rng.randf_range(0.16, 0.28)
				g.prism(p, rad, rad * 0.42, hh * 0.82, 6, col.lightened(rng.randf_range(0.02, 0.22)))
				g.prism(p + Vector3(0, hh * 0.82, 0), rad * 0.7, 0.0, hh * 0.24, 6, col.darkened(0.3))
		"city":
			_city(R - 60.0, base, H, col)
			_ridge(g, R + 420.0, base, H * 0.55, col.darkened(0.2), null, 90.0, false, 0.8)
	if th.get("landmarks", []).has("volcano"):
		_volcano(g, base)

func _at(a: float, r: float, y: float) -> Vector3:
	var c: Vector3 = d.land.centre
	return Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)

func _height(a: float, seed_: float, H: float, sharp: bool, k: float) -> float:
	var x := cos(a) * 2.6 * k + seed_
	var y := sin(a) * 2.6 * k
	var n := noise.get_noise_2d(x, y) * 1.3 + noise.get_noise_2d(x * 3.1, y * 3.1) * (0.55 if sharp else 0.25)
	if sharp:
		n += (1.0 - absf(noise.get_noise_2d(x * 2.0 + 9.0, y * 2.0))) * 0.55 - 0.35
	return H * clampf(0.55 + n, 0.12, 1.25)

func _ridge(g: Geo, R: float, base: float, H: float, col: Color, cap: Variant, seed_: float, sharp: bool, k: float) -> void:
	var n := 110
	var rows := []
	for i in n:
		var a := TAU * i / n
		var h := _height(a, seed_, H, sharp, k)
		var jit := noise.get_noise_2d(i * 0.71, seed_) * 70.0
		rows.append([_at(a, R - 90.0, base), _at(a, R + jit, base + h * 0.60), _at(a, R + 140.0 + jit, base + h), _at(a, R + 320.0, base), h])
	for i in n:
		var p: Array = rows[i]
		var q: Array = rows[(i + 1) % n]
		var shade := col.darkened(0.06 * (i % 3))
		g.quad(p[0], q[0], q[1], p[1], shade)
		var top := shade.lightened(0.05)
		if cap != null and (p[4] + q[4]) * 0.5 > H * 0.55:
			top = (cap as Color).darkened(0.05 * (i % 2))
		g.quad(p[1], q[1], q[2], p[2], top)
		g.quad(p[2], q[2], q[3], p[3], shade.darkened(0.2))

func _mesa(g: Geo, R: float, base: float, H: float, col: Color) -> void:
	var n := 96
	var rows := []
	for i in n:
		var a := TAU * i / n
		var m := noise.get_noise_2d(cos(a) * 4.0 + R, sin(a) * 4.0)
		var h := H * (1.0 if m > 0.08 else (0.62 if m > -0.12 else 0.2))
		rows.append([_at(a, R - 70.0, base), _at(a, R, base + h * 0.35), _at(a, R + 12.0, base + h * 0.92), _at(a, R + 26.0, base + h), _at(a, R + 220.0, base + h * 0.96)])
	for i in n:
		var p: Array = rows[i]
		var q: Array = rows[(i + 1) % n]
		var tones := [col.darkened(0.22), col, col.lightened(0.16), col.darkened(0.05)]
		for j in 4:
			g.quad(p[j], q[j], q[j + 1], p[j + 1], (tones[j] as Color).darkened(0.05 * (i % 3)))

func _islands(g: Geo, R: float, base: float, H: float, col: Color) -> void:
	var n := 110
	var prev := []
	var first := []
	for i in n + 1:
		var a := TAU * (i % n) / n
		var m := noise.get_noise_2d(cos(a) * 3.0 + R * 0.01, sin(a) * 3.0)
		var h := H * clampf((m + 0.08) * 2.6, 0.0, 1.0)
		var row := [_at(a, R - 40.0 - h, base), _at(a, R, base + h * 0.7), _at(a, R + 60.0, base + h), _at(a, R + 200.0, base)]
		if not prev.is_empty() and h + prev[4] > 1.0:
			for j in 3:
				g.quad(prev[j], row[j], row[j + 1], prev[j + 1], col.darkened(0.06 * ((i + j) % 3)))
		row.append(h)
		prev = row

func _peak(g: Geo, R: float, a: float, base: float, H: float, rad: float, col: Color, snow: Color) -> void:
	var c := _at(a, R, base)
	g.prism(c, rad, rad * 0.30, H * 0.70, 14, col)
	g.prism(c + Vector3(0, H * 0.70, 0), rad * 0.30, rad * 0.06, H * 0.30, 14, snow, Vector2(0.05, 0.8), true)

func _city(R: float, base: float, H: float, col: Color) -> void:
	var sea: float = d.land.sea
	for i in 150:
		var a := TAU * (i + rng.randf() * 0.8) / 150.0
		var r := R + rng.randf_range(0.0, 280.0)
		var p := _at(a, r, base)
		# a gap over the open sea
		var probe := _at(a, maxf(d.land.half.x, d.land.half.y) + 330.0, 0.0)
		if sea > -1.0e8 and d.land.water(probe.x, probe.z) and rng.randf() < 0.75:
			continue
		var wid := rng.randf_range(18.0, 42.0)
		var cluster := clampf(noise.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0) * 2.0 + 0.5, 0.15, 1.2)
		var floors := int((14.0 + H * cluster * rng.randf_range(0.35, 1.0)) / 3.2)
		var to: Vector3 = d.land.centre - p
		to.y = 0.0
		var z := to.normalized()
		var b := Basis(Vector3.UP.cross(z), Vector3.UP, z)
		d._building("horizon", p, b, wid, wid * 0.7, floors, {"style": 1 if H > 80.0 and rng.randf() < 0.6 else 3, "tint": col.lightened(rng.randf_range(0.05, 0.4)),
			"detail": false, "back": false, "suffix": ":far"})

func _volcano(g: Geo, base: float) -> void:
	var land: RefCounted = d.land
	var R: float = maxf(land.half.x, land.half.y) + 800.0
	var a := -1.7
	var c := _at(a, R, base)
	var rock := Color(0.14, 0.09, 0.09)
	var H := 410.0
	var rings := [[0.0, 520.0], [0.10, 390.0], [0.22, 300.0], [0.36, 220.0], [0.52, 165.0], [0.74, 108.0], [1.0, 68.0]]
	var sides := 22
	for j in rings.size() - 1:
		for i in sides:
			var pts := []
			for e: Array in [[rings[j], i], [rings[j], i + 1], [rings[j + 1], i + 1], [rings[j + 1], i]]:
				var ang: float = TAU * (e[1] % sides) / sides
				var r: float = e[0][1] * (1.0 + noise.get_noise_2d((e[1] % sides) * 0.9, e[0][0] * 4.0) * 0.35)
				pts.append(c + Vector3(cos(ang) * r, H * e[0][0], -sin(ang) * r))
			var lava := i % 5 == 1 and j >= 1
			if lava:
				var m0: Vector3 = pts[0].lerp(pts[1], 0.30 + 0.1 * j)
				var m1: Vector3 = pts[3].lerp(pts[2], 0.36 + 0.06 * j)
				g.quad(pts[0], m0, m1, pts[3], rock)
				g.quad(m0, pts[1], pts[2], m1, rock.darkened(0.1))
				var out: Vector3 = (m0 - c) * Vector3(1, 0, 1)
				out = out.normalized() * 2.5
				var wdt: Vector3 = (pts[1] - pts[0]).normalized() * (5.0 + j * 2.5)
				g.quad(m0 + out - wdt, m0 + out + wdt, m1 + out + wdt * 1.1, m1 + out - wdt * 1.1, Color(1.0, 0.36, 0.04), Vector2(2.4, 0.5))
			else:
				g.quad(pts[0], pts[1], pts[2], pts[3], rock.lightened(0.04 * ((i + j) % 3)))
	var top := c + Vector3(0, H, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		g.tri(top + Vector3(0, -6, 0), top + Vector3(cos(a0) * 58.0, 1, -sin(a0) * 58.0), top + Vector3(cos(a1) * 58.0, 1, -sin(a1) * 58.0), Color(1.0, 0.45, 0.06), Vector2(3.0, 0.5))
	# smoke column, lit from below
	for i in 9:
		var u := i / 8.0
		var p := top + Vector3(u * u * 190.0 + rng.randf_range(-20, 20), 40.0 + u * 210.0, rng.randf_range(-30, 30))
		var r := 40.0 + u * 75.0
		g.blob(p, Vector3(r, r * 0.7, r), Color(0.20, 0.13, 0.13).lerp(Color(0.34, 0.28, 0.30), u), i + 3, Vector2(0.28 * (1.0 - u), 1.0), 0.3)
