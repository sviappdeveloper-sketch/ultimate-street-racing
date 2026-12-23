extends RefCounted
## Skyscrapers and day apartments. All use the facade material (lit windows come from its shader).

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_urban_kit.gd")

const RED := Color(1.0, 0.08, 0.05)

static func _beacon(g: Geo, p: Vector3, s := 0.9) -> void:
	K.fbox(g, p, Vector3(s, s, s), RED, K.GLOW_UV)

static func _mast(g: Geo, p: Vector3, h: float, far: bool, col := Color(0.55, 0.57, 0.62)) -> void:
	var r := maxf(0.25, h * 0.022)
	K.floft(g, K.rect_ring(p, r * 2.0, r * 2.0), K.rect_ring(p + Vector3(0, h, 0), r * 0.5, r * 0.5), col)
	if not far:
		_beacon(g, p + Vector3(0, h + 0.4, 0))
		K.fbox(g, p + Vector3(0, h * 0.45, 0), Vector3(r * 6.0, r, r), col)

## One tier: walls, flat roof and (near) a parapet band.
static func _tier(g: Geo, lo: PackedVector3Array, hi: PackedVector3Array, tint: Color, style: int, seed_: float, trim: Color, far: bool, band := 1.2) -> void:
	K.fwalls(g, lo, hi, tint, style, seed_)
	if far:
		K.fcap(g, hi, tint.darkened(0.45))
		return
	var up := PackedVector3Array()
	var c := Vector3.ZERO
	for p in hi:
		c += p
	c /= hi.size()
	var out := PackedVector3Array()
	for p in hi:
		var d := Vector3(p.x - c.x, 0, p.z - c.z).normalized() * 0.35
		out.append(p + d)
		up.append(p + d + Vector3(0, band, 0))
	K.floft(g, hi, out, trim.darkened(0.35))
	K.floft(g, out, up, trim)
	K.fcap(g, up, tint.darkened(0.55))

static func _plinth(g: Geo, w: float, d: float, far: bool, col: Color) -> void:
	if far:
		return
	K.fbox(g, Vector3(0, 2.6, 0), Vector3(w + 3.0, 5.2, d + 3.0), col.darkened(0.3))
	K.fbox(g, Vector3(0, 5.45, 0), Vector3(w + 4.0, 0.5, d + 4.0), col.lightened(0.15))
	# lit lobby glazing on the street side
	var n := int(w / 3.0)
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		var z := (d + 3.0) * 0.5 + 0.03
		K.fq(g, Vector3(x - w / n * 0.38, 0.2, z), Vector3(x + w / n * 0.38, 0.2, z), Vector3(x + w / n * 0.38, 3.8, z),
				Vector3(x - w / n * 0.38, 3.8, z), Color(0.34, 0.33, 0.30), Vector2(0.02, 0.02))

static func skyscraper(g: Geo, kind: String, v: int, far: bool) -> void:
	var tints := [Color(0.62, 0.72, 0.84), Color(0.84, 0.80, 0.72), Color(0.55, 0.62, 0.70)]
	var tint: Color = tints[v % 3]
	var trim := Color(0.80, 0.82, 0.85) if v != 1 else Color(0.86, 0.74, 0.55)
	var sd := 0.11 + v * 0.29
	var hs := 1.0 + (v % 3 - 1) * 0.09
	var O := Vector3.ZERO
	match kind:
		"a": # three set-back tiers with chamfered corners
			var y := [0.0, 64.0 * hs, 104.0 * hs, 130.0 * hs]
			var w := [26.0, 20.0, 13.0]
			_plinth(g, 26, 26, far, trim)
			for i in 3:
				var cut: float = 0.0 if far else w[i] * 0.16
				var lo := K.rect_ring(Vector3(0, y[i], 0), w[i], w[i]) if far else K.cham_ring(Vector3(0, y[i], 0), w[i], w[i], cut)
				var hi := K.rect_ring(Vector3(0, y[i + 1], 0), w[i], w[i]) if far else K.cham_ring(Vector3(0, y[i + 1], 0), w[i], w[i], cut)
				_tier(g, lo, hi, tint, 1 if i != 1 or v != 1 else 0, sd + i * 0.2, trim, far)
				if not far:
					for sx: float in [-1.0, 1.0]:
						for sz: float in [-1.0, 1.0]:
							K.fbox(g, Vector3(sx * (w[i] * 0.5 - cut * 0.4), (y[i] + y[i + 1]) * 0.5, sz * (w[i] * 0.5 - cut * 0.4)), Vector3(0.7, y[i + 1] - y[i] + 2.0, 0.7), trim)
			_mast(g, Vector3(0, y[3], 0), 20.0, far)
		"b": # round glass tower with an open crown
			var n := 6 if far else 14
			var h := 122.0 * hs
			_plinth(g, 20, 20, far, trim)
			var lo := K.oval_ring(O, 13, 13, n)
			var hi := K.oval_ring(Vector3(0, h, 0), 13, 13, n)
			_tier(g, lo, hi, tint, 1, sd, trim, far)
			if not far:
				for f in range(1, 4):
					var y := h * f / 4.0
					K.floft(g, K.oval_ring(Vector3(0, y, 0), 13.5, 13.5, n), K.oval_ring(Vector3(0, y + 0.9, 0), 13.5, 13.5, n), trim)
				K.fwalls(g, K.oval_ring(Vector3(0, h + 1.2, 0), 9.5, 9.5, n), K.oval_ring(Vector3(0, h + 9, 0), 9.5, 9.5, n), tint, 1, sd + 0.4)
				K.fcap(g, K.oval_ring(Vector3(0, h + 9, 0), 9.5, 9.5, n), tint.darkened(0.5))
				for i in n:
					var a := TAU * i / n
					K.fbox(g, Vector3(cos(a) * 12.6, h + 7.0, sin(a) * 12.6), Vector3(0.5, 12.0, 0.5), trim)
				var r0 := K.oval_ring(Vector3(0, h + 12.4, 0), 13.1, 13.1, n)
				var r1 := K.oval_ring(Vector3(0, h + 13.6, 0), 13.1, 13.1, n)
				K.floft(g, r0, r1, Color(0.35, 0.8, 1.0), K.GLOW_UV)
				K.floft(g, K.oval_ring(Vector3(0, h + 13.6, 0), 12.4, 12.4, n), K.oval_ring(Vector3(0, h + 12.4, 0), 12.4, 12.4, n), trim.darkened(0.4))
			_mast(g, Vector3(0, h + (1.0 if far else 9.0), 0), 16.0, far)
		"c": # slab with a sloped wedge roof
			var w := 34.0
			var d := 17.0
			var h0 := 88.0 * hs
			var h1 := 114.0 * hs
			_plinth(g, w, d, far, trim)
			K.fwalls(g, K.rect_ring(O, w, d), K.rect_ring(Vector3(0, h0, 0), w, d), tint, 1 if v != 2 else 0, sd)
			var a := Vector3(-w * 0.5, h0, d * 0.5)
			var b := Vector3(w * 0.5, h0, d * 0.5)
			var c := Vector3(w * 0.5, h1, -d * 0.5)
			var dd := Vector3(-w * 0.5, h1, -d * 0.5)
			K.fq(g, a, b, c, dd, tint.darkened(0.3))
			K.fq(g, Vector3(w * 0.5, h0, -d * 0.5), Vector3(-w * 0.5, h0, -d * 0.5), dd, c, tint)
			g.tri(b, Vector3(w * 0.5, h0, -d * 0.5), c, trim, Vector2.ZERO, K.WALL_UV, K.WALL_UV, K.WALL_UV)
			g.tri(Vector3(-w * 0.5, h0, -d * 0.5), a, dd, trim, Vector2.ZERO, K.WALL_UV, K.WALL_UV, K.WALL_UV)
			if not far:
				for x: float in [-0.5, -0.17, 0.17, 0.5]:
					K.fbox(g, Vector3(x * w, h0 * 0.5, d * 0.5 + 0.25), Vector3(0.6, h0, 0.5), trim)
				for x: float in [-0.5, 0.5]:
					K.beam(g, Vector3(x * w, h0, d * 0.5), Vector3(x * w, h1, -d * 0.5), 0.8, Color(0.4, 0.75, 1.0), Vector2.ZERO)
				# louvre rows and two plant boxes break up the sloped roof
				for k in range(1, 8):
					var f := k / 8.0
					var p := a.lerp(dd, f) + Vector3(0, 0.25, 0.15)
					K.fq(g, p + Vector3(1.0, 0, 0), p + Vector3(w - 1.0, 0, 0), p + Vector3(w - 1.0, 1.1, -0.7), p + Vector3(1.0, 1.1, -0.7), trim if k % 2 == 0 else tint.darkened(0.6))
				_beacon(g, c + Vector3(0, 0.6, 0))
				_beacon(g, dd + Vector3(0, 0.6, 0))
		"d": # twisting tower
			var seg := 4 if far else 11
			var h := 118.0 * hs
			var prev := K.rect_ring(O, 21, 21)
			_plinth(g, 24, 24, far, trim)
			var u := sd
			for i in seg:
				var f := float(i + 1) / seg
				var w := 21.0 - f * 5.0
				var ring := K.rect_ring(Vector3(0, h * f, 0), w, w, f * 1.45 * (1.0 if v != 1 else -1.0))
				K.fwalls(g, prev, ring, tint, 1, u)
				if not far:
					for k in 4:
						K.beam(g, prev[k], ring[k], 0.7, trim, Vector2.ZERO)
				prev = ring
			K.fcap(g, prev, tint.darkened(0.5))
			if not far:
				for k in 4:
					K.beam(g, prev[k], prev[(k + 1) % 4], 0.8, Color(0.3, 0.9, 1.0), Vector2.ZERO)
			_mast(g, Vector3(0, h, 0), 13.0, far)
		"e": # tapered obelisk with pyramid cap
			var h := 126.0 * hs
			_plinth(g, 25, 25, far, trim)
			var lo := K.rect_ring(O, 25, 25) if far else K.cham_ring(O, 25, 25, 5)
			var hi := K.rect_ring(Vector3(0, h, 0), 14, 14) if far else K.cham_ring(Vector3(0, h, 0), 14, 14, 3)
			_tier(g, lo, hi, tint, 1, sd, trim, far, 1.6)
			var y := h + (0.0 if far else 1.6)
			var tip := Vector3(0, y + 17, 0)
			var base := K.rect_ring(Vector3(0, y, 0), 12, 12)
			for i in 4:
				g.tri(base[i], base[(i + 1) % 4], tip, trim, Vector2.ZERO, K.WALL_UV, K.WALL_UV, K.WALL_UV)
			if not far:
				for i in 8:
					K.beam(g, lo[i], hi[i], 0.8, trim, Vector2.ZERO)
				K.floft(g, K.rect_ring(Vector3(0, y + 7, 0), 7.4, 7.4), K.rect_ring(Vector3(0, y + 8.2, 0), 6.8, 6.8), Color(1.0, 0.75, 0.35), K.GLOW_UV)
			_mast(g, tip - Vector3(0, 1.0, 0), 14.0, far)
		"f": # two shifted slabs on a shared core
			var h := 100.0 * hs
			_plinth(g, 30, 22, far, trim)
			_tier(g, K.rect_ring(Vector3(-8, 0, 2), 14, 16), K.rect_ring(Vector3(-8, h, 2), 14, 16), tint, 0 if v == 1 else 1, sd, trim, far, 2.0)
			_tier(g, K.rect_ring(Vector3(8, 0, -2), 14, 16), K.rect_ring(Vector3(8, h * 1.24, -2), 14, 16), tint.darkened(0.12), 1, sd + 0.4, trim, far, 2.0)
			K.fbox(g, Vector3(0, h * 0.66, 0), Vector3(4, h * 1.32, 9), trim.darkened(0.25))
			if not far:
				for i in range(1, 6):
					K.fbox(g, Vector3(-8, h * i / 6.0, 10.2), Vector3(14.4, 0.7, 0.6), trim)
				K.fbox(g, Vector3(0, h * 0.66, 4.6), Vector3(0.8, h * 1.28, 0.25), Color(0.3, 0.75, 1.0), K.GLOW_UV)
				_mast(g, Vector3(0, h * 1.32, 0), 12.0, far)
				K.fbox(g, Vector3(-8, h + 3.0, 2), Vector3(7, 2.4, 8), trim.darkened(0.3))
		"g": # elliptical tower with projecting floor rings
			var n := 8 if far else 16
			var h := 108.0 * hs
			_plinth(g, 28, 18, far, trim)
			var hs2 := [0.0, 0.34, 0.67, 1.0]
			var rx := [13.0, 15.0, 14.2, 11.0]
			for i in 3:
				var lo := K.oval_ring(Vector3(0, h * hs2[i], 0), rx[i], rx[i] * 0.64, n)
				var hi := K.oval_ring(Vector3(0, h * hs2[i + 1], 0), rx[i + 1], rx[i + 1] * 0.64, n)
				K.fwalls(g, lo, hi, tint, 1, sd + i * 0.21)
			K.fcap(g, K.oval_ring(Vector3(0, h, 0), rx[3], rx[3] * 0.64, n), tint.darkened(0.5))
			if not far:
				for f in range(1, 10):
					var t := f / 10.0
					var r: float = lerpf(rx[int(t * 3.0)], rx[int(t * 3.0) + 1], fposmod(t * 3.0, 1.0)) + 0.55
					var a := K.oval_ring(Vector3(0, h * t, 0), r, r * 0.64 + 0.2, n)
					var b := K.oval_ring(Vector3(0, h * t + 0.55, 0), r, r * 0.64 + 0.2, n)
					K.floft(g, a, b, trim)
				var c0 := K.oval_ring(Vector3(0, h, 0), 11.3, 7.4, n)
				var c1 := K.oval_ring(Vector3(0, h + 4, 0), 8.0, 5.2, n)
				K.floft(g, c0, c1, trim)
				K.floft(g, c1, K.oval_ring(Vector3(0, h + 4.8, 0), 8.0, 5.2, n), Color(1.0, 0.7, 0.3), K.GLOW_UV)
				K.fcap(g, K.oval_ring(Vector3(0, h + 4.8, 0), 8.0, 5.2, n), trim.darkened(0.4))
			_mast(g, Vector3(0, h, 0), 17.0, far)
		"h": # stepped deco tower with vertical fins
			var stone := Color(0.86, 0.76, 0.60) if v != 2 else Color(0.70, 0.72, 0.76)
			var y := [0.0, 40.0 * hs, 70.0 * hs, 92.0 * hs, 106.0 * hs]
			var w := [28.0, 22.0, 16.0, 9.0]
			_plinth(g, 28, 24, far, stone)
			for i in 4:
				_tier(g, K.rect_ring(Vector3(0, y[i], 0), w[i], w[i] * 0.85), K.rect_ring(Vector3(0, y[i + 1], 0), w[i], w[i] * 0.85), stone, 3 if i < 3 else 1, sd + i * 0.17, stone.lightened(0.12), far, 1.0)
				if not far:
					var m := 4 - mini(i, 2)
					for k in m:
						var x: float = (float(k) / (m - 1) - 0.5) * (w[i] - 1.0)
						K.fbox(g, Vector3(x, (y[i] + y[i + 1]) * 0.5 + 1.2, w[i] * 0.425 + 0.3), Vector3(0.8, y[i + 1] - y[i] + 2.4, 0.6), stone.lightened(0.15))
						K.fbox(g, Vector3(x, y[i + 1] + 2.8, w[i] * 0.425 + 0.3), Vector3(0.5, 0.8, 0.5), Color(1.0, 0.75, 0.35), K.GLOW_UV)
			_mast(g, Vector3(0, y[4], 0), 22.0, far, Color(0.85, 0.72, 0.45))

static func twin(g: Geo, v: int, far: bool) -> void:
	var tint: Color = [Color(0.64, 0.72, 0.82), Color(0.84, 0.78, 0.68)][v % 2]
	var trim := Color(0.82, 0.84, 0.86)
	var h := 120.0
	_plinth(g, 52, 18, far, trim)
	for sx: float in [-1.0, 1.0]:
		var x := sx * 17.0
		var n := 4 if far else 12
		var lo := K.oval_ring(Vector3(x, 0, 0), 10, 10, n, PI / 4.0 if far else 0.0)
		var hi := K.oval_ring(Vector3(x, h, 0), 10, 10, n, PI / 4.0 if far else 0.0)
		_tier(g, lo, hi, tint, 1, 0.2 + sx * 0.13 + v * 0.2, trim, far)
		if not far:
			K.fbox(g, Vector3(x, h + 5.0, 0), Vector3(9, 8, 9), tint.darkened(0.2))
		_mast(g, Vector3(x, h + (0.0 if far else 9.0), 0), 26.0 if far else 17.0, far)
		if not far:
			for f in range(1, 6):
				K.floft(g, K.oval_ring(Vector3(x, h * f / 6.0, 0), 10.45, 10.45, n), K.oval_ring(Vector3(x, h * f / 6.0 + 0.8, 0), 10.45, 10.45, n), trim)
	# sky bridge
	K.fbox(g, Vector3(0, 74, 0), Vector3(16, 6.4, 6), trim.darkened(0.2))
	if not far:
		for sz: float in [-3.05, 3.05]:
			var a := Vector3(-7.5 * signf(sz), 72.0, sz)
			var b := Vector3(7.5 * signf(sz), 72.0, sz)
			g.quad(a, b, b + Vector3(0, 4.2, 0), a + Vector3(0, 4.2, 0), tint, Vector2(1, 0.7), Vector2(0, -22.5), Vector2(5, -22.5), Vector2(5, -23.8), Vector2(0, -23.8))
		K.beam(g, Vector3(-8, 58, 0), Vector3(0, 71, 0), 1.1, trim)
		K.beam(g, Vector3(8, 58, 0), Vector3(0, 71, 0), 1.1, trim)
		K.fbox(g, Vector3(0, 70.6, 0), Vector3(16, 0.5, 6.4), Color(0.3, 0.8, 1.0), K.GLOW_UV)

## Sail tower: straight mast on the left, billowing curved glass on the right.
static func sail(g: Geo, v: int, far: bool) -> void:
	var tint: Color = [Color(0.75, 0.84, 0.94), Color(0.92, 0.86, 0.74)][v % 2]
	var white := Color(0.92, 0.93, 0.95)
	var seg := 4 if far else 12
	var h := 128.0
	var prev_x := 0.0
	var prev_d := 0.0
	var prev_y := 6.0
	for i in seg + 1:
		var f := float(i) / seg
		var y := 6.0 + (h - 6.0) * f
		var x := -12.0 + 34.0 * sqrt(maxf(0.0, 1.0 - pow(f, 2.2))) + 0.6
		var d := 9.0 * (1.0 - f * 0.55)
		if i > 0:
			var v0 := -prev_y / 3.2
			var v1 := -y / 3.2
			# curved outer face
			g.quad(Vector3(prev_x, prev_y, prev_d), Vector3(prev_x, prev_y, -prev_d), Vector3(x, y, -d), Vector3(x, y, d), tint, Vector2(1, 0.3), Vector2(0, v0), Vector2(5, v0), Vector2(5, v1), Vector2(0, v1))
			# front and back walls
			g.quad(Vector3(-12, prev_y, prev_d), Vector3(prev_x, prev_y, prev_d), Vector3(x, y, d), Vector3(-12, y, d), tint, Vector2(1, 0.6), Vector2(0, v0), Vector2((prev_x + 12) / 3.0, v0), Vector2((x + 12) / 3.0, v1), Vector2(0, v1))
			g.quad(Vector3(prev_x, prev_y, -prev_d), Vector3(-12, prev_y, -prev_d), Vector3(-12, y, -d), Vector3(x, y, -d), tint, Vector2(1, 0.8), Vector2(0, v0), Vector2((prev_x + 12) / 3.0, v0), Vector2((x + 12) / 3.0, v1), Vector2(0, v1))
			g.quad(Vector3(-12, prev_y, -prev_d), Vector3(-12, prev_y, prev_d), Vector3(-12, y, d), Vector3(-12, y, -d), white, Vector2.ZERO, K.WALL_UV, K.WALL_UV, K.WALL_UV, K.WALL_UV)
			if not far:
				for sz: float in [-1.0, 1.0]:
					K.beam(g, Vector3(prev_x, prev_y, prev_d * sz), Vector3(x, y, d * sz), 1.0, white, Vector2.ZERO)
				if i % 2 == 0 and i < seg:
					K.beam(g, Vector3(-12, y, d + 0.2), Vector3(x, y, d + 0.2), 0.45, white, Vector2.ZERO)
		prev_x = x
		prev_d = d
		prev_y = y
	K.fbox(g, Vector3(-13.2, h * 0.55, 0), Vector3(2.4, h * 1.1, 3.0), white)
	K.fbox(g, Vector3(5, 3, 0), Vector3(40, 6, 22), tint.darkened(0.45))
	if not far:
		K.fbox(g, Vector3(5, 6.3, 0), Vector3(42, 0.6, 24), white)
		K.fbox(g, Vector3(-14.5, h * 0.55, 0), Vector3(0.3, h * 1.02, 0.5), Color(0.3, 0.8, 1.0), K.GLOW_UV)
		# cantilevered disc deck
		K.floft(g, K.oval_ring(Vector3(-4, 112, 6), 5, 5, 10), K.oval_ring(Vector3(-4, 113.4, 6), 7, 7, 10), white)
		K.fcap(g, K.oval_ring(Vector3(-4, 113.4, 6), 7, 7, 10), white)
		K.floft(g, K.oval_ring(Vector3(-4, 113.4, 6), 6.6, 6.6, 10), K.oval_ring(Vector3(-4, 114.2, 6), 6.6, 6.6, 10), Color(1.0, 0.75, 0.35), K.GLOW_UV)
		_beacon(g, Vector3(-13.2, h * 1.1 + 0.5, 0))

## Observation needle: tapering concrete shaft, disc pod, antenna.
static func needle(g: Geo, v: int, far: bool) -> void:
	var stone := Color(0.90, 0.88, 0.84)
	var n := 5 if far else 14
	var ring := func(r: float, y: float) -> PackedVector3Array: return K.oval_ring(Vector3(0, y, 0), r, r, n)
	if far:
		K.floft(g, ring.call(7.5, 0.0), ring.call(2.6, 70.0), stone)
		K.floft(g, ring.call(2.6, 70.0), ring.call(2.4, 136.0), stone)
		K.floft(g, ring.call(2.4, 136.0), ring.call(12.5, 143.0), stone.darkened(0.2))
		K.fwalls(g, ring.call(12.5, 143.0), ring.call(13.5, 151.0), Color(0.60, 0.72, 0.86), 1, 0.3 + v * 0.2)
		K.floft(g, ring.call(13.5, 151.0), ring.call(1.3, 164.0), stone)
		K.floft(g, ring.call(1.3, 164.0), ring.call(0.5, 210.0), Color(0.90, 0.28, 0.22))
		_beacon(g, Vector3(0, 210.5, 0), 1.2)
		return
	K.floft(g, ring.call(7.5, 0.0), ring.call(3.2, 40.0), stone)
	K.floft(g, ring.call(3.2, 40.0), ring.call(2.4, 132.0), stone)
	K.floft(g, ring.call(2.4, 132.0), ring.call(12.5, 143.0), stone.darkened(0.2))
	K.fwalls(g, ring.call(12.5, 143.0), ring.call(13.5, 150.0), Color(0.60, 0.72, 0.86), 1, 0.3 + v * 0.2)
	K.floft(g, ring.call(13.5, 150.0), ring.call(10.0, 153.0), stone)
	K.fwalls(g, ring.call(7.0, 153.0), ring.call(7.0, 159.0), Color(0.60, 0.72, 0.86), 1, 0.7)
	K.floft(g, ring.call(7.0, 159.0), ring.call(1.6, 164.0), stone)
	K.fcap(g, ring.call(1.6, 164.0), stone)
	var accent: Color = [Color(0.25, 0.7, 1.0), Color(1.0, 0.45, 0.3), Color(0.4, 1.0, 0.7)][v % 3]
	K.floft(g, ring.call(13.75, 149.6), ring.call(13.75, 150.8), accent, K.GLOW_UV)
	K.floft(g, ring.call(1.3, 164.0), ring.call(0.8, 190.0), Color(0.90, 0.28, 0.22))
	K.floft(g, ring.call(0.6, 190.0), ring.call(0.2, 210.0), stone)
	_beacon(g, Vector3(0, 210.5, 0), 1.2)
	K.floft(g, ring.call(12.9, 142.6), ring.call(12.9, 143.6), stone)
	K.floft(g, ring.call(5.0, 132.0), ring.call(5.0, 133.4), accent, K.GLOW_UV)
	K.fcap(g, ring.call(10.0, 153.0), stone.darkened(0.3))
	for y: float in [70.0, 101.0, 176.0]:
		_beacon(g, Vector3(0, y, 2.9 if y < 132 else 1.2), 0.7)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 2.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * 0.7
		var p0 := d * 13.0
		var p1 := d * 2.8 + Vector3(0, 66, 0)
		var p2 := d * 2.8
		for sg: float in [-1.0, 1.0]:
			if sg > 0:
				K.fq(g, p2 + s, p0 + s, p1 + s, p1 + s, stone.darkened(0.08))
			else:
				K.fq(g, p0 - s, p2 - s, p1 - s, p1 - s, stone.darkened(0.08))
		K.fq(g, p0 + s, p0 - s, p1 - s, p1 + s, stone)

## Balcony apartment block, 16-22 m wide, +Z is the street front.
static func apartment(g: Geo, kind: String, v: int, far: bool) -> void:
	var pal := [Color(0.95, 0.88, 0.74), Color(0.90, 0.68, 0.52), Color(0.72, 0.80, 0.86), Color(0.93, 0.92, 0.88), Color(0.76, 0.84, 0.70), Color(0.94, 0.80, 0.50)]
	var ki := "abcd".find(kind)
	var tint: Color = pal[(ki + v * 2) % pal.size()]
	var trim := Color(0.96, 0.95, 0.92)
	var w: float = [16.0, 21.0, 12.0, 18.0][ki]
	var d: float = [11.0, 10.0, 11.0, 12.0][ki]
	var floors: int = [5, 4, 7, 6][ki] + (v % 2)
	var fh := 3.2
	var h := floors * fh
	var style: int = [2, 0, 0, 3][ki]
	var seed_ := 0.13 + ki * 0.21 + v * 0.07
	K.fwalls(g, K.rect_ring(Vector3(0, fh, 0), w, d), K.rect_ring(Vector3(0, h, 0), w, d), tint, style, seed_, 0.0)
	K.fwalls(g, K.rect_ring(Vector3.ZERO, w, d), K.rect_ring(Vector3(0, fh, 0), w, d), tint.darkened(0.3), 3 if far else 0, seed_ + 0.5, 0.0)
	var roofc := Color(0.78, 0.36, 0.24)
	if ki == 1 or (ki == 0 and v == 1):
		# hipped tile roof
		var o := 0.5
		var e := K.rect_ring(Vector3(0, h, 0), w + o * 2, d + o * 2)
		var r0 := Vector3(-w * 0.32, h + 2.8, 0)
		var r1 := Vector3(w * 0.32, h + 2.8, 0)
		K.fq(g, e[0], e[1], r1, r0, roofc)
		K.fq(g, e[2], e[3], r0, r1, roofc.darkened(0.2))
		g.tri(e[1], e[2], r1, roofc.lightened(0.05), Vector2.ZERO, K.WALL_UV, K.WALL_UV, K.WALL_UV)
		g.tri(e[3], e[0], r0, roofc.lightened(0.05), Vector2.ZERO, K.WALL_UV, K.WALL_UV, K.WALL_UV)
		if not far:
			K.floft(g, K.rect_ring(Vector3(0, h - 0.25, 0), w + o * 2, d + o * 2), e, trim.darkened(0.2))
			for x: float in [-0.25, 0.28]:
				K.fbox(g, Vector3(x * w, h + 2.4, -1.0), Vector3(1.0, 2.0, 0.8), tint.darkened(0.25))
	else:
		K.fcap(g, K.rect_ring(Vector3(0, h, 0), w, d), Color(0.36, 0.33, 0.32))
		K.floft(g, K.rect_ring(Vector3(0, h - 0.1, 0), w + 0.5, d + 0.5), K.rect_ring(Vector3(0, h + 0.9, 0), w + 0.5, d + 0.5), trim)
		if not far:
			K.floft(g, K.rect_ring(Vector3(0, h + 0.9, 0), w + 0.1, d + 0.1), K.rect_ring(Vector3(0, h - 0.1, 0), w + 0.1, d + 0.1), trim.darkened(0.3))
			K.fbox(g, Vector3(-w * 0.22, h + 1.4, -1.0), Vector3(3.6, 2.8, 3.2), tint.darkened(0.12))
			# rooftop solar water heaters
			for i in 3:
				var x := w * 0.02 + i * w * 0.14
				K.fbox(g, Vector3(x, h + 1.15, -2.0), Vector3(0.45, 0.45, 1.5), Color(0.9, 0.92, 0.94), K.WALL_UV)
				K.fq(g, Vector3(x - 0.6, h + 0.2, 0.0), Vector3(x + 0.6, h + 0.2, 0.0), Vector3(x + 0.6, h + 1.1, -1.4), Vector3(x - 0.6, h + 1.1, -1.4), Color(0.12, 0.18, 0.34))
	if far:
		return
	var z := d * 0.5
	K.fbox(g, Vector3(0, fh, z), Vector3(w + 0.3, 0.3, 0.35), trim)
	var cols := 2 if w < 14.0 else 3
	var bw := w / cols
	for f in range(1, floors):
		for i in cols:
			var x := -w * 0.5 + (i + 0.5) * bw
			if ki == 3 and i == 1:
				continue
			if ki == 1 and i != 1 and f % 2 == 0:
				continue
			var y := f * fh
			var bww := bw * (0.82 if ki != 2 else 0.94)
			K.fbox(g, Vector3(x, y + 0.08, z + 0.6), Vector3(bww, 0.16, 1.2), trim)
			if ki == 0 or ki == 2:
				# solid balcony front with a coloured panel
				K.fbox(g, Vector3(x, y + 0.6, z + 1.15), Vector3(bww, 0.9, 0.1), tint.darkened(0.18) if ki == 0 else trim)
			else:
				K.fbox(g, Vector3(x, y + 1.05, z + 1.16), Vector3(bww, 0.09, 0.08), Color(0.2, 0.2, 0.22))
				for p in 5:
					K.fq(g, Vector3(x + (p / 4.0 - 0.5) * bww - 0.04, y + 0.16, z + 1.17), Vector3(x + (p / 4.0 - 0.5) * bww + 0.04, y + 0.16, z + 1.17),
							Vector3(x + (p / 4.0 - 0.5) * bww + 0.04, y + 1.02, z + 1.17), Vector3(x + (p / 4.0 - 0.5) * bww - 0.04, y + 1.02, z + 1.17), Color(0.2, 0.2, 0.22))
	if ki == 3:
		# stair tower with tall glazing in the middle
		var lo := K.rect_ring(Vector3(0, 0, z), 3.6, 1.0)
		var hi := K.rect_ring(Vector3(0, h + 1.6, z), 3.6, 1.0)
		K.fwalls(g, lo, hi, trim, 1, seed_ + 0.3)
		K.fcap(g, hi, trim)
	# ground floor: entrance, awnings
	var aw := [Color(0.75, 0.16, 0.12), Color(0.10, 0.40, 0.55), Color(0.85, 0.62, 0.12), Color(0.15, 0.45, 0.28)]
	for i in cols:
		var x := -w * 0.5 + (i + 0.5) * bw
		var c: Color = aw[(i + ki + v) % 4]
		var a := Vector3(x - bw * 0.4, 2.5, z + 1.2)
		var b := Vector3(x + bw * 0.4, 2.5, z + 1.2)
		var cc := Vector3(x + bw * 0.4, 3.0, z + 0.02)
		var dd := Vector3(x - bw * 0.4, 3.0, z + 0.02)
		K.fq(g, a, b, cc, dd, c)
		K.fq(g, dd, cc, b, a, c.darkened(0.4))
		K.fq(g, a - Vector3(0, 0.3, 0), b - Vector3(0, 0.3, 0), b, a, trim)
