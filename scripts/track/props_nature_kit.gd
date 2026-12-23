extends RefCounted
## Shared shape helpers for the nature props: soft-normal rocks, lathes, tubes, leaves, bevelled boxes.
## Colours are sRGB; UV2 = (emission, roughness) for the "prop" material. UV stays zero (UV.x = metallic).

const Geo := preload("res://scripts/track/geo.gd")
const MATTE := Vector2(0, 0.92)
const WOOD := Vector2(0, 0.85)

static var _ico_cache := {}
static var _noise: FastNoiseLite

static func noise() -> FastNoiseLite:
	if _noise == null:
		var f := FastNoiseLite.new()
		f.noise_type = FastNoiseLite.TYPE_SIMPLEX
		f.frequency = 1.0
		f.fractal_type = FastNoiseLite.FRACTAL_NONE
		_noise = f
	return _noise

static func nz(x: float, y: float, z: float) -> float:
	return noise().get_noise_3d(x, y, z)

static func rng(s: String, variant: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(s) + variant * 7919 + 11
	return r

static func mul(c: Color, f: float) -> Color:
	return Color(clampf(c.r * f, 0, 1), clampf(c.g * f, 0, 1), clampf(c.b * f, 0, 1))

# ---------------------------------------------------------------- raw triangles

static func vtx(g: Geo, p: Vector3, n: Vector3, c: Color, e: Vector2) -> void:
	g.v.push_back(p)
	g.n.push_back(n)
	g.c.push_back(c)
	g.uv.push_back(Vector2.ZERO)
	g.uv2.push_back(e)

## Smooth triangle, a-b-c counter-clockwise from the front.
static func stri(g: Geo, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3,
		ca: Color, cb: Color, cc: Color, e := MATTE) -> void:
	vtx(g, a, na, ca, e)
	vtx(g, c, nc, cc, e)
	vtx(g, b, nb, cb, e)

## Flat triangle with per-corner colours.
static func ftri(g: Geo, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color, e := MATTE) -> void:
	var n := (b - a).cross(c - a).normalized()
	stri(g, a, b, c, n, n, n, ca, cb, cc, e)

static func fquad(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col_lo: Color, col_hi: Color, e := MATTE) -> void:
	ftri(g, a, b, c, col_lo, col_lo, col_hi, e)
	ftri(g, a, c, d, col_lo, col_hi, col_hi, e)

## Double-sided triangle with one soft normal (leaves, blades).
static func leaf(g: Geo, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color, e := MATTE) -> void:
	stri(g, a, b, c, n, n, n, ca, cb, cc, e)
	stri(g, a, c, b, n, n, n, ca, cc, cb, e)

# ---------------------------------------------------------------- indexed surfaces

## Emit an indexed surface. soft = 1 gives fully smooth normals, 0 fully faceted.
static func emit(g: Geo, p: PackedVector3Array, idx: PackedInt32Array, colfn: Callable, soft := 1.0, e := MATTE) -> void:
	var nn := PackedVector3Array()
	nn.resize(p.size())
	var fn := PackedVector3Array()
	fn.resize(idx.size() / 3)
	for f in fn.size():
		var i0 := idx[f * 3]
		var i1 := idx[f * 3 + 1]
		var i2 := idx[f * 3 + 2]
		var n := (p[i1] - p[i0]).cross(p[i2] - p[i0])
		nn[i0] += n
		nn[i1] += n
		nn[i2] += n
		fn[f] = n.normalized()
	var col := PackedColorArray()
	col.resize(p.size())
	for i in p.size():
		var n := nn[i].normalized()
		nn[i] = n
		col[i] = colfn.call(p[i], n)
	var blend := soft < 0.99
	for f in fn.size():
		var i0 := idx[f * 3]
		var i1 := idx[f * 3 + 1]
		var i2 := idx[f * 3 + 2]
		var n0 := nn[i0]
		var n1 := nn[i1]
		var n2 := nn[i2]
		if blend:
			var q := fn[f]
			n0 = q.lerp(n0, soft).normalized()
			n1 = q.lerp(n1, soft).normalized()
			n2 = q.lerp(n2, soft).normalized()
		stri(g, p[i0], p[i1], p[i2], n0, n1, n2, col[i0], col[i1], col[i2], e)

## Unit icosphere (level 0: 20 tris, 1: 80, 2: 320, 3: 1280). Returns [points, indices].
static func ico(level: int) -> Array:
	if _ico_cache.has(level):
		return _ico_cache[level]
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	if level == 0:
		var t := 1.618034
		for q: Vector3 in [Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
				Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
				Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1)]:
			p.push_back(q.normalized())
		idx = PackedInt32Array([0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8,
			3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1])
	else:
		var base := ico(level - 1)
		p = base[0].duplicate()
		var bi: PackedInt32Array = base[1]
		var mid := {}
		for f in bi.size() / 3:
			var v := [bi[f * 3], bi[f * 3 + 1], bi[f * 3 + 2]]
			var m := [0, 0, 0]
			for k in 3:
				var a: int = v[k]
				var b: int = v[(k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mid.has(key):
					mid[key] = p.size()
					p.push_back((p[a] + p[b]).normalized())
				m[k] = mid[key]
			idx.append_array(PackedInt32Array([v[0], m[0], m[2], v[1], m[1], m[0], v[2], m[2], m[1], m[0], m[1], m[2]]))
	_ico_cache[level] = [p, idx]
	return _ico_cache[level]

## Chunky rock: noisy icosphere with random flat facets. opts: cuts, rough, soft, flat_base (fraction kept below centre), e.
static func rock(g: Geo, centre: Vector3, r: Vector3, seed_: int, level: int, colfn: Callable, cuts := 7, rough := 0.22, soft := 0.45, floor_y := -0.45, e := MATTE) -> Array:
	var src := ico(level)
	var sp: PackedVector3Array = src[0]
	var rn := RandomNumberGenerator.new()
	rn.seed = seed_
	var planes := []
	for i in cuts:
		var d := Vector3(rn.randf_range(-1, 1), rn.randf_range(-0.35, 1), rn.randf_range(-1, 1)).normalized()
		planes.append([d, rn.randf_range(0.62, 0.88)])
	var off := Vector3(rn.randf() * 60.0, rn.randf() * 60.0, rn.randf() * 60.0)
	var p := PackedVector3Array()
	p.resize(sp.size())
	for i in sp.size():
		var d := sp[i]
		var q := d * 1.7 + off
		var k := 1.0 + nz(q.x, q.y, q.z) * rough * 1.5 + nz(q.x * 2.7, q.y * 2.7, q.z * 2.7) * rough * 0.6
		var v := d * k
		for pl in planes:
			var over: float = v.dot(pl[0]) - pl[1]
			if over > 0.0:
				v -= pl[0] * over * 0.93
		if v.y < floor_y:
			v.y = floor_y + (v.y - floor_y) * 0.12
		p[i] = centre + v * r
	emit(g, p, src[1], colfn, soft, e)
	return [p, src[1]]

## Surface of revolution. prof = [[radius, y], ...] bottom to top; rad(a, y, i) multiplies the radius.
static func lathe(g: Geo, base: Vector3, prof: Array, seg: int, rad: Callable, colfn: Callable, soft := 1.0, e := MATTE, cap := true) -> void:
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in prof.size():
		var rr: float = prof[j][0]
		var y: float = prof[j][1]
		for i in seg:
			var a := TAU * i / seg
			var k: float = rad.call(a, y, j) if rad.is_valid() else 1.0
			p.push_back(base + Vector3(cos(a) * rr * k, y, sin(a) * rr * k))
	for j in prof.size() - 1:
		for i in seg:
			var a := j * seg + i
			var b := j * seg + (i + 1) % seg
			var c := a + seg
			var d := b + seg
			idx.append_array(PackedInt32Array([a, c, d, a, d, b]))
	if cap and prof[-1][0] > 0.001:
		var top := p.size()
		p.push_back(base + Vector3(0, prof[-1][1], 0))
		var o := (prof.size() - 1) * seg
		for i in seg:
			idx.append_array(PackedInt32Array([o + i, top, o + (i + 1) % seg]))
	emit(g, p, idx, colfn, soft, e)

## Tube through points with per-point radius, smooth, colour from a to b along the length.
static func tube(g: Geo, pts: Array, radii: Array, sides: int, ca: Color, cb: Color, e := WOOD, cap := false) -> void:
	var rings := []
	var norms := []
	var n := pts.size()
	for k in n:
		var axis: Vector3 = (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var x := axis.cross(Vector3.FORWARD)
		if x.length_squared() < 0.01:
			x = axis.cross(Vector3.RIGHT)
		x = x.normalized()
		var y := axis.cross(x)
		var ring := []
		var nr := []
		for i in sides:
			var a := TAU * i / sides
			var d := x * cos(a) + y * sin(a)
			ring.append(pts[k] + d * radii[k])
			nr.append(d)
		rings.append(ring)
		norms.append(nr)
	for k in n - 1:
		var c0 := ca.lerp(cb, float(k) / (n - 1))
		var c1 := ca.lerp(cb, float(k + 1) / (n - 1))
		for i in sides:
			var j := (i + 1) % sides
			var s0 := 1.0 - 0.10 * (i % 2)
			var s1 := 1.0 - 0.10 * (j % 2)
			stri(g, rings[k][i], rings[k][j], rings[k + 1][j], norms[k][i], norms[k][j], norms[k + 1][j],
				mul(c0, s0), mul(c0, s1), mul(c1, s1), e)
			stri(g, rings[k][i], rings[k + 1][j], rings[k + 1][i], norms[k][i], norms[k + 1][j], norms[k + 1][i],
				mul(c0, s0), mul(c1, s1), mul(c1, s0), e)
	if cap:
		var tip: Vector3 = pts[n - 1] + (pts[n - 1] - pts[n - 2]).normalized() * radii[n - 1] * 0.7
		var up: Vector3 = (pts[n - 1] - pts[n - 2]).normalized()
		for i in sides:
			var j := (i + 1) % sides
			stri(g, rings[n - 1][i], rings[n - 1][j], tip, norms[n - 1][i], norms[n - 1][j], up, cb, cb, mul(cb, 1.08), e)

## Box with chamfered edges, gradient from darker bottom to lighter top. xf origin = centre.
static func bbox(g: Geo, xf: Transform3D, size: Vector3, bev: float, col: Color, e := WOOD, ao := 0.22, bottom := false) -> void:
	var h := size * 0.5
	bev = minf(bev, minf(h.x, minf(h.y, h.z)) * 0.9)
	var i := h - Vector3(bev, bev, bev)
	# three points per corner: on the x, y and z faces
	var cp := func(sx: float, sy: float, sz: float, axis: int) -> Vector3:
		var v := Vector3(i.x * sx, i.y * sy, i.z * sz)
		if axis == 0:
			v.x = h.x * sx
		elif axis == 1:
			v.y = h.y * sy
		else:
			v.z = h.z * sz
		return v
	var shade := func(v: Vector3) -> Color:
		return mul(col, 1.0 - ao + ao * 1.25 * clampf(v.y / size.y + 0.5, 0.0, 1.0))
	var put := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		if (b - a).cross(c - a).dot(a + b + c) < 0.0:
			var t := b
			b = c
			c = t
		var wa: Vector3 = xf * a
		var wb: Vector3 = xf * b
		var wc: Vector3 = xf * c
		ftri(g, wa, wb, wc, shade.call(a), shade.call(b), shade.call(c), e)
	var q := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		put.call(a, b, c)
		put.call(a, c, d)
	for s: float in [-1.0, 1.0]:
		q.call(cp.call(s, -1, -1, 0), cp.call(s, 1, -1, 0), cp.call(s, 1, 1, 0), cp.call(s, -1, 1, 0))
		q.call(cp.call(-1, -1, s, 2), cp.call(1, -1, s, 2), cp.call(1, 1, s, 2), cp.call(-1, 1, s, 2))
		if s > 0.0 or bottom:
			q.call(cp.call(-1, s, -1, 1), cp.call(1, s, -1, 1), cp.call(1, s, 1, 1), cp.call(-1, s, 1, 1))
	if bev <= 0.001:
		return
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			q.call(cp.call(a, b, -1, 0), cp.call(a, b, 1, 0), cp.call(a, b, 1, 1), cp.call(a, b, -1, 1))
			q.call(cp.call(a, -1, b, 0), cp.call(a, 1, b, 0), cp.call(a, 1, b, 2), cp.call(a, -1, b, 2))
			q.call(cp.call(-1, a, b, 1), cp.call(1, a, b, 1), cp.call(1, a, b, 2), cp.call(-1, a, b, 2))
			for c: float in [-1.0, 1.0]:
				if b > 0.0 or bottom:
					put.call(cp.call(a, b, c, 0), cp.call(a, b, c, 1), cp.call(a, b, c, 2))

static func at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z))

## Post/beam between two points as a bevelled box.
static func beam(g: Geo, a: Vector3, b: Vector3, th: float, col: Color, e := WOOD, bev := 0.0) -> void:
	var d := b - a
	var l := d.length()
	var z := d / l
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 0.001:
		x = Vector3.RIGHT
	x = x.normalized()
	bbox(g, Transform3D(Basis(x, z.cross(x), z), (a + b) * 0.5), Vector3(th, th, l), bev, col, e, 0.1, true)
