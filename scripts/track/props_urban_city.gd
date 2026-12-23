extends RefCounted
## Neon district, street furniture, sea front and leisure landmarks (vertex colour material).

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_urban_kit.gd")

const PINK := Color(1.0, 0.16, 0.56)
const CYAN := Color(0.12, 0.86, 1.0)
const AMBER := Color(1.0, 0.66, 0.08)
const LIME := Color(0.42, 1.0, 0.36)
const VIOLET := Color(0.66, 0.32, 1.0)
const REDN := Color(1.0, 0.18, 0.14)
const ICE := Color(0.90, 0.96, 1.0)
const NEON := Vector2(1.7, 0.4)
const LAMP := Vector2(3.2, 0.4)

## One window: mostly dark glass, some lit in varying warmth and strength.
static func _win(g: Geo, c: Vector3, w: float, h: float, rng: RandomNumberGenerator, lit_ratio: float, yaw := 0.0) -> void:
	var r := rng.randf()
	if r < lit_ratio:
		var cols := [Color(1.0, 0.72, 0.36), Color(1.0, 0.84, 0.58), Color(0.72, 0.86, 1.0), Color(1.0, 0.56, 0.24)]
		var col: Color = cols[rng.randi() % 4]
		K.panel(g, c, w, h, col.darkened(rng.randf() * 0.3), Vector2(rng.randf_range(0.55, 0.95), 0.2), yaw)
	else:
		K.panel(g, c, w, h, K.PANE.lightened(rng.randf() * 0.16), K.GLASS, yaw)

## Window grid on the front (+z) and both sides of a block.
static func _windows(g: Geo, c: Vector3, s: Vector3, floor_h: float, col_w: float, rng: RandomNumberGenerator, y_from: float, frame: Color, lit := 0.45) -> void:
	var rows := int((s.y - y_from) / floor_h)
	for face in 4:
		var yaw: float = [0.0, PI * 0.5, -PI * 0.5, PI][face]
		var along_x := face == 0 or face == 3
		var wid := s.x if along_x else s.z
		var out := (s.z if along_x else s.x) * 0.5
		var n := Vector3(sin(yaw), 0, cos(yaw))
		var r := Vector3(cos(yaw), 0, -sin(yaw))
		var cols := maxi(1, int(wid / (col_w * (1.0 if face == 0 else (1.45 if face < 3 else 1.7)))))
		var cw := wid / cols
		for f in rows:
			var y := y_from + (f + 0.5) * floor_h
			for i in cols:
				var p := c + n * (out + 0.04) + r * ((i + 0.5) * cw - wid * 0.5) + Vector3(0, y, 0)
				_win(g, p, cw * 0.72, floor_h * 0.62, rng, lit, yaw)
			K.panel(g, c + n * (out + 0.07) + Vector3(0, y_from + (f + 1) * floor_h, 0), wid, 0.14, frame, K.MAT, yaw)

## Neon strip running round a w x d block at height y (leaves the roof open).
static func _band(g: Geo, y: float, w: float, d: float, h: float, col: Color) -> void:
	K.panel(g, Vector3(0, y, d * 0.5 + 0.02), w + 0.04, h, col, NEON)
	for s: float in [-1.0, 1.0]:
		K.panel(g, Vector3(s * (w * 0.5 + 0.02), y, 0), d + 0.04, h, col, NEON, s * PI * 0.5)
	K.panel(g, Vector3(0, y, -d * 0.5 - 0.02), w + 0.04, h, col, NEON, PI)

static func _sign(g: Geo, c: Vector3, word: String, h: float, col: Color, back := Color(0.045, 0.035, 0.085), yaw := 0.0, border := true) -> void:
	var w := K.word_width(word, h) + h * 0.9
	var n := Vector3(sin(yaw), 0, cos(yaw))
	var r := Vector3(cos(yaw), 0, -sin(yaw))
	K.box(g, c, Vector3(w, h * 1.7, 0.3), back, K.GLOSS, yaw)
	K.text(g, word, c + n * 0.18, h, col, NEON, yaw)
	if border:
		for sy: float in [-0.78, 0.78]:
			K.panel(g, c + n * 0.17 + Vector3(0, sy * h, 0), w - 0.2, h * 0.09, col.lerp(Color.WHITE, 0.2), NEON, yaw)
		for sx: float in [-0.5, 0.5]:
			K.panel(g, c + n * 0.17 + r * sx * (w - 0.25), h * 0.09, h * 1.56, col.lerp(Color.WHITE, 0.2), NEON, yaw)

## Distance version of the lit windows: a sparse grid of bright panes on the front.
static func _far_windows(g: Geo, c: Vector3, w: float, z: float, y0: float, y1: float, cols: int, rows: int) -> void:
	for r in rows:
		for i in cols:
			if (i * 5 + r * 3) % 4 == 1:
				continue
			var p := c + Vector3((float(i) + 0.5) / cols * w - w * 0.5, lerpf(y0, y1, (r + 0.5) / rows), z)
			var col: Color = [Color(1.0, 0.72, 0.36), Color(1.0, 0.84, 0.58), Color(0.72, 0.86, 1.0)][(i + r) % 3]
			K.panel(g, p, w / cols * 0.6, (y1 - y0) / rows * 0.55, col.darkened(0.15), Vector2(0.65, 0.2))

static func _storefront(g: Geo, w: float, z: float, rng: RandomNumberGenerator, accent: Color, words: Array) -> void:
	var n := maxi(1, int(w / 6.0))
	var sw := w / n
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * sw
		K.panel(g, Vector3(x, 1.7, z + 0.05), sw * 0.84, 2.9, Color(1.0, 0.82, 0.54).lerp(accent, 0.12), Vector2(0.75, 0.2))
		for k in 3:
			K.panel(g, Vector3(x + (k - 1) * sw * 0.28, 1.7, z + 0.08), 0.09, 2.9, K.DARK)
		K.panel(g, Vector3(x, 0.75, z + 0.09), sw * 0.84, 0.1, K.DARK)
		var aw := accent.darkened(0.35) if i % 2 == 0 else Color(0.14, 0.12, 0.2)
		g.quad(Vector3(x - sw * 0.46, 3.15, z + 1.0), Vector3(x + sw * 0.46, 3.15, z + 1.0), Vector3(x + sw * 0.46, 3.6, z), Vector3(x - sw * 0.46, 3.6, z), aw)
		g.quad(Vector3(x - sw * 0.46, 3.6, z), Vector3(x + sw * 0.46, 3.6, z), Vector3(x + sw * 0.46, 3.15, z + 1.0), Vector3(x - sw * 0.46, 3.15, z + 1.0), aw.darkened(0.4))
		var word: String = words[i % words.size()]
		var h := minf(0.75, sw * 0.8 / (word.length() * 0.72))
		K.panel(g, Vector3(x, 4.25, z + 0.07), sw * 0.9, 1.1, Color(0.05, 0.04, 0.09), K.GLOSS)
		K.text(g, word, Vector3(x, 4.25, z + 0.12), h, [AMBER, CYAN, PINK, LIME, ICE][rng.randi() % 5], NEON)

static func _roof_kit(g: Geo, c: Vector3, w: float, d: float, rng: RandomNumberGenerator) -> void:
	for i in 3:
		var s := Vector3(rng.randf_range(1.2, 2.8), rng.randf_range(0.7, 1.6), rng.randf_range(1.0, 2.2))
		K.stand(g, c + Vector3(rng.randf_range(-0.36, 0.36) * w, 0, rng.randf_range(-0.35, 0.1) * d), s, Color(0.46, 0.47, 0.52), K.METAL)

static func neon_block(g: Geo, kind: String, v: int, rng: RandomNumberGenerator, far: bool) -> void:
	var walls := [Color(0.24, 0.20, 0.34), Color(0.16, 0.24, 0.34), Color(0.36, 0.22, 0.28), Color(0.30, 0.30, 0.36), Color(0.20, 0.28, 0.27)]
	var ki := "abcde".find(kind)
	var wall: Color = walls[(ki + v * 2) % 5]
	var trim := wall.lightened(0.35)
	var acc: Color = [PINK, CYAN, AMBER, VIOLET, LIME][(ki + v) % 5]
	var acc2: Color = [CYAN, AMBER, PINK, LIME, PINK][(ki + v) % 5]
	var O := Vector3.ZERO
	match kind:
		"a": # mid-rise arcade with neon floor bands and a roof sign
			var s := Vector3(16, 17, 11)
			K.stand(g, O, s, wall)
			if far:
				K.panel(g, Vector3(0, 19, 5.0), 10, 2.4, acc, NEON)
				_far_windows(g, O, 16, 5.54, 5.0, 16.5, 5, 4)
				for y: float in [4.9, 10.9, 17.0]:
					K.panel(g, Vector3(0, y, 5.56), 16.0, 0.4, acc, NEON)
				return
			_windows(g, O, s, 3.0, 2.3, rng, 5.0, trim)
			_storefront(g, 16, 5.5, rng, acc, ["BÜFE", "PLAK"])
			for y: float in [4.95, 10.97, 17.05]:
				_band(g, y, 16.0, 11.0, 0.22, acc if y < 15.0 else acc2)
			for x: float in [-7.9, 7.9]:
				K.stand(g, Vector3(x, 0, 5.5), Vector3(0.45, 17.4, 0.45), trim)
			_roof_kit(g, Vector3(0, 17, 0), 16, 11, rng)
			for x: float in [-3.5, 3.5]:
				K.beam(g, Vector3(x, 17, 3.6), Vector3(x, 19.2, 3.6), 0.25, K.DARK)
			_sign(g, Vector3(0, 19.6, 3.8), ["YILDIZ", "GECE", "MERKEZ"][v % 3], 1.6, acc2)
		"b": # slim tower with a tall vertical sign
			var s := Vector3(10, 27, 10)
			K.bblock(g, O, s, 0.8, wall)
			if far:
				K.panel(g, Vector3(-3.0, 15, 5.05), 1.8, 20, acc, NEON)
				_far_windows(g, Vector3(1.2, 0, 0), 6, 5.05, 5.0, 26.0, 2, 6)
				return
			_windows(g, O, Vector3(8.4, 27, 10), 3.3, 2.0, rng, 4.8, trim, 0.4)
			_storefront(g, 8.4, 5.0, rng, acc, ["SİMİT"])
			K.box(g, Vector3(-3.6, 15.8, 5.6), Vector3(2.4, 20.5, 0.7), Color(0.05, 0.03, 0.09), K.GLOSS)
			K.text(g, ["GALAKSİ", "ROKETÇİ", "DENİZCİ"][v % 3], Vector3(-3.6, 15.8, 5.98), 1.9, ICE, NEON, 0.0, true, 0.17)
			for x: float in [-4.9, -2.3]:
				K.panel(g, Vector3(x, 15.8, 5.99), 0.18, 20.5, acc, NEON)
			K.panel(g, Vector3(4.6, 15.8, 5.07), 0.25, 21, acc2, NEON)
			for y: float in [4.7, 27.0]:
				_band(g, y - 0.15, 10.0 if y < 20.0 else 8.4, 10.0 if y < 20.0 else 8.4, 0.3, acc2)
			K.cyl(g, Vector3(1.5, 27, -1), 1.7, 1.7, 2.4, 8, Color(0.5, 0.5, 0.56), K.METAL)
			K.beam(g, Vector3(-2, 27, 0), Vector3(-2, 33, 0), 0.22, K.STEEL)
			K.box(g, Vector3(-2, 33.2, 0), Vector3(0.45, 0.45, 0.45), REDN, LAMP)
		"c": # wide cinema / game hall with a big marquee
			var s := Vector3(24, 11, 12)
			K.stand(g, O, s, wall)
			if far:
				K.panel(g, Vector3(0, 8, 6.05), 18, 3.6, acc, NEON)
				_far_windows(g, O, 22, 6.05, 0.3, 4.0, 8, 1)
				return
			_storefront(g, 24, 6.0, rng, acc, ["OYUN", "SAHNE", "OYUN", "KAFE"])
			for i in 7:
				K.box(g, Vector3(-11.4 + i * 3.8, 5.5, -6.1), Vector3(0.5, 11.0, 0.25), trim.darkened(0.3))
				if i < 6:
					_win(g, Vector3(-9.5 + i * 3.8, 7.6, -6.03), 1.8, 1.4, rng, 0.5, PI)
			_band(g, 10.9, 24.0, 12.0, 0.2, acc2)
			_sign(g, Vector3(0, 8.0, 6.45), ["YILDIZ SİNEMA", "OYUN SALONU", "NEON ÇARŞI"][v % 3], 1.5, acc2)
			for i in 30:
				var x := -11.6 + i * 0.8
				K.panel(g, Vector3(x, 5.35, 6.12), 0.24, 0.24, AMBER if i % 2 == 0 else ICE, LAMP)
			for x: float in [-11.9, -10.6, 10.6, 11.9]:
				K.panel(g, Vector3(x, 8.0, 6.06), 0.3, 5.4, acc, NEON)
			# stepped crown with sun rays
			K.stand(g, Vector3(0, 11, 2), Vector3(13, 1.6, 6), trim.darkened(0.3))
			K.stand(g, Vector3(0, 12.6, 2), Vector3(8, 1.2, 4), trim.darkened(0.2))
			for i in 7:
				var a := PI * (i + 0.5) / 7.0
				K.beam(g, Vector3(cos(a) * 2.0, 13.8 + sin(a) * 1.2, 3.6), Vector3(cos(a) * 5.4, 13.8 + sin(a) * 3.6, 3.6), 0.28, acc if i % 2 == 0 else acc2, NEON)
			for x: float in [-12.0, 12.0]:
				K.stand(g, Vector3(x, 0, 5.8), Vector3(0.7, 12.2, 0.7), trim)
				K.box(g, Vector3(x, 12.5, 5.8), Vector3(0.9, 0.5, 0.9), acc, LAMP)
			_roof_kit(g, Vector3(-7, 11, -2), 8, 8, rng)
		"d": # stacked, shifted boxes outlined in neon
			var parts := [[Vector3(0, 0, 0), Vector3(17, 7, 11)], [Vector3(-2.5, 7, -0.6), Vector3(11, 7, 10)], [Vector3(2.0, 14, 0.2), Vector3(12, 6.5, 9)]]
			for i in 3:
				var o: Vector3 = parts[i][0]
				var s: Vector3 = parts[i][1]
				K.bblock(g, o, s, 0.4, wall.lightened(0.07 * i))
				var col: Color = [acc, acc2, acc][i]
				if far:
					K.panel(g, o + Vector3(0, s.y - 0.3, s.z * 0.5 + 0.05), s.x, 0.5, col, NEON)
					continue
				if i > 0:
					_windows(g, o, s, 2.9, 2.4, rng, 0.5, trim, 0.5)
				var z := s.z * 0.5 + 0.12
				for y: float in [0.25, s.y - 0.2]:
					if i > 0 or y > 1.0:
						K.panel(g, o + Vector3(0, y, z), s.x - 0.6, 0.18, col, NEON)
				for x: float in [-0.5, 0.5]:
					K.panel(g, o + Vector3(x * (s.x - 0.6), s.y * 0.5, z), 0.18, s.y - 0.4, col, NEON)
			if far:
				return
			_storefront(g, 17, 5.5, rng, acc2, ["ÇAYCI", "PİDE"])
			_sign(g, Vector3(2.0, 21.6, 3.5), ["KEBAPÇI", "LOKANTA", "PASTANE"][v % 3], 1.25, acc2)
			_roof_kit(g, Vector3(-4.5, 14, 0), 5, 9, rng)
		"e": # round corner tower with ring bands
			var n := 8 if far else 16
			K.stand(g, Vector3(-4, 0, 0), Vector3(10, 16, 10), wall.darkened(0.15))
			K.cyl(g, Vector3(3.5, 0, 1.0), 5.2, 5.2, 21.0, n, wall)
			if far:
				K.cyl(g, Vector3(3.5, 18, 1.0), 5.45, 5.45, 0.7, n, acc, NEON, false)
				K.panel(g, Vector3(-4, 14, 5.05), 8, 0.7, acc2, NEON)
				_far_windows(g, Vector3(-4.5, 0, 0), 7, 5.05, 4.0, 13.0, 3, 3)
				return
			_windows(g, Vector3(-4, 0, 0), Vector3(10, 16, 10), 3.2, 2.2, rng, 4.8, trim)
			_storefront(g, 8, 5.0, rng, acc, ["MARKET"])
			for f in 6:
				var y := 3.6 + f * 3.0
				K.cyl(g, Vector3(3.5, y, 1.0), 5.45, 5.45, 0.32, n, acc if f % 2 == 0 else acc2, NEON, false)
				if f < 5:
					for i in n:
						var a := TAU * (i + 0.5) / n
						if sin(a) < 0.75:
							var nn := Vector3(cos(a), 0, -sin(a))
							_win(g, Vector3(3.5, y + 1.65, 1.0) + nn * (5.2 * cos(PI / n) + 0.05), 1.55, 1.8, rng, 0.55, atan2(nn.x, nn.z))
			K.cyl(g, Vector3(3.5, 21, 1.0), 3.2, 2.0, 2.0, n, trim, K.METAL)
			K.beam(g, Vector3(3.5, 23, 1.0), Vector3(3.5, 28, 1.0), 0.25, K.STEEL)
			K.box(g, Vector3(3.5, 28.3, 1.0), Vector3(0.6, 0.6, 0.6), acc2, LAMP)
			_sign(g, Vector3(-4, 17.2, 4.6), ["ECZANE", "KİTAP", "MANAV"][v % 3], 1.15, LIME if v % 3 == 0 else acc2)

static func neon_sign_v(g: Geo, v: int, far: bool) -> void:
	var word: String = ["BÜFE", "KEBAP", "ÇORBA"][v % 3]
	var col: Color = [PINK, CYAN, AMBER][v % 3]
	var h := word.length() * 1.05 * 1.3 + 0.6
	var y0 := 2.8
	K.cyl(g, Vector3.ZERO, 0.18, 0.14, y0 + h, 6, K.STEEL, K.METAL)
	K.box(g, Vector3(0, y0 + h * 0.5, 0.40), Vector3(1.5, h, 0.35), Color(0.05, 0.04, 0.1), K.GLOSS)
	if far:
		K.panel(g, Vector3(0, y0 + h * 0.5, 0.60), 0.8, h - 0.6, col, NEON)
		return
	K.text(g, word, Vector3(0, y0 + h * 0.5, 0.60), 1.05, ICE, NEON, 0.0, true, 0.18)
	K.text(g, word, Vector3(0, y0 + h * 0.5, 0.21), 1.05, col.lerp(Color.WHITE, 0.4), NEON, PI, true, 0.18)
	for x: float in [-0.68, 0.68]:
		K.panel(g, Vector3(x, y0 + h * 0.5, 0.60), 0.1, h - 0.15, col, NEON)
	for y: float in [y0 + 0.1, y0 + h - 0.1]:
		K.panel(g, Vector3(0, y, 0.60), 1.4, 0.1, col, NEON)
	# arrow pointing down to the door
	for sx: float in [-1.0, 1.0]:
		K.beam(g, Vector3(sx * 0.55, y0 - 0.3, 0.45), Vector3(0, y0 - 0.9, 0.45), 0.16, col, NEON)
	K.box(g, Vector3(0, y0 + h + 0.3, 0.1), Vector3(0.45, 0.45, 0.60), col, LAMP)

static func vending_box(g: Geo, v: int, far: bool) -> void:
	var col: Color = [Color(0.82, 0.12, 0.10), Color(0.08, 0.36, 0.72), Color(0.10, 0.55, 0.35)][v % 3]
	K.bblock(g, Vector3.ZERO, Vector3(1.15, 2.05, 0.85), 0.09, col, K.GLOSS)
	K.panel(g, Vector3(-0.12, 1.25, 0.431), 0.72, 1.15, Color(0.72, 0.9, 1.0), Vector2(0.8, 0.1))
	if far:
		return
	for r in 3:
		K.panel(g, Vector3(-0.12, 0.83 + r * 0.355, 0.436), 0.72, 0.05, K.DARK)
		for i in 4:
			var c: Color = [Color(0.95, 0.3, 0.2), Color(0.95, 0.8, 0.15), Color(0.2, 0.7, 0.3), Color(0.3, 0.4, 0.9), Color(0.9, 0.5, 0.1)][(i + r * 2 + v) % 5]
			K.box(g, Vector3(-0.37 + i * 0.17, 0.975 + r * 0.355, 0.45), Vector3(0.1, 0.24, 0.04), c, Vector2(0.35, 0.3))
	K.panel(g, Vector3(0.4, 1.35, 0.433), 0.2, 0.55, K.DARK, K.GLOSS)
	K.panel(g, Vector3(0.4, 1.52, 0.437), 0.14, 0.09, LIME, NEON)
	K.panel(g, Vector3(-0.1, 0.42, 0.433), 0.75, 0.25, K.DARK)
	K.panel(g, Vector3(0, 1.915, 0.433), 0.9, 0.18, Color(0.95, 0.95, 0.92), Vector2(0.6, 0.3))
	K.text(g, "İÇECEK", Vector3(0, 1.905, 0.44), 0.105, col.darkened(0.3), Vector2(0.0, 0.3))

static func overhead_wires(g: Geo, v: int, far: bool) -> void:
	var wood := Color(0.34, 0.24, 0.17) if v % 2 == 0 else Color(0.56, 0.55, 0.52)
	var xs := [-14.0, 14.0]
	for x: float in xs:
		K.cyl(g, Vector3(x, 0, 0), 0.19, 0.12, 9.0, 5 if far else 7, wood)
		K.box(g, Vector3(x, 8.6, 0), Vector3(0.14, 0.14, 1.9), wood.darkened(0.2))
		if not far:
			K.box(g, Vector3(x, 7.9, 0), Vector3(0.12, 0.12, 1.3), wood.darkened(0.2))
			for z: float in [-0.85, -0.4, 0.4, 0.85]:
				K.stand(g, Vector3(x, 8.67, z), Vector3(0.1, 0.18, 0.1), Color(0.55, 0.75, 0.72), K.GLOSS)
	if x_has_transformer(v) and not far:
		K.cyl(g, Vector3(-14, 6.1, 0.4), 0.45, 0.45, 1.1, 8, Color(0.42, 0.46, 0.48), K.METAL)
	var seg := 2 if far else 7
	var wires := [[8.8, -0.85], [8.8, 0.85]] if far else [[8.8, -0.85], [8.8, -0.4], [8.8, 0.4], [8.8, 0.85], [7.98, -0.6], [7.98, 0.6]]
	for wi: Array in wires:
		var prev := Vector3(-14, wi[0], wi[1])
		for i in range(1, seg + 1):
			var t := float(i) / seg
			var p := Vector3(lerpf(-14, 14, t), wi[0] - sin(PI * t) * (0.6 if wi[0] > 8.0 else 0.85), wi[1])
			g.quad(prev - Vector3(0, 0.022, 0), p - Vector3(0, 0.022, 0), p + Vector3(0, 0.022, 0), prev + Vector3(0, 0.022, 0), K.DARK)
			g.quad(p - Vector3(0, 0.022, 0), prev - Vector3(0, 0.022, 0), prev + Vector3(0, 0.022, 0), p + Vector3(0, 0.022, 0), K.DARK)
			prev = p

static func x_has_transformer(v: int) -> bool:
	return v % 3 == 0

static func market_stall(g: Geo, v: int, rng: RandomNumberGenerator, far: bool) -> void:
	var col: Color = [Color(0.86, 0.14, 0.10), Color(0.10, 0.52, 0.34), Color(0.12, 0.40, 0.78)][v % 3]
	var wood := Color(0.55, 0.37, 0.2)
	K.stand(g, Vector3(0, 0, 0.1), Vector3(3.0, 0.95, 1.3), wood)
	# striped canopy
	var n := 2 if far else 8
	for i in n:
		var x0 := -1.75 + 3.5 * i / n
		var x1 := -1.75 + 3.5 * (i + 1) / n
		var c := col if i % 2 == 0 else Color(0.95, 0.93, 0.86)
		var a := Vector3(x0, 2.35, 1.25)
		var b := Vector3(x1, 2.35, 1.25)
		var cc := Vector3(x1, 3.0, -0.1)
		var d := Vector3(x0, 3.0, -0.1)
		g.quad(a, b, cc, d, c)
		g.quad(d, cc, b, a, c.darkened(0.3))
		g.quad(d, Vector3(x1, 2.6, -1.1), Vector3(x1, 2.6, -1.1), cc, c)
		g.quad(cc, Vector3(x1, 2.6, -1.1), Vector3(x0, 2.6, -1.1), d, c.darkened(0.1))
		if not far:
			g.tri(a - Vector3(0, 0.28, 0), b, a, c)
			g.tri(a - Vector3(0, 0.28, 0), b - Vector3(0, 0.28, 0), b, c)
	for x: float in [-1.6, 1.6]:
		for z: float in [-0.95, 0.95]:
			K.beam(g, Vector3(x, 0, z), Vector3(x, 2.45 if z > 0 else 2.65, z), 0.08, K.STEEL)
	if far:
		return
	var fruit := [Color(0.95, 0.45, 0.05), Color(0.85, 0.1, 0.1), Color(0.95, 0.8, 0.1), Color(0.35, 0.7, 0.15), Color(0.5, 0.12, 0.35)]
	for i in 4:
		var x := -1.12 + i * 0.75
		K.box(g, Vector3(x, 1.02, 0.45), Vector3(0.66, 0.16, 0.6), wood.darkened(0.3))
		var fc: Color = fruit[(i + v * 2) % 5]
		for r in 2:
			for k in 3:
				K.box(g, Vector3(x - 0.19 + k * 0.19 + rng.randf() * 0.03, 1.17 + r * 0.03, 0.32 + r * 0.22), Vector3(0.16, 0.15, 0.16), fc.lightened(rng.randf() * 0.18), K.GLOSS, rng.randf())
		K.box(g, Vector3(x, 0.55, 0.77), Vector3(0.6, 0.4, 0.05), wood.lightened(0.15))
	for i in 3:
		K.stand(g, Vector3(-1.9, i * 0.3, 0.5), Vector3(0.6, 0.28, 0.45), wood.lightened(0.05 * i), K.MAT, i * 0.2)
	K.panel(g, Vector3(0, 1.83, 1.22), 1.9, 0.34, Color(0.08, 0.07, 0.1))
	K.text(g, ["MANAV", "PAZAR", "ŞEKERCİ"][v % 3], Vector3(0, 1.83, 1.24), 0.24, Color(1.0, 0.85, 0.35), Vector2(0.5, 0.4))
	# string of bulbs under the awning edge
	for i in 6:
		K.panel(g, Vector3(-1.5 + i * 0.6, 2.02, 1.27), 0.09, 0.11, Color(1.0, 0.78, 0.42), LAMP)

static func bus_stop(g: Geo, v: int, far: bool) -> void:
	var col: Color = [Color(0.10, 0.45, 0.75), Color(0.75, 0.16, 0.14), Color(0.12, 0.52, 0.40)][v % 3]
	var frame := Color(0.24, 0.26, 0.30)
	K.box(g, Vector3(0, 2.75, 0), Vector3(4.6, 0.18, 1.9), col, K.GLOSS)
	for x: float in [-2.1, 2.1]:
		K.stand(g, Vector3(x, 0, -0.75), Vector3(0.12, 2.7, 0.12), frame, K.METAL)
	K.panel(g, Vector3(0, 1.45, -0.74), 4.1, 1.9, Color(0.36, 0.52, 0.60), K.GLASS)
	if far:
		return
	K.panel(g, Vector3(0, 1.45, -0.76), 4.1, 1.9, Color(0.3, 0.42, 0.5), K.GLASS, PI)
	K.panel(g, Vector3(0, 2.63, 0.96), 4.6, 0.1, ICE, NEON)
	for x: float in [-1.35, 0.0, 1.35]:
		K.panel(g, Vector3(x, 1.45, -0.72), 0.07, 1.9, frame)
	K.panel(g, Vector3(0, 0.95, -0.72), 4.1, 0.07, frame)
	K.box(g, Vector3(-0.3, 0.55, -0.35), Vector3(2.8, 0.1, 0.45), Color(0.6, 0.4, 0.22))
	for x: float in [-1.4, 0.8]:
		K.stand(g, Vector3(x, 0, -0.35), Vector3(0.09, 0.5, 0.35), frame)
	# route map light box and stop flag
	K.box(g, Vector3(2.1, 1.35, 0.0), Vector3(0.14, 1.7, 1.0), frame)
	for s: float in [-1.0, 1.0]:
		K.panel(g, Vector3(2.1 + 0.075 * s, 1.35, 0.0), 0.86, 1.52, Color(0.92, 0.94, 0.9), Vector2(0.55, 0.3), s * PI * 0.5)
	for i in 4:
		K.panel(g, Vector3(2.19, 0.9 + i * 0.3, 0.0), 0.65, 0.06, [col, AMBER, col, LIME][i], Vector2(0.3, 0.3), PI * 0.5)
	K.cyl(g, Vector3(2.8, 0, 0.6), 0.06, 0.06, 3.3, 6, frame)
	K.box(g, Vector3(2.8, 3.55, 0.6), Vector3(1.5, 0.6, 0.1), col, Vector2(0.4, 0.3))
	K.text(g, "DURAK", Vector3(2.8, 3.55, 0.66), 0.33, ICE, Vector2(0.9, 0.3))
	K.text(g, "DURAK", Vector3(0, 2.75, 0.96), 0.15, Color.WHITE, Vector2(0.6, 0.3))

static func mosque(g: Geo, v: int) -> void:
	var stone := Color(0.90, 0.85, 0.74) if v % 2 == 0 else Color(0.93, 0.92, 0.88)
	var lead := Color(0.40, 0.52, 0.62) if v % 3 != 2 else Color(0.33, 0.55, 0.50)
	var gold := Color(0.95, 0.72, 0.22)
	var n := 14
	K.stand(g, Vector3.ZERO, Vector3(12, 7.0, 11), stone)
	_dome(g, Vector3(0, 8.6, 0), 4.6, n, 4, lead)
	K.cyl(g, Vector3(0, 7.0, 0), 5.0, 5.0, 1.6, n, stone)
	K.beam(g, Vector3(0, 13.1, 0), Vector3(0, 14.6, 0), 0.16, gold, K.GLOSS)
	# minaret
	var mx := 7.6
	K.cyl(g, Vector3(mx, 0, 2.5), 0.85, 0.72, 19.0, 10, stone, K.MAT, false)
	K.cyl(g, Vector3(mx, 14.6, 2.5), 0.8, 1.35, 0.7, 10, stone.darkened(0.12), K.MAT, false)
	K.cyl(g, Vector3(mx, 15.3, 2.5), 1.35, 1.35, 0.75, 10, stone)
	K.cyl(g, Vector3(mx, 19.0, 2.5), 0.9, 0.0, 4.6, 10, lead, K.METAL, false)
	K.beam(g, Vector3(mx, 23.4, 2.5), Vector3(mx, 24.4, 2.5), 0.1, gold, K.GLOSS)
	K.cyl(g, Vector3(mx, 16.05, 2.5), 0.75, 0.75, 0.18, 10, Color(1.0, 0.82, 0.5), Vector2(1.4, 0.4), false)
	# side domes and arched porch
	for x: float in [-4.2, 4.2]:
		for z: float in [-3.6, 3.6]:
			K.cyl(g, Vector3(x, 7.0, z), 1.55, 1.55, 0.5, 8, stone)
			_dome(g, Vector3(x, 7.5, z), 1.45, 8, 3, lead)
	for x: float in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		_arch(g, Vector3(x, 4.3, 5.54), 1.15, 1.5, Color(1.0, 0.74, 0.40), Vector2(0.6, 0.2))
	for x: float in [-4.8, -2.4, 0.0, 2.4, 4.8]:
		K.cyl(g, Vector3(x, 0, 7.1), 0.19, 0.19, 2.9, 7, stone.lightened(0.05))
	K.box(g, Vector3(0, 3.15, 6.35), Vector3(10.6, 0.45, 1.9), stone.darkened(0.08))
	for x: float in [-3.6, -1.2, 1.2, 3.6]:
		_dome(g, Vector3(x, 3.35, 6.3), 0.8, 8, 2, lead)
	_arch(g, Vector3(0, 1.3, 5.53), 1.7, 2.6, Color(0.36, 0.22, 0.12), Vector2(0.0, 0.6))
	for x: float in [-3.6, 3.6]:
		_arch(g, Vector3(x, 1.5, 5.53), 1.0, 1.7, K.PANE, K.GLASS)
	for x: float in [-6.03, 6.03]:
		for z: float in [-3.0, 0.0, 3.0]:
			_arch(g, Vector3(x, 3.6, z), 1.0, 2.1, K.PANE, K.GLASS, PI * 0.5 * signf(x))
	K.box(g, Vector3(0, 7.05, 0), Vector3(12.4, 0.3, 11.4), stone.lightened(0.08))

static func _dome(g: Geo, c: Vector3, r: float, n: int, rings: int, col: Color) -> void:
	for k in rings:
		var a0 := PI * 0.5 * k / rings
		var a1 := PI * 0.5 * (k + 1) / rings
		for i in n:
			var t0 := TAU * i / n
			var t1 := TAU * (i + 1) / n
			var d0 := Vector3(cos(t0), 0, -sin(t0))
			var d1 := Vector3(cos(t1), 0, -sin(t1))
			var p0 := c + d0 * r * cos(a0) + Vector3(0, r * 0.95 * sin(a0), 0)
			var p1 := c + d1 * r * cos(a0) + Vector3(0, r * 0.95 * sin(a0), 0)
			var p2 := c + d1 * r * cos(a1) + Vector3(0, r * 0.95 * sin(a1), 0)
			var p3 := c + d0 * r * cos(a1) + Vector3(0, r * 0.95 * sin(a1), 0)
			var cc := col.lightened(0.05) if i % 2 == 0 else col
			if k == rings - 1:
				g.tri(p0, p1, p2, cc, K.METAL)
			else:
				g.quad(p0, p1, p2, p3, cc, K.METAL)

## Flat arched opening facing local +z of yaw.
static func _arch(g: Geo, c: Vector3, w: float, h: float, col: Color, e: Vector2, yaw := 0.0) -> void:
	var r := Vector3(cos(yaw), 0, -sin(yaw)) * w * 0.5
	var up := Vector3(0, h * 0.5 - w * 0.4, 0)
	g.quad(c - r - Vector3(0, h * 0.5, 0), c + r - Vector3(0, h * 0.5, 0), c + r + up, c - r + up, col, e)
	var tip := c + up + Vector3(0, w * 0.55, 0)
	var ml := c - r * 0.65 + up + Vector3(0, w * 0.38, 0)
	var mr := c + r * 0.65 + up + Vector3(0, w * 0.38, 0)
	g.tri(c - r + up, c + r + up, mr, col, e)
	g.tri(c - r + up, mr, ml, col, e)
	g.tri(ml, mr, tip, col, e)

static func water_tower(g: Geo, v: int) -> void:
	var tank: Color = [Color(0.82, 0.84, 0.86), Color(0.45, 0.62, 0.72), Color(0.80, 0.56, 0.42)][v % 3]
	var n := 14
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		K.beam(g, d * 5.0, d * 2.8 + Vector3(0, 18, 0), 0.4, K.STEEL)
		var d2 := Vector3(cos(a + PI * 0.5), 0, sin(a + PI * 0.5))
		for k in 3:
			var f0 := k / 3.0
			var f1 := (k + 1) / 3.0
			K.beam(g, d.lerp(d * 0.56, f0) * 5.0 + Vector3(0, 18 * f0, 0), d2.lerp(d2 * 0.56, f1) * 5.0 + Vector3(0, 18 * f1, 0), 0.16, K.STEEL)
			K.beam(g, d.lerp(d * 0.56, f1) * 5.0 + Vector3(0, 18 * f1, 0), d2.lerp(d2 * 0.56, f1) * 5.0 + Vector3(0, 18 * f1, 0), 0.16, K.STEEL)
	K.cyl(g, Vector3.ZERO, 0.6, 0.6, 18, 8, K.STEEL, K.METAL, false)
	K.cyl(g, Vector3(0, 17.2, 0), 2.0, 4.8, 2.2, n, tank.darkened(0.2), K.METAL, false)
	K.cyl(g, Vector3(0, 19.4, 0), 4.8, 4.8, 4.6, n, tank, K.METAL, false)
	K.cyl(g, Vector3(0, 24.0, 0), 5.0, 0.5, 2.0, n, tank.darkened(0.1), K.METAL, false)
	K.box(g, Vector3(0, 26.3, 0), Vector3(0.5, 0.5, 0.5), REDN, LAMP)
	K.cyl(g, Vector3(0, 19.4, 0), 5.15, 5.15, 0.3, n, K.STEEL, K.METAL, false)
	K.cyl(g, Vector3(0, 21.3, 0), 4.85, 4.85, 1.2, n, Color(0.82, 0.16, 0.12), K.GLOSS, false)
	K.cyl(g, Vector3(0, 23.8, 0), 4.9, 4.9, 0.25, n, K.STEEL, K.METAL, false)
	K.beam(g, Vector3(4.9, 0, 0.3), Vector3(4.9, 19.4, 0.3), 0.08, K.DARK)
	K.beam(g, Vector3(4.9, 0, -0.3), Vector3(4.9, 19.4, -0.3), 0.08, K.DARK)
	for i in 24:
		K.box(g, Vector3(4.9, 0.6 + i * 0.8, 0), Vector3(0.06, 0.06, 0.6), K.DARK)

static func telecom_mast(g: Geo, v: int) -> void:
	var h := 38.0 + v * 3.0
	var seg := 7
	var red := Color(0.85, 0.14, 0.10)
	for k in seg:
		var f0 := float(k) / seg
		var f1 := float(k + 1) / seg
		var r0 := lerpf(2.6, 0.55, f0)
		var r1 := lerpf(2.6, 0.55, f1)
		var col := red if k % 2 == 0 else Color(0.92, 0.92, 0.90)
		for i in 4:
			var m := 4
			var a := TAU * i / m + PI / 4.0
			var b := TAU * (i + 1) / m + PI / 4.0
			var p := Vector3(cos(a) * r0, h * f0, sin(a) * r0)
			var q := Vector3(cos(a) * r1, h * f1, sin(a) * r1)
			K.beam(g, p, q, 0.18, col)
			K.beam(g, p, Vector3(cos(b) * r1, h * f1, sin(b) * r1), 0.07, col)
			K.beam(g, q, Vector3(cos(b) * r1, h * f1, sin(b) * r1), 0.07, col)
	K.beam(g, Vector3(0, h, 0), Vector3(0, h + 5, 0), 0.2, K.STEEL)
	K.box(g, Vector3(0, h + 5.2, 0), Vector3(0.55, 0.55, 0.55), REDN, LAMP)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var d := Vector3(sin(a), 0, cos(a))
		K.box(g, d * 1.15 + Vector3(0, h - 2.0, 0), Vector3(0.5, 2.6, 0.2), K.WHITE, K.GLOSS, a)
		K.beam(g, Vector3(0, h - 2.0, 0), d * 1.1 + Vector3(0, h - 2.0, 0), 0.1, K.STEEL)
		var dd := Vector3(sin(a + 1.0), 0, cos(a + 1.0))
		K.tube(g, dd * 1.0 + Vector3(0, h * 0.7 + i * 0.8, 0), dd * 1.45 + Vector3(0, h * 0.7 + i * 0.8, 0), 0.6, 8, K.WHITE, K.GLOSS, true)
	K.box(g, Vector3(0, h * 0.5, 0), Vector3(0.45, 0.45, 0.45), REDN, LAMP)
	K.stand(g, Vector3(3.4, 0, 0), Vector3(2.2, 2.4, 2.6), Color(0.72, 0.73, 0.70))

static func wind_turbine(g: Geo, v: int) -> void:
	var white := Color(0.93, 0.94, 0.95)
	var h := 46.0
	var n := 12
	K.cyl(g, Vector3.ZERO, 1.7, 0.9, h, n, white, K.GLOSS, false)
	K.bblock(g, Vector3(0, h - 0.9, -0.4), Vector3(2.0, 2.0, 4.6), 0.5, white, K.GLOSS)
	var hub := Vector3(0, h + 0.1, 2.3)
	K.tube(g, hub, hub + Vector3(0, 0, 1.0), 0.8, n, white, K.GLOSS, false, 0.1)
	var rot := 0.25 + v * 0.7
	for i in 3:
		var a := rot + TAU * i / 3.0
		var d := Vector3(sin(a), cos(a), 0)
		var s := Vector3(d.y, -d.x, 0)
		var z := Vector3(0, 0, 0.45)
		var p0 := hub + d * 1.0 - s * 0.5 + z
		var p1 := hub + d * 4.5 - s * 1.5 + z
		var p2 := hub + d * 19.0 - s * 0.15 + z
		var p3 := hub + d * 19.0 + s * 0.15 + z
		var p4 := hub + d * 4.5 + s * 0.55 + z
		var p5 := hub + d * 1.0 + s * 0.5 + z
		for tr: Array in [[p0, p1, p4], [p0, p4, p5], [p1, p2, p3], [p1, p3, p4]]:
			g.tri(tr[0], tr[1], tr[2], white, K.GLOSS)
			g.tri(tr[0], tr[2], tr[1], white.darkened(0.18), K.GLOSS)
		var t0 := hub + d * 16.0 - s * 0.53 + z * 1.05
		var t1 := hub + d * 17.6 - s * 0.33 + z * 1.05
		var t2 := hub + d * 17.6 + s * 0.22 + z * 1.05
		var t3 := hub + d * 16.0 + s * 0.26 + z * 1.05
		g.quad(t0, t1, t2, t3, Color(0.9, 0.2, 0.12), K.GLOSS)
		g.quad(t3, t2, t1, t0, Color(0.9, 0.2, 0.12), K.GLOSS)
	K.box(g, Vector3(0, h + 1.35, -1.6), Vector3(0.4, 0.4, 0.4), REDN, LAMP)
	K.panel(g, Vector3(0, 1.1, 1.72), 0.9, 2.0, K.STEEL, K.METAL)

static func toll_gate(g: Geo, v: int) -> void:
	var col: Color = [Color(0.10, 0.42, 0.74), Color(0.86, 0.46, 0.08), Color(0.10, 0.54, 0.40)][v % 3]
	K.bblock(g, Vector3(0, 0, -0.6), Vector3(3.0, 2.9, 2.4), 0.25, K.WHITE, K.GLOSS)
	K.box(g, Vector3(0, 4.6, 0.1), Vector3(8.0, 1.0, 4.2), col, K.GLOSS)
	for x: float in [-3.6, 3.6]:
		K.stand(g, Vector3(x, 0, -0.9), Vector3(0.35, 4.2, 0.35), K.STEEL, K.METAL)
	K.text(g, "GİŞE", Vector3(0, 4.52, 2.23), 0.52, ICE, NEON)
	K.panel(g, Vector3(0, 1.85, 0.62), 2.3, 1.1, Color(1.0, 0.82, 0.55), Vector2(0.7, 0.15))
	K.panel(g, Vector3(0, 1.85, -1.82), 1.8, 1.0, Color(1.0, 0.82, 0.55), Vector2(0.6, 0.15), PI)
	K.text(g, "GİŞE", Vector3(0, 4.52, -2.03), 0.52, ICE, NEON, PI)
	for y: float in [4.13, 5.07]:
		K.panel(g, Vector3(0, y, 2.23), 8.0, 0.1, ICE, NEON)
	for x: float in [-0.75, 0.0, 0.75]:
		K.panel(g, Vector3(x, 1.85, 0.65), 0.08, 1.1, K.DARK)
	K.panel(g, Vector3(0, 0.85, 0.63), 3.0, 0.4, col, K.GLOSS)
	for x: float in [-2.4, 2.4]:
		K.box(g, Vector3(x, 4.04, 1.2), Vector3(0.9, 0.08, 0.9), Color(1.0, 0.94, 0.8), LAMP)
		# signal head
		K.stand(g, Vector3(x, 0, 0.9), Vector3(0.14, 2.4, 0.14), K.DARK)
		K.box(g, Vector3(x, 2.6, 0.9), Vector3(0.45, 0.8, 0.3), K.DARK)
		K.panel(g, Vector3(x, 2.78, 1.06), 0.26, 0.26, REDN if x < 0 else Color(0.25, 0.05, 0.05), LAMP if x < 0 else K.GLOSS)
		K.panel(g, Vector3(x, 2.42, 1.06), 0.26, 0.26, Color(0.2, 1.0, 0.4) if x > 0 else Color(0.05, 0.2, 0.08), LAMP if x > 0 else K.GLOSS)
	# raised barrier arm
	K.stand(g, Vector3(1.9, 0, 1.5), Vector3(0.4, 1.0, 0.4), Color(0.95, 0.75, 0.1))
	for i in 6:
		var a := Vector3(1.9, 1.0, 1.5).lerp(Vector3(3.8, 4.0, 1.5), i / 6.0)
		var b := Vector3(1.9, 1.0, 1.5).lerp(Vector3(3.8, 4.0, 1.5), (i + 1) / 6.0)
		K.beam(g, a, b, 0.14, Color(0.9, 0.1, 0.08) if i % 2 == 0 else K.WHITE, K.GLOSS)

## Generic parked cars (invented shapes): a = hatchback, b = saloon, c = small van. Length along x.
static func parked_car(g: Geo, kind: String, v: int, far: bool) -> void:
	var paints := [Color(0.78, 0.12, 0.10), Color(0.12, 0.34, 0.66), Color(0.86, 0.87, 0.88), Color(0.16, 0.17, 0.20), Color(0.92, 0.66, 0.08), Color(0.10, 0.46, 0.42), Color(0.55, 0.57, 0.60)]
	var ki := "abc".find(kind)
	var paint: Color = paints[(ki * 2 + v * 3) % paints.size()]
	var body: PackedVector2Array
	var cabin: PackedVector2Array
	var hw := 0.88
	var wx := 1.3
	match kind:
		"a":
			body = PackedVector2Array([Vector2(-1.92, 0.34), Vector2(1.86, 0.34), Vector2(2.02, 0.62), Vector2(1.9, 0.83), Vector2(0.85, 0.99), Vector2(-1.9, 0.99), Vector2(-2.0, 0.7)])
			cabin = PackedVector2Array([Vector2(-1.86, 0.99), Vector2(0.85, 0.99), Vector2(0.15, 1.52), Vector2(-1.45, 1.55), Vector2(-1.78, 1.38)])
			wx = 1.3
		"b":
			body = PackedVector2Array([Vector2(-2.2, 0.34), Vector2(2.14, 0.34), Vector2(2.3, 0.6), Vector2(2.14, 0.8), Vector2(1.05, 0.94), Vector2(-1.5, 0.98), Vector2(-2.24, 0.92), Vector2(-2.3, 0.6)])
			cabin = PackedVector2Array([Vector2(-1.45, 0.97), Vector2(1.02, 0.94), Vector2(0.28, 1.42), Vector2(-0.75, 1.45)])
			wx = 1.45
		_:
			body = PackedVector2Array([Vector2(-2.15, 0.36), Vector2(2.02, 0.36), Vector2(2.2, 0.72), Vector2(2.06, 1.02), Vector2(1.45, 1.14), Vector2(-2.18, 1.14), Vector2(-2.2, 0.6)])
			cabin = PackedVector2Array([Vector2(-2.16, 1.14), Vector2(1.45, 1.14), Vector2(0.9, 1.93), Vector2(-2.0, 1.98)])
			hw = 0.93
			wx = 1.45
	K.slab(g, body, -hw, hw, paint, K.GLOSS, 0.0 if far else 0.1)
	K.slab(g, cabin, -hw + 0.1, hw - 0.1, Color(0.10, 0.16, 0.24), K.GLASS, 0.0, paint)
	for sx: float in [-wx, wx]:
		for sz: float in [-1.0, 1.0]:
			var c := Vector3(sx, 0.34, sz * (hw - 0.08))
			if far:
				K.panel(g, c + Vector3(0, 0, sz * 0.1), 0.66, 0.62, K.RUBBER, K.MAT, 0.0 if sz > 0 else PI)
				continue
			K.tube(g, c - Vector3(0, 0, 0.12), c + Vector3(0, 0, 0.12), 0.34, 10, K.RUBBER, K.MAT, true)
			K.tube(g, c + Vector3(0, 0, sz * 0.12), c + Vector3(0, 0, sz * 0.15), 0.2, 8, Color(0.72, 0.74, 0.78), K.METAL, true)
	if far:
		return
	# roof and pillars in body colour
	var tl: Vector2 = cabin[cabin.size() - 2] if kind != "a" else cabin[3]
	var tr: Vector2 = cabin[2]
	var rh := hw - 0.09
	# windscreen and rear window laid over the slanted ends of the cabin
	var n_c := cabin.size()
	for edge: Array in [[cabin[1], cabin[2]], [cabin[n_c - 1], cabin[0]]]:
		var lo: Vector2 = edge[0] if (edge[0] as Vector2).y < (edge[1] as Vector2).y else edge[1]
		var hi: Vector2 = edge[1] if lo == edge[0] else edge[0]
		var dir := (hi - lo).normalized()
		var out := Vector2(dir.y, -dir.x) if lo.x > 0.0 else Vector2(-dir.y, dir.x)
		var a2 := lo.lerp(hi, 0.1) + out * 0.015
		var b2 := lo.lerp(hi, 0.9) + out * 0.015
		var w2 := hw - 0.2
		var glass := Color(0.12, 0.20, 0.30)
		if lo.x > 0.0:
			g.quad(Vector3(a2.x, a2.y, w2), Vector3(a2.x, a2.y, -w2), Vector3(b2.x, b2.y, -w2), Vector3(b2.x, b2.y, w2), glass, K.GLASS)
		else:
			g.quad(Vector3(a2.x, a2.y, -w2), Vector3(a2.x, a2.y, w2), Vector3(b2.x, b2.y, w2), Vector3(b2.x, b2.y, -w2), glass, K.GLASS)
	K.box(g, Vector3((tl.x + tr.x) * 0.5, maxf(tl.y, tr.y) + 0.0, 0), Vector3(absf(tr.x - tl.x) + 0.12, 0.08, rh * 2.0), paint, K.GLOSS)
	for sz: float in [-1.0, 1.0]:
		var z := sz * (rh + 0.0)
		K.beam(g, Vector3(cabin[1].x, cabin[1].y, z), Vector3(tr.x, tr.y, z), 0.07, paint, K.GLOSS)
		K.beam(g, Vector3(cabin[0].x, cabin[0].y, z), Vector3(cabin[cabin.size() - 1].x, cabin[cabin.size() - 1].y, z), 0.1, paint, K.GLOSS)
		K.beam(g, Vector3((tl.x + tr.x) * 0.5, body[5].y, z), Vector3((tl.x + tr.x) * 0.5, tr.y, z), 0.09, K.DARK, K.MAT)
		# mirrors, sill, door line
		K.box(g, Vector3(cabin[1].x - 0.12, cabin[1].y + 0.08, sz * (hw + 0.08)), Vector3(0.14, 0.13, 0.2), paint.darkened(0.2), K.GLOSS)
		K.box(g, Vector3(0, 0.4, sz * (hw + 0.005)), Vector3(wx * 2.0 - 0.8, 0.14, 0.02), K.DARK)
		K.box(g, Vector3(0.1, 0.83, sz * (hw + 0.006)), Vector3(0.18, 0.045, 0.02), Color(0.8, 0.8, 0.82), K.METAL)
	if kind == "c":
		# closed cargo sides behind the cab doors
		for sz: float in [-1.0, 1.0]:
			K.panel(g, Vector3(-1.2, 1.53, sz * (hw - 0.085)), 1.7, 0.74, paint, K.GLOSS, 0.0 if sz > 0.0 else PI)
	var front := 2.02 if kind == "a" else (2.3 if kind == "b" else 2.2)
	var rear := -2.0 if kind == "a" else (-2.3 if kind == "b" else -2.2)
	for sz: float in [-0.55, 0.55]:
		K.box(g, Vector3(front - 0.07, 0.68, sz), Vector3(0.1, 0.14, 0.34), Color(0.92, 0.95, 1.0), Vector2(0.35, 0.1))
		K.box(g, Vector3(rear + 0.03, 0.72, sz), Vector3(0.08, 0.16, 0.34), Color(0.85, 0.05, 0.04), Vector2(0.45, 0.2))
	K.box(g, Vector3(front - 0.04, 0.46, 0), Vector3(0.08, 0.16, 0.9), K.DARK)
	K.box(g, Vector3(rear - 0.005, 0.56, 0), Vector3(0.03, 0.14, 0.5), K.WHITE)

static func ferris_wheel(g: Geo, v: int) -> void:
	var white := Color(0.90, 0.91, 0.94)
	var R := 22.0
	var c := Vector3(0, 26, 0)
	var n := 36
	for z: float in [-1.1, 1.1]:
		for i in n:
			var a := TAU * i / n
			var b := TAU * (i + 1) / n
			var p := c + Vector3(cos(a), sin(a), 0) * R + Vector3(0, 0, z)
			var q := c + Vector3(cos(b), sin(b), 0) * R + Vector3(0, 0, z)
			K.beam(g, p, q, 0.4, white, K.METAL)
			var lc: Color = [PINK, CYAN, AMBER][(i / 3 + v) % 3]
			K.beam(g, p + Vector3(0, 0, signf(z) * 0.24), q + Vector3(0, 0, signf(z) * 0.24), 0.16, lc, NEON)
			var p2 := c + Vector3(cos(a), sin(a), 0) * R * 0.8 + Vector3(0, 0, z)
			var q2 := c + Vector3(cos(b), sin(b), 0) * R * 0.8 + Vector3(0, 0, z)
			K.beam(g, p2, q2, 0.18, white)
			K.beam(g, p, p2 if i % 2 == 0 else q2, 0.14, white)
			if i % 3 == 0:
				K.beam(g, c + Vector3(0, 0, z), p, 0.22, white)
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), sin(a), 0)
		K.beam(g, c + d * 2.0, c + d * (R - 0.6), 0.1, [PINK, CYAN, AMBER][(i + v) % 3], NEON)
	var cabs := 12
	var cols := [Color(0.86, 0.16, 0.12), Color(0.95, 0.72, 0.1), Color(0.1, 0.5, 0.78), Color(0.14, 0.6, 0.36), Color(0.7, 0.3, 0.75), Color(0.95, 0.45, 0.08)]
	for i in cabs:
		var a := TAU * i / cabs + 0.13
		var p := c + Vector3(cos(a), sin(a), 0) * R
		var col: Color = cols[(i + v) % 6]
		K.beam(g, p - Vector3(0, 0, 1.1), p + Vector3(0, 0, 1.1), 0.16, K.STEEL)
		K.beam(g, p, p - Vector3(0, 0.9, 0), 0.12, K.STEEL)
		K.bblock(g, p - Vector3(0, 3.1, 0), Vector3(2.3, 1.0, 1.9), 0.2, col, K.GLOSS)
		K.box(g, p - Vector3(0, 1.6, 0), Vector3(2.05, 1.0, 1.7), Color(1.0, 0.85, 0.6), Vector2(0.55, 0.15))
		K.bblock(g, p - Vector3(0, 1.1, 0), Vector3(2.4, 0.4, 2.0), 0.15, col.darkened(0.15), K.GLOSS)
	K.tube(g, c - Vector3(0, 0, 1.8), c + Vector3(0, 0, 1.8), 1.3, 12, white, K.METAL, true)
	for z: float in [-2.2, 2.2]:
		for x: float in [-10.0, 10.0]:
			K.beam(g, Vector3(x, 0, z * 2.0), c + Vector3(0, 0, z * 0.8), 0.9, Color(0.34, 0.40, 0.62))
		K.beam(g, Vector3(-5, 13, z * 1.4), Vector3(5, 13, z * 1.4), 0.4, Color(0.34, 0.40, 0.62))
	K.tube(g, c + Vector3(0, 0, 1.8), c + Vector3(0, 0, 2.0), 0.8, 10, AMBER, LAMP, true)
	K.stand(g, Vector3(0, 0, 0), Vector3(24, 0.5, 11), Color(0.45, 0.44, 0.46))
	K.stand(g, Vector3(0, 0.5, 4.2), Vector3(5.5, 2.6, 2.0), Color(0.82, 0.2, 0.16))
	K.text(g, "DÖNME DOLAP", Vector3(0, 2.5, 5.24), 0.45, ICE, NEON)

static func stadium(g: Geo, v: int) -> void:
	var accent: Color = [Color(0.82, 0.14, 0.12), Color(0.10, 0.40, 0.78), Color(0.12, 0.55, 0.36)][v % 3]
	var shell := Color(0.86, 0.87, 0.89)
	var rx := 38.0
	var rz := 29.0
	var n := 48
	var ring := func(k: float, y: float) -> PackedVector3Array: return K.oval_ring(Vector3(0, y, 0), rx * k, rz * k, n)
	K.loft(g, ring.call(0.93, 0.0), ring.call(1.0, 13.0), shell.darkened(0.22))
	K.loft(g, ring.call(1.0, 13.0), ring.call(1.04, 16.0), shell, K.GLOSS)
	K.loft(g, ring.call(1.04, 16.0), ring.call(0.74, 18.0), shell.darkened(0.05), K.GLOSS)
	# underside of the roof and the seating bowl seen from above
	K.loft(g, ring.call(0.74, 17.6), ring.call(1.0, 15.0), shell.darkened(0.55))
	K.loft(g, ring.call(0.54, 2.0), ring.call(0.93, 13.5), accent.darkened(0.15))
	K.cap(g, ring.call(0.54, 2.0), Color(0.18, 0.55, 0.22))
	K.loft(g, ring.call(1.005, 9.6), ring.call(1.015, 10.8), accent, Vector2(0.5, 0.3))
	K.loft(g, ring.call(0.738, 17.55), ring.call(0.738, 18.05), Color(1.0, 0.96, 0.85), LAMP)
	var lo: PackedVector3Array = ring.call(0.93, 0.0)
	var hi: PackedVector3Array = ring.call(1.012, 13.0)
	for i in n:
		var j := (i + 1) % n
		K.beam(g, lo[i] * Vector3(1.012, 1, 1.012), hi[i], 0.55, shell)
		g.quad(lo[i].lerp(lo[j], 0.15) * Vector3(1.012, 1, 1.012), lo[i].lerp(lo[j], 0.85) * Vector3(1.012, 1, 1.012),
				lo[i].lerp(lo[j], 0.85).lerp(hi[i].lerp(hi[j], 0.85), 0.55) * Vector3(1.003, 1, 1.003), lo[i].lerp(lo[j], 0.15).lerp(hi[i].lerp(hi[j], 0.15), 0.55) * Vector3(1.003, 1, 1.003),
				Color(1.0, 0.80, 0.50) if i % 5 != 0 else K.PANE, Vector2(0.6, 0.2) if i % 5 != 0 else K.GLASS)
	var seats: PackedVector3Array = ring.call(0.54, 2.0)
	var seats2: PackedVector3Array = ring.call(0.93, 13.5)
	for k in range(1, 5):
		for i in n:
			var j := (i + 1) % n
			var up := Vector3(0, 0.12, 0)
			g.quad(seats[i].lerp(seats2[i], k / 5.0) + up, seats[j].lerp(seats2[j], k / 5.0) + up, seats[j].lerp(seats2[j], k / 5.0 + 0.04) + up, seats[i].lerp(seats2[i], k / 5.0 + 0.04) + up, K.WHITE)
	# main entrance and name
	K.stand(g, Vector3(0, 0, rz), Vector3(20, 6.0, 3.0), shell, K.GLOSS)
	K.box(g, Vector3(0, 6.3, rz + 0.3), Vector3(22, 0.6, 4.0), accent, K.GLOSS)
	K.panel(g, Vector3(0, 2.4, rz + 1.52), 17, 3.8, Color(1.0, 0.82, 0.55), Vector2(0.65, 0.2))
	for i in 7:
		K.panel(g, Vector3(-7.5 + i * 2.5, 2.4, rz + 1.55), 0.2, 3.8, K.DARK)
	K.box(g, Vector3(0, 8.6, rz + 1.6), Vector3(19, 3.0, 0.4), Color(0.05, 0.05, 0.1), K.GLOSS)
	K.text(g, ["YILDIZ ARENA", "DENİZ ARENA", "ÇINAR ARENA"][v % 3], Vector3(0, 8.6, rz + 1.83), 1.6, Color.WHITE, NEON)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var b := Vector3(sx * rx * 0.82, 0, sz * rz * 0.82)
			K.cyl(g, b, 0.55, 0.35, 29, 7, K.STEEL, K.METAL)
			var yaw := atan2(-b.x, -b.z)
			K.box(g, b + Vector3(0, 30.0, 0), Vector3(5.0, 2.6, 0.6), K.DARK, K.METAL, yaw)
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var rt := Vector3(cos(yaw), 0, -sin(yaw))
			for i in 4:
				for r in 2:
					K.panel(g, b + Vector3(0, 29.4 + r * 1.2, 0) + rt * (i - 1.5) * 1.1 + fwd * 0.32, 0.85, 0.85, Color(1.0, 0.96, 0.86), LAMP, yaw)

static func lighthouse(g: Geo, v: int) -> void:
	var white := Color(0.93, 0.92, 0.88)
	var band: Color = [Color(0.82, 0.12, 0.10), Color(0.10, 0.28, 0.55), Color(0.14, 0.15, 0.18)][v % 3]
	var n := 14
	K.cyl(g, Vector3.ZERO, 4.4, 4.0, 2.0, n, Color(0.55, 0.52, 0.48))
	var h := 20.0
	for i in 5:
		var r0 := lerpf(2.9, 1.9, i / 5.0)
		var r1 := lerpf(2.9, 1.9, (i + 1) / 5.0)
		K.cyl(g, Vector3(0, 2.0 + h * i / 5.0, 0), r0, r1, h / 5.0, n, white if i % 2 == 0 else band, K.GLOSS, false)
	K.cyl(g, Vector3(0, 22.0, 0), 2.8, 2.8, 0.45, n, K.DARK, K.METAL)
	K.cyl(g, Vector3(0, 22.45, 0), 1.6, 1.6, 2.4, n, Color(1.0, 0.86, 0.45), LAMP, false)
	K.cyl(g, Vector3(0, 24.85, 0), 2.1, 0.0, 1.9, n, band, K.GLOSS, false)
	K.beam(g, Vector3(0, 26.6, 0), Vector3(0, 27.8, 0), 0.14, K.DARK)
	for i in n:
		var a := TAU * i / n
		var p := Vector3(cos(a) * 2.7, 22.45, sin(a) * 2.7)
		var b := TAU * (i + 1) / n
		K.beam(g, p, p + Vector3(0, 1.0, 0), 0.08, K.DARK)
		K.beam(g, p + Vector3(0, 1.0, 0), Vector3(cos(b) * 2.7, 23.45, sin(b) * 2.7), 0.08, K.DARK)
	for i in 7:
		var a := TAU * i / 7.0
		K.beam(g, Vector3(cos(a) * 1.64, 22.45, sin(a) * 1.64), Vector3(cos(a) * 1.64, 24.85, sin(a) * 1.64), 0.09, K.DARK)
	K.stand(g, Vector3(0, 2.0, 2.7), Vector3(1.3, 2.2, 0.6), white)
	K.panel(g, Vector3(0, 2.95, 3.02), 0.85, 1.8, Color(0.3, 0.18, 0.1))
	for y: float in [8.0, 13.0, 18.0]:
		var r := lerpf(2.9, 1.9, (y - 2.0) / h)
		K.box(g, Vector3(0, y, r - 0.06), Vector3(0.6, 0.9, 0.25), Color(1.0, 0.78, 0.45), Vector2(0.8, 0.2))
	K.stand(g, Vector3(-5.4, 0, 0.0), Vector3(4.2, 3.0, 4.0), white)
	K.cyl(g, Vector3(-5.4, 3.0, 0.0), 3.2, 0.0, 1.8, 4, Color(0.7, 0.3, 0.2), K.MAT, false)
	K.panel(g, Vector3(-5.4, 1.6, 2.02), 1.2, 1.2, Color(1.0, 0.78, 0.45), Vector2(0.8, 0.2))

static func pier(g: Geo, v: int, rng: RandomNumberGenerator) -> void:
	# deck runs away from the road (towards -z)
	var wood := Color(0.56, 0.40, 0.25)
	var post := Color(0.28, 0.20, 0.14)
	var L := 24.0
	var m := 16
	for i in m:
		var z := -L * 0.5 + (i + 0.5) * L / m
		K.box(g, Vector3(0, 0.9, z), Vector3(4.0, 0.2, L / m - 0.07), wood.darkened(rng.randf() * 0.22))
	var z := -11.5
	while z <= 11.6:
		for x: float in [-1.9, 1.9]:
			K.cyl(g, Vector3(x, -1.0, z), 0.2, 0.2, 2.3, 7, post)
		z += 3.83
	for x: float in [-1.9, 1.9]:
		K.box(g, Vector3(x, 0.72, 0), Vector3(0.22, 0.22, L), post)
		var zz := -11.5
		while zz <= 11.6:
			K.beam(g, Vector3(x, 1.0, zz), Vector3(x, 1.95, zz), 0.1, post)
			zz += 2.875
		K.beam(g, Vector3(x, 1.9, -11.5), Vector3(x, 1.9, 11.5), 0.09, wood.lightened(0.1), K.MAT)
		K.beam(g, Vector3(x, 1.45, -11.5), Vector3(x, 1.45, 11.5), 0.05, post)
	for zz: float in [-11.6, 0.0, 9.0]:
		K.beam(g, Vector3(1.9, 1.0, zz), Vector3(1.9, 3.1, zz), 0.09, K.DARK)
		K.box(g, Vector3(1.9, 3.25, zz), Vector3(0.3, 0.34, 0.3), Color(1.0, 0.76, 0.4), LAMP)
	for i in 3:
		K.cyl(g, Vector3(-1.3, 1.0, -9.0 + i * 0.7), 0.28, 0.28, 0.7, 8, Color(0.2, 0.4, 0.55) if i != 1 else Color(0.65, 0.25, 0.15))

static func yacht(g: Geo, v: int) -> void:
	var white := Color(0.93, 0.94, 0.95)
	var stripe: Color = [Color(0.08, 0.20, 0.45), Color(0.62, 0.10, 0.10), Color(0.08, 0.34, 0.34)][v % 3]
	var st := [[-8.0, 2.3], [-4.0, 2.6], [1.0, 2.55], [5.0, 1.8], [8.0, 0.7], [9.6, 0.02]]
	for i in st.size() - 1:
		var x0: float = st[i][0]
		var x1: float = st[i + 1][0]
		var w0: float = st[i][1]
		var w1: float = st[i + 1][1]
		var y0 := 1.5 + maxf(0.0, x0) * 0.07
		var y1 := 1.5 + maxf(0.0, x1) * 0.07
		for s: float in [-1.0, 1.0]:
			var b0 := Vector3(x0, 0, s * w0 * 0.72)
			var b1 := Vector3(x1, 0, s * w1 * 0.72)
			var m0 := Vector3(x0, 0.55, s * w0 * 0.93)
			var m1 := Vector3(x1, 0.55, s * w1 * 0.93)
			var t0 := Vector3(x0, y0, s * w0)
			var t1 := Vector3(x1, y1, s * w1)
			if s > 0.0:
				g.quad(b0, b1, m1, m0, stripe, K.GLOSS)
				g.quad(m0, m1, t1, t0, white, K.GLOSS)
			else:
				g.quad(b1, b0, m0, m1, stripe, K.GLOSS)
				g.quad(m1, m0, t0, t1, white, K.GLOSS)
		g.quad(Vector3(x0, y0, w0), Vector3(x1, y1, w1), Vector3(x1, y1, -w1), Vector3(x0, y0, -w0), Color(0.66, 0.50, 0.32))
	g.quad(Vector3(-8, 0, -1.65), Vector3(-8, 0, 1.65), Vector3(-8, 1.5, 2.3), Vector3(-8, 1.5, -2.3), white.darkened(0.1), K.GLOSS)
	K.slab(g, PackedVector2Array([Vector2(-5.5, 1.5), Vector2(4.2, 1.5), Vector2(2.6, 3.1), Vector2(-5.2, 3.1)]), -1.8, 1.8, white, K.GLOSS, 0.15)
	K.slab(g, PackedVector2Array([Vector2(-3.8, 3.1), Vector2(1.4, 3.1), Vector2(0.1, 4.3), Vector2(-3.4, 4.3)]), -1.35, 1.35, white, K.GLOSS, 0.12)
	for s: float in [-1.0, 1.0]:
		var yaw := 0.0 if s > 0 else PI
		K.panel(g, Vector3(-1.2, 2.4, s * 1.82), 6.6, 0.6, Color(1.0, 0.80, 0.50), Vector2(0.6, 0.1), yaw)
		K.panel(g, Vector3(-1.6, 3.72, s * 1.37), 3.2, 0.55, Color(0.14, 0.24, 0.36), K.GLASS, yaw)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			K.panel(g, Vector3(-3.9 + i * 1.1, 2.4, s * 1.84), 0.1, 0.62, white, K.GLOSS, 0.0 if s > 0 else PI)
		var prev := Vector3(-8, 2.35, s * 2.25)
		for i in range(1, st.size()):
			var x: float = st[i][0]
			var p := Vector3(x, 2.35 + maxf(0.0, x) * 0.07, s * maxf(0.03, st[i][1] - 0.08))
			K.beam(g, prev, p, 0.07, K.STEEL, K.METAL)
			K.beam(g, p, p - Vector3(0, 0.85, 0), 0.05, K.STEEL, K.METAL)
			prev = p
		for i in 4:
			K.panel(g, Vector3(0.5 + i * 1.4, 1.05, s * (2.52 - maxf(0.0, i - 1.0) * 0.45)), 0.3, 0.3, Color(1.0, 0.8, 0.5), Vector2(0.7, 0.1), 0.0 if s > 0 else PI)
	K.beam(g, Vector3(-2.0, 4.3, 0), Vector3(-2.6, 6.6, 0), 0.18, white, K.GLOSS)
	K.box(g, Vector3(-2.45, 5.9, 0), Vector3(0.5, 0.2, 1.8), white, K.GLOSS)
	K.box(g, Vector3(-2.62, 6.75, 0), Vector3(0.2, 0.2, 0.2), Color(1.0, 0.95, 0.8), LAMP)
	K.box(g, Vector3(-2.3, 6.15, 0.9), Vector3(0.14, 0.14, 0.14), Color(0.2, 1.0, 0.4), LAMP)
	K.box(g, Vector3(-2.3, 6.15, -0.9), Vector3(0.14, 0.14, 0.14), REDN, LAMP)
	K.box(g, Vector3(-6.8, 1.75, 0), Vector3(1.2, 0.45, 2.4), stripe, K.GLOSS)

static func gas_station(g: Geo, v: int) -> void:
	var brand: Color = [Color(0.86, 0.16, 0.10), Color(0.08, 0.46, 0.72), Color(0.10, 0.56, 0.34)][v % 3]
	var name_: String = ["POYRAZ", "LODOS", "MELTEM"][v % 3]
	# canopy
	K.box(g, Vector3(0, 5.3, 2.0), Vector3(14, 1.0, 8), K.WHITE, K.GLOSS)
	K.box(g, Vector3(0, 5.3, 2.0), Vector3(14.15, 0.8, 8.15), brand, Vector2(0.6, 0.3))
	for x: float in [-4.5, 4.5]:
		K.stand(g, Vector3(x, 0, 2.0), Vector3(0.45, 4.8, 0.45), K.WHITE, K.GLOSS)
	# shop
	K.stand(g, Vector3(0, 0, -5.0), Vector3(12, 3.8, 4.5), Color(0.82, 0.80, 0.76))
	K.box(g, Vector3(0, 3.95, -4.9), Vector3(12.4, 0.35, 5.0), brand, K.GLOSS)
	K.panel(g, Vector3(-1.5, 1.55, -2.72), 7.6, 2.6, Color(1.0, 0.86, 0.60), Vector2(0.75, 0.2))
	K.text(g, name_, Vector3(0, 5.35, 6.12), 0.62, Color.WHITE, NEON)
	for i in 6:
		K.panel(g, Vector3(-5.3 + i * 1.52, 1.55, -2.69), 0.1, 2.6, K.DARK)
	K.panel(g, Vector3(4.1, 1.2, -2.7), 1.4, 2.3, Color(0.2, 0.3, 0.4), K.GLASS)
	K.text(g, "MARKET", Vector3(0, 3.35, -2.68), 0.45, brand, Vector2(1.2, 0.3))
	for x: float in [-4.5, -1.5, 1.5, 4.5]:
		K.box(g, Vector3(x, 4.78, 2.0), Vector3(1.3, 0.06, 1.3), Color(1.0, 0.96, 0.86), LAMP)
	for x: float in [-4.5, 4.5]:
		K.stand(g, Vector3(x, 0, 2.0), Vector3(1.6, 0.2, 4.4), K.CONCRETE)
		for z: float in [0.5, 3.5]:
			K.bblock(g, Vector3(x, 0.2, z), Vector3(0.75, 1.7, 0.6), 0.1, brand, K.GLOSS)
			for s: float in [-1.0, 1.0]:
				K.panel(g, Vector3(x + s * 0.381, 1.45, z), 0.42, 0.42, Color(0.75, 0.92, 1.0), Vector2(0.8, 0.1), s * PI * 0.5)
				K.panel(g, Vector3(x + s * 0.381, 0.85, z), 0.14, 0.5, K.DARK, K.MAT, s * PI * 0.5)
		for z: float in [-0.3, 4.3]:
			K.cyl(g, Vector3(x, 0.2, z), 0.11, 0.11, 0.9, 6, Color(0.95, 0.75, 0.1))
	# price totem
	K.bblock(g, Vector3(8.6, 0, 4.5), Vector3(2.0, 7.2, 0.55), 0.12, Color(0.14, 0.15, 0.2), K.GLOSS)
	K.box(g, Vector3(8.6, 6.4, 4.5), Vector3(2.1, 1.3, 0.65), brand, Vector2(0.55, 0.3))
	K.text(g, name_, Vector3(8.6, 6.4, 4.85), 0.34, Color.WHITE, NEON)
	for i in 3:
		var y := 4.8 - i * 1.0
		K.text(g, ["BENZİN", "DİZEL", "ŞARJ"][i], Vector3(8.6, y + 0.24, 4.8), 0.22, Color.WHITE, Vector2(0.8, 0.3))
		K.text(g, ["42-9", "44-7", "9-5"][i], Vector3(8.6, y - 0.2, 4.8), 0.38, [AMBER, LIME, CYAN][i], NEON)

static func billboard(g: Geo, kind: String, v: int, far: bool) -> void:
	# "sign" material: every vertex needs an atlas UV. Frame parts sample a dark texel.
	var ki := "abc".find(kind)
	var row := 1 + (ki * 3 + v) % 7
	var row2 := 1 + (row + 2) % 7
	var w: float = [12.0, 16.0, 7.2][ki]
	var band := w / 8.0                                      # atlas rows are 8:1
	var h: float = [band * 1.6, band * 2.0, band * 1.6][ki]
	var y0: float = [5.0, 8.0, 2.4][ki]
	var frame := Geo.new()
	match kind:
		"a": # two posts
			for x: float in [-w * 0.3, w * 0.3]:
				K.stand(frame, Vector3(x, 0, -0.25), Vector3(0.4, y0 + 0.2, 0.4), K.DARK)
		"b": # single column with a V brace, tall
			K.cyl(frame, Vector3(0, 0, -0.5), 0.65, 0.5, y0, 6 if far else 10, K.DARK)
			if not far:
				for x: float in [-0.35, 0.35]:
					K.beam(frame, Vector3(0, y0 - 3.0, -0.5), Vector3(x * w, y0, -0.3), 0.3, K.DARK)
		"c": # low roadside frame
			for x: float in [-w * 0.42, w * 0.42]:
				K.stand(frame, Vector3(x, 0, -0.2), Vector3(0.28, y0 + h + 0.3, 0.28), K.DARK)
	K.box(frame, Vector3(0, y0 + h * 0.5, -0.12), Vector3(w + 0.45, h + 0.45, 0.22), K.DARK)
	if not far:
		for x: float in [-0.36, 0.0, 0.36]:
			K.beam(frame, Vector3(x * w, y0 + h + 0.2, 0.0), Vector3(x * w, y0 + h + 0.55, 0.75), 0.09, K.DARK)
			K.box(frame, Vector3(x * w, y0 + h + 0.55, 0.85), Vector3(0.55, 0.16, 0.3), K.DARK)
		K.box(frame, Vector3(0, y0 - 0.5, 0.25), Vector3(w * 0.9, 0.08, 0.7), K.DARK)
		for i in 4:
			var x0 := -w * 0.5 + i * w * 0.25
			K.beam(frame, Vector3(x0, y0, -0.28), Vector3(x0 + w * 0.25, y0 + h, -0.28), 0.1, K.STEEL)
			K.beam(frame, Vector3(x0, y0 + h, -0.28), Vector3(x0 + w * 0.25, y0, -0.28), 0.1, K.STEEL)
	for i in frame.uv.size():
		frame.uv[i] = Vector2(0.008, 0.93)
	g.add(frame, Transform3D.IDENTITY)
	var strip := func(ya: float, yb: float, u0: float, u1: float, va: float, vb: float) -> void:
		g.quad(Vector3(-w * 0.5, ya, 0.01), Vector3(w * 0.5, ya, 0.01), Vector3(w * 0.5, yb, 0.01), Vector3(-w * 0.5, yb, 0.01), Color.WHITE, Vector2.ZERO,
				Vector2(u0, vb), Vector2(u1, vb), Vector2(u1, va), Vector2(u0, va))
	var v0 := row / 8.0 + 0.004
	var v1 := (row + 1) / 8.0 - 0.004
	if ki == 1:
		# two sponsors, one above the other
		strip.call(y0 + band, y0 + band * 2.0, 0.0, 1.0, v0, v1)
		strip.call(y0, y0 + band, 0.0, 1.0, row2 / 8.0 + 0.004, (row2 + 1) / 8.0 - 0.004)
	else:
		# one sponsor band, padded above and below with its own background colour
		var pad := (h - band) * 0.5
		var bg := Vector2(0.004, (row + 0.5) / 8.0)
		strip.call(y0 + pad, y0 + pad + band, 0.0, 1.0, v0, v1)
		strip.call(y0, y0 + pad, bg.x, bg.x, bg.y, bg.y)
		strip.call(y0 + pad + band, y0 + h, bg.x, bg.x, bg.y, bg.y)
