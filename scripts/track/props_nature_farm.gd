extends RefCounted
## Countryside props, sheep, hot-air balloon and waterfall.

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_nature_kit.gd")
const Rocks := preload("res://scripts/track/props_nature_rocks.gd")
const Built := preload("res://scripts/track/props_nature_built.gd")
const LEAFY := Vector2(0.04, 0.9)

static func fence(g: Geo, variant: int, far: bool) -> void:
	var wood := [Color(0.55, 0.41, 0.27), Color(0.48, 0.38, 0.30), Color(0.88, 0.86, 0.80)][variant % 3] as Color
	var rn := K.rng("fence", variant)
	if far:
		for x: float in [-3.0, 0.0, 3.0]:
			K.beam(g, Vector3(x, 0, 0), Vector3(x, 1.2, 0), 0.18, wood)
		for y: float in [0.55, 0.95]:
			K.fquad(g, Vector3(-3, y - 0.07, 0), Vector3(3, y - 0.07, 0), Vector3(3, y + 0.07, 0), Vector3(-3, y + 0.07, 0), wood, wood)
			K.fquad(g, Vector3(3, y - 0.07, 0), Vector3(-3, y - 0.07, 0), Vector3(-3, y + 0.07, 0), Vector3(3, y + 0.07, 0), wood, wood)
		return
	for i in 4:
		var x := -3.0 + i * 2.0
		var top := Vector3(x + rn.randf_range(-0.05, 0.05), 1.22 + rn.randf_range(-0.08, 0.08), rn.randf_range(-0.04, 0.04))
		K.tube(g, [Vector3(x, -0.1, 0), top], [0.1, 0.085], 7, K.mul(wood, 0.65), wood, K.WOOD, true)
	for i in 3:
		var x := -3.0 + i * 2.0
		for y: float in [0.5, 0.95]:
			var a := Vector3(x - 0.08, y + rn.randf_range(-0.06, 0.06), 0.09)
			var b := Vector3(x + 2.08, y + rn.randf_range(-0.06, 0.06), 0.09)
			K.beam(g, a, b, 0.11, K.mul(wood, rn.randf_range(0.9, 1.15)), K.WOOD, 0.025)
	var blade := Color(0.38, 0.55, 0.2)
	for i in 26:
		var p := Vector3(-3.0 + rn.randf() * 6.0, 0, rn.randf_range(-0.25, 0.25))
		K.leaf(g, p + Vector3(-0.1, 0, 0), p + Vector3(0.1, 0, 0), p + Vector3(rn.randf_range(-0.15, 0.15), rn.randf_range(0.2, 0.42), rn.randf_range(-0.1, 0.1)), Vector3.UP,
			K.mul(blade, 0.7), K.mul(blade, 0.7), K.mul(blade, 1.35), LEAFY)

# ---------------------------------------------------------------- hay

static func _round_bale(g: Geo, xf: Transform3D, r: float, w: float, far: bool, seed_: int) -> void:
	var seg := 6 if far else 12
	var straw := Color(0.88, 0.70, 0.29)
	var at := func(a: float, rr: float, x: float) -> Vector3:
		return xf * Vector3(x, sin(a) * rr, cos(a) * rr)
	var nrm := func(a: float) -> Vector3:
		return xf.basis * Vector3(0, sin(a), cos(a))
	var shade := func(a: float) -> float:
		return 0.70 + 0.34 * clampf(sin(a) * 0.7 + 0.55, 0, 1) + K.nz(a * 6.0, seed_, 0) * 0.2
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var c0 := K.mul(straw, shade.call(a0))
		var c1 := K.mul(straw, shade.call(a1))
		var xs := [-w * 0.5, -w * 0.4, w * 0.4, w * 0.5]
		var rs := [r * 0.94, r, r, r * 0.94]
		if far:
			xs = [-w * 0.5, w * 0.5]
			rs = [r, r]
		for k in xs.size() - 1:
			var cc0: Color = c0 if k == 1 else K.mul(c0, 0.9)
			var cc1: Color = c1 if k == 1 else K.mul(c1, 0.9)
			var p0: Vector3 = at.call(a0, rs[k], xs[k])
			var p1: Vector3 = at.call(a1, rs[k], xs[k])
			var q0: Vector3 = at.call(a0, rs[k + 1], xs[k + 1])
			var q1: Vector3 = at.call(a1, rs[k + 1], xs[k + 1])
			K.stri(g, p0, q0, q1, nrm.call(a0), nrm.call(a0), nrm.call(a1), cc0, cc0, cc1)
			K.stri(g, p0, q1, p1, nrm.call(a0), nrm.call(a1), nrm.call(a1), cc0, cc1, cc1)
		for s: float in [-1.0, 1.0]:
			# spiral rings on the cut faces
			var radii := [r * 0.94, r * 0.66, r * 0.36, 0.0] if not far else [r, 0.0]
			for k in radii.size() - 1:
				var col := K.mul(straw, (1.12 if k % 2 == 0 else 0.78) * (0.85 + 0.15 * sin(a0)))
				var p0: Vector3 = at.call(a0, radii[k], s * w * 0.5)
				var p1: Vector3 = at.call(a1, radii[k], s * w * 0.5)
				var q0: Vector3 = at.call(a0, radii[k + 1], s * (w * 0.5 + 0.015 * k))
				var q1: Vector3 = at.call(a1, radii[k + 1], s * (w * 0.5 + 0.015 * k))
				if s > 0.0:
					K.ftri(g, p1, p0, q0, col, col, col)
					if radii[k + 1] > 0.0:
						K.ftri(g, p1, q0, q1, col, col, col)
				else:
					K.ftri(g, p0, p1, q1, col, col, col)
					if radii[k + 1] > 0.0:
						K.ftri(g, p0, q1, q0, col, col, col)
	if not far:
		for x: float in [-w * 0.22, w * 0.22]:
			for i in seg:
				var a0 := TAU * i / seg
				var a1 := TAU * (i + 1) / seg
				var tw := Color(0.55, 0.36, 0.16)
				K.stri(g, at.call(a0, r + 0.012, x - 0.03), at.call(a0, r + 0.012, x + 0.03), at.call(a1, r + 0.012, x + 0.03), nrm.call(a0), nrm.call(a0), nrm.call(a1), tw, tw, tw)
				K.stri(g, at.call(a0, r + 0.012, x - 0.03), at.call(a1, r + 0.012, x + 0.03), at.call(a1, r + 0.012, x - 0.03), nrm.call(a0), nrm.call(a1), nrm.call(a1), tw, tw, tw)

static func hay_bale(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("hay", variant)
	if variant == 2:
		# stacked rectangular bales
		var spots := [[-0.66, 0.0, 0.0], [0.66, 0.0, 0.05], [0.0, 0.66, -0.03], [1.75, 0.0, 0.45]]
		for i in spots.size():
			var q: Array = spots[i]
			var xf := K.at(q[0], q[1] + 0.33, q[2], (i - 1) * 0.07)
			K.bbox(g, xf, Vector3(1.28, 0.66, 0.8), 0.0 if far else 0.1, K.mul(Color(0.86, 0.69, 0.30), 0.92 + 0.07 * i), K.MATTE, 0.25)
			if not far:
				for x: float in [-0.3, 0.3]:
					K.bbox(g, xf * Transform3D(Basis.IDENTITY, Vector3(x, 0, 0)), Vector3(0.06, 0.675, 0.815), 0.1, Color(0.52, 0.33, 0.15), K.MATTE)
	else:
		var r := 0.78
		_round_bale(g, K.at(-0.7, r - 0.05, 0.0, 0.35 + variant), r, 1.15, far, 3)
		_round_bale(g, K.at(0.95, r - 0.05, -0.55, -0.5), r, 1.15, far, 4)
		if variant == 1:
			_round_bale(g, K.at(0.1, r + 1.2, -0.25, 0.1), r, 1.15, far, 5)
	if not far:
		var straw := Color(0.90, 0.74, 0.33)
		for i in 20:
			var p := Vector3(rn.randf_range(-1.9, 1.9), 0.02 + rn.randf() * 0.04, rn.randf_range(-1.0, 1.3))
			var a := rn.randf() * TAU
			var dv := Vector3(cos(a), 0, sin(a))
			K.leaf(g, p, p + dv * 0.34, p + Vector3(-dv.z, 0.02, dv.x) * 0.05, Vector3.UP, straw, K.mul(straw, 0.85), straw)

# ---------------------------------------------------------------- sunflowers

static func sunflowers(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("sunflower", variant)
	var soil := Color(0.38, 0.27, 0.16)
	var leafc := Color(0.27, 0.47, 0.15)
	if far:
		# rows as green walls topped with a yellow band
		for r in 4:
			var z := -3.0 + r * 2.0
			K.leaf(g, Vector3(-4.5, 0, z), Vector3(4.5, 0, z), Vector3(4.5, 1.35, z), Vector3.UP, K.mul(leafc, 0.6), K.mul(leafc, 0.6), leafc)
			K.leaf(g, Vector3(-4.5, 0, z), Vector3(4.5, 1.35, z), Vector3(-4.5, 1.35, z), Vector3.UP, K.mul(leafc, 0.6), leafc, leafc)
			for i in 4:
				var x := -3.6 + i * 2.4 + (r % 2) * 0.5
				K.leaf(g, Vector3(x - 1.0, 1.35, z + 0.05), Vector3(x + 1.0, 1.35, z + 0.05), Vector3(x, 1.85, z + 0.05), Vector3.UP, Color(0.90, 0.62, 0.05), Color(0.90, 0.62, 0.05), Color(1.0, 0.85, 0.15))
		return
	K.fquad(g, Vector3(-4.7, 0.02, 3.8), Vector3(4.7, 0.02, 3.8), Vector3(4.7, 0.02, -3.8), Vector3(-4.7, 0.02, -3.8), soil, K.mul(soil, 0.85))
	for row in 6:
		var z := 3.0 - row * 1.2
		for i in 7:
			var x := -4.1 + i * 1.33 + (row % 2) * 0.35 + rn.randf_range(-0.18, 0.18)
			var h := rn.randf_range(1.25, 1.75)
			var base := Vector3(x, 0, z + rn.randf_range(-0.2, 0.2))
			var head := base + Vector3(rn.randf_range(-0.1, 0.1), h, 0.1)
			var stem := Color(0.36, 0.52, 0.17)
			K.leaf(g, base + Vector3(-0.045, 0, 0), base + Vector3(0.045, 0, 0), head, Vector3(0, 0.6, 0.8), K.mul(stem, 0.6), K.mul(stem, 0.6), stem, LEAFY)
			# two broad heart-shaped leaves
			var front := row < 2
			for k in (2 if front else 1):
				var s := 1.0 if (k + i) % 2 == 0 else -1.0
				var p := base.lerp(head, 0.34 + k * 0.28)
				var tip := p + Vector3(s * 0.46, -0.1, rn.randf_range(-0.15, 0.3))
				var c := K.mul(leafc, rn.randf_range(0.8, 1.25))
				K.leaf(g, p, p.lerp(tip, 0.55) + Vector3(0, 0.12, -0.17), tip, Vector3.UP, K.mul(c, 0.75), c, K.mul(c, 1.15), LEAFY)
				K.leaf(g, p, tip, p.lerp(tip, 0.55) + Vector3(0, -0.02, 0.19), Vector3.UP, K.mul(c, 0.75), K.mul(c, 1.15), c, LEAFY)
			# head turned to the road: petals + seed disc
			var face := Vector3(rn.randf_range(-0.25, 0.25), 0.35, 1.0).normalized()
			var u := face.cross(Vector3.RIGHT).normalized()
			var v := face.cross(u)
			var r := rn.randf_range(0.27, 0.36)
			var petals := 7 if front else 5
			for k in petals:
				var a := TAU * k / petals
				var mid := head + (u * cos(a) + v * sin(a)) * r * 1.0
				var l := head + (u * cos(a - TAU / petals * 0.62) + v * sin(a - TAU / petals * 0.62)) * r * 0.5
				var rr := head + (u * cos(a + TAU / petals * 0.62) + v * sin(a + TAU / petals * 0.62)) * r * 0.5
				var yc := Color(1.0, 0.82, 0.08) if k % 2 == 0 else Color(0.98, 0.68, 0.04)
				K.ftri(g, l, mid + face * 0.02, rr, yc, K.mul(yc, 1.05), yc, LEAFY)
			var disc := head + face * 0.04
			for k in 5:
				var a0 := TAU * k / 5.0
				var a1 := TAU * (k + 1) / 5.0
				K.ftri(g, disc + face * 0.05, disc + (u * cos(a0) + v * sin(a0)) * r * 0.52, disc + (u * cos(a1) + v * sin(a1)) * r * 0.52,
					Color(0.45, 0.27, 0.08), Color(0.24, 0.13, 0.05), Color(0.24, 0.13, 0.05))
			if front:
				for k in 4:
					var a0 := TAU * k / 4.0 + 0.4
					var a1 := a0 + TAU / 4.0
					K.ftri(g, head - face * 0.08, head + (u * cos(a1) + v * sin(a1)) * r * 0.6, head + (u * cos(a0) + v * sin(a0)) * r * 0.6,
						K.mul(leafc, 0.7), leafc, leafc)

# ---------------------------------------------------------------- tractor

static func _wheel(g: Geo, c: Vector3, r: float, w: float, rim: Color, far: bool) -> void:
	var seg := 10 if r > 0.7 else 8
	var rubber := Color(0.09, 0.09, 0.10)
	var at := func(a: float, rr: float, x: float) -> Vector3:
		return c + Vector3(x, sin(a) * rr, cos(a) * rr)
	var side := signf(c.x)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var k := 1.0 if i % 2 == 0 or far else 0.9
		var tread := K.mul(rubber, 1.0 if i % 2 == 0 else 1.7)
		K.fquad(g, at.call(a0, r * k, -w * 0.5), at.call(a0, r * k, w * 0.5), at.call(a1, r * k, w * 0.5), at.call(a1, r * k, -w * 0.5), tread, tread)
		var prof := [[r * k, w * 0.5], [r * 0.58, w * 0.6], [r * 0.44, w * 0.2], [0.0, w * 0.48]]
		var cols := [rubber, K.mul(rim, 0.7), rim]
		var ic := c + Vector3(-side * w * 0.5, 0, 0)
		if side > 0.0:
			K.ftri(g, ic, at.call(a0, r * k, -w * 0.5), at.call(a1, r * k, -w * 0.5), rubber, rubber, rubber)
		else:
			K.ftri(g, ic, at.call(a1, r * k, w * 0.5), at.call(a0, r * k, w * 0.5), rubber, rubber, rubber)
		for s: float in [side]:
			for j in prof.size() - 1:
				var p0: Vector3 = at.call(a0, prof[j][0], s * prof[j][1])
				var p1: Vector3 = at.call(a1, prof[j][0], s * prof[j][1])
				var q0: Vector3 = at.call(a0, prof[j + 1][0], s * prof[j + 1][1])
				var q1: Vector3 = at.call(a1, prof[j + 1][0], s * prof[j + 1][1])
				var col: Color = cols[j]
				if s > 0.0:
					K.ftri(g, p0, p1, q1, col, col, col)
					if prof[j + 1][0] > 0.0:
						K.ftri(g, p0, q1, q0, col, col, col)
				else:
					K.ftri(g, p1, p0, q0, col, col, col)
					if prof[j + 1][0] > 0.0:
						K.ftri(g, p1, q0, q1, col, col, col)

static func tractor(g: Geo, variant: int, far: bool) -> void:
	var paint := [Color(0.80, 0.16, 0.10), Color(0.14, 0.46, 0.22), Color(0.14, 0.36, 0.72)][variant % 3] as Color
	var metal := Color(0.20, 0.21, 0.23)
	var rim := Color(0.95, 0.80, 0.24)
	var e := Vector2(0, 0.38)
	var b := 0.0 if far else 1.0
	# built nose to +z (faces the road)
	if far:
		for s: float in [-1.0, 1.0]:
			K.bbox(g, K.at(s * 0.98, 0.95, -0.85), Vector3(0.46, 1.8, 1.8), 0.0, Color(0.1, 0.1, 0.11), K.MATTE)
			K.bbox(g, K.at(s * 0.80, 0.52, 1.35), Vector3(0.28, 1.0, 1.0), 0.0, Color(0.1, 0.1, 0.11), K.MATTE)
		K.bbox(g, K.at(0, 1.2, 0.6), Vector3(0.82, 0.9, 2.3), 0.0, paint, e)
		K.bbox(g, K.at(0, 1.95, -0.55), Vector3(1.15, 1.45, 1.25), 0.0, Color(0.45, 0.60, 0.72), Vector2(0, 0.15))
		K.bbox(g, K.at(0, 2.75, -0.55), Vector3(1.35, 0.16, 1.5), 0.0, paint, e)
		return
	for s: float in [-1.0, 1.0]:
		_wheel(g, Vector3(s * 0.98, 0.95, -0.85), 0.95, 0.46, rim, far)
		_wheel(g, Vector3(s * 0.80, 0.52, 1.35), 0.52, 0.28, rim, far)
	K.bbox(g, K.at(0, 0.82, 0.25), Vector3(0.7, 0.5, 2.6), 0.08 * b, metal, K.WOOD)
	K.bbox(g, K.at(0, 1.35, 0.98), Vector3(0.82, 0.66, 1.55), 0.2 * b, paint, e, 0.3)
	for s: float in [-1.0, 1.0]:
		# curved rear mudguards
		var pts := []
		var n := 4
		for i in n + 1:
			var a := lerpf(0.2, PI - 0.45, float(i) / n)
			pts.append(Vector2(-0.85 - cos(a) * 1.08, 0.95 + sin(a) * 1.08))
		for i in n:
			var a: Vector2 = pts[i]
			var c: Vector2 = pts[i + 1]
			var x0 := s * 0.68
			var x1 := s * 1.22
			var p := [Vector3(x0, a.y, a.x), Vector3(x1, a.y, a.x), Vector3(x1, c.y, c.x), Vector3(x0, c.y, c.x)]
			var col := K.mul(paint, 0.9 + 0.16 * sin(PI * float(i) / n))
			K.leaf(g, p[0], p[1], p[2], Vector3(0, a.y - 0.95, a.x + 0.85).normalized(), col, col, col, e)
			K.leaf(g, p[0], p[2], p[3], Vector3(0, c.y - 0.95, c.x + 0.85).normalized(), col, col, col, e)
	K.bbox(g, K.at(0, 1.12, -0.55), Vector3(1.15, 0.2, 1.3), 0.05 * b, K.mul(paint, 0.75), e)
	# cab frame, glass and roof
	var glass := Color(0.45, 0.60, 0.72)
	for sx: float in [-0.56, 0.56]:
		for sz: float in [-1.16, 0.06]:
			K.beam(g, Vector3(sx, 1.2, sz), Vector3(sx * 0.94, 2.68, sz * 0.98 - 0.01), 0.08, metal, K.WOOD, 0.02)
	K.bbox(g, K.at(0, 2.75, -0.55), Vector3(1.38, 0.18, 1.52), 0.07, paint, e, 0.1, true)
	K.fquad(g, Vector3(-0.52, 1.75, 0.07), Vector3(0.52, 1.75, 0.07), Vector3(0.50, 2.62, 0.05), Vector3(-0.50, 2.62, 0.05), K.mul(glass, 0.75), K.mul(glass, 1.25), Vector2(0, 0.1))
	# seat, wheel and driverless steering column
	K.bbox(g, K.at(0, 1.42, -0.85), Vector3(0.45, 0.16, 0.42), 0.05, metal)
	K.bbox(g, K.at(0, 1.72, -1.02), Vector3(0.45, 0.52, 0.12), 0.05, metal)
	K.beam(g, Vector3(0, 1.3, 0.1), Vector3(0, 1.85, -0.2), 0.06, metal)
	for i in 6:
		var a0 := TAU * i / 6.0
		var a1 := TAU * (i + 1) / 6.0
		K.leaf(g, Vector3(0, 1.86, -0.21), Vector3(cos(a0) * 0.22, 1.86 + sin(a0) * 0.08, -0.21 + sin(a0) * 0.19), Vector3(cos(a1) * 0.22, 1.86 + sin(a1) * 0.08, -0.21 + sin(a1) * 0.19), Vector3(0, 0.9, 0.4), metal, metal, metal)
	# exhaust, grille, lamps, weights
	K.tube(g, [Vector3(0.28, 1.6, 0.55), Vector3(0.28, 2.55, 0.55), Vector3(0.28, 2.75, 0.62)], [0.07, 0.065, 0.075], 5, metal, Color(0.3, 0.3, 0.32), Vector2(0, 0.4))
	for i in 2:
		K.bbox(g, K.at(0, 1.18 + i * 0.24, 1.77), Vector3(0.56, 0.045, 0.04), 0.0, metal)
	for s: float in [-0.27, 0.27]:
		K.bbox(g, K.at(s, 1.58, 1.76), Vector3(0.16, 0.14, 0.06), 0.03, Color(1.0, 0.92, 0.65), Vector2(0.6, 0.2))
	K.bbox(g, K.at(0, 0.62, 1.82), Vector3(0.8, 0.28, 0.22), 0.06, metal)
	K.tube(g, [Vector3(-0.8, 0.52, 1.35), Vector3(0.8, 0.52, 1.35)], [0.08, 0.08], 6, metal, metal)

# ---------------------------------------------------------------- beehives

static func beehive(g: Geo, variant: int, far: bool) -> void:
	var cols := [Color(0.30, 0.55, 0.85), Color(0.95, 0.82, 0.28), Color(0.92, 0.90, 0.84), Color(0.35, 0.68, 0.42), Color(0.88, 0.42, 0.28)]
	var spots := [[-1.5, 0.1, 2], [-0.5, -0.15, 3], [0.5, 0.05, 1], [1.5, -0.1, 2], [0.0, -1.2, 2]]
	var wood := Color(0.45, 0.33, 0.22)
	for i in spots.size():
		if far and i > 3:
			break
		var q: Array = spots[i]
		var x: float = q[0]
		var z: float = q[1]
		var n: int = q[2]
		var h := 0.3
		var top_y := 0.35 + n * h
		if far:
			K.bbox(g, K.at(x, top_y * 0.5 + 0.1, z), Vector3(0.62, top_y - 0.1, 0.55), 0.0, cols[(i + variant) % 5])
			continue
		for sx: float in [-0.24, 0.24]:
			K.bbox(g, K.at(x + sx, 0.17, z), Vector3(0.1, 0.36, 0.5), 0.0, wood)
		for k in n:
			K.bbox(g, K.at(x, 0.35 + h * (k + 0.5), z), Vector3(0.62, h - 0.025, 0.55), 0.035, cols[(i + k + variant) % 5], K.WOOD, 0.18, true)
		K.bbox(g, K.at(x, top_y + 0.06, z), Vector3(0.74, 0.11, 0.68), 0.04, Color(0.62, 0.64, 0.66), Vector2(0, 0.45))
		K.bbox(g, K.at(x, 0.43, z + 0.28), Vector3(0.32, 0.04, 0.03), 0.0, Color(0.10, 0.07, 0.04))
		K.bbox(g, K.at(x, 0.375, z + 0.33), Vector3(0.46, 0.035, 0.14), 0.0, wood)
	if not far:
		var rn := K.rng("bees", variant)
		for i in 16:
			var p := Vector3(rn.randf_range(-2.1, 2.1), 0, rn.randf_range(0.4, 1.3))
			var blade := Color(0.36, 0.55, 0.2)
			K.leaf(g, p + Vector3(-0.09, 0, 0), p + Vector3(0.09, 0, 0), p + Vector3(rn.randf_range(-0.1, 0.1), 0.3, 0), Vector3.UP, K.mul(blade, 0.7), K.mul(blade, 0.7), K.mul(blade, 1.3), LEAFY)
			if i % 3 == 0:
				var f: Color = [Color(1, 1, 0.95), Color(1.0, 0.85, 0.2), Color(0.8, 0.45, 0.85)][i % 9 / 3]
				var t := p + Vector3(0.0, 0.3, 0.02)
				K.leaf(g, t + Vector3(-0.07, 0, 0), t + Vector3(0.07, 0, 0), t + Vector3(0, 0.02, 0.09), Vector3.UP, f, f, f, LEAFY)
				K.leaf(g, t + Vector3(-0.07, 0.01, 0.05), t + Vector3(0, 0.0, -0.06), t + Vector3(0.07, 0.01, 0.05), Vector3.UP, f, f, f, LEAFY)

# ---------------------------------------------------------------- tea terraces

static func tea_terrace(g: Geo, variant: int, far: bool) -> void:
	var levels := 3 if far else 5
	var nx := 3 if far else 20
	var w := 15.0
	var step_h := 0.95 if not far else 1.58
	var step_d := 1.7 if not far else 2.83
	var off := variant * 13.0
	var front := 4.2
	var zline := func(x: float, lv: float) -> float:
		return front - lv * step_d + sin(x * 0.28 + off + lv * 0.25) * 0.9 - pow(x / (w * 0.5), 2) * 2.0
	var earth := Color(0.46, 0.33, 0.20)
	for lv in levels:
		var y0 := lv * step_h
		var y1 := y0 + step_h
		for i in nx:
			var x0 := -w * 0.5 + w * i / nx
			var x1 := x0 + w / nx
			var k0 := 1.0 - lv * 0.05
			var a := Vector3(x0 * k0, y0 - (0.2 if lv == 0 else 0.0), zline.call(x0, lv))
			var b := Vector3(x1 * k0, y0 - (0.2 if lv == 0 else 0.0), zline.call(x1, lv))
			var c := Vector3(x1 * k0, y1, zline.call(x1, lv) - 0.18)
			var d := Vector3(x0 * k0, y1, zline.call(x0, lv) - 0.18)
			var sh := 0.85 + absf(K.nz(i * 1.9, lv * 4.0, off)) * 0.6
			K.fquad(g, a, b, c, d, K.mul(earth, sh * 0.62), K.mul(earth, sh))
			var e := Vector3(x1 * k0, y1, zline.call(x1, lv + 1))
			var f := Vector3(x0 * k0, y1, zline.call(x0, lv + 1))
			K.fquad(g, d, c, e, f, Color(0.33, 0.45, 0.17), Color(0.27, 0.38, 0.14))
		for s: int in ([] if far else [-1, 1]):
			var x := s * w * 0.5 * (1.0 - lv * 0.05)
			var zf: float = zline.call(s * w * 0.5, lv)
			var zb: float = zline.call(s * w * 0.5, levels)
			var p0 := Vector3(x, -0.2, zf)
			var p1 := Vector3(x, -0.2, zb)
			var p2 := Vector3(x, y1, zb)
			var p3 := Vector3(x, y1, zf - 0.18)
			if s > 0:
				K.fquad(g, p0, p1, p2, p3, K.mul(earth, 0.55), K.mul(earth, 0.8))
			else:
				K.fquad(g, p1, p0, p3, p2, K.mul(earth, 0.55), K.mul(earth, 0.8))
		if lv == levels - 1 and not far:
			for i in 5:
				var xa := (-w * 0.5 + w * i / 5.0) * (1.0 - lv * 0.05)
				var xb := xa + w / 5.0 * (1.0 - lv * 0.05)
				var za: float = zline.call(-w * 0.5 + w * i / 5.0, levels)
				var zb: float = zline.call(-w * 0.5 + w * (i + 1) / 5.0, levels)
				K.fquad(g, Vector3(xb, -0.2, zb), Vector3(xa, -0.2, za), Vector3(xa, y1, za), Vector3(xb, y1, zb), K.mul(earth, 0.5), K.mul(earth, 0.75))
		# clipped tea hedge: one rounded, bumpy row per terrace
		var seg := nx if far else 30
		var prof := [[0.50, 0.0], [0.54, 0.34], [0.34, 0.68], [0.0, 0.76], [-0.34, 0.66], [-0.52, 0.0]] if not far else [[0.6, 0.0], [0.0, 0.8], [-0.6, 0.0]]
		var p := PackedVector3Array()
		var idx := PackedInt32Array()
		var np := prof.size()
		for i in seg + 1:
			var x := (-w * 0.5 + w * i / seg) * (1.0 - lv * 0.05) * 0.97
			var z: float = zline.call(x, lv) - step_d * 0.55
			var bump := 1.0 + (0.1 if i % 2 == 0 else -0.06) + K.nz(x * 1.3, lv * 3.0, off) * 0.45
			if i == 0 or i == seg:
				bump = 0.15
			for q: Array in prof:
				p.push_back(Vector3(x, y1 + q[1] * bump - 0.03, z + q[0] * bump))
		for i in seg:
			for j in np - 1:
				var a := i * np + j
				var c := a + np
				idx.append_array(PackedInt32Array([a, c, c + 1, a, c + 1, a + 1]))
		var tea := func(q: Vector3, n: Vector3) -> Color:
			var k := K.nz(q.x * 2.6, q.y * 3.0, q.z * 2.6)
			var t := clampf((q.y - y1) / 0.8, 0, 1)
			return K.mul(Color(0.09, 0.25, 0.11).lerp(Color(0.34, 0.56, 0.20), t * t), 1.0 + k * 0.8 + n.y * 0.05)
		K.emit(g, p, idx, tea, 0.7, LEAFY)
	if not far and variant != 1:
		# little pickers' basket
		K.lathe(g, Vector3(3.6, -0.02, 4.0), [[0.22, 0.0], [0.34, 0.5], [0.36, 0.55], [0.28, 0.55]], 10, Callable(),
			func(q: Vector3, _n: Vector3) -> Color: return K.mul(Color(0.72, 0.52, 0.26), 0.7 + q.y * 0.6), 0.3)

# ---------------------------------------------------------------- sheep

static func _sheep(g: Geo, xf: Transform3D, graze: bool, black: bool, far: bool, seed_: int) -> void:
	var wool := Color(0.20, 0.17, 0.15) if black else Color(0.93, 0.90, 0.83)
	var face := Color(0.30, 0.24, 0.20) if not black else Color(0.42, 0.35, 0.30)
	var src := K.ico(0 if far else 1)
	var blob := func(src_: Array, c: Vector3, r: Vector3, col: Color, lump: float, soft: float) -> void:
		var p := PackedVector3Array()
		for v: Vector3 in src_[0]:
			var k := 1.0 + K.nz(v.x * 3.0 + seed_, v.y * 3.0, v.z * 3.0) * lump
			p.push_back(xf * (c + v * r * k))
		K.emit(g, p, src_[1], func(q: Vector3, n: Vector3) -> Color: return K.mul(col, 0.70 + 0.22 * clampf(n.y + 0.6, 0, 1.3) + clampf(q.y * 0.1, 0, 0.1)), soft, LEAFY)
	blob.call(src, Vector3(0, 0.66, 0), Vector3(0.40, 0.39, 0.60), wool, 0.34, 0.85)
	var head := Vector3(0, 0.36, 0.74) if graze else Vector3(0, 0.98, 0.68)
	if far:
		K.bbox(g, xf * K.at(0, head.y - 0.12, 0.5), Vector3(0.28, 0.32, 0.42), 0.0, face)
		K.bbox(g, xf * K.at(0, 0.2, 0.0), Vector3(0.3, 0.4, 0.5), 0.0, K.mul(face, 0.9))
		return
	var tilt := Basis(Vector3.RIGHT, 0.95 if graze else 0.15)
	var fsrc := K.ico(0)
	var hp := PackedVector3Array()
	for v: Vector3 in fsrc[0]:
		var taper := 1.0 - v.z * 0.25
		hp.push_back(xf * (head + tilt * (v * Vector3(0.18 * taper, 0.2 * taper, 0.30))))
	K.emit(g, hp, fsrc[1], func(_q: Vector3, n: Vector3) -> Color: return K.mul(face, 0.9 + n.y * 0.35), 0.8)
	for s: float in [-1.0, 1.0]:
		var ear := head + tilt * Vector3(s * 0.12, 0.08, -0.08)
		K.leaf(g, xf * ear, xf * (ear + tilt * Vector3(s * 0.22, -0.02, -0.02)), xf * (ear + tilt * Vector3(s * 0.06, -0.09, 0.02)), xf.basis * Vector3(s * 0.3, 0.8, 0.5), face, face, K.mul(face, 1.2))
		for z: float in [-0.3, 0.3]:
			var top: Vector3 = xf * Vector3(s * 0.2, 0.45, z)
			var bot: Vector3 = xf * Vector3(s * 0.21, -0.02, z + K.nz(seed_, z * 5.0, s) * 0.12)
			K.tube(g, [top, bot], [0.07, 0.05], 3, face, K.mul(face, 0.6))
	# topknot and tail
	var knot := head + Vector3(0, 0.13 if not graze else 0.16, -0.06)
	blob.call(fsrc, knot, Vector3(0.12, 0.09, 0.12), wool, 0.3, 0.8)
	blob.call(fsrc, Vector3(0, 0.72, -0.6), Vector3(0.11, 0.13, 0.11), wool, 0.3, 0.8)

static func flock(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("flock", variant)
	var spots := [[0.0, 0.3], [1.6, -0.4], [-1.5, -0.2], [0.6, -1.7], [-0.8, 1.6], [2.3, 1.2]]
	for i in spots.size():
		if i > 4 or (far and i > 1):
			break
		var q: Array = spots[i]
		var yaw := rn.randf_range(-1.6, 1.6)
		var s := rn.randf_range(0.86, 1.08) if i != 4 else 0.62
		var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(q[0] + rn.randf_range(-0.2, 0.2), 0, q[1]))
		_sheep(g, xf, (i + variant) % 3 == 0, i == 3 and variant != 0, far, i + variant * 9)

# ---------------------------------------------------------------- balloon

static func balloon(g: Geo, variant: int, far: bool) -> void:
	var pal: Array = [
		[Color(0.90, 0.20, 0.14), Color(0.98, 0.93, 0.80), Color(0.98, 0.70, 0.12)],
		[Color(0.13, 0.40, 0.76), Color(0.98, 0.93, 0.80), Color(0.16, 0.68, 0.70)],
		[Color(0.55, 0.22, 0.62), Color(0.98, 0.66, 0.14), Color(0.92, 0.30, 0.30)],
	][variant % 3]
	# the mesh floats: basket height above the ground origin
	var lift: float = [24.0, 36.0, 17.0][variant % 3]
	var gores := 8 if far else 24
	var prof := [[0.95, 3.2], [2.3, 4.6], [4.1, 6.6], [5.2, 8.7], [5.55, 10.6], [5.2, 12.5], [4.2, 14.0], [2.6, 15.2], [0.9, 15.8], [0.0, 15.95]]
	if far:
		prof = [[0.95, 3.2], [5.3, 9.0], [4.4, 13.8], [0.0, 16.0]]
	var at := func(a: float, j: int, k: float) -> Vector3:
		return Vector3(cos(a) * prof[j][0] * k, lift + prof[j][1], sin(a) * prof[j][0] * k)
	var sub := 1 if far else 2
	for i in gores:
		for j in prof.size() - 1:
			var cell: int = i / (1 if far else 3)
			var col: Color = pal[i % 2] if far else pal[cell % 2]
			# chevron band around the belly
			if not far and (j == 3 or j == 4):
				col = pal[2] if (i + j) % 2 == 0 else pal[1]
			if not far and j >= 7:
				col = pal[0]
			for h in sub:
				var a0 := TAU * (i + float(h) / sub) / gores
				var a1 := TAU * (i + float(h + 1) / sub) / gores
				var k0 := 1.0 if far or h == 0 else 1.055
				var k1 := 1.0 if far or h == sub - 1 else 1.055
				var p0: Vector3 = at.call(a0, j, k0)
				var p1: Vector3 = at.call(a1, j, k1)
				var p2: Vector3 = at.call(a1, j + 1, k1)
				var p3: Vector3 = at.call(a0, j + 1, k0)
				var mid := Vector3(0, lift + 10.0, 0)
				var n0 := (p0 - mid).normalized()
				var n1 := (p1 - mid).normalized()
				var n2 := (p2 - mid).normalized()
				var n3 := (p3 - mid).normalized()
				var s0 := 0.72 + 0.36 * smoothstep(3.0, 13.0, prof[j][1])
				var s1 := 0.72 + 0.36 * smoothstep(3.0, 13.0, prof[j + 1][1])
				var c0 := K.mul(col, s0)
				var c1 := K.mul(col, s1)
				var e := Vector2(0.06, 0.6)
				K.stri(g, p1, p0, p3, n1, n0, n3, c0, c0, c1, e)
				if prof[j + 1][0] > 0.0:
					K.stri(g, p1, p3, p2, n1, n3, n2, c0, c1, c1, e)
	# basket, burner frame, flame and ropes
	var wick := Color(0.62, 0.43, 0.22)
	K.bbox(g, K.at(0, lift + 0.55, 0), Vector3(1.5, 1.1, 1.5), 0.0 if far else 0.14, wick, K.WOOD, 0.3, true)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var a := Vector3(sx * 0.66, lift + 1.1, sz * 0.66)
			var b := Vector3(sx * 0.67, lift + 3.22, sz * 0.67)
			if far:
				if sz > 0.0:
					K.beam(g, a, b, 0.09, Color(0.2, 0.2, 0.22))
			else:
				K.beam(g, a, b, 0.05, Color(0.25, 0.22, 0.2))
	var flame := Vector2(2.0, 0.6)
	for i in (3 if far else 6):
		var a0 := TAU * i / (3.0 if far else 6.0)
		var a1 := TAU * (i + 1) / (3.0 if far else 6.0)
		K.ftri(g, Vector3(cos(a1) * 0.28, lift + 2.35, sin(a1) * 0.28), Vector3(cos(a0) * 0.28, lift + 2.35, sin(a0) * 0.28), Vector3(0, lift + 3.6, 0),
			Color(1.0, 0.62, 0.14), Color(1.0, 0.62, 0.14), Color(1.0, 0.9, 0.4), flame)
	if far:
		return
	K.bbox(g, K.at(0, lift + 1.14, 0), Vector3(1.66, 0.14, 1.66), 0.06, K.mul(wick, 0.65))
	for i in 4:
		K.bbox(g, K.at(0, lift + 0.2 + i * 0.22, 0), Vector3(1.54, 0.05, 1.54), 0.0, K.mul(wick, 0.75))
	K.bbox(g, K.at(0, lift + 2.2, 0), Vector3(0.5, 0.3, 0.5), 0.08, Color(0.6, 0.62, 0.66), Vector2(0, 0.3))
	for i in 4:
		var a := TAU * i / 4.0 + PI * 0.25
		var b := a + TAU / 4.0
		K.beam(g, Vector3(cos(a) * 0.95, lift + 2.2, sin(a) * 0.95), Vector3(cos(b) * 0.95, lift + 2.2, sin(b) * 0.95), 0.06, Color(0.4, 0.4, 0.42))
	for i in 24:
		# inside of the skirt
		var a0 := TAU * i / 24.0
		var a1 := TAU * (i + 1) / 24.0
		var c := K.mul(pal[0], 0.55)
		K.fquad(g, at.call(a0, 0, 0.98), at.call(a1, 0, 0.98), at.call(a1, 1, 0.98), at.call(a0, 1, 0.98), c, K.mul(c, 0.7), Vector2(0.3, 0.7))

# ---------------------------------------------------------------- waterfall

static func waterfall(g: Geo, variant: int, far: bool) -> void:
	var h := 13.0 + variant * 1.5
	var rockc := Rocks.paint(Color(0.45, 0.43, 0.41), 0.0, h, {"top": Color(0.27, 0.42, 0.17), "top_at": 0.62, "mottle": 0.24, "ao": 0.4})
	var lvl := 0 if far else 2
	# cliff blocks on both sides and behind the chute
	var blocks := [[-6.2, h * 0.34, -1.0, 4.0, h * 0.55, 3.4], [6.3, h * 0.30, -1.2, 4.2, h * 0.5, 3.4], [0.0, h * 0.35, -4.2, 4.8, h * 0.52, 2.8],
		[-3.6, h * 0.74, -2.6, 2.4, h * 0.26, 2.4], [3.8, h * 0.70, -2.8, 2.7, h * 0.28, 2.6], [-8.6, h * 0.14, 0.6, 2.6, h * 0.24, 2.4], [8.8, h * 0.12, 0.4, 2.4, h * 0.2, 2.2]]
	for i in blocks.size():
		if far and i > 2:
			break
		var q: Array = blocks[i]
		K.rock(g, Vector3(q[0], q[1], q[2]), Vector3(q[3], q[4], q[5]) * (1.08 if far else 1.0), 900 + i + variant * 31, lvl if i < 2 else mini(lvl, 1), rockc, 11, 0.24, 0.15, -0.75)
	# water: ribbon of strands pouring over the lip
	var lip := Vector3(0, h * 0.85, -1.9)
	var ny := 4 if far else 13
	var nx := 1 if far else 9
	var path := func(u: float, v: float) -> Vector3:
		var wid := 1.55 + v * v * 1.3 + (variant % 2) * 0.4
		var x := (u - 0.5) * 2.0 * wid
		var fall := v
		var z := lip.z + 2.6 * sqrt(fall) + 1.2 * fall + (1.0 - absf(u - 0.5) * 2.0) * 0.45 + K.nz(u * 7.0, v * 5.0, variant) * 0.3
		return Vector3(x + K.nz(v * 4.0, u * 3.0, 2.0) * 0.35, lip.y * (1.0 - pow(fall, 1.55)) + 0.25, z)
	var we := Vector2(0.35, 0.25)
	var wp := PackedVector3Array()
	var wc := PackedColorArray()
	for j in ny + 1:
		for i in nx + 1:
			var u := float(i) / nx
			var v := float(j) / ny
			wp.push_back(path.call(u, v))
			var streak := K.nz(u * 16.0, v * 2.2, variant * 3.0)
			var foam := clampf(0.3 + streak * 1.3 + smoothstep(0.65, 1.0, v) * 0.6 + (0.3 if v < 0.06 else 0.0), 0, 1)
			wc.push_back(Color(0.24, 0.58, 0.70).lerp(Color(0.95, 0.99, 1.0), foam))
	for i in nx:
		for j in ny:
			var k := j * (nx + 1) + i
			var d := k + nx + 1
			K.ftri(g, wp[k], wp[d + 1], wp[k + 1], wc[k], wc[d + 1], wc[k + 1], we)
			K.ftri(g, wp[k], wp[d], wp[d + 1], wc[k], wc[d], wc[d + 1], we)
	# stream on top, pool and foam at the bottom
	K.fquad(g, lip + Vector3(-1.6, 0.25, 0), lip + Vector3(1.6, 0.25, 0), lip + Vector3(1.2, 0.5, -2.6), lip + Vector3(-1.2, 0.5, -2.6), Color(0.5, 0.78, 0.84), Color(0.26, 0.55, 0.66), we)
	var seg := 6 if far else 22
	var centre := Vector3(0, 0.28, 3.0)
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := Vector3(cos(a0) * 4.8, 0.12, 3.2 + sin(a0) * 2.8)
		var p1 := Vector3(cos(a1) * 4.8, 0.12, 3.2 + sin(a1) * 2.8)
		K.ftri(g, centre, p1, p0, Color(0.80, 0.94, 0.96), Color(0.10, 0.38, 0.48), Color(0.10, 0.38, 0.48), Vector2(0.15, 0.12))
		if not far and (i % 2 == 0):
			var r := 0.35 + absf(K.nz(i, variant, 3.0)) * 0.8
			K.rock(g, Vector3(p0.x * 1.04, r * 0.3, 3.2 + sin(a0) * 2.95), Vector3(r, r * 0.75, r), 950 + i, 0 if i % 4 else 1, rockc, 3, 0.25, 0.4)
	var foam := func(_p: Vector3, n: Vector3) -> Color:
		return K.mul(Color(0.90, 0.96, 1.0), 0.88 + n.y * 0.14)
	for i in (0 if far else 7):
		var x := -2.4 + i * (2.4 if far else 0.8)
		var s := 0.55 + absf(K.nz(i * 2.0, variant, 1.0)) * 0.9
		K.rock(g, Vector3(x, 0.3, 2.0 + absf(K.nz(i, 4.0, variant)) * 1.2), Vector3(s, s * 0.7, s * 0.8), 970 + i, 0 if far else 1, foam, 0, 0.35, 0.9, -0.6, Vector2(0.3, 0.6))
	if far:
		return
	var green := Rocks.paint(Color(0.20, 0.36, 0.14), 0.0, 3.0, {"top": Color(0.42, 0.58, 0.22), "ao": 0.0, "mottle": 0.3})
	for i in 12:
		var q: Array = blocks[[0, 1, 3, 4, 2, 5, 6][i % 7]]
		var s := 0.55 + absf(K.nz(i * 4.0, 1.0, variant)) * 1.1
		var x: float = q[0] + K.nz(i * 3.0, variant, 0.0) * q[3] * 1.2
		K.rock(g, Vector3(x, q[1] + q[4] * (0.82 if i < 7 else 0.3), q[2] + (0.6 if i < 7 else q[5] * 0.95)), Vector3(s, s * 0.7, s * 0.8), 990 + i, 0, green, 0, 0.45, 1.0, -0.5)
