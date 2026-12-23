extends RefCounted
## Procedural trees: alpha-scissor leaf cards from assets/tex/leaves.png with spherical normals.
## make(type, variant, far) returns a Geo builder; `far` is the few-triangle version.

const Geo := preload("res://scripts/track/geo.gd")

const BROAD := Rect2(0.008, 0.008, 0.484, 0.484)
const CYPRESS := Rect2(0.57, 0.01, 0.36, 0.482)
const PINE := Rect2(0.008, 0.508, 0.484, 0.484)
const FROND := Rect2(0.504, 0.504, 0.492, 0.242)
const BARK := Rect2(0.505, 0.755, 0.49, 0.24)
const VARIANTS := {"plane": 2, "cypress": 2, "pine": 2, "palm": 2, "bush": 1}

static func _vert(g: Geo, p: Vector3, n: Vector3, col: Color, uv: Vector2, kind: float, sway: float) -> void:
	g.v.push_back(p)
	g.n.push_back(n)
	g.c.push_back(col)
	g.uv.push_back(uv)
	g.uv2.push_back(Vector2(kind, sway))

static func _quad(g: Geo, p: Array, n: Array, col: Color, uv: Array, kind: float, sway: Array) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		_vert(g, p[i], n[i], col, uv[i], kind, sway[i])

## Flat card centred at c spanned by half extents r (right) and u (up).
static func _card(g: Geo, c: Vector3, r: Vector3, u: Vector3, rect: Rect2, crown: Vector3, shade: float, sway := 0.6) -> void:
	var p := [c - r - u, c + r - u, c + r + u, c - r + u]
	var n := []
	for q: Vector3 in p:
		n.append(((q - crown).normalized() * 0.9 + Vector3(0, 0.55, 0)).normalized())
	var a := rect.position
	var b := rect.end
	_quad(g, p, n, Color(shade, shade, shade), [Vector2(a.x, b.y), Vector2(b.x, b.y), Vector2(b.x, a.y), Vector2(a.x, a.y)], 0.0, [sway, sway, sway, sway])

## Tapered bark tube through the points.
static func _tube(g: Geo, pts: Array, radii: Array, sides: int, shade := 1.0) -> void:
	for k in pts.size() - 1:
		var axis: Vector3 = (pts[k + 1] - pts[k]).normalized()
		var x := axis.cross(Vector3.FORWARD).normalized()
		var y := axis.cross(x)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := x * cos(a0) + y * sin(a0)
			var d1 := x * cos(a1) + y * sin(a1)
			var u0 := BARK.position.x + BARK.size.x * float(i) / sides
			var u1 := BARK.position.x + BARK.size.x * float(i + 1) / sides
			var p := [pts[k] + d0 * radii[k], pts[k] + d1 * radii[k], pts[k + 1] + d1 * radii[k + 1], pts[k + 1] + d0 * radii[k + 1]]
			_quad(g, p, [d0, d1, d1, d0], Color(shade, shade, shade),
				[Vector2(u0, BARK.end.y), Vector2(u1, BARK.end.y), Vector2(u1, BARK.position.y), Vector2(u0, BARK.position.y)], 1.0, [0.0, 0.0, 0.0, 0.0])

## Cards spread evenly over an ellipsoidal crown.
static func _crown(g: Geo, rng: RandomNumberGenerator, centre: Vector3, radii: Vector3, count: int, size: float, rect: Rect2, flat := 0.0) -> void:
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var rr := sqrt(1.0 - y * y)
		var a := i * 2.39996 + rng.randf() * 0.5
		var dir := Vector3(cos(a) * rr, y, sin(a) * rr)
		var p := centre + dir * radii * rng.randf_range(0.55, 0.92)
		var n := (dir + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.3, 0.4) + flat, rng.randf_range(-0.4, 0.4))).normalized()
		var r := Vector3.UP.cross(n)
		if r.length_squared() < 0.01:
			r = Vector3.RIGHT
		r = r.normalized().rotated(n, rng.randf_range(-0.8, 0.8))
		var u := n.cross(r).normalized()
		var s := size * rng.randf_range(0.8, 1.15) * 0.5
		_card(g, p, r * s, u * s, rect, centre, lerpf(0.68, 1.15, (y + 1.0) * 0.5) * rng.randf_range(0.92, 1.08))

## Vertical cards crossing each other: the distant version of a crown.
static func _cross(g: Geo, centre: Vector3, half: Vector2, count: int, rect: Rect2, shade := 0.95) -> void:
	for i in count:
		var a := PI * i / count + 0.3
		_card(g, centre, Vector3(cos(a), 0, sin(a)) * half.x, Vector3(0, half.y, 0), rect, centre, shade, 0.3)

static func make(type: String, variant: int, far: bool) -> Geo:
	var g := Geo.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(type) + variant * 977
	match type:
		"plane":
			var h := 4.9 + variant * 0.4
			var c := Vector3(0, h, 0)
			var radii := Vector3(2.3 - variant * 0.15, 1.8 + variant * 0.25, 2.3 - variant * 0.15)
			if far:
				_tube(g, [Vector3.ZERO, Vector3(0, h - 1.0, 0)], [0.26, 0.12], 3)
				_cross(g, c, Vector2(radii.x * 1.05, radii.y * 1.1), 3, BROAD)
				return g
			_tube(g, [Vector3.ZERO, Vector3(0.05, 1.6, 0.02), Vector3(0.0, 3.2, 0.0)], [0.30, 0.22, 0.17], 6)
			for k in 3:
				var a := TAU * k / 3.0 + variant
				_tube(g, [Vector3(0, 2.8, 0), Vector3(cos(a) * 1.2, h - 0.4, sin(a) * 1.2)], [0.13, 0.05], 4)
			_crown(g, rng, c, radii, 42, 1.75, BROAD)
		"cypress":
			var top := 8.6 + variant * 0.9
			var wide := 1.05 - variant * 0.18
			_tube(g, [Vector3.ZERO, Vector3(0, 1.4, 0)], [0.2, 0.14], 4 if far else 5)
			if far:
				_cross(g, Vector3(0, top * 0.54, 0), Vector2(wide * 0.98, top * 0.49), 2, CYPRESS)
				return g
			# dark core so the crown never looks hollow
			var core := [[1.2, 0.15], [2.8, 0.62 * wide], [top * 0.6, 0.55 * wide], [top - 0.9, 0.04]]
			for k in core.size() - 1:
				for i in 6:
					var d0 := Vector3(cos(TAU * i / 6.0), 0, sin(TAU * i / 6.0))
					var d1 := Vector3(cos(TAU * (i + 1) / 6.0), 0, sin(TAU * (i + 1) / 6.0))
					var lo: float = core[k][0]
					var hi: float = core[k + 1][0]
					var p := [d0 * core[k][1] + Vector3(0, lo, 0), d1 * core[k][1] + Vector3(0, lo, 0),
						d1 * core[k + 1][1] + Vector3(0, hi, 0), d0 * core[k + 1][1] + Vector3(0, hi, 0)]
					_quad(g, p, [d0, d1, d1, d0], Color.WHITE, [BARK.position, BARK.position, BARK.position, BARK.position], 2.0, [0.0, 0.0, 0.0, 0.0])
			var levels := 7
			for k in levels:
				var u := (k + 0.5) / levels
				var y := lerpf(1.7, top - 0.9, u)
				var rad := wide * sin(PI * lerpf(0.2, 0.93, u)) + 0.12
				for i in 4:
					var a := TAU * i / 4.0 + k * 0.8 + rng.randf() * 0.4
					var out := Vector3(cos(a), 0, sin(a))
					var side := Vector3(-out.z, 0, out.x)
					var p := Vector3(0, y, 0) + out * rad * 0.62
					_card(g, p, side * (rad * 0.68 + 0.1), Vector3(0, 1.05, 0) + out * 0.05, CYPRESS, Vector3(0, y, 0), lerpf(0.75, 1.15, u) * rng.randf_range(0.9, 1.1), 0.25 + u * 0.7)
		"pine":
			if variant == 0:       # umbrella (stone) pine
				var c := Vector3(0.3, 6.2, 0)
				if far:
					_tube(g, [Vector3.ZERO, c - Vector3(0, 0.6, 0)], [0.3, 0.14], 3)
					_cross(g, c, Vector2(3.0, 1.35), 3, PINE)
					return g
				_tube(g, [Vector3.ZERO, Vector3(-0.15, 2.6, 0.05), Vector3(0.15, 4.6, 0)], [0.34, 0.24, 0.17], 6)
				for k in 4:
					var a := TAU * k / 4.0 + 0.4
					_tube(g, [Vector3(0.1, 4.4, 0), c + Vector3(cos(a) * 1.7, -0.25, sin(a) * 1.7)], [0.14, 0.05], 4)
				_crown(g, rng, c, Vector3(3.1, 1.15, 3.1), 40, 1.85, PINE, 0.7)
			else:                  # conical pine
				if far:
					_tube(g, [Vector3.ZERO, Vector3(0, 2.0, 0)], [0.24, 0.16], 3)
					# stacked, narrowing tiers keep the cone silhouette
					for k in 3:
						_cross(g, Vector3(0, 3.0 + k * 2.1, 0), Vector2(2.1 - k * 0.6, 1.4), 2, PINE)
					return g
				_tube(g, [Vector3.ZERO, Vector3(0, 7.4, 0)], [0.27, 0.05], 6)
				for k in 6:
					var y := 2.3 + k * 1.02
					var rad := lerpf(2.1, 0.55, k / 5.0)
					var centre := Vector3(0, y - 0.6, 0)
					for i in 7:
						var a := TAU * i / 7.0 + k * 0.55
						var out := Vector3(cos(a), 0, sin(a))
						var side := Vector3(-out.z, 0, out.x)
						var up := (-out * 0.85 + Vector3(0, 0.55, 0)).normalized()
						_card(g, Vector3(0, y, 0) + out * rad * 0.55, side * rad * 0.66, up * rad * 0.72, PINE, centre, lerpf(0.72, 1.12, k / 5.0), 0.3)
				_cross(g, Vector3(0, 7.9, 0), Vector2(0.55, 0.9), 2, PINE, 1.1)
		"palm":
			var height := 6.6 + variant * 0.9
			var lean := 0.7 if variant == 0 else -0.45
			var pts := []
			var rad := []
			var segs := 2 if far else 7
			for i in segs + 1:
				var u := float(i) / segs
				pts.append(Vector3(lean * u * u, height * u, 0))
				rad.append(lerpf(0.27, 0.16, u))
			_tube(g, pts, rad, 3 if far else 6)
			var top: Vector3 = pts[segs]
			var fronds := 6 if far else 12
			for i in fronds:
				var a := TAU * i / fronds + rng.randf() * 0.3
				var d := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-d.z, 0, d.x)
				var lift := rng.randf_range(-0.2, 0.5) + (0.7 if i % 3 == 0 else 0.0)
				var path := [top, top + d * 1.2 + Vector3(0, 0.55 + lift * 0.6, 0), top + d * 2.35 + Vector3(0, 0.45 + lift, 0),
					top + d * 3.2 + Vector3(0, -0.95 + lift, 0)]
				if far:
					path = [top, path[2], path[3]]
				var shade := rng.randf_range(0.82, 1.12)
				for k in path.size() - 1:
					var t0 := float(k) / (path.size() - 1)
					var t1 := float(k + 1) / (path.size() - 1)
					var w := 0.85 if not far else 1.0
					# V-shaped cross-section: two half strips
					for half: float in [-1.0, 1.0]:
						var drop := Vector3(0, -0.34 - 0.1 * t1, 0)
						var q := [path[k], path[k + 1], path[k + 1] + side * half * w + drop, path[k] + side * half * w + drop]
						var nn := (Vector3.UP + d * 0.35 + side * half * 0.3).normalized()
						var vm := FROND.position.y + FROND.size.y * 0.5
						var ve := vm + FROND.size.y * 0.5 * half
						var u0 := FROND.position.x + FROND.size.x * t0
						var u1 := FROND.position.x + FROND.size.x * t1
						_quad(g, q, [nn, nn, nn, nn], Color(shade, shade, shade), [Vector2(u0, vm), Vector2(u1, vm), Vector2(u1, ve), Vector2(u0, ve)], 0.0,
							[t0, t1, t1, t0])
			if not far:
				_crown(g, rng, top + Vector3(0, 0.1, 0), Vector3(0.55, 0.5, 0.55), 5, 0.9, PINE)
		"bush":
			var c := Vector3(0, 0.5, 0)
			_crown(g, rng, c, Vector3(1.05, 0.65, 1.05), 16, 1.05, BROAD, 0.3)
	return g
