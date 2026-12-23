extends RefCounted
## Man-made landscape pieces: gates, huts, houses, mill, bridge and ruins.

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_nature_kit.gd")
const Rocks := preload("res://scripts/track/props_nature_rocks.gd")
const LIT := Vector2(0.75, 0.45)
const SNOW := Vector2(0.05, 0.7)

# ---------------------------------------------------------------- building blocks

## Roof along x: `prof` = [(z, y)] from the front eave over the ridge to the back eave, shingled in rows.
static func roof(g: Geo, x0: float, x1: float, prof: Array, col: Color, rows: int, tiles: int, seed_: int, lip := 0.07) -> void:
	for s in prof.size() - 1:
		var a: Vector2 = prof[s]
		var b: Vector2 = prof[s + 1]
		var up := b.y >= a.y
		var lo := a if up else b
		var hi := b if up else a
		var out := Vector2(-(hi.y - lo.y), hi.x - lo.x).normalized()
		if out.y < 0.0:
			out = -out
		var o := Vector3(0, out.y, out.x) * lip
		var flip := lo.x < hi.x
		for r in rows:
			var p := lo.lerp(hi, float(r) / rows)
			var q := lo.lerp(hi, float(r + 1) / rows)
			for i in tiles:
				var xa := lerpf(x0, x1, float(i) / tiles)
				var xb := lerpf(x0, x1, float(i + 1) / tiles)
				var shade := 0.86 + absf(K.nz(i * 3.7 + seed_, r * 5.1, s * 2.0)) * 0.55
				var p0 := Vector3(xa, p.y, p.x) + o
				var p1 := Vector3(xb, p.y, p.x) + o
				var p2 := Vector3(xb, q.y, q.x)
				var p3 := Vector3(xa, q.y, q.x)
				var c := K.mul(col, shade)
				var sag := o * K.nz(i * 9.0, r * 2.0 + seed_, 1.0) * 0.4
				if flip:
					K.fquad(g, p1 + sag, p0 + sag, p3, p2, K.mul(c, 0.9), c)
					K.fquad(g, p0 - o, p0 + sag, p1 + sag, p1 - o, K.mul(c, 0.5), K.mul(c, 0.55))
				else:
					K.fquad(g, p0 + sag, p1 + sag, p2, p3, K.mul(c, 0.9), c)
					K.fquad(g, p1 - o, p1 + sag, p0 + sag, p0 - o, K.mul(c, 0.5), K.mul(c, 0.55))
		# underside
		var u0 := Vector3(x0, lo.y - 0.06, lo.x)
		var u1 := Vector3(x1, lo.y - 0.06, lo.x)
		var u2 := Vector3(x1, hi.y - 0.06, hi.x)
		var u3 := Vector3(x0, hi.y - 0.06, hi.x)
		var dk := K.mul(col, 0.4)
		if flip:
			K.fquad(g, u0, u1, u2, u3, dk, dk)
		else:
			K.fquad(g, u1, u0, u3, u2, dk, dk)

## Gable-end wall under a roof profile, facing +x or -x.
static func gable(g: Geo, x: float, y0: float, prof: Array, col: Color, side: float) -> void:
	var zmid := 0.0
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]
		var b: Vector2 = prof[i + 1]
		var p0 := Vector3(x, y0, a.x)
		var p1 := Vector3(x, y0, b.x)
		var p2 := Vector3(x, b.y - 0.08, b.x)
		var p3 := Vector3(x, a.y - 0.08, a.x)
		var c := K.mul(col, 0.9 + 0.14 * (i % 2) + zmid)
		if (side > 0.0) == (a.x > b.x):
			K.fquad(g, p0, p1, p2, p3, K.mul(c, 0.85), c)
		else:
			K.fquad(g, p1, p0, p3, p2, K.mul(c, 0.85), c)

## Plank or log wall on the plane through a..b (bottom edge), height h; vertical boards with shade changes.
static func planks(g: Geo, a: Vector3, b: Vector3, h: float, n: int, col: Color, seed_: int) -> void:
	var nrm := (b - a).cross(Vector3.UP).normalized()
	for i in n:
		var p0 := a.lerp(b, float(i) / n)
		var p1 := a.lerp(b, float(i + 1) / n)
		var c := K.mul(col, 0.85 + absf(K.nz(i * 4.3 + seed_, 2.0, 7.0)) * 0.7)
		var mid := (p0 + p1) * 0.5 + nrm * 0.035
		var up := Vector3(0, h, 0)
		K.fquad(g, p0, mid, mid + up, p0 + up, K.mul(c, 0.55), K.mul(c, 0.92))
		K.fquad(g, mid, p1, p1 + up, mid + up, K.mul(c, 0.72), K.mul(c, 1.12))

## Horizontal logs (round, front half only) from a to b stacked to height h.
static func logs(g: Geo, a: Vector3, b: Vector3, h: float, n: int, col: Color) -> void:
	var nrm := (b - a).cross(Vector3.UP).normalized()
	var r := h / n * 0.5
	for i in n:
		var c := K.mul(col, 0.88 + 0.24 * (i % 2))
		var y := Vector3(0, r * (2 * i + 1), 0)
		var prev := Vector3.ZERO
		var pn := Vector3.ZERO
		var pc := c
		for k in 5:
			var ang := -PI * 0.5 + PI * k / 4.0
			var d := nrm * cos(ang) + Vector3.UP * sin(ang)
			var off := y + d * r * Vector3(0.75, 1.08, 0.75)
			var cc := K.mul(c, 0.62 + 0.48 * float(k) / 4.0)
			if k > 0:
				K.stri(g, a + prev, b + prev, b + off, pn, pn, d, pc, pc, cc)
				K.stri(g, a + prev, b + off, a + off, pn, d, d, pc, cc, cc)
			prev = off
			pn = d
			pc = cc

## Window on a wall: centre c on the wall surface, facing normal n.
static func window(g: Geo, c: Vector3, n: Vector3, w: float, h: float, frame: Color, lit: bool, far := false) -> void:
	var s := Vector3.UP.cross(n).normalized()
	var rect := func(half_w: float, half_h: float, lift: float, off: Vector3, lo: Color, hi: Color, e: Vector2) -> void:
		var o: Vector3 = c + n * lift + off
		var u := Vector3(0, half_h, 0)
		K.fquad(g, o - s * half_w - u, o + s * half_w - u, o + s * half_w + u, o - s * half_w + u, lo, hi, e)
	var glass_lo := Color(1.0, 0.62, 0.24) if lit else Color(0.14, 0.18, 0.25)
	var glass_hi := Color(1.0, 0.85, 0.52) if lit else Color(0.36, 0.45, 0.58)
	if far:
		rect.call(w * 0.55, h * 0.55, 0.06, Vector3.ZERO, glass_lo, glass_hi, LIT if lit else K.MATTE)
		return
	rect.call(w * 0.5 + 0.09, h * 0.5 + 0.09, 0.05, Vector3.ZERO, K.mul(frame, 0.8), frame, K.WOOD)
	rect.call(w * 0.5, h * 0.5, 0.07, Vector3.ZERO, glass_lo, glass_hi, LIT if lit else Vector2(0, 0.2))
	rect.call(0.025, h * 0.5, 0.085, Vector3.ZERO, frame, frame, K.WOOD)
	rect.call(w * 0.5, 0.025, 0.09, Vector3.ZERO, frame, frame, K.WOOD)
	rect.call(w * 0.5 + 0.16, 0.05, 0.16, Vector3(0, -h * 0.5 - 0.1, 0), K.mul(frame, 0.75), frame, K.WOOD)

static func stone(g: Geo, xf: Transform3D, size: Vector3, col: Color, seed_: int, bev := 0.06) -> void:
	var k := 0.82 + absf(K.nz(seed_ * 1.37, 4.0, 9.0)) * 0.6
	K.bbox(g, xf, size, bev, K.mul(col, k), K.MATTE, 0.2)

# ---------------------------------------------------------------- gate and lantern

static func gate(g: Geo, variant: int, far: bool) -> void:
	var wood: Color = [Color(0.45, 0.28, 0.16), Color(0.33, 0.22, 0.16), Color(0.56, 0.38, 0.22)][variant % 3]
	var b := 0.0 if far else 0.08
	for s: float in [-1.0, 1.0]:
		if far:
			K.beam(g, Vector3(s * 2.4, 0, 0), Vector3(s * 2.4, 4.3, 0), 0.42, wood)
		else:
			K.tube(g, [Vector3(s * 2.45, -0.1, 0), Vector3(s * 2.4, 2.2, 0), Vector3(s * 2.36, 4.35, 0)], [0.27, 0.23, 0.2], 10, K.mul(wood, 0.8), wood)
			K.bbox(g, K.at(s * 2.45, 0.18, 0), Vector3(0.82, 0.36, 0.82), 0.08, Color(0.55, 0.54, 0.50), K.MATTE)
			# knee braces
			K.beam(g, Vector3(s * 1.45, 3.62, 0), Vector3(s * 2.3, 2.85, 0), 0.16, wood, K.WOOD, 0.03)
	K.bbox(g, K.at(0, 3.72, 0), Vector3(5.7, 0.28, 0.24), b, K.mul(wood, 0.95))
	K.bbox(g, K.at(0, 4.42, 0), Vector3(6.3, 0.34, 0.42), b, K.mul(wood, 1.12), K.WOOD, 0.2, true)
	if far:
		roof(g, -3.5, 3.5, [Vector2(0.9, 4.55), Vector2(0, 5.15), Vector2(-0.9, 4.55)], Color(0.34, 0.30, 0.30), 1, 1, 3, 0.0)
		return
	for x: float in [-1.0, 0.0, 1.0]:
		K.bbox(g, K.at(x * 1.0, 4.06, 0), Vector3(0.18, 0.46, 0.18), 0.03, wood)
	roof(g, -3.5, 3.5, [Vector2(0.95, 4.6), Vector2(0, 5.2), Vector2(-0.95, 4.6)], Color(0.36, 0.32, 0.31), 3, 10, 3, 0.07)
	for s: float in [-1.0, 1.0]:
		gable(g, s * 3.3, 4.55, [Vector2(0.7, 4.72), Vector2(0, 5.2), Vector2(-0.7, 4.72)], wood, s)
	K.tube(g, [Vector3(-3.6, 5.24, 0), Vector3(0, 5.22, 0), Vector3(3.6, 5.24, 0)], [0.11, 0.11, 0.11], 6, Color(0.28, 0.25, 0.25), Color(0.28, 0.25, 0.25))
	# hanging blank wooden plank
	K.bbox(g, K.at(0, 3.25, 0), Vector3(1.3, 0.42, 0.08), 0.03, K.mul(wood, 1.35))
	for x: float in [-0.5, 0.5]:
		K.beam(g, Vector3(x, 3.45, 0), Vector3(x, 3.6, 0), 0.04, Color(0.2, 0.18, 0.16))

static func lantern(g: Geo, variant: int, far: bool) -> void:
	var seg := 4 if far else 6
	var stone_col := func(p: Vector3, n: Vector3) -> Color:
		var c := Color(0.60, 0.60, 0.56)
		if n.y > 0.5 or p.y < 0.4:
			c = c.lerp(Color(0.38, 0.47, 0.25), smoothstep(0.0, 0.4, K.nz(p.x * 3.0, p.y * 2.0, p.z * 3.0 + variant)))
		return K.mul(c, 0.72 + 0.15 * clampf(p.y, 0, 2) + K.nz(p.x * 7.0, p.y * 7.0, p.z * 7.0) * 0.2)
	var turn := func(_a: float, _y: float, _j: int) -> float: return 1.0
	var prof_base := [[0.55, -0.05], [0.55, 0.12], [0.42, 0.18], [0.40, 0.3], [0.20, 0.36], [0.16, 0.6], [0.17, 1.05], [0.21, 1.1], [0.44, 1.2], [0.46, 1.3], [0.3, 1.34]]
	if far:
		prof_base = [[0.45, 0.0], [0.17, 0.5], [0.45, 1.3]]
	K.lathe(g, Vector3.ZERO, prof_base, seg if far else 8, turn, stone_col, 0.35)
	# light chamber: glowing core behind stone posts
	K.lathe(g, Vector3.ZERO, [[0.24, 1.3], [0.24, 1.76]], seg, turn, func(p: Vector3, _n: Vector3) -> Color:
		return Color(1.0, 0.62, 0.22).lerp(Color(1.0, 0.86, 0.50), clampf((p.y - 1.3) * 2.2, 0, 1)), 0.2, Vector2(0.85, 0.5), false)
	if not far:
		for i in 6:
			var a := TAU * i / 6.0
			K.beam(g, Vector3(cos(a) * 0.28, 1.3, sin(a) * 0.28), Vector3(cos(a) * 0.28, 1.76, sin(a) * 0.28), 0.09, Color(0.58, 0.58, 0.54), K.MATTE)
		K.lathe(g, Vector3.ZERO, [[0.3, 1.5], [0.3, 1.55]], 6, turn, stone_col, 0.0, K.MATTE, false)
	var roofp := [[0.30, 1.72], [0.70, 1.80], [0.66, 1.90], [0.38, 2.02], [0.14, 2.16], [0.09, 2.2], [0.15, 2.3], [0.12, 2.4], [0.0, 2.48]]
	if far:
		roofp = [[0.68, 1.76], [0.0, 2.4]]
	K.lathe(g, Vector3.ZERO, roofp, seg if far else 6, turn, stone_col, 0.15, K.MATTE, false)

# ---------------------------------------------------------------- snow hut / igloo

static func _snow_slab(g: Geo, x0: float, x1: float, a: Vector2, b: Vector2, thick: float, nx: int, seed_: float) -> void:
	# pillowy snow lying on one roof plane from eave a to ridge b
	var ny := 4
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	var front := a.x > b.x
	var out := Vector2(-(b.y - a.y), b.x - a.x).normalized()
	if out.y < 0.0:
		out = -out
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			var q := a.lerp(b, v)
			var edge := minf(1.0, sin(PI * clampf(u, 0.02, 0.98)) * 3.0)
			var t := thick * edge * (1.0 if j > 0 else 0.65) * (1.0 + K.nz(u * 6.0 + seed_, v * 3.0, 0) * 0.6)
			var drip := 0.0 if j > 0 else -absf(K.nz(i * 1.9 + seed_, 3.0, 0)) * 0.35
			p.push_back(Vector3(lerpf(x0, x1, u), q.y + out.y * t + drip, q.x + out.x * t))
	for j in ny:
		for i in nx:
			var k := j * (nx + 1) + i
			var c := k + nx + 1
			if front:
				idx.append_array(PackedInt32Array([k, k + 1, c + 1, k, c + 1, c]))
			else:
				idx.append_array(PackedInt32Array([k, c, c + 1, k, c + 1, k + 1]))
	K.emit(g, p, idx, Rocks.snow_col(a.y - 0.6, b.y - a.y), 1.0, SNOW)
	# snowy front edge
	for i in nx:
		var p0 := p[i]
		var p1 := p[i + 1]
		var d0 := Vector3(p0.x, a.y - 0.06, a.x)
		var d1 := Vector3(p1.x, a.y - 0.06, a.x)
		var c := Color(0.74, 0.83, 0.96)
		if front:
			K.fquad(g, d0, d1, p1, p0, K.mul(c, 0.9), c, SNOW)
		else:
			K.fquad(g, d1, d0, p0, p1, K.mul(c, 0.9), c, SNOW)

static func hut_snow(g: Geo, variant: int, far: bool) -> void:
	if variant == 2:
		_igloo(g, far)
		return
	var wood := Color(0.48, 0.30, 0.18) if variant == 0 else Color(0.56, 0.20, 0.14)
	var w := 2.6 + variant * 0.4
	var d := 2.0
	var wh := 2.4
	var prof := [Vector2(d + 0.55, wh - 0.15), Vector2(0, wh + 1.9), Vector2(-d - 0.55, wh - 0.15)]
	if far:
		K.bbox(g, K.at(0, wh * 0.5, 0), Vector3(w * 2.0, wh, d * 2.0), 0.0, wood)
		roof(g, -w - 0.4, w + 0.4, prof, Color(0.88, 0.92, 0.98), 1, 1, 1, 0.0)
		gable(g, -w, wh, prof, wood, -1.0)
		gable(g, w, wh, prof, wood, 1.0)
		window(g, Vector3(0.9, 1.3, d), Vector3.BACK, 0.9, 0.8, wood, true, true)
		return
	logs(g, Vector3(-w, 0, d), Vector3(w, 0, d), wh, 7, wood)
	logs(g, Vector3(w, 0, -d), Vector3(-w, 0, -d), wh, 6, wood)
	logs(g, Vector3(w, 0, d), Vector3(w, 0, -d), wh, 7, K.mul(wood, 0.85))
	logs(g, Vector3(-w, 0, -d), Vector3(-w, 0, d), wh, 7, K.mul(wood, 0.85))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			K.tube(g, [Vector3(sx * w, -0.05, sz * d), Vector3(sx * w, wh, sz * d)], [0.17, 0.17], 6, K.mul(wood, 0.6), K.mul(wood, 0.9), K.WOOD, true)
		gable(g, sx * w, wh, [Vector2(d, wh + 0.3), Vector2(0, wh + 1.9), Vector2(-d, wh + 0.3)], wood, sx)
	roof(g, -w - 0.4, w + 0.4, prof, Color(0.30, 0.20, 0.15), 2, 4, 5, 0.05)
	_snow_slab(g, -w - 0.42, w + 0.42, prof[0], prof[1], 0.3, 12, 1.0 + variant)
	_snow_slab(g, -w - 0.42, w + 0.42, prof[2], prof[1], 0.3, 6, 7.0 + variant)
	K.tube(g, [Vector3(-w - 0.45, wh + 2.05, 0), Vector3(0, wh + 2.16, 0), Vector3(w + 0.45, wh + 2.05, 0)], [0.2, 0.24, 0.2], 6, Color(0.95, 0.97, 1.0), Color(0.95, 0.97, 1.0), SNOW, true)
	# door, windows, chimney with snow cap
	K.bbox(g, K.at(-w * 0.42, 0.95, d + 0.1), Vector3(1.05, 1.9, 0.14), 0.04, K.mul(wood, 0.55))
	K.bbox(g, K.at(-w * 0.42 + 0.33, 0.95, d + 0.2), Vector3(0.09, 0.09, 0.06), 0.02, Color(0.9, 0.75, 0.35))
	window(g, Vector3(w * 0.42, 1.35, d + 0.1), Vector3.BACK, 1.1, 0.9, Color(0.86, 0.82, 0.72), true)
	window(g, Vector3(w + 0.1, 1.35, 0), Vector3.RIGHT, 0.8, 0.8, Color(0.86, 0.82, 0.72), true)
	window(g, Vector3(-w - 0.1, 1.35, 0), Vector3.LEFT, 0.8, 0.8, Color(0.86, 0.82, 0.72), false)
	for i in 3:
		stone(g, K.at(w * 0.5, wh + 0.9 + i * 0.45, -d * 0.45), Vector3(0.62, 0.44, 0.62), Color(0.55, 0.50, 0.47), i + 3, 0.08)
	K.rock(g, Vector3(w * 0.5, wh + 2.12, -d * 0.45), Vector3(0.48, 0.22, 0.48), 9, 1, Rocks.snow_col(wh + 1.9, 0.4), 0, 0.2, 1.0, -0.5, SNOW)
	for s: float in [-1.0, 1.0]:
		K.rock(g, Vector3(s * (w + 0.1), 0.05, d + 0.1), Vector3(1.0, 0.45, 0.7), 12 + int(s), 1, Rocks.snow_col(0.0, 0.5), 0, 0.25, 1.0, -0.3, SNOW)

static func _igloo(g: Geo, far: bool) -> void:
	var rows := 2 if far else 7
	var cols := 8 if far else 18
	var r := 2.6
	for j in rows:
		var e0 := PI * 0.5 * j / rows * 0.96
		var e1 := PI * 0.5 * (j + 1) / rows * 0.96
		var n := maxi(5, int(cols * cos(e0 * 0.85)))
		for i in n:
			var a0 := TAU * (i + 0.5 * (j % 2)) / n
			var a1 := a0 + TAU / n
			var at := func(a: float, e: float, k: float) -> Vector3:
				return Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)) * r * k
			var c := K.mul(Color(0.88, 0.93, 1.0), 0.86 + absf(K.nz(i * 3.0, j * 5.0, 1.0)) * 0.35)
			var lo := K.mul(c, 0.78 + 0.22 * float(j) / rows)
			# one bevelled snow block: raised face with dark mortar round it
			var o := [at.call(a0, e0, 1.0), at.call(a1, e0, 1.0), at.call(a1, e1, 1.0), at.call(a0, e1, 1.0)]
			var mid: Vector3 = (o[0] + o[1] + o[2] + o[3]) * 0.25
			var inner := []
			for k in 4:
				inner.append((o[k] as Vector3).lerp(mid, 0.12) * 1.035)
			K.fquad(g, inner[1], inner[0], inner[3], inner[2], lo, c, SNOW)
			if not far:
				for k in 4:
					var m := (k + 1) % 4
					K.fquad(g, o[m], o[k], inner[k], inner[m], Color(0.55, 0.66, 0.84), K.mul(c, 0.86), SNOW)
	var cap := r * sin(PI * 0.48)
	K.rock(g, Vector3(0, cap - 0.05, 0), Vector3(0.55, 0.14, 0.55), 2, 0 if far else 1, Rocks.snow_col(cap - 0.4, 0.5), 0, 0.1, 1.0, -1.0, SNOW)
	# entrance tunnel facing the road
	var seg := 4 if far else 10
	for i in seg:
		var a0 := PI * i / seg
		var a1 := PI * (i + 1) / seg
		var p0 := Vector3(cos(a0) * 1.0, sin(a0) * 1.15, 1.9)
		var p1 := Vector3(cos(a1) * 1.0, sin(a1) * 1.15, 1.9)
		var f := Vector3(0, 0, 1.5)
		var c := K.mul(Color(0.88, 0.93, 1.0), 0.9 + 0.1 * (i % 2))
		K.fquad(g, p0 + f, p0, p1, p1 + f, K.mul(c, 0.9), c, SNOW)
		var k := Vector3(0.72, 0.72, 1.0)
		var q0 := p0 * k + f * 1.0 + Vector3(0, 0, 1.9 * (1.0 - k.z))
		var q1 := p1 * k + f
		K.fquad(g, p1 + f, q1, q0, p0 + f, Color(0.66, 0.77, 0.92), c, SNOW)
		K.ftri(g, Vector3(0, 0, 3.25), q0 - Vector3(0, 0, 0.12), q1 - Vector3(0, 0, 0.12), Color(1.0, 0.6, 0.24), Color(0.25, 0.13, 0.10), Color(0.25, 0.13, 0.10), Vector2(0.35, 0.8))

# ---------------------------------------------------------------- houses

static func bamboo_hut(g: Geo, variant: int, far: bool) -> void:
	var bam := Color(0.78, 0.62, 0.32)
	var w := 2.4
	var d := 1.8
	var fl := 1.15
	var wh := 2.2
	for x: float in ([-1.0, 1.0] if far else [-1.0, 0.0, 1.0]):
		for z: float in [-1.0, 1.0]:
			K.tube(g, [Vector3(x * w, -0.1, z * d), Vector3(x * w, fl, z * d)], [0.13, 0.12], 3 if far else 6, K.mul(bam, 0.55), K.mul(bam, 0.8))
	K.bbox(g, K.at(0, fl + 0.08, 0.25), Vector3(w * 2.0 + 0.4, 0.18, d * 2.0 + 0.9), 0.0 if far else 0.04, K.mul(bam, 0.75), K.WOOD, 0.1, true)
	var y := fl + 0.17
	var back := -d + 0.1
	var front := d - 0.55
	var n := 2 if far else 20
	planks(g, Vector3(-w + 0.15, y, front), Vector3(w - 0.15, y, front), wh, n, bam, 3 + variant)
	planks(g, Vector3(w - 0.15, y, back), Vector3(-w + 0.15, y, back), wh, 2 if far else 10, bam, 5)
	planks(g, Vector3(w - 0.15, y, front), Vector3(w - 0.15, y, back), wh, 2 if far else 9, K.mul(bam, 0.9), 8)
	planks(g, Vector3(-w + 0.15, y, back), Vector3(-w + 0.15, y, front), wh, 2 if far else 9, K.mul(bam, 0.9), 9)
	# thatch: two shaggy tiers over a hipped roof
	var seg := 4 if far else 36
	var eave := y + wh - 0.25
	var thatch := func(a: float, yy: float, j: int) -> float:
		# squircle outline so the roof covers a rectangular room
		var c := absf(cos(a))
		var s := absf(sin(a))
		var sq := 1.0 / pow(c * c * c * c + s * s * s * s, 0.25)
		return sq * (1.0 + (K.nz(cos(a) * 9.0, j * 3.0, sin(a) * 9.0 + variant) * 0.14 if j == 0 else 0.0))
	var straw := func(p: Vector3, _n: Vector3) -> Color:
		var k := K.nz(p.x * 5.0, p.y * 0.8, p.z * 5.0)
		return K.mul(Color(0.80, 0.63, 0.29), 0.62 + clampf((p.y - eave) * 0.22, 0, 0.5) + k * 0.45)
	var tmp := Geo.new()
	var prof := [[3.15, eave - 0.1], [2.5, eave + 0.5], [1.55, eave + 1.2], [0.75, eave + 1.85], [0.0, eave + 2.25]]
	if far:
		prof = [[3.2, eave], [0.0, eave + 2.2]]
	K.lathe(tmp, Vector3.ZERO, prof, seg, thatch, straw, 0.55, K.MATTE, false)
	g.add(tmp, Transform3D(Basis.from_scale(Vector3(1.05, 1.0, 0.82)), Vector3.ZERO))
	if far:
		return
	tmp = Geo.new()
	K.lathe(tmp, Vector3.ZERO, [[2.05, eave + 0.95], [1.05, eave + 1.75], [0.0, eave + 2.45]], seg, thatch, straw, 0.55, K.MATTE, false)
	g.add(tmp, Transform3D(Basis.from_scale(Vector3(1.05, 1.0, 0.82)), Vector3.ZERO))
	# under-eave disc so the roof is closed from below
	for i in 16:
		var a0 := TAU * i / 16.0
		var a1 := TAU * (i + 1) / 16.0
		var p0 := Vector3(cos(a0) * 3.0, eave - 0.05, sin(a0) * 2.3)
		var p1 := Vector3(cos(a1) * 3.0, eave - 0.05, sin(a1) * 2.3)
		K.ftri(g, Vector3(0, eave + 0.3, 0), p0, p1, Color(0.22, 0.16, 0.09), Color(0.3, 0.22, 0.12), Color(0.3, 0.22, 0.12))
	K.bbox(g, K.at(-0.6, y + 0.85, front + 0.06), Vector3(0.9, 1.7, 0.08), 0.02, Color(0.24, 0.16, 0.09))
	window(g, Vector3(1.0, y + 1.15, front + 0.07), Vector3.BACK, 0.85, 0.7, K.mul(bam, 0.6), true)
	# porch rail and ladder
	var rail := K.mul(bam, 1.05)
	for x: float in [-w, -w * 0.5, 0.1, w * 0.55, w]:
		K.beam(g, Vector3(x, y, d + 0.55), Vector3(x, y + 0.75, d + 0.55), 0.09, rail)
	K.beam(g, Vector3(-w, y + 0.75, d + 0.55), Vector3(0.1, y + 0.75, d + 0.55), 0.09, rail)
	K.beam(g, Vector3(w * 0.55, y + 0.75, d + 0.55), Vector3(w, y + 0.75, d + 0.55), 0.09, rail)
	for s: float in [0.3, 1.1]:
		K.beam(g, Vector3(s, y, d + 0.75), Vector3(s, 0.0, d + 1.55), 0.1, K.mul(bam, 0.65))
	for i in 4:
		var u := (i + 0.5) / 4.0
		K.beam(g, Vector3(0.3, y * (1.0 - u), d + 0.75 + 0.8 * u), Vector3(1.1, y * (1.0 - u), d + 0.75 + 0.8 * u), 0.08, rail)

static func yayla_house(g: Geo, variant: int, far: bool) -> void:
	var wood := [Color(0.55, 0.34, 0.19), Color(0.42, 0.27, 0.18), Color(0.64, 0.45, 0.26)][variant % 3] as Color
	var roofc := [Color(0.55, 0.26, 0.18), Color(0.34, 0.38, 0.42), Color(0.24, 0.38, 0.30)][variant % 3] as Color
	var w := 3.0
	var d := 2.4
	var y1 := 1.7
	var y2 := 4.3
	var prof := [Vector2(d + 1.1, y2 - 0.1), Vector2(0, y2 + 1.9), Vector2(-d - 0.8, y2 + 0.05)]
	if far:
		K.bbox(g, K.at(0, y1 * 0.5, 0), Vector3(w * 2.0, y1, d * 2.0), 0.0, Color(0.54, 0.52, 0.48))
		K.bbox(g, K.at(0, (y1 + y2) * 0.5, 0), Vector3(w * 2.0 + 0.2, y2 - y1, d * 2.0 + 0.2), 0.0, wood)
		roof(g, -w - 0.6, w + 0.6, prof, roofc, 1, 1, 1, 0.0)
		gable(g, -w, y2, prof, wood, -1.0)
		gable(g, w, y2, prof, wood, 1.0)
		for x: float in [-1.6, 1.6]:
			window(g, Vector3(x, 3.1, d + 0.1), Vector3.BACK, 0.9, 1.0, wood, true, true)
		return
	# rubble-stone ground floor
	var mortar := Color(0.36, 0.33, 0.29)
	K.bbox(g, K.at(0, y1 * 0.5, 0), Vector3(w * 2.0 - 0.14, y1, d * 2.0 - 0.14), 0.0, mortar)
	var i := 0
	for row in 4:
		var x := -w
		while x < w - 0.05:
			var bw := minf(0.75 + absf(K.nz(i * 2.2, row, variant)) * 0.9, w - x)
			stone(g, K.at(x + bw * 0.5, y1 / 4.0 * (row + 0.5), d - 0.04), Vector3(bw - 0.07, y1 / 4.0 - 0.06, 0.16), Color(0.62, 0.59, 0.53), i, 0.0)
			x += bw
			i += 1
		for s: float in [-1.0, 1.0]:
			for k in 3:
				stone(g, K.at(s * (w - 0.04), y1 / 4.0 * (row + 0.5), -d + d * 2.0 / 3.0 * (k + 0.5)), Vector3(0.16, y1 / 4.0 - 0.06, d * 2.0 / 3.0 - 0.08), Color(0.58, 0.55, 0.50), i + k * 7 + int(s) * 3, 0.0)
	# timber upper floor
	var dz := d + 0.1
	var dx := w + 0.1
	var h := y2 - y1
	planks(g, Vector3(-dx, y1, dz), Vector3(dx, y1, dz), h, 20, wood, 1 + variant)
	planks(g, Vector3(dx, y1, -dz), Vector3(-dx, y1, -dz), h, 10, wood, 2)
	planks(g, Vector3(dx, y1, dz), Vector3(dx, y1, -dz), h, 14, K.mul(wood, 0.9), 3)
	planks(g, Vector3(-dx, y1, -dz), Vector3(-dx, y1, dz), h, 14, K.mul(wood, 0.9), 4)
	for sx: float in [-1.0, 1.0]:
		gable(g, sx * dx, y2, [Vector2(dz, y2 + 0.1), Vector2(0, y2 + 1.95), Vector2(-dz, y2 + 0.2)], K.mul(wood, 1.05), sx)
		for sz: float in [-1.0, 1.0]:
			K.bbox(g, K.at(sx * dx, (y1 + y2) * 0.5, sz * dz), Vector3(0.22, h, 0.22), 0.04, K.mul(wood, 0.65))
		window(g, Vector3(sx * (dx + 0.04), 3.1, 0.3), Vector3.RIGHT * sx, 0.8, 0.9, Color(0.90, 0.87, 0.78), sx > 0.0)
	roof(g, -w - 0.7, w + 0.7, prof, roofc, 6, 13, 9 + variant, 0.08)
	K.tube(g, [Vector3(-w - 0.75, y2 + 1.96, 0), Vector3(w + 0.75, y2 + 1.96, 0)], [0.11, 0.11], 5, K.mul(roofc, 0.6), K.mul(roofc, 0.6))
	# windows, door and balcony along the road side
	for x: float in [-1.85, 0.0, 1.85]:
		window(g, Vector3(x, 3.2, dz + 0.04), Vector3.BACK, 0.85, 1.05, Color(0.90, 0.87, 0.78), x != 0.0 or variant == 1)
	K.bbox(g, K.at(0.4, 0.75, d + 0.07), Vector3(1.1, 1.5, 0.12), 0.03, K.mul(wood, 0.6))
	window(g, Vector3(-1.7, 0.95, d + 0.06), Vector3.BACK, 0.8, 0.65, Color(0.82, 0.80, 0.72), false)
	var bz := dz + 0.85
	K.bbox(g, K.at(0, y1 + 0.06, dz + 0.45), Vector3(w * 2.0 + 0.5, 0.16, 0.95), 0.03, K.mul(wood, 0.75), K.WOOD, 0.1, true)
	for k in 17:
		var x := -w - 0.2 + k * (w * 2.0 + 0.4) / 16.0
		var post := k % 4 == 0
		K.beam(g, Vector3(x, y1 + 0.12, bz), Vector3(x, y2 - 0.25 if post else y1 + 0.95, bz), 0.12 if post else 0.06, K.mul(wood, 1.15))
	K.beam(g, Vector3(-w - 0.25, y1 + 0.98, bz), Vector3(w + 0.25, y1 + 0.98, bz), 0.11, K.mul(wood, 1.25))
	for x: float in [-w, 0.0 - 0.8, w]:
		K.beam(g, Vector3(x, 0, bz), Vector3(x, y1, bz), 0.18, K.mul(wood, 0.7))
	# chimney
	for k in 3:
		stone(g, K.at(w * 0.55, y2 + 0.95 + k * 0.45, -0.8), Vector3(0.6, 0.44, 0.6), Color(0.60, 0.55, 0.50), k + 40, 0.07)
	K.bbox(g, K.at(w * 0.55, y2 + 2.3, -0.8), Vector3(0.78, 0.12, 0.78), 0.03, Color(0.3, 0.27, 0.26))
	# firewood stacked by the wall
	for k in 9:
		var row := 0 if k < 4 else (1 if k < 7 else 2)
		var x := w + 0.45
		var z: float = -0.9 + (k - int([0, 4, 7][row])) * 0.34 + row * 0.17
		K.tube(g, [Vector3(x - 0.3, 0.16 + row * 0.29, z), Vector3(x + 0.35, 0.16 + row * 0.29, z)], [0.16, 0.16], 6, Color(0.45, 0.31, 0.20), Color(0.45, 0.31, 0.20), K.WOOD, false)
		var cc := Vector3(x + 0.36, 0.16 + row * 0.29, z)
		for j in 6:
			var a0 := TAU * j / 6.0
			var a1 := TAU * (j + 1) / 6.0
			K.ftri(g, cc, cc + Vector3(0, cos(a0), sin(a0)) * 0.16, cc + Vector3(0, cos(a1), sin(a1)) * 0.16, Color(0.86, 0.68, 0.42), Color(0.74, 0.55, 0.32), Color(0.74, 0.55, 0.32))

static func barn(g: Geo, variant: int, far: bool) -> void:
	var red := [Color(0.62, 0.17, 0.12), Color(0.45, 0.30, 0.20), Color(0.30, 0.42, 0.46)][variant % 3] as Color
	var trim := Color(0.90, 0.87, 0.80)
	var roofc := Color(0.33, 0.31, 0.33)
	var w := 4.0
	var d := 3.2
	var wh := 3.4
	# gambrel along x (the big door is on the long side facing the road)
	var prof := [Vector2(d + 0.4, wh - 0.1), Vector2(d * 0.68, wh + 1.55), Vector2(0, wh + 2.45), Vector2(-d * 0.68, wh + 1.55), Vector2(-d - 0.4, wh - 0.1)]
	if far:
		K.bbox(g, K.at(0, wh * 0.5, 0), Vector3(w * 2.0, wh, d * 2.0), 0.0, red)
		roof(g, -w - 0.3, w + 0.3, prof, roofc, 1, 1, 1, 0.0)
		gable(g, -w, wh, prof, red, -1.0)
		gable(g, w, wh, prof, red, 1.0)
		K.fquad(g, Vector3(-1.2, 0, d + 0.05), Vector3(1.2, 0, d + 0.05), Vector3(1.2, 2.6, d + 0.05), Vector3(-1.2, 2.6, d + 0.05), trim, trim)
		return
	planks(g, Vector3(-w, 0, d), Vector3(w, 0, d), wh, 24, red, 1)
	planks(g, Vector3(w, 0, -d), Vector3(-w, 0, -d), wh, 12, red, 2)
	planks(g, Vector3(w, 0, d), Vector3(w, 0, -d), wh, 14, K.mul(red, 0.9), 3)
	planks(g, Vector3(-w, 0, -d), Vector3(-w, 0, d), wh, 14, K.mul(red, 0.9), 4)
	var gp := [Vector2(d, wh + 0.45), Vector2(d * 0.68, wh + 1.6), Vector2(0, wh + 2.5), Vector2(-d * 0.68, wh + 1.6), Vector2(-d, wh + 0.45)]
	roof(g, -w - 0.35, w + 0.35, prof, roofc, 3, 11, 21, 0.07)
	for sx: float in [-1.0, 1.0]:
		gable(g, sx * w, wh, gp, red, sx)
		for sz: float in [-1.0, 1.0]:
			K.bbox(g, K.at(sx * w, wh * 0.5, sz * d), Vector3(0.24, wh, 0.24), 0.04, trim)
		window(g, Vector3(sx * (w + 0.04), wh + 0.8, 0), Vector3.RIGHT * sx, 0.85, 0.85, trim, false)
		window(g, Vector3(sx * (w + 0.04), 1.6, 0), Vector3.RIGHT * sx, 0.9, 0.8, trim, sx < 0.0)
		# white trim following the gambrel
		for k in prof.size() - 1:
			var a: Vector2 = prof[k]
			var b: Vector2 = prof[k + 1]
			K.beam(g, Vector3(sx * (w + 0.36), a.y - 0.02, a.x), Vector3(sx * (w + 0.36), b.y - 0.02, b.x), 0.14, trim)
	K.tube(g, [Vector3(-w - 0.4, wh + 2.5, 0), Vector3(w + 0.4, wh + 2.5, 0)], [0.12, 0.12], 5, K.mul(roofc, 0.7), K.mul(roofc, 0.7))
	# double doors with cross braces
	for s: float in [-1.0, 1.0]:
		var cx := s * 0.72
		planks(g, Vector3(cx - 0.68, 0, d + 0.07), Vector3(cx + 0.68, 0, d + 0.07), 2.7, 5, K.mul(red, 0.72), 9)
		for y: float in [0.12, 2.66]:
			K.beam(g, Vector3(cx - 0.68, y, d + 0.14), Vector3(cx + 0.68, y, d + 0.14), 0.13, trim)
		for x: float in [-0.68, 0.68]:
			K.beam(g, Vector3(cx + x, 0.1, d + 0.14), Vector3(cx + x, 2.7, d + 0.14), 0.13, trim)
		K.beam(g, Vector3(cx - 0.62, 0.18, d + 0.13), Vector3(cx + 0.62, 2.6, d + 0.13), 0.1, trim)
		K.beam(g, Vector3(cx + 0.62, 0.18, d + 0.13), Vector3(cx - 0.62, 2.6, d + 0.13), 0.1, trim)
		window(g, Vector3(s * 2.75, 1.7, d + 0.05), Vector3.BACK, 0.9, 0.9, trim, false)
	K.bbox(g, K.at(0, 2.9, d + 0.12), Vector3(3.3, 0.16, 0.18), 0.03, trim)

# ---------------------------------------------------------------- windmill

static func windmill(g: Geo, variant: int, far: bool) -> void:
	var seg := 6 if far else 20
	var h := 7.2 + variant * 0.5
	var stonec := func(p: Vector3, _n: Vector3) -> Color:
		var c := Color(0.88, 0.83, 0.72) if variant != 2 else Color(0.72, 0.66, 0.56)
		var k := 1.0 + K.nz(p.x * 1.8, p.y * 2.6, p.z * 1.8) * 0.24
		return K.mul(c, k * (0.68 + 0.32 * smoothstep(0.0, 2.5, p.y)) * (1.0 - smoothstep(h - 0.9, h, p.y) * 0.18))
	var prof := [[2.55, -0.1], [2.35, 0.8], [2.14, 2.2], [1.98, 3.8], [1.85, 5.4], [1.78, h]]
	if far:
		prof = [[2.55, 0.0], [1.78, h]]
	K.lathe(g, Vector3.ZERO, prof, seg, Callable(), stonec, 0.9, K.MATTE, false)
	var capc := func(p: Vector3, _n: Vector3) -> Color:
		return K.mul(Color(0.52, 0.27, 0.18), 0.75 + (p.y - h) * 0.14 + K.nz(p.x * 6.0, p.y * 1.5, p.z * 6.0) * 0.3)
	var cap := [[1.82, h - 0.05], [2.14, h + 0.08], [1.75, h + 0.75], [0.95, h + 1.55], [0.12, h + 2.05], [0.0, h + 2.4]]
	if far:
		cap = [[2.1, h], [0.0, h + 2.2]]
	K.lathe(g, Vector3.ZERO, cap, seg, Callable(), capc, 0.5, K.MATTE, false)
	var hub := Vector3(0, h - 0.15, 2.45)
	var wood := Color(0.40, 0.27, 0.17)
	if not far:
		K.beam(g, Vector3(0, h - 0.15, 1.2), hub, 0.34, wood)
	var sails := 4
	var turn := 0.42 + variant * 0.5
	for i in sails:
		var a := turn + TAU * i / sails
		var d := Vector3(cos(a), sin(a), 0)
		var s := Vector3(-d.y, d.x, 0)
		var tip := hub + d * 5.1
		if not far:
			K.beam(g, hub, tip, 0.14, wood)
		var p0 := hub + d * (0.2 if far else 1.1) + s * 0.1
		var p1 := tip + s * 0.1
		var p2 := tip + s * 1.15
		var p3 := hub + d * 1.1 + s * 1.15
		var canvas := Color(0.95, 0.91, 0.80)
		var torn := 0.62 if i == 2 else 1.0
		if far:
			K.leaf(g, p0, p1, p2, Vector3.BACK, canvas, canvas, canvas)
			K.leaf(g, p0, p2, p3, Vector3.BACK, canvas, canvas, canvas)
			continue
		var z := Vector3(0, 0, 0.03)
		K.leaf(g, p0 - z, p0.lerp(p1, torn) - z, p3.lerp(p2, torn * 0.9) - z, Vector3.BACK, K.mul(canvas, 0.86), canvas, K.mul(canvas, 0.96))
		K.leaf(g, p0 - z, p3.lerp(p2, torn * 0.9) - z, p3 - z, Vector3.BACK, K.mul(canvas, 0.86), K.mul(canvas, 0.96), K.mul(canvas, 0.82))
		K.beam(g, p3, p2, 0.08, wood)
		K.beam(g, hub + d * 1.1 + s * 0.62, tip + s * 0.62, 0.045, wood)
		for k in 6:
			var u := k / 5.0
			K.beam(g, p0.lerp(p1, u) - s * 0.1, p3.lerp(p2, u), 0.07, wood)
	if far:
		return
	K.tube(g, [hub + Vector3(0, 0, -0.15), hub + Vector3(0, 0, 0.25), hub + Vector3(0, 0, 0.5)], [0.36, 0.3, 0.06], 10, Color(0.26, 0.2, 0.16), Color(0.5, 0.38, 0.24), K.WOOD, true)
	K.bbox(g, K.at(0, 0.95, 2.34), Vector3(1.15, 1.9, 0.3), 0.06, K.mul(wood, 0.8))
	K.bbox(g, K.at(0, 2.02, 2.36), Vector3(1.5, 0.24, 0.34), 0.05, Color(0.62, 0.57, 0.50), K.MATTE)
	window(g, Vector3(0, 3.6, 2.02), Vector3.BACK, 0.5, 0.65, wood, true)
	window(g, Vector3(cos(0.6) * 1.93, 5.0, sin(0.6) * 1.93), Vector3(cos(0.6), 0, sin(0.6)), 0.45, 0.55, wood, false)
	for i in 16:
		var a := TAU * i / 16.0
		stone(g, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 2.55, 0.16, sin(a) * 2.55)), Vector3(0.45, 0.34, 0.85), Color(0.62, 0.57, 0.50), i, 0.0)

# ---------------------------------------------------------------- stone bridge

static func stone_bridge(g: Geo, variant: int, far: bool) -> void:
	var half := 7.0
	var span := 4.2 + variant * 0.3
	var rise := 3.0
	var wz := 1.5
	var deck := func(x: float) -> float:
		var u := x / half
		return 1.0 + (rise + 0.1) * pow(maxf(1.0 - u * u, 0.0), 1.1) + (variant % 2) * 0.2 * (1.0 - absf(u))
	var soffit := func(x: float) -> float:
		var u := x / span
		return (rise - 0.1) * sqrt(maxf(1.0 - u * u, 0.0)) if absf(u) < 1.0 else 0.0
	var xs := []
	var n := 8 if far else 30
	for i in n + 1:
		xs.append(-half + 2.0 * half * i / n)
	var base := Color(0.62, 0.57, 0.48)
	for i in n:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		var a0: float = soffit.call(x0)
		var a1: float = soffit.call(x1)
		var t0: float = deck.call(x0)
		var t1: float = deck.call(x1)
		var k := 0.84 + absf(K.nz(i * 2.3, variant, 1.0)) * 0.5
		var c := K.mul(base, k)
		for s: float in [-1.0, 1.0]:
			var z := s * wz
			# two courses of spandrel masonry
			var m0 := lerpf(a0, t0, 0.52)
			var m1 := lerpf(a1, t1, 0.52)
			var rows := [[a0, a1, m0, m1, K.mul(c, 0.8)], [m0, m1, t0, t1, K.mul(c, 1.05 if i % 2 == 0 else 0.92)]]
			if far:
				rows = [[a0, a1, t0, t1, c]]
			for r: Array in rows:
				var p0 := Vector3(x0, r[0], z)
				var p1 := Vector3(x1, r[1], z)
				var p2 := Vector3(x1, r[3], z)
				var p3 := Vector3(x0, r[2], z)
				if s > 0.0:
					K.fquad(g, p0, p1, p2, p3, K.mul(r[4], 0.85), r[4])
				else:
					K.fquad(g, p1, p0, p3, p2, K.mul(r[4], 0.85), r[4])
		K.fquad(g, Vector3(x0, t0, wz), Vector3(x1, t1, wz), Vector3(x1, t1, -wz), Vector3(x0, t0, -wz), K.mul(c, 0.75), K.mul(c, 0.8))
		if a0 > 0.0 or a1 > 0.0:
			K.fquad(g, Vector3(x0, a0, -wz), Vector3(x1, a1, -wz), Vector3(x1, a1, wz), Vector3(x0, a0, wz), K.mul(c, 0.4), K.mul(c, 0.55))
	if far:
		return
	# arch ring voussoirs, parapets and river stones
	var nv := 17
	for i in nv:
		var a := PI * (i + 0.5) / nv
		var x := -cos(a) * (span + 0.14)
		var y := sin(a) * (rise + 0.04)
		var ang := atan2(cos(a) * (rise), sin(a) * span)
		for s: float in [-1.0, 1.0]:
			stone(g, Transform3D(Basis(Vector3.BACK, ang), Vector3(x, y, s * (wz + 0.03))), Vector3(PI * (span + rise) * 0.5 / nv - 0.04, 0.55, 0.16), Color(0.74, 0.68, 0.56), i * 3 + int(s), 0.0)
	for i in 14:
		var x0 := -half + i * half / 7.0
		var x1 := x0 + half / 7.0
		var y0: float = deck.call(x0)
		var y1: float = deck.call(x1)
		var ang := atan2(y1 - y0, x1 - x0)
		for s: float in [-1.0, 1.0]:
			stone(g, Transform3D(Basis(Vector3.BACK, ang), Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 0.28, s * (wz - 0.12))), Vector3(sqrt((x1 - x0) * (x1 - x0) + (y1 - y0) * (y1 - y0)) - 0.03, 0.55, 0.32), Color(0.68, 0.63, 0.53), 50 + i * 2 + int(s), 0.0)
	var col := Rocks.paint(Color(0.52, 0.50, 0.44), 0.0, 1.2, {"top": Color(0.40, 0.47, 0.25)})
	for i in 8:
		var s := -1.0 if i < 4 else 1.0
		var j := i % 4
		K.rock(g, Vector3(s * (span + 0.7 + j * 0.8), 0.2, (1.7 + (j % 2) * 0.6) * (1.0 if j < 2 else -1.0)), Vector3(0.7, 0.55, 0.6), 60 + i, 1 if j == 0 else 0, col, 4, 0.25, 0.3)

# ---------------------------------------------------------------- ruins

const MARBLE := Color(0.90, 0.84, 0.70)

static func _marble(y0: float, h: float) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		var k := K.nz(p.x * 1.6, p.y * 0.9, p.z * 1.6)
		var c := MARBLE.lerp(Color(0.72, 0.58, 0.42), smoothstep(0.05, 0.5, k))
		return K.mul(c, 0.72 + 0.28 * clampf((p.y - y0) / h, 0, 1) + n.y * 0.06 + K.nz(p.x * 7.0, p.y * 7.0, p.z * 7.0) * 0.1)

## Fluted column shaft built of drums; broken columns end in a jagged top.
static func column(g: Geo, base: Vector3, r: float, h: float, broken: bool, seed_: int, far: bool) -> void:
	var seg := 6 if far else 12
	var flute := func(a: float, _y: float, _j: int) -> float:
		return 1.0 if far or int(round(a / TAU * seg)) % 2 == 0 else 0.86
	var drums := 1 if far else maxi(1, int(h / 1.3))
	for k in drums:
		var y0 := h * k / drums
		var y1 := h * (k + 1) / drums - (0.0 if far else 0.035)
		var rr := r * (1.0 - 0.14 * k / maxf(drums, 1))
		var off := Vector3(K.nz(k * 2.0, seed_, 0), 0, K.nz(k * 2.0, seed_, 5.0)) * r * 0.12
		var last := k == drums - 1
		var p := PackedVector3Array()
		var idx := PackedInt32Array()
		for j in 2:
			for i in seg:
				var a := TAU * i / seg
				var q: float = flute.call(a, 0.0, 0)
				var y := y0 if j == 0 else y1
				if j == 1 and broken and last:
					y += K.nz(i * 0.45, seed_ * 1.7, 2.0) * r * 1.8
				p.push_back(base + off + Vector3(cos(a) * rr * q, y, sin(a) * rr * q))
		p.push_back(base + off + Vector3(0, y1 + (r * 0.3 if broken and last else 0.0), 0))
		for i in seg:
			var j := (i + 1) % seg
			idx.append_array(PackedInt32Array([i, i + seg, j + seg, i, j + seg, j, i + seg, seg * 2, j + seg]))
		K.emit(g, p, idx, _marble(base.y, maxf(h, 4.0)), 0.25)
	K.bbox(g, Transform3D(Basis(Vector3.UP, seed_), base + Vector3(0, 0.12, 0)), Vector3(r * 2.7, 0.26, r * 2.7), 0.0 if far else 0.05, K.mul(MARBLE, 0.85), K.MATTE)
	if not broken:
		K.lathe(g, base + Vector3(0, h - 0.04, 0), [[r * 0.9, 0.0], [r * 1.25, r * 0.55]], 4 if far else 12, Callable(), _marble(base.y, h), 0.5, K.MATTE, false)
		K.bbox(g, Transform3D(Basis.IDENTITY, base + Vector3(0, h + r * 0.75, 0)), Vector3(r * 2.8, r * 0.55, r * 2.8), 0.0 if far else 0.06, MARBLE, K.MATTE, 0.15, true)
		if not far:
			for s: float in [-1.0, 1.0]:
				K.tube(g, [base + Vector3(s * r * 1.15, h + r * 0.35, -r * 1.3), base + Vector3(s * r * 1.15, h + r * 0.35, r * 1.3)], [r * 0.3, r * 0.3], 8, K.mul(MARBLE, 0.8), MARBLE, K.MATTE, true)

static func ruin_column(g: Geo, variant: int, far: bool) -> void:
	var cols := [[-1.6, 0.0, 6.0, false], [1.3, -0.2, 6.0 if variant == 0 else 3.4, variant != 0], [3.6, 0.3, 1.9, true]]
	if variant == 2:
		cols = [[-1.4, 0.0, 4.4, true], [1.2, 0.0, 6.2, false]]
	if far:
		for c: Array in cols:
			var hh: float = c[2]
			K.lathe(g, Vector3(c[0], 0.3, c[1]), [[0.45, 0.0], [0.39, hh]], 4, Callable(), _marble(0.3, 6.0), 0.3, K.MATTE, false)
			K.bbox(g, K.at(c[0], 0.45 + hh, c[1]), Vector3(1.2, 0.35, 1.2), 0.0, MARBLE, K.MATTE)
		K.bbox(g, K.at(0.6, 0.1, 0), Vector3(7.6, 0.45, 2.0), 0.0, K.mul(MARBLE, 0.72), K.MATTE)
		if variant == 0:
			K.bbox(g, K.at(-0.15, 7.1, -0.1), Vector3(4.2, 0.62, 0.95), 0.0, MARBLE, K.MATTE)
		return
	for i in cols.size():
		var c: Array = cols[i]
		column(g, Vector3(c[0], 0.3, c[1]), 0.45, c[2], c[3], variant * 10 + i, far)
	K.bbox(g, K.at(0.6, 0.1, 0), Vector3(7.6, 0.45, 2.0), 0.0 if far else 0.08, K.mul(MARBLE, 0.72), K.MATTE)
	if variant == 0:
		# architrave still bridging the two standing columns
		stone(g, K.at(-0.15, 7.1, -0.1), Vector3(4.2, 0.62, 0.95), MARBLE, 4)
	if far:
		return
	for i in 3:
		var at := Vector3(-3.0 + i * 1.5 + K.nz(i, variant, 0), 0.35, 1.7 + K.nz(i * 3.0, variant, 1.0) * 0.6)
		var dirv := Vector3(cos(i * 1.4 + variant), 0, sin(i * 1.4 + variant)) * 0.45
		if i < 2:
			# fallen drums lying on their sides
			var pts := [at - dirv, at + dirv]
			K.tube(g, pts, [0.4, 0.4], 14, K.mul(MARBLE, 0.8), MARBLE, K.MATTE)
			for s: float in [-1.0, 1.0]:
				var c := at + dirv * s
				var ax := dirv.normalized()
				var u := Vector3.UP
				var v := ax.cross(u)
				for k in 14:
					var a0 := TAU * k / 14.0 * s
					var a1 := TAU * (k + 1) / 14.0 * s
					K.ftri(g, c, c + (v * cos(a0) + u * sin(a0)) * 0.4, c + (v * cos(a1) + u * sin(a1)) * 0.4, MARBLE, K.mul(MARBLE, 0.8), K.mul(MARBLE, 0.8))
		else:
			stone(g, Transform3D(Basis(Vector3(0.3, 1, 0.2).normalized(), 0.8), at), Vector3(1.0, 0.45, 0.7), MARBLE, 8)

static func ruin_wall(g: Geo, variant: int, far: bool) -> void:
	var tan_c := Color(0.82, 0.71, 0.53)
	if far:
		var hs := [2.6, 3.4, 1.8, 2.8, 1.0]
		for i in 5:
			var h: float = hs[(i + variant * 2) % 5]
			K.bbox(g, K.at(-3.2 + i * 1.6, h * 0.5, 0), Vector3(1.6, h, 0.8), 0.0, K.mul(tan_c, 0.9 + 0.06 * i), K.MATTE)
		return
	var rn := K.rng("ruinwall", variant)
	var rows := 7
	var bh := 0.52
	var x := -4.0
	var k := 0
	var heights := []
	for i in 10:
		var u := i / 9.0
		heights.append(clampi(int(2.0 + absf(K.nz(u * 4.0 + variant * 7.0, 0.5, 0)) * 9.0 + (1.0 - u if variant != 1 else u) * 3.0), 1, rows))
	for row in rows:
		x = -4.0 - (row % 2) * 0.4
		while x < 4.0:
			var w := rn.randf_range(0.8, 1.45)
			var col_i := clampi(int((x + w * 0.5 + 4.0) / 8.0 * 10.0), 0, 9)
			var win := variant == 2 and row >= 2 and row <= 3 and absf(x + w * 0.5) < 0.8
			if row < heights[col_i] and not win:
				stone(g, Transform3D(Basis(Vector3.UP, rn.randf_range(-0.04, 0.04)), Vector3(x + w * 0.5, bh * (row + 0.5) - 0.04, rn.randf_range(-0.05, 0.05))),
					Vector3(w - 0.045, bh - 0.035, 0.75), tan_c, k, 0.07 if row >= int(heights[col_i]) - 1 and k % 2 == 0 else 0.0)
			x += w
			k += 1
	if variant == 2:
		stone(g, K.at(0, bh * 4.3, 0), Vector3(2.4, 0.4, 0.85), K.mul(tan_c, 1.08), 3)
	for i in 6:
		var s := rn.randf_range(0.2, 0.5)
		stone(g, Transform3D(Basis(Vector3(rn.randf(), 1, rn.randf()).normalized(), rn.randf() * 3.0), Vector3(rn.randf_range(-3.6, 3.6), s * 0.3, rn.randf_range(0.7, 1.5))), Vector3(s * 1.5, s, s * 1.1), tan_c, 80 + i, 0.05)
	var moss := func(_p: Vector3, n: Vector3) -> Color:
		return K.mul(Color(0.34, 0.45, 0.19), 0.8 + n.y * 0.35)
	for i in 2:
		K.rock(g, Vector3(-2.0 + i * 3.5 + rn.randf(), 0.08, 0.5), Vector3(0.55, 0.3, 0.3), 90 + i, 0, moss, 0, 0.45, 1.0, -0.4)

static func ruin_theatre(g: Geo, variant: int, far: bool) -> void:
	var seg := 6 if far else 24
	var tiers := 2 if far else 7
	var r0 := 5.0
	var depth := 1.05 if not far else 3.67
	var rise := 0.62 if not far else 2.17
	var rn := K.rng("theatre", variant)
	var stonec := Color(0.86, 0.78, 0.62)
	# cavea: concentric stone steps opening toward the road (+z)
	var at := func(a: float, r: float, y: float) -> Vector3:
		return Vector3(cos(a) * r, y, -sin(a) * r)
	for i in seg:
		var a0 := PI * i / seg
		var a1 := PI * (i + 1) / seg
		var ruined := 0
		if not far and (i < 3 or i > seg - 4):
			ruined = rn.randi_range(0, 3)
		elif not far and rn.randf() < 0.14:
			ruined = 1
		var aisle := i % 6 == 3
		for t in tiers - ruined:
			var ra := r0 + t * depth
			var rb := ra + depth
			var y := rise * (t + 1)
			var k := 0.82 + absf(K.nz(i * 2.7, t * 3.3, variant)) * 0.55
			var c := K.mul(stonec, k * (0.82 if aisle else 1.0))
			K.fquad(g, at.call(a1, ra, y), at.call(a0, ra, y), at.call(a0, rb, y), at.call(a1, rb, y), c, K.mul(c, 0.96))
			K.fquad(g, at.call(a1, ra, y - rise), at.call(a0, ra, y - rise), at.call(a0, ra, y), at.call(a1, ra, y), K.mul(c, 0.5), K.mul(c, 0.76))
		var top := tiers - ruined
		var rr := r0 + top * depth
		# outer back wall
		var h := rise * top
		K.fquad(g, at.call(a0, rr, 0.0), at.call(a1, rr, 0.0), at.call(a1, rr, h), at.call(a0, rr, h), K.mul(stonec, 0.55), K.mul(stonec, 0.82))
	# end walls
	for s in 2:
		var a := 0.0 if s == 0 else PI
		for t in tiers - (0 if far else 1):
			var ra := r0 + t * depth
			var p0: Vector3 = at.call(a, ra, 0.0)
			var p1: Vector3 = at.call(a, ra + depth, 0.0)
			var up := Vector3(0, rise * (t + 1), 0)
			var c := K.mul(stonec, 0.7 + 0.05 * t)
			if s == 0:
				K.fquad(g, p0, p1, p1 + up, p0 + up, K.mul(c, 0.8), c)
			else:
				K.fquad(g, p1, p0, p0 + up, p1 + up, K.mul(c, 0.8), c)
	# stage with its broken colonnade
	K.bbox(g, K.at(0, 0.3, 2.3), Vector3(11.0, 0.62, 2.2), 0.0 if far else 0.08, K.mul(stonec, 0.85), K.MATTE)
	if far:
		return
	var hs := [3.6, 3.6, 1.6, 0.9, 3.0, 3.6]
	for i in 6:
		if far and i % 2 != 0:
			continue
		var h: float = hs[(i + variant) % 6]
		if far:
			K.bbox(g, K.at(-4.6 + i * 1.84, 0.6 + h * 0.5, 2.7), Vector3(0.6, h, 0.6), 0.0, MARBLE, K.MATTE)
		else:
			column(g, Vector3(-4.6 + i * 1.84, 0.6, 2.7), 0.24, h, h < 3.5, 30 + i + variant, true)
	if not far:
		stone(g, K.at(-3.7, 4.8, 2.7), Vector3(2.4, 0.4, 0.62), MARBLE, 6)
		for i in 9:
			var s := rn.randf_range(0.25, 0.6)
			var a := rn.randf_range(0.0, PI)
			var r := rn.randf_range(1.0, 4.4)
			stone(g, Transform3D(Basis(Vector3(rn.randf(), 1, rn.randf()).normalized(), rn.randf() * 3.0), Vector3(cos(a) * r, s * 0.3, -sin(a) * r)), Vector3(s * 1.6, s, s), stonec, 110 + i, 0.05)
