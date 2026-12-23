extends RefCounted
## Plants. jungle_tree and cypress_far use the "foliage" material (leaf atlas); the rest are "prop" geometry.

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_nature_kit.gd")
const F := preload("res://scripts/track/foliage.gd")
const LEAFY := Vector2(0.04, 0.9)

# ---------------------------------------------------------------- shared

## Arched blade or frond: a folded ribbon from `root` going out along `dir`.
static func _frond(g: Geo, root: Vector3, dir: Vector3, reach: float, rise: float, droop: float, wide: float, segs: int, ca: Color, cb: Color, ragged := 0.0, fold := 0.35) -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var side := Vector3(-d.z, 0, d.x)
	var path := []
	var w := []
	for k in segs + 1:
		var u := float(k) / segs
		path.append(root + d * reach * u + Vector3(0, rise * 2.0 * u * (1.0 - u * 0.5) - droop * u * u, 0))
		var q := sin(PI * lerpf(0.06, 1.0, u))
		w.append(wide * (maxf(q, 0.0) * 0.9 + (0.1 if k < segs else 0.0)))
	for k in segs:
		var c0 := ca.lerp(cb, float(k) / segs)
		var c1 := ca.lerp(cb, float(k + 1) / segs)
		var w0: float = w[k]
		var w1: float = w[k + 1]
		var j0 := 1.0 - ragged if k % 2 == 1 else 1.0
		var j1 := 1.0 - ragged if (k + 1) % 2 == 1 else 1.0
		for half: float in [-1.0, 1.0]:
			var a: Vector3 = path[k]
			var b: Vector3 = path[k + 1]
			var a2 := a + side * half * w0 * j0 - Vector3(0, fold * w0, 0)
			var b2 := b + side * half * w1 * j1 - Vector3(0, fold * w1, 0)
			var n := (Vector3.UP + d * 0.2 + side * half * 0.4).normalized()
			var s := 1.08 if half > 0.0 else 0.88
			K.leaf(g, a, b, b2, n, K.mul(c0, s * 1.08), K.mul(c1, s * 1.08), K.mul(c1, s * 0.92), LEAFY)
			if w0 > 0.001:
				K.leaf(g, a, b2, a2, n, K.mul(c0, s * 1.08), K.mul(c1, s * 0.92), K.mul(c0, s * 0.92), LEAFY)

## Clumps of small pointed leaves round a dark core: broadleaf crowns with a ragged outline.
static func _clump(g: Geo, c: Vector3, r: Vector3, leaves: int, size: float, deep: Color, mid: Color, light: Color, seed_: int, core_level := 1) -> void:
	var core := func(p: Vector3, n: Vector3) -> Color:
		return K.mul(deep.lerp(mid, clampf(n.y * 0.6 + 0.6, 0, 1)), 1.0 + K.nz(p.x * 2.6, p.y * 2.6, p.z * 2.6) * 0.6)
	K.rock(g, c, r * 0.80, seed_, core_level, core, 0, 0.36, 1.0, -0.9, LEAFY)
	var rn := RandomNumberGenerator.new()
	rn.seed = seed_ * 13 + 5
	for i in leaves:
		var y := 1.0 - 1.85 * (i + 0.5) / leaves
		var rr := sqrt(maxf(1.0 - y * y, 0.0))
		var a := i * 2.39996 + rn.randf() * 0.6
		var d := Vector3(cos(a) * rr, y, sin(a) * rr)
		var p := c + d * r * rn.randf_range(0.80, 1.04)
		var t := d.cross(Vector3(rn.randf_range(-1, 1), rn.randf_range(-1, 1), rn.randf_range(-1, 1))).normalized()
		var u := d.cross(t)
		var s := size * rn.randf_range(0.7, 1.25)
		var n := (d + Vector3(0, 0.5, 0)).normalized()
		var k := clampf(y * 0.55 + 0.55 + rn.randf_range(-0.2, 0.2), 0, 1)
		var col := deep.lerp(mid, k * 2.0) if k < 0.5 else mid.lerp(light, k * 2.0 - 1.0)
		var lift := d * s * 0.3
		K.leaf(g, p - t * s * 0.6, p + t * s * 0.6, p + u * s + lift, n, col, col, K.mul(col, 1.1), LEAFY)

# ---------------------------------------------------------------- cactus

static func _rib_stem(g: Geo, pts: Array, radii: Array, ribs: int, far: bool) -> void:
	var seg := 5 if far else ribs * 2
	var n := pts.size()
	var rings := []
	for k in n:
		var axis: Vector3 = (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var x := axis.cross(Vector3.FORWARD)
		if x.length_squared() < 0.01:
			x = axis.cross(Vector3.RIGHT)
		x = x.normalized()
		var y := axis.cross(x)
		var ring := []
		for i in seg:
			var a := TAU * i / seg
			var rib := 1.0 if far or i % 2 == 0 else 0.82
			ring.append(pts[k] + (x * cos(a) + y * sin(a)) * radii[k] * rib)
		rings.append(ring)
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for ring: Array in rings:
		for q: Vector3 in ring:
			p.push_back(q)
	p.push_back(pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * radii[n - 1] * 0.75)
	for k in n - 1:
		for i in seg:
			var a := k * seg + i
			var b := k * seg + (i + 1) % seg
			idx.append_array(PackedInt32Array([a, b, b + seg, a, b + seg, a + seg]))
	for i in seg:
		idx.append_array(PackedInt32Array([(n - 1) * seg + i, (n - 1) * seg + (i + 1) % seg, n * seg]))
	# darker in the furrows: derive from the ring index of each point
	var shade := {}
	for k in n:
		for i in seg:
			shade[p[k * seg + i]] = 1.12 if i % 2 == 0 else 0.72
	var col := func(q: Vector3, nn: Vector3) -> Color:
		var s: float = shade.get(q, 1.0)
		var c := Color(0.27, 0.50, 0.24).lerp(Color(0.44, 0.63, 0.30), clampf(q.y * 0.18, 0, 1))
		return K.mul(c, s * (0.75 + 0.25 * clampf(q.y * 0.8, 0, 1)) * (1.0 + nn.y * 0.08))
	K.emit(g, p, idx, col, 0.75)

static func _flower(g: Geo, p: Vector3, r: float, col: Color) -> void:
	for i in 6:
		var a := TAU * i / 6.0
		var b := a + TAU / 6.0
		K.leaf(g, p, p + Vector3(cos(a) * r, r * 0.7, sin(a) * r), p + Vector3(cos(b) * r, r * 0.45, sin(b) * r), Vector3.UP, Color(1.0, 0.85, 0.3), col, col, LEAFY)

static func cactus(g: Geo, variant: int, far: bool) -> void:
	if variant < 2:
		var h := 5.2 - variant * 0.6
		if far:
			_rib_stem(g, [Vector3(0, -0.1, 0), Vector3(0, h * 0.9, 0), Vector3(0, h, 0)], [0.38, 0.38, 0.25], 5, true)
		else:
			_rib_stem(g, [Vector3(0, -0.1, 0), Vector3(0, 0.5, 0), Vector3(0, h * 0.6, 0), Vector3(0, h * 0.92, 0), Vector3(0, h, 0)],
				[0.32, 0.38, 0.40, 0.36, 0.24], 7, false)
		var arms := [[-1.0, h * 0.38, h * 0.42], [1.0, h * 0.54, h * 0.28]]
		if variant == 1:
			arms = [[1.0, h * 0.32, h * 0.5]]
		for a: Array in arms:
			var s: float = a[0]
			var y: float = a[1]
			var l: float = a[2]
			var pts := [Vector3(s * 0.15, y, 0), Vector3(s * 0.75, y + 0.05, 0.05), Vector3(s * 1.0, y + 0.45, 0.08), Vector3(s * 1.04, y + l - 0.15, 0.08), Vector3(s * 1.04, y + l, 0.08)]
			if far:
				pts = [pts[0], pts[2], pts[4]]
				_rib_stem(g, pts, [0.25, 0.26, 0.18], 5, true)
			else:
				_rib_stem(g, pts, [0.22, 0.24, 0.25, 0.24, 0.15], 5, false)
				_flower(g, Vector3(s * 1.04, y + l + 0.1, 0.08), 0.14, Color(0.98, 0.95, 0.88))
		if not far:
			_flower(g, Vector3(0, h + 0.17, 0), 0.19, Color(0.98, 0.95, 0.88))
	else:
		# prickly pear: stacked flat pads with red fruit
		var pads := [[0.0, 0.55, 0.0, 0.62, 0.0, 0.0], [-0.55, 1.35, 0.1, 0.55, 0.45, 0.4], [0.55, 1.3, -0.05, 0.5, -0.55, -0.5],
			[-0.85, 2.1, 0.2, 0.42, 0.15, 0.9], [0.3, 2.0, 0.15, 0.4, 0.2, -0.3], [1.0, 1.85, -0.1, 0.36, -0.7, 0.2], [0.9, 0.4, 0.45, 0.45, -0.9, 0.7]]
		var col := func(q: Vector3, nn: Vector3) -> Color:
			return K.mul(Color(0.36, 0.57, 0.27), 0.74 + 0.16 * clampf(q.y, 0, 1.6) + nn.y * 0.1 + K.nz(q.x * 5.0, q.y * 5.0, q.z * 5.0) * 0.18)
		for i in pads.size():
			if far and i > 3:
				break
			var q: Array = pads[i]
			var r: float = q[3]
			var centre := Vector3(q[0], q[1], q[2])
			var src := K.ico(0 if far else 1)
			var b := Basis(Vector3.UP, q[5]) * Basis(Vector3(0, 0, 1), q[4])
			var p := PackedVector3Array()
			for v: Vector3 in src[0]:
				p.push_back(centre + b * (v * Vector3(r * 0.8, r, r * 0.26)))
			K.emit(g, p, src[1], col, 0.9, LEAFY)
			if not far and i >= 3 and i < 6:
				for k in 3:
					var t := b * Vector3((k - 1) * r * 0.38, r * (1.02 - absf(k - 1) * 0.12), 0)
					K.rock(g, centre + t, Vector3(0.09, 0.13, 0.09), 30 + k, 0, func(_a: Vector3, nn: Vector3) -> Color:
						return K.mul(Color(0.86, 0.20, 0.30), 0.9 + nn.y * 0.25), 0, 0.05, 1.0, -1.0)
	if not far:
		for i in 5:
			var a := TAU * i / 5.0 + variant
			K.rock(g, Vector3(cos(a) * 0.75, 0.05, sin(a) * 0.65), Vector3(0.18, 0.13, 0.17), 40 + i, 0,
				func(_p: Vector3, n: Vector3) -> Color: return K.mul(Color(0.72, 0.55, 0.38), 0.8 + n.y * 0.3), 3, 0.25, 0.2)

# ---------------------------------------------------------------- dead tree

static func _branch(g: Geo, rn: RandomNumberGenerator, from: Vector3, dir: Vector3, len_: float, r: float, depth: int, far: bool) -> void:
	var mid := from + dir * len_ * 0.5 + Vector3(rn.randf_range(-0.2, 0.2), rn.randf_range(-0.1, 0.2), rn.randf_range(-0.2, 0.2)) * len_ * 0.5
	var end := from + dir * len_ + Vector3(rn.randf_range(-0.15, 0.15), rn.randf_range(-0.05, 0.2), rn.randf_range(-0.15, 0.15)) * len_
	var ca := Color(0.40, 0.33, 0.27)
	var cb := Color(0.60, 0.53, 0.45)
	var sides := 3 if far or depth == 0 else (4 if depth == 1 else 6)
	K.tube(g, [from, mid, end], [r, r * 0.74, r * (0.5 if depth > 0 else 0.1)], sides, ca, cb, K.WOOD, depth > 0 and depth < 2)
	if depth <= (1 if far else 0):
		return
	var kids := 2 if depth < 3 else 3
	for i in kids:
		var a := TAU * i / kids + rn.randf_range(-0.6, 0.6)
		var out := Vector3(cos(a), rn.randf_range(0.25, 1.0), sin(a)).normalized()
		var nd := (dir * 0.45 + out * 0.8).normalized()
		var at := end if i == 0 else mid.lerp(end, rn.randf_range(0.2, 0.9))
		_branch(g, rn, at, nd, len_ * rn.randf_range(0.6, 0.78), r * 0.52, depth - 1, far)

static func dead_tree(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("dead", variant)
	var lean := Vector3([0.12, -0.2, 0.05][variant % 3], 1.0, 0.05).normalized()
	_branch(g, rn, Vector3(0, -0.1, 0), lean, 2.5, 0.36, 2 if far else 3, far)
	if not far:
		for i in 5:
			var a := TAU * i / 5.0 + 0.5
			K.tube(g, [Vector3(0, 0.5, 0), Vector3(cos(a) * 0.45, 0.08, sin(a) * 0.45), Vector3(cos(a) * 0.95, -0.08, sin(a) * 0.95)],
				[0.2, 0.11, 0.02], 4, Color(0.34, 0.28, 0.23), Color(0.46, 0.39, 0.32))

# ---------------------------------------------------------------- snowy pine

static func snow_pine(g: Geo, variant: int, far: bool) -> void:
	var h := 7.6 + variant * 1.1
	var tiers := 7
	var seg := 18
	K.tube(g, [Vector3(0, -0.1, 0), Vector3(0, h * 0.4, 0)], [0.28, 0.16], 3 if far else 6, Color(0.24, 0.17, 0.12), Color(0.30, 0.22, 0.16))
	if far:
		# three overlapping skirts, green at the hem and snow toward each tip
		for k in 3:
			var y: float = [1.1, 3.0, 4.9][k] * h / 7.6
			var rad: float = [2.2, 1.7, 1.15][k]
			var apex := Vector3(0, y + [3.3, 3.0, 2.7][k] * h / 7.6, 0)
			for i in 7:
				var a0 := TAU * i / 7.0 + k
				var a1 := TAU * (i + 1) / 7.0 + k
				var p0 := Vector3(cos(a0) * rad, y, sin(a0) * rad)
				var p1 := Vector3(cos(a1) * rad, y, sin(a1) * rad)
				var hem := Color(0.26, 0.48, 0.36)
				K.stri(g, apex, p0, p1, Vector3.UP, Vector3(p0.x, rad, p0.z).normalized(), Vector3(p1.x, rad, p1.z).normalized(),
					Color(0.82, 0.89, 0.95), hem, hem if i % 2 == 0 else Color(0.62, 0.74, 0.80), LEAFY)
		return
	var rn := K.rng("snowpine", variant)
	for k in tiers:
		var u := float(k) / (tiers - 1)
		var y := lerpf(1.25, h * 0.80, u)
		var rad := lerpf(2.35, 0.72, pow(u, 0.9)) * (1.0 + rn.randf_range(-0.08, 0.08))
		var rise := lerpf(1.55, h * 0.22, u) * (1.0 if not far else 1.5)
		var rot := rn.randf() * TAU
		var apex := Vector3(rn.randf_range(-0.06, 0.06), y + rise, rn.randf_range(-0.06, 0.06))
		var green := Color(0.24, 0.48, 0.34).lerp(Color(0.34, 0.60, 0.40), u)
		var tip := []
		var mid := []
		for i in seg:
			var a := rot + TAU * i / seg
			var out := Vector3(cos(a), 0, sin(a))
			var long := i % 2 == 0
			var rr := rad * (rn.randf_range(0.92, 1.12) if long else rn.randf_range(0.66, 0.78))
			tip.append(out * rr + Vector3(0, y + (-0.22 if long else 0.05) * rad * 0.5, 0))
			mid.append(out * rr * 0.55 + Vector3(0, y + rise * (0.40 if long else 0.34), 0))
		for i in seg:
			var j := (i + 1) % seg
			var t0: Vector3 = tip[i]
			var t1: Vector3 = tip[j]
			var m0: Vector3 = mid[i]
			var m1: Vector3 = mid[j]
			var n0 := Vector3(t0.x, rad * 0.9, t0.z).normalized()
			var n1 := Vector3(t1.x, rad * 0.9, t1.z).normalized()
			var snow := Color(0.93, 0.95, 0.99)
			var snow2 := Color(0.80, 0.87, 0.97)
			var tc0 := snow2 if i % 2 == 0 else green
			var tc1 := snow2 if j % 2 == 0 else green
			# outer needle band (snow caught on the long boughs), then the snow blanket
			K.stri(g, m1, m0, t0, n1, n0, n0, snow, snow, tc0, LEAFY)
			K.stri(g, m1, t0, t1, n1, n0, n1, snow, tc0, tc1, LEAFY)
			K.stri(g, apex, m0, m1, Vector3.UP, n0, n1, K.mul(green, 1.25) if k < tiers - 1 else snow, snow, snow, LEAFY)
			# shadowed underside
			var under := Vector3(0, y + rad * 0.12, 0)
			if far:
				continue
			K.stri(g, under, t1, t0, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, K.mul(green, 0.75), K.mul(green, 0.9), K.mul(green, 0.9), LEAFY)
	K.tube(g, [Vector3(0, h * 0.82, 0), Vector3(0, h, 0)], [0.16, 0.0], 3 if far else 6, Color(0.88, 0.92, 0.98), Color(0.97, 0.98, 1.0), LEAFY)
	if not far:
		K.lathe(g, Vector3.ZERO, [[1.5, -0.1], [1.0, 0.16], [0.35, 0.3]], 12,
			func(a: float, _y: float, j: int) -> float: return 1.0 + K.nz(cos(a) * 2.0, j, sin(a) * 2.0 + variant) * 0.45,
			func(_p: Vector3, n: Vector3) -> Color: return K.mul(Color(0.90, 0.93, 0.99), 0.82 + n.y * 0.18), 1.0, Vector2(0.05, 0.7))

# ---------------------------------------------------------------- maples and olive

static func maple(g: Geo, orange: bool, variant: int, far: bool) -> void:
	var deep := Color(0.56, 0.09, 0.07)
	var mid := Color(0.80, 0.14, 0.09)
	var light := Color(0.98, 0.35, 0.13)
	if orange:
		deep = Color(0.66, 0.24, 0.05)
		mid = Color(0.94, 0.48, 0.07)
		light = Color(1.0, 0.76, 0.18)
	var h := 4.3 + variant * 0.35
	var bark := Color(0.27, 0.19, 0.15)
	var clumps := [[0.0, h + 0.7, 0.0, 1.75], [-1.45, h - 0.2, 0.35, 1.25], [1.4, h - 0.05, -0.2, 1.3], [0.25, h - 0.4, 1.15, 1.05], [-0.3, h + 0.1, -1.25, 1.1], [0.7 - variant * 0.7, h + 1.65, 0.2, 0.95]]
	if far:
		K.tube(g, [Vector3.ZERO, Vector3(0, h - 0.5, 0)], [0.24, 0.12], 3, bark, bark)
		for i in 3:
			var c: Array = clumps[i]
			var col := func(_p: Vector3, n: Vector3) -> Color:
				return deep.lerp(light, clampf(n.y * 0.55 + 0.45, 0, 1))
			K.rock(g, Vector3(c[0], c[1], c[2]), Vector3(c[3], c[3] * 0.85, c[3]) * 1.12, 20 + i + variant, 0, col, 0, 0.3, 0.6, -0.9, LEAFY)
		return
	K.tube(g, [Vector3(0, -0.1, 0), Vector3(0.07, 1.4, 0.03), Vector3(-0.04, h - 1.6, 0)], [0.30, 0.20, 0.17], 7, bark, K.mul(bark, 1.25))
	for i in [1, 2, 4, 5]:
		var c: Array = clumps[i]
		var end := Vector3(c[0], c[1] - 0.3, c[2])
		K.tube(g, [Vector3(-0.02, h - 2.0, 0), Vector3(end.x * 0.45, h - 1.0, end.z * 0.45), end], [0.13, 0.09, 0.03], 4, bark, K.mul(bark, 1.2))
	for i in [0, 1, 2, 4, 5]:
		var c: Array = clumps[i]
		var r: float = c[3]
		_clump(g, Vector3(c[0], c[1], c[2]), Vector3(r, r * 0.8, r), int(r * r * 22), 0.37, deep, mid, light, 40 + i * 3 + variant * 19, 1)
	# fallen leaves
	var rn := K.rng("maplefall", variant)
	for i in 12:
		var a := rn.randf() * TAU
		var d := sqrt(rn.randf()) * 2.3
		var p := Vector3(cos(a) * d, 0.03 + rn.randf() * 0.02, sin(a) * d)
		var col := mid.lerp(light, rn.randf())
		K.leaf(g, p, p + Vector3(0.22, 0.01, 0.05).rotated(Vector3.UP, a * 3.0), p + Vector3(0.08, 0.02, 0.2).rotated(Vector3.UP, a * 3.0), Vector3.UP, col, col, col, LEAFY)

static func olive(g: Geo, variant: int, far: bool) -> void:
	var deep := Color(0.32, 0.42, 0.27)
	var mid := Color(0.48, 0.58, 0.38)
	var light := Color(0.62, 0.70, 0.52)
	var bark := Color(0.38, 0.32, 0.26)
	var s := 1.0 + variant * 0.12
	var clumps := [[-1.05, 2.9, 0.15, 1.05], [0.95, 3.15, -0.25, 1.15], [0.05, 3.75, 0.1, 1.1], [0.35, 2.75, 0.85, 0.75], [-0.45, 3.0, -0.85, 0.8]]
	if far:
		K.tube(g, [Vector3.ZERO, Vector3(0, 2.4, 0)], [0.34, 0.18], 3, bark, bark)
		for i in 3:
			var c: Array = clumps[i]
			K.rock(g, Vector3(c[0], c[1], c[2]) * s, Vector3(c[3], c[3] * 0.72, c[3]) * s * 1.1, 60 + i, 0,
				func(_p: Vector3, n: Vector3) -> Color: return deep.lerp(light, clampf(n.y * 0.5 + 0.45, 0, 1)), 0, 0.35, 0.5, -0.9, LEAFY)
		return
	# two gnarled stems twisting round each other
	for k in 2:
		var f := 1.0 if k == 0 else -1.0
		K.tube(g, [Vector3(f * 0.34, -0.12, 0.05 * f), Vector3(f * 0.05, 0.55, 0.14 * f), Vector3(-f * 0.14, 1.15, 0.0), Vector3(f * 0.12, 1.7, -0.08 * f), Vector3(f * 0.8 * s, 2.55, 0.0)],
			[0.34, 0.21, 0.19, 0.15, 0.07], 6, K.mul(bark, 0.85 + k * 0.2), K.mul(bark, 1.2))
	for i in 3:
		var a := TAU * i / 3.0 + 0.8
		K.tube(g, [Vector3(0, 0.45, 0), Vector3(cos(a) * 0.5, 0.05, sin(a) * 0.5), Vector3(cos(a) * 0.85, -0.08, sin(a) * 0.85)], [0.19, 0.11, 0.02], 4, K.mul(bark, 0.8), bark)
	for i in clumps.size():
		var c: Array = clumps[i]
		var r: float = c[3]
		_clump(g, Vector3(c[0], c[1], c[2]) * s, Vector3(r, r * 0.68, r) * s, int(r * r * 36), 0.28 * s, deep, mid, light, 70 + i * 5 + variant * 23)

# ---------------------------------------------------------------- bamboo

static func bamboo(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("bamboo", variant)
	var stalks := 4 if far else 7
	for i in stalks:
		var a := i * 2.39996 + variant
		var d := 0.18 + 0.95 * sqrt(float(i) / stalks)
		var base := Vector3(cos(a) * d, -0.1, sin(a) * d)
		var h := rn.randf_range(5.4, 8.4)
		var lean := Vector3(cos(a), 0, sin(a)) * rn.randf_range(0.04, 0.15)
		var at := func(u: float) -> Vector3:
			return base + Vector3(0, h * u, 0) + lean * h * u * u
		var tone := rn.randf_range(0.0, 1.0)
		var lo := Color(0.30, 0.46, 0.17).lerp(Color(0.55, 0.60, 0.20), tone)
		var hi := Color(0.52, 0.68, 0.24).lerp(Color(0.78, 0.76, 0.34), tone)
		var r := rn.randf_range(0.065, 0.095)
		if far:
			K.tube(g, [at.call(0.0), at.call(1.0)], [r * 1.5, r], 3, lo, hi)
		else:
			var joints := 3
			for k in joints:
				var u0 := float(k) / joints
				var u1 := float(k + 1) / joints
				K.tube(g, [at.call(u0), at.call(u1 - 0.012)], [r * 1.02, r * 0.9], 4, K.mul(lo.lerp(hi, u0), 0.82), lo.lerp(hi, u1))
				if k < joints - 1:
					K.tube(g, [at.call(u1 - 0.012), at.call(u1)], [r * 1.35, r * 1.02], 4, Color(0.80, 0.78, 0.52), Color(0.30, 0.34, 0.14))
		# leaf sprays toward the top
		var sprays := 2 if far else 3
		for s in sprays:
			var u := 0.56 + 0.44 * s / maxf(sprays - 1, 1.0) + rn.randf_range(-0.05, 0.03)
			var p: Vector3 = at.call(minf(u, 1.0))
			var blades := 1 if far else 5
			for k in blades:
				var aa := rn.randf() * TAU
				var out := Vector3(cos(aa), rn.randf_range(-0.55, 0.25), sin(aa)).normalized()
				var l := rn.randf_range(0.7, 1.1) * (1.8 if far else 1.0)
				var side := out.cross(Vector3.UP).normalized() * l * (0.13 if not far else 0.28)
				var col := Color(0.30, 0.52, 0.18).lerp(Color(0.62, 0.77, 0.27), rn.randf() * 0.6 + u * 0.4)
				var m := p + out * l * 0.45
				var tip := p + out * l + Vector3(0, -0.22 * l, 0)
				K.leaf(g, p, m - side, tip, Vector3.UP, K.mul(col, 0.8), col, K.mul(col, 1.1), LEAFY)
				K.leaf(g, p, tip, m + side, Vector3.UP, K.mul(col, 0.8), K.mul(col, 1.1), col, LEAFY)

# ---------------------------------------------------------------- jungle

static func jungle_tree(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("jungle", variant)
	var h := 9.5 + variant * 1.2
	var crowns := [[0.2, h + 1.3, 0.0, 3.6, 1.8], [-3.6, h - 1.4, 0.6, 2.6, 1.2], [3.5, h - 0.5, -0.5, 2.7, 1.3], [0.8 + variant, h - 3.4, 1.5, 1.8, 1.0]]
	if far:
		F._tube(g, [Vector3.ZERO, Vector3(0, h - 1.0, 0)], [0.55, 0.22], 3)
		for i in 3:
			var c: Array = crowns[i]
			F._cross(g, Vector3(c[0], c[1], c[2]), Vector2(c[3] * 1.05, c[4] * 1.15), 3 if i == 0 else 2, F.BROAD, 0.9 - i * 0.07)
		return
	var trunk := [Vector3(0, -0.1, 0), Vector3(0.15, 1.5, 0.05), Vector3(-0.2, h * 0.55, -0.05), Vector3(0.0, h - 0.8, 0)]
	F._tube(g, trunk, [0.58, 0.40, 0.29, 0.2], 7, 0.95)
	# buttress roots
	for i in 4:
		var a := TAU * i / 4.0 + variant + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		F._tube(g, [Vector3(0, 2.0, 0), d * 0.7 + Vector3(0, 0.55, 0), d * 1.6 + Vector3(0, -0.1, 0)], [0.16, 0.2, 0.06], 4, 0.8)
	for i in range(1, crowns.size()):
		var c: Array = crowns[i]
		F._tube(g, [Vector3(-0.1, h * 0.55 + i * 0.3, 0), Vector3(c[0] * 0.5, c[1] - 1.1, c[2] * 0.5), Vector3(c[0], c[1] - 0.3, c[2])], [0.2, 0.13, 0.05], 4)
	for i in crowns.size():
		var c: Array = crowns[i]
		F._crown(g, rn, Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[3]), int(c[3] * 14.0), c[3] * 0.62, F.BROAD, 0.25)
	# hanging lianas with leaves
	for i in 8:
		var a := i * 2.39996 + variant
		var d := rn.randf_range(1.2, 3.6)
		var top := Vector3(cos(a) * d, h - rn.randf_range(0.6, 1.4), sin(a) * d)
		var l := rn.randf_range(2.0, 4.6)
		var side := Vector3(-sin(a), 0, cos(a)) * 0.24
		F._card(g, top - Vector3(0, l * 0.5, 0), side, Vector3(0, l * 0.5, 0), F.CYPRESS, top - Vector3(0, l * 0.5, 0) - Vector3(cos(a), 0, sin(a)), 0.85, 0.9)
	# leaf rosettes clinging to the trunk
	for i in 3:
		var p := Vector3(-0.15, 2.8 + i * 1.7, 0.25)
		F._crown(g, rn, p, Vector3(0.6, 0.35, 0.6), 4, 0.9, F.PINE, 0.6)

static func cypress_far(g: Geo, variant: int, far: bool) -> void:
	var spots := [[0.0, 0.0, 1.0], [2.2, -0.6, 0.78], [-1.9, 0.5, 0.64], [0.9, 1.4, 0.45]]
	if variant == 1:
		spots = [[-1.2, 0.0, 0.92], [1.0, -0.3, 1.0], [2.8, 0.6, 0.6]]
	for i in spots.size():
		if far and i > 2:
			break
		var q: Array = spots[i]
		var h: float = 9.8 * q[2]
		var w: float = 1.15 * (0.55 + 0.45 * q[2])
		var c := Vector3(q[0], h * 0.52, q[1])
		if not far:
			F._tube(g, [Vector3(q[0], -0.1, q[1]), Vector3(q[0], h * 0.25, q[1])], [0.2, 0.12], 4)
		F._cross(g, c, Vector2(w, h * 0.49), 2 if far else 4, F.CYPRESS, 1.0 - i * 0.04)
		if not far:
			for k in 6:
				var u := k / 6.0
				var a := k * 2.4 + i
				var y := lerpf(h * 0.2, h * 0.8, u)
				var out := Vector3(cos(a), 0, sin(a))
				F._card(g, Vector3(q[0], y, q[1]) + out * w * 0.3, Vector3(-out.z, 0, out.x) * w * 0.55, Vector3(0, h * 0.14, 0) + out * 0.1, F.CYPRESS, Vector3(q[0], y, q[1]), lerpf(0.9, 1.0, u), 0.3)

# ---------------------------------------------------------------- understorey

static func fern_clump(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("fern", variant)
	var plants := [[0.0, 0.0, 1.0], [1.15, 0.45, 0.66], [-1.0, -0.35, 0.72]]
	for i in plants.size():
		var q: Array = plants[i]
		var s: float = q[2]
		var root := Vector3(q[0], 0.12, q[1])
		var n := (5 if i == 0 else 3) if far else (9 if i == 0 else 5)
		if far and i > 0:
			break
		for k in n:
			var a := TAU * k / n + rn.randf_range(-0.3, 0.3) + i
			var young := k % 3 == 0
			var col := Color(0.16, 0.36, 0.13).lerp(Color(0.26, 0.48, 0.17), rn.randf())
			var tip := Color(0.52, 0.72, 0.25) if young else Color(0.36, 0.58, 0.20)
			_frond(g, root, Vector3(cos(a), 0, sin(a)), (0.95 if young else 1.45) * s * rn.randf_range(0.85, 1.15), (1.05 if young else 0.75) * s, (0.4 if young else 0.8) * s,
				0.30 * s * (1.5 if far else 1.0), 2 if far else (6 if i == 0 else 5), col, tip, 0.0 if far else 0.55, 0.2)
		if not far and i == 0:
			# curled new shoots
			K.tube(g, [root, root + Vector3(0.05, 0.45 * s, 0), root + Vector3(0.16, 0.6 * s, 0.02), root + Vector3(0.22, 0.5 * s, 0.03)], [0.05, 0.04, 0.035, 0.015], 4,
				Color(0.36, 0.46, 0.18), Color(0.62, 0.72, 0.30))

static func banana_plant(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("banana", variant)
	var stems := [[0.0, 0.0, 2.7, 1.0], [0.85, -0.5, 1.7, 0.75], [-0.7, 0.45, 1.1, 0.55]]
	for i in (1 if far else stems.size()):
		var q: Array = stems[i]
		var h: float = q[2] * (1.0 + variant * 0.1)
		var s: float = q[3]
		var top := Vector3(q[0] * 1.12, h, q[1] * 1.12)
		K.tube(g, [Vector3(q[0], -0.1, q[1]), Vector3(q[0], h * 0.5, q[1]), top], [0.2 * s, 0.15 * s, 0.09 * s], 3 if far else 7, Color(0.33, 0.33, 0.14), Color(0.52, 0.66, 0.24))
		var n := (4 if i == 0 else 2) if far else (8 if i == 0 else 4 + (i % 2))
		for k in n:
			var a := TAU * k / n + rn.randf_range(-0.35, 0.35) + i * 2.0
			var old := k % 4 == 3
			var col := Color(0.20, 0.43, 0.14) if not old else Color(0.50, 0.46, 0.16)
			var tip := Color(0.46, 0.70, 0.22) if not old else Color(0.62, 0.45, 0.20)
			var rise := rn.randf_range(0.5, 1.5) if not old else 0.15
			_frond(g, top - Vector3(0, 0.15, 0), Vector3(cos(a), 0, sin(a)), rn.randf_range(1.6, 2.3) * s, rise * s, (rise * 0.9 + 0.7) * s, 0.55 * s, 2 if far else 5, col, tip, 0.0 if far else 0.22, 0.15)
		if i == 0 and not far:
			# hanging bunch of bananas with a purple bud
			var from := top + Vector3(0.1, 0.1, 0.1)
			var end := from + Vector3(0.55, -1.05, 0.45)
			K.tube(g, [from, from + Vector3(0.45, 0.05, 0.36), end], [0.05, 0.04, 0.03], 4, Color(0.35, 0.45, 0.15), Color(0.45, 0.5, 0.18))
			for k in 5:
				var a := k * 2.39996
				var p := from.lerp(end, 0.45 + 0.05 * k) + Vector3(cos(a) * 0.1, 0, sin(a) * 0.1)
				K.tube(g, [p, p + Vector3(cos(a) * 0.16, -0.02, sin(a) * 0.16), p + Vector3(cos(a) * 0.2, 0.2, sin(a) * 0.2)], [0.035, 0.055, 0.015], 3, Color(0.72, 0.68, 0.14), Color(0.98, 0.84, 0.22))
			K.rock(g, end + Vector3(0, -0.14, 0), Vector3(0.11, 0.19, 0.11), 5, 0, func(_p: Vector3, nn: Vector3) -> Color: return K.mul(Color(0.55, 0.12, 0.25), 0.9 + nn.y * 0.3), 0, 0.02, 1.0, -1.0)
