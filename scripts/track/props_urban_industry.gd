extends RefCounted
## Harbour, industry and airport props (vertex colour material). Long objects lie along x.

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_urban_kit.gd")

const RED := Color(1.0, 0.14, 0.10)
const LAMP := Vector2(3.2, 0.4)
const NEON := Vector2(1.6, 0.4)
const CARGO := [Color(0.72, 0.20, 0.12), Color(0.10, 0.33, 0.58), Color(0.14, 0.46, 0.34), Color(0.86, 0.56, 0.10), Color(0.56, 0.58, 0.60), Color(0.42, 0.14, 0.30), Color(0.12, 0.52, 0.56)]

## One shipping container, 6.1 x 2.6 x 2.44, standing on base.
static func _container(g: Geo, base: Vector3, col: Color, detail: int, yaw := 0.0) -> void:
	var L := 6.1
	var H := 2.6
	var W := 2.44
	var b := Basis(Vector3.UP, yaw)
	K.box(g, base + Vector3(0, H * 0.5, 0), Vector3(L, H, W), col, K.METAL, yaw)
	if detail <= 0:
		return
	var dk := col.darkened(0.28)
	# corrugation ribs on both long sides
	var n := 10 if detail > 1 else 6
	for s: float in [-1.0, 1.0]:
		for i in n:
			var x := -L * 0.5 + 0.35 + (i + 0.5) * (L - 0.7) / n
			K.panel(g, base + b * Vector3(x, H * 0.5, s * (W * 0.5 + 0.012)), (L - 0.7) / n * 0.45, H - 0.36, dk if i % 1 == 0 else col, K.METAL, yaw + (0.0 if s > 0 else PI))
		if detail > 1:
			for y: float in [0.09, H - 0.09]:
				K.panel(g, base + b * Vector3(0, y, s * (W * 0.5 + 0.02)), L, 0.18, col.lightened(0.14), K.METAL, yaw + (0.0 if s > 0 else PI))
			for x: float in [-L * 0.5 + 0.1, L * 0.5 - 0.1]:
				K.panel(g, base + b * Vector3(x, H * 0.5, s * (W * 0.5 + 0.025)), 0.2, H, col.lightened(0.1), K.METAL, yaw + (0.0 if s > 0 else PI))
	if detail > 1:
		# doors with lock rods
		for z: float in [-0.75, -0.3, 0.3, 0.75]:
			K.panel(g, base + b * Vector3(L * 0.5 + 0.015, H * 0.5, z), 0.06, H - 0.3, Color(0.75, 0.76, 0.78), K.METAL, yaw + PI * 0.5)
		K.panel(g, base + b * Vector3(L * 0.5 + 0.012, H * 0.5, 0), 0.04, H - 0.2, K.DARK, K.MAT, yaw + PI * 0.5)

static func container_single(g: Geo, v: int, far: bool) -> void:
	var col: Color = CARGO[(v * 2) % 7]
	_container(g, Vector3.ZERO, col, 0 if far else 2)
	if far:
		return
	K.text(g, ["MARTI", "POYRAZ", "LODOS"][v % 3], Vector3(0, 1.45, 1.255), 0.75, Color(0.94, 0.94, 0.92), Vector2(0.0, 0.5))

static func container_stack(g: Geo, v: int, rng: RandomNumberGenerator) -> void:
	var heights := [[3, 2], [2, 3], [3, 1]]
	var k := rng.randi()
	for c in 2:
		var x := (c - 0.5) * 6.35
		for row in 2:
			var z := (row - 0.5) * 2.6
			var n: int = heights[(v + row) % 3][c]
			for f in n:
				var col: Color = CARGO[(k + c * 3 + row * 5 + f * 2) % 7]
				var off := rng.randf_range(-0.12, 0.12)
				_container(g, Vector3(x + off, f * 2.62, z), col, 0 if row == 0 and f < n - 1 else (2 if row == 1 and f == 0 else 1))
				if row == 1 and (f + c) % 2 == 0:
					K.text(g, ["MARTI", "POYRAZ", "LODOS", "KUZEY"][(k + f + c) % 4], Vector3(x + off, f * 2.62 + 1.45, z + 1.26), 0.62, Color(0.93, 0.93, 0.9), Vector2(0.0, 0.5))

static func gantry_crane(g: Geo, v: int) -> void:
	var col: Color = [Color(0.95, 0.70, 0.08), Color(0.90, 0.42, 0.08), Color(0.12, 0.42, 0.72)][v % 3]
	var H := 17.0
	var span := 11.0
	for x: float in [-span, span]:
		for z: float in [-3.4, 3.4]:
			K.beam(g, Vector3(x, 0.9, z), Vector3(x, H, z * 0.45), 0.75, col, K.GLOSS)
			K.box(g, Vector3(x, 0.55, z), Vector3(0.9, 0.5, 2.0), K.DARK, K.METAL)
			for dz: float in [-0.65, 0.65]:
				K.tube(g, Vector3(x - 0.25, 0.42, z + dz), Vector3(x + 0.25, 0.42, z + dz), 0.42, 9, K.RUBBER, K.MAT, true)
		K.beam(g, Vector3(x, 2.4, -3.2), Vector3(x, 2.4, 3.2), 0.5, col, K.GLOSS)
		K.beam(g, Vector3(x, 2.6, -3.1), Vector3(x, 12.0, 1.9), 0.25, col)
		K.beam(g, Vector3(x, 2.6, 3.1), Vector3(x, 12.0, -1.9), 0.25, col)
	for z: float in [-1.5, 1.5]:
		K.box(g, Vector3(0, H + 0.6, z), Vector3(span * 2.0 + 5.0, 1.4, 0.7), col, K.GLOSS)
	K.box(g, Vector3(3.0, H + 1.7, 0), Vector3(2.6, 1.0, 3.8), K.DARK, K.METAL)
	_container(g, Vector3(3.0, 8.0, 0), CARGO[(v + 1) % 7], 1, PI * 0.5)
	for x: float in [2.2, 3.8]:
		K.beam(g, Vector3(x, 10.7, 0), Vector3(x, H + 1.2, 0), 0.07, K.DARK)
	K.box(g, Vector3(3.0, 10.9, 0), Vector3(2.6, 0.45, 5.6), K.DARK, K.METAL)
	# operator cab, walkway railing, lamps, hazard stripes
	K.bblock(g, Vector3(-4.0, H - 2.4, 0), Vector3(2.4, 2.3, 2.4), 0.3, K.WHITE, K.GLOSS)
	K.panel(g, Vector3(-4.0, H - 1.0, 1.22), 1.9, 1.0, Color(0.55, 0.85, 1.0), Vector2(0.5, 0.1))
	for z: float in [-2.2, 2.2]:
		K.beam(g, Vector3(-span - 2.4, H + 2.2, z), Vector3(span + 2.4, H + 2.2, z), 0.09, K.STEEL)
		for i in 9:
			var x := -span - 2.4 + i * (span * 2.0 + 4.8) / 8.0
			K.beam(g, Vector3(x, H + 1.2, z), Vector3(x, H + 2.2, z), 0.07, K.STEEL)
	for x: float in [-11.0, 11.0]:
		K.box(g, Vector3(x, 8.0, 2.55), Vector3(0.6, 0.3, 0.4), Color(1.0, 0.90, 0.66), LAMP)
	for x: float in [-13.4, 13.4]:
		K.box(g, Vector3(x, H + 1.55, 0), Vector3(0.45, 0.45, 0.45), RED, LAMP)
		for i in 3:
			K.panel(g, Vector3(x - signf(x) * (0.35 + i * 0.5), H + 0.6, 1.87), 0.24, 1.4, K.DARK)
	for x: float in [-7.0, -1.0, 7.0]:
		K.box(g, Vector3(x, H - 0.2, 0), Vector3(0.8, 0.2, 0.8), Color(1.0, 0.95, 0.82), LAMP)
	K.text(g, ["VİNÇ 1", "VİNÇ 2", "VİNÇ 3"][v % 3], Vector3(-6.0, H + 0.6, 1.87), 0.85, K.DARK, Vector2(0.0, 0.5))

static func harbor_crane(g: Geo, v: int) -> void:
	# ship-to-shore crane, boom reaching away from the road (-z)
	var col: Color = [Color(0.88, 0.22, 0.12), Color(0.14, 0.38, 0.70), Color(0.95, 0.68, 0.08)][v % 3]
	var white := Color(0.90, 0.90, 0.88)
	for x: float in [-8.0, 8.0]:
		for z: float in [-7.0, 7.0]:
			K.beam(g, Vector3(x, 1.2, z), Vector3(x, 32.0, z), 1.2, col, K.GLOSS)
			K.box(g, Vector3(x, 0.7, z), Vector3(3.6, 1.0, 1.2), K.DARK, K.METAL)
			for dx: float in [-1.2, 0.0, 1.2]:
				K.tube(g, Vector3(x + dx, 0.45, z - 0.35), Vector3(x + dx, 0.45, z + 0.35), 0.45, 8, K.RUBBER, K.MAT, true)
		K.beam(g, Vector3(x, 13.0, -7), Vector3(x, 13.0, 7), 0.8, col, K.GLOSS)
		K.beam(g, Vector3(x, 31.6, -7), Vector3(x, 31.6, 7), 0.8, col, K.GLOSS)
		K.beam(g, Vector3(x, 13.0, 7), Vector3(x, 31.0, -7), 0.45, col)
	for z: float in [-7.0, 7.0]:
		K.beam(g, Vector3(-8, 13.0, z), Vector3(8, 13.0, z), 0.8, col, K.GLOSS)
		K.beam(g, Vector3(-8, 31.6, z), Vector3(8, 31.6, z), 0.8, col, K.GLOSS)
	# boom and backreach girders
	for x: float in [-2.4, 2.4]:
		K.box(g, Vector3(x, 33.0, -10.0), Vector3(0.8, 1.8, 46.0), white, K.GLOSS)
		K.beam(g, Vector3(x, 33.0, -5), Vector3(x * 0.6, 49.0, 0), 0.7, col, K.GLOSS)
		K.beam(g, Vector3(x * 0.6, 49.0, 0), Vector3(x, 33.6, -28), 0.22, K.STEEL)
		K.beam(g, Vector3(x * 0.6, 49.0, 0), Vector3(x, 33.6, 11), 0.22, K.STEEL)
		K.beam(g, Vector3(x, 33.0, 5), Vector3(x * 0.6, 49.0, 0), 0.5, col)
		K.beam(g, Vector3(x * 0.6, 49.0, 0), Vector3(x, 33.6, -16), 0.18, K.STEEL)
	K.beam(g, Vector3(-1.5, 49.0, 0), Vector3(1.5, 49.0, 0), 0.7, col)
	K.box(g, Vector3(0, 49.8, 0), Vector3(0.7, 0.7, 0.7), RED, LAMP)
	K.bblock(g, Vector3(0, 33.9, 9.0), Vector3(7.0, 3.6, 6.0), 0.4, col.darkened(0.15), K.GLOSS)
	K.box(g, Vector3(0, 33.0, -33.0), Vector3(5.6, 0.7, 0.8), white, K.GLOSS)
	for x: float in [-2.8, 2.8]:
		K.box(g, Vector3(x, 34.3, -32.8), Vector3(0.5, 0.5, 0.5), RED, LAMP)
	K.text(g, ["MARTI LİMAN", "POYRAZ LİMAN", "KUZEY LİMAN"][v % 3], Vector3(0, 35.8, 12.05), 0.75, Color.WHITE, Vector2(0.9, 0.3))
	for i in 5:
		K.panel(g, Vector3(-2.4 + i * 1.2, 34.5, 12.02), 0.7, 0.6, Color(1.0, 0.82, 0.5), Vector2(0.75, 0.2))
	# trolley, cab, spreader and load
	K.box(g, Vector3(0, 31.9, -18.0), Vector3(4.4, 0.8, 3.0), K.DARK, K.METAL)
	K.bblock(g, Vector3(2.6, 29.4, -17.0), Vector3(1.9, 2.1, 1.9), 0.25, white, K.GLOSS)
	K.panel(g, Vector3(2.6, 30.5, -16.03), 1.5, 1.0, Color(0.55, 0.85, 1.0), Vector2(0.5, 0.1))
	for x: float in [-1.6, 1.6]:
		K.beam(g, Vector3(x, 20.4, -18), Vector3(x, 31.6, -18), 0.08, K.DARK)
	K.box(g, Vector3(0, 20.2, -18), Vector3(6.2, 0.4, 2.5), K.DARK, K.METAL)
	_container(g, Vector3(0, 17.4, -18), CARGO[(v + 2) % 7], 1)
	K.beam(g, Vector3(-8, 14.0, 7.7), Vector3(-8, 31.0, 7.7), 0.12, K.DARK)
	for x: float in [-8.0, 8.0]:
		for y: float in [13.9, 26.0]:
			K.box(g, Vector3(x, y, 7.75), Vector3(0.7, 0.35, 0.35), Color(1.0, 0.94, 0.8), LAMP)

static func ship_cargo(g: Geo, v: int, rng: RandomNumberGenerator) -> void:
	var hull: Color = [Color(0.10, 0.18, 0.34), Color(0.14, 0.14, 0.16), Color(0.08, 0.32, 0.32)][v % 3]
	var keel := Color(0.60, 0.14, 0.10)
	var st := [[-37.0, 5.4], [-32.0, 7.0], [24.0, 7.0], [32.0, 4.6], [39.0, 0.05]]
	for i in st.size() - 1:
		var x0: float = st[i][0]
		var x1: float = st[i + 1][0]
		var w0: float = st[i][1]
		var w1: float = st[i + 1][1]
		var top0 := 9.6 if x0 >= 24.0 else 7.4
		var top1 := 9.6 if x1 > 24.0 else 7.4
		for s: float in [-1.0, 1.0]:
			var pts := [[Vector3(x0, 0, s * w0 * 0.82), Vector3(x1, 0, s * w1 * 0.82)], [Vector3(x0, 2.2, s * w0), Vector3(x1, 2.2, s * w1)],
					[Vector3(x0, 2.7, s * w0), Vector3(x1, 2.7, s * w1)], [Vector3(x0, top0, s * w0 * 1.02), Vector3(x1, top1, s * w1 * 1.04)]]
			for k in 3:
				var col: Color = [keel, Color(0.9, 0.9, 0.88), hull][k]
				if s > 0.0:
					g.quad(pts[k][0], pts[k][1], pts[k + 1][1], pts[k + 1][0], col, K.GLOSS)
				else:
					g.quad(pts[k][1], pts[k][0], pts[k + 1][0], pts[k + 1][1], col, K.GLOSS)
		g.quad(Vector3(x0, top0, w0), Vector3(x1, top1, w1), Vector3(x1, top1, -w1), Vector3(x0, top0, -w0), Color(0.45, 0.20, 0.16))
	g.quad(Vector3(-37, 0, -4.43), Vector3(-37, 0, 4.43), Vector3(-37, 7.4, 5.5), Vector3(-37, 7.4, -5.5), hull.darkened(0.1), K.GLOSS)
	# superstructure at the stern
	var white := Color(0.90, 0.91, 0.90)
	K.bblock(g, Vector3(-28, 7.4, 0), Vector3(9, 10.0, 11), 0.5, white, K.GLOSS)
	K.box(g, Vector3(-27.6, 18.5, 0), Vector3(6.0, 2.2, 14.0), white, K.GLOSS)
	K.box(g, Vector3(-32.0, 19.0, 0), Vector3(3.0, 6.0, 4.0), Color(0.85, 0.30, 0.10), K.GLOSS)
	K.panel(g, Vector3(-27.6, 18.7, 7.02), 5.6, 1.1, Color(0.6, 0.85, 1.0), Vector2(0.45, 0.1))
	for f in 3:
		K.panel(g, Vector3(-28, 9.4 + f * 3.0, 5.53), 7.6, 1.0, Color(1.0, 0.82, 0.52), Vector2(0.7, 0.2))
		for i in 6:
			K.panel(g, Vector3(-31.2 + i * 1.3, 9.4 + f * 3.0, 5.56), 0.55, 1.05, white, K.GLOSS)
		K.box(g, Vector3(-28, 8.5 + f * 3.0, 5.9), Vector3(10, 0.16, 0.8), K.STEEL, K.METAL)
	# deck cargo
	var bays := 7
	var bl := 49.0 / bays
	for i in bays:
		var x := -20.0 + (i + 0.5) * bl
		for row in 4:
			var z := -4.0 + row * 2.66
			var tiers := 1 + (rng.randi() % 3)
			for t in tiers:
				_container(g, Vector3(x, 7.45 + t * 2.62, z), CARGO[rng.randi() % 7], 1 if row == 3 and i % 2 == 0 and t == tiers - 1 else 0)
	K.beam(g, Vector3(33, 9.6, 0), Vector3(33, 19, 0), 0.4, white)
	K.box(g, Vector3(33, 19.3, 0), Vector3(0.6, 0.6, 0.6), Color(1.0, 0.95, 0.8), LAMP)
	K.box(g, Vector3(-32.0, 22.3, 0), Vector3(0.6, 0.6, 0.6), RED, LAMP)
	for s: float in [-1.0, 1.0]:
		K.text(g, ["MARTI", "POYRAZ", "LODOS"][v % 3], Vector3(16.0, 5.0, s * 7.2), 2.0, Color(0.95, 0.95, 0.93), Vector2(0.0, 0.5), 0.0 if s > 0 else PI)
	for i in 12:
		K.panel(g, Vector3(-31.0 + i * 1.2, 5.4, 7.16), 0.4, 0.4, Color(1.0, 0.85, 0.55), Vector2(0.9, 0.2))

static func warehouse(g: Geo, v: int, far: bool) -> void:
	var wall: Color = [Color(0.66, 0.68, 0.70), Color(0.70, 0.46, 0.34), Color(0.46, 0.56, 0.66)][v % 3]
	var roof: Color = [Color(0.56, 0.20, 0.14), Color(0.30, 0.34, 0.40), Color(0.78, 0.80, 0.82)][v % 3]
	var w := 24.0
	var d := 14.0
	var h := 7.0
	var r := 2.8
	K.stand(g, Vector3.ZERO, Vector3(w, h, d), wall)
	for s: float in [-1.0, 1.0]:
		var e0 := Vector3(-w * 0.5 - 0.3, h, s * (d * 0.5 + 0.5))
		var e1 := Vector3(w * 0.5 + 0.3, h, s * (d * 0.5 + 0.5))
		var r0 := Vector3(-w * 0.5 - 0.3, h + r, 0)
		var r1 := Vector3(w * 0.5 + 0.3, h + r, 0)
		if s > 0:
			g.quad(e0, e1, r1, r0, roof, K.METAL)
		else:
			g.quad(e1, e0, r0, r1, roof.darkened(0.12), K.METAL)
		var x := s * w * 0.5
		g.tri(Vector3(x, h, s * d * 0.5), Vector3(x, h, -s * d * 0.5), Vector3(x, h + r, 0), wall)
	var z := d * 0.5
	for i in 6:
		K.panel(g, Vector3(-9.5 + i * 3.8, 5.0, -z - 0.04), 1.8, 0.9, Color(1.0, 0.80, 0.50) if i % 3 == v else K.PANE, Vector2(0.6, 0.2) if i % 3 == v else K.GLASS, PI)
	K.panel(g, Vector3(-9.0, 1.3, -z - 0.04), 1.4, 2.6, K.DARK, K.METAL, PI)
	for i in 3:
		var x := -7.4 + i * 7.4
		K.panel(g, Vector3(x, 2.35, z + 0.04), 4.6, 4.7, Color(0.24, 0.27, 0.32) if i != v % 3 else Color(1.0, 0.74, 0.38), K.METAL if i != v % 3 else Vector2(0.55, 0.4))
	if far:
		return
	for i in 3:
		var x := -7.4 + i * 7.4
		if i != v % 3:
			for k in 7:
				K.panel(g, Vector3(x, 0.55 + k * 0.62, z + 0.06), 4.6, 0.07, K.DARK)
		K.box(g, Vector3(x, 4.85, z + 0.18), Vector3(5.0, 0.3, 0.36), K.DARK, K.METAL)
		for sx: float in [-2.4, 2.4]:
			K.stand(g, Vector3(x + sx, 0, z + 0.12), Vector3(0.22, 4.7, 0.24), Color(0.95, 0.72, 0.1))
		K.box(g, Vector3(x, 5.35, z + 0.3), Vector3(0.6, 0.22, 0.4), Color(1.0, 0.86, 0.55), LAMP)
	for i in 25:
		for sz: float in [-1.0, 1.0]:
			K.panel(g, Vector3(-w * 0.5 + 0.5 + i * (w - 1.0) / 24.0, h * 0.5, sz * (d * 0.5 + 0.015)), 0.1, h, wall.darkened(0.14), K.METAL, 0.0 if sz > 0 else PI)
	K.box(g, Vector3(0, 0.5, z + 0.5), Vector3(w, 1.0 * 0.3, 1.0), K.CONCRETE)
	for i in 4:
		K.bblock(g, Vector3(-7.5 + i * 5.0, h + r - 0.45, 0), Vector3(1.4, 0.9, 1.6), 0.25, K.STEEL, K.METAL)
	K.panel(g, Vector3(0, 6.1, z + 0.08), 9.0, 1.1, Color(0.06, 0.08, 0.14))
	K.text(g, ["ANBAR 3", "DEPO 7", "AMBAR 5"][v % 3], Vector3(0, 6.1, z + 0.12), 0.72, Color(1.0, 0.8, 0.2), NEON)

static func silo(g: Geo, v: int) -> void:
	var col: Color = [Color(0.82, 0.83, 0.84), Color(0.84, 0.78, 0.64), Color(0.66, 0.72, 0.78)][v % 3]
	var n := 12
	for i in 3:
		var x := (i - 1) * 5.6
		var h := 17.0 + (1.5 if (i + v) % 2 == 0 else 0.0)
		K.cyl(g, Vector3(x, 2.4, 0), 2.7, 2.7, h, n, col.darkened(0.03 * i), K.METAL, false)
		K.cyl(g, Vector3(x, 2.4 + h, 0), 2.75, 0.5, 1.6, n, col.darkened(0.16), K.METAL)
		K.cyl(g, Vector3(x, 0.0, 0), 1.0, 2.6, 2.4, n, col.darkened(0.3), K.METAL, false)
		for k in range(1, 6):
			K.cyl(g, Vector3(x, 2.4 + h * k / 6.0, 0), 2.76, 2.76, 0.16, n, col.darkened(0.18), K.METAL, false)
		for a: float in [0.4, 2.74, 3.54, 5.88]:
			K.beam(g, Vector3(x + cos(a) * 2.45, 0, sin(a) * 2.45), Vector3(x + cos(a) * 2.45, 2.6, sin(a) * 2.45), 0.24, K.STEEL)
	K.box(g, Vector3(0, 21.4, 0), Vector3(14, 0.5, 1.2), K.STEEL, K.METAL)
	for z: float in [-0.65, 0.65]:
		K.beam(g, Vector3(-7, 22.5, z), Vector3(7, 22.5, z), 0.08, K.DARK)
		for i in 8:
			K.beam(g, Vector3(-7 + i * 2.0, 21.6, z), Vector3(-7 + i * 2.0, 22.5, z), 0.06, K.DARK)
	K.stand(g, Vector3(8.8, 0, 0), Vector3(1.4, 23.0, 1.4), Color(0.90, 0.68, 0.14), K.METAL)
	K.bblock(g, Vector3(8.8, 22.4, 0), Vector3(2.2, 1.6, 2.2), 0.3, col.darkened(0.2), K.METAL)
	K.tube(g, Vector3(8.8, 22.6, 0), Vector3(6.0, 21.7, 0), 0.3, 7, K.STEEL)
	K.box(g, Vector3(8.8, 24.3, 0), Vector3(0.4, 0.4, 0.4), RED, LAMP)
	for x: float in [-5.6, 0.0, 5.6]:
		K.box(g, Vector3(x, 3.1, 2.85), Vector3(0.5, 0.22, 0.3), Color(1.0, 0.80, 0.45), LAMP)
	K.beam(g, Vector3(0, 0, 2.95), Vector3(0, 20.0, 2.95), 0.09, K.DARK)
	K.beam(g, Vector3(0.55, 0, 2.95), Vector3(0.55, 20.0, 2.95), 0.09, K.DARK)
	for i in 28:
		K.box(g, Vector3(0.27, 0.5 + i * 0.7, 2.95), Vector3(0.55, 0.06, 0.06), K.DARK)

static func _tank(g: Geo, c: Vector3, r: float, h: float, col: Color) -> void:
	var n := 18
	K.cyl(g, c, r, r, h, n, col, K.GLOSS, false)
	K.cyl(g, c + Vector3(0, h, 0), r, 0.3, r * 0.22, n, col.darkened(0.12), K.METAL)
	K.cyl(g, c + Vector3(0, h - 0.15, 0), r + 0.12, r + 0.12, 0.3, n, K.STEEL, K.METAL, false)
	K.cyl(g, c + Vector3(0, h * 0.55, 0), r + 0.04, r + 0.04, 0.7, n, Color(0.80, 0.18, 0.12), K.GLOSS, false)
	for i in 10:
		var a := 1.1 + i * 0.11
		var p := c + Vector3(cos(a) * (r + 0.4), 0.4 + i * h / 10.0, sin(a) * (r + 0.4))
		K.box(g, p, Vector3(0.9, 0.14, 0.7), K.DARK, K.METAL, -a)
		K.beam(g, p + Vector3(0, 1.0, 0), p + Vector3(cos(a + 0.11) - cos(a), 0, sin(a + 0.11) - sin(a)) * (r + 0.4) + Vector3(0, h / 10.0 + 1.0, 0), 0.07, K.STEEL)
	K.box(g, c + Vector3(0, h + r * 0.22 + 0.25, 0), Vector3(0.4, 0.4, 0.4), RED, LAMP)

static func tank_farm(g: Geo, v: int) -> void:
	var col: Color = [Color(0.88, 0.89, 0.90), Color(0.80, 0.77, 0.68), Color(0.66, 0.76, 0.72)][v % 3]
	_tank(g, Vector3(-7.0, 0, -2.0), 6.0, 8.5, col)
	_tank(g, Vector3(6.5, 0, -3.5), 5.0, 10.5, col.darkened(0.06))
	_tank(g, Vector3(4.0, 0, 6.0), 3.0, 5.5, col.darkened(0.02))
	for y: float in [0.8, 1.45]:
		K.tube(g, Vector3(-13.0, y, 6.5), Vector3(0.6, y, 6.5), 0.26, 7, Color(0.95, 0.70, 0.10) if y > 1.0 else K.STEEL)
		K.tube(g, Vector3(-7.0, y, 4.0), Vector3(-7.0, y, 6.5), 0.26, 7, Color(0.95, 0.70, 0.10) if y > 1.0 else K.STEEL)
	for i in 6:
		K.stand(g, Vector3(-12.0 + i * 2.4, 0, 6.5), Vector3(0.22, 0.6, 0.22), K.DARK)
	K.box(g, Vector3(0, 0.45, 9.3), Vector3(27, 0.9, 0.35), K.CONCRETE)
	for x: float in [-12.5, 12.5]:
		K.beam(g, Vector3(x, 0, 8.6), Vector3(x, 5.0, 8.6), 0.16, K.STEEL)
		K.box(g, Vector3(x, 5.1, 8.6), Vector3(0.7, 0.35, 0.45), Color(1.0, 0.90, 0.66), LAMP)

static func chimney_stack(g: Geo, v: int) -> void:
	var h := 38.0 + v * 3.0
	var n := 14
	var red := Color(0.80, 0.16, 0.10)
	var bands := 7
	for i in bands:
		var r0 := lerpf(2.3, 1.4, float(i) / bands)
		var r1 := lerpf(2.3, 1.4, float(i + 1) / bands)
		var col := Color(0.90, 0.89, 0.86) if i % 2 == 0 else red
		if i < 3:
			col = Color(0.66, 0.62, 0.58)
		K.cyl(g, Vector3(0, h * i / bands, 0), r0, r1, h / bands, n, col, K.MAT, false)
	K.cyl(g, Vector3(0, h, 0), 1.6, 1.6, 0.6, n, K.DARK, K.METAL, false)
	K.cyl(g, Vector3(0, h - 0.3, 0), 1.2, 1.2, 0.5, n, Color(0.04, 0.03, 0.03))
	for y: float in [h - 1.0, h * 0.55]:
		var r := lerpf(2.3, 1.4, y / h) + 0.3
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			K.box(g, Vector3(cos(a) * r, y, sin(a) * r), Vector3(0.4, 0.4, 0.4), RED, LAMP)
		K.cyl(g, Vector3(0, y - 0.55, 0), r + 0.1, r + 0.1, 0.18, n, K.DARK, K.METAL, false)
	K.stand(g, Vector3(4.2, 0, 0), Vector3(4.5, 4.5, 5.0), Color(0.58, 0.42, 0.34))
	K.box(g, Vector3(4.2, 4.7, 0), Vector3(4.9, 0.35, 5.4), K.DARK, K.METAL)
	K.tube(g, Vector3(2.4, 3.2, 0), Vector3(1.0, 3.2, 0), 0.8, 9, K.STEEL)
	K.panel(g, Vector3(4.2, 2.6, 2.52), 2.8, 1.2, Color(1.0, 0.76, 0.42), Vector2(0.6, 0.3))

static func pipes(g: Geo, v: int) -> void:
	var cols := [Color(0.95, 0.70, 0.10), Color(0.72, 0.75, 0.78), Color(0.16, 0.55, 0.40), Color(0.78, 0.22, 0.14), Color(0.20, 0.42, 0.72)]
	for x: float in [-7.0, 0.0, 7.0]:
		for z: float in [-1.5, 1.5]:
			K.beam(g, Vector3(x, 0, z), Vector3(x, 5.6, z), 0.3, K.STEEL)
		for y: float in [3.6, 5.4]:
			K.beam(g, Vector3(x, y, -1.7), Vector3(x, y, 1.7), 0.22, K.STEEL)
	var n := 9
	var list := [[4.05, -1.0, 0.42], [4.0, 0.05, 0.3], [4.1, 1.0, 0.46], [5.8, -0.8, 0.28], [5.9, 0.7, 0.36]]
	for i in list.size():
		var p: Array = list[i]
		var col: Color = cols[(i + v * 2) % 5]
		K.tube(g, Vector3(-9.0, p[0], p[1]), Vector3(9.0, p[0], p[1]), p[2], n, col, K.GLOSS)
		for x: float in [-4.5, 3.0]:
			K.tube(g, Vector3(x, p[0], p[1]), Vector3(x + 0.3, p[0], p[1]), p[2] + 0.09, n, col.darkened(0.3), K.METAL, true)
		if i < 3:
			K.tube(g, Vector3(9.0, p[0], p[1]), Vector3(9.0, 0, p[1]), p[2], n, col, K.GLOSS)
			K.tube(g, Vector3(-9.0, p[0], p[1]), Vector3(-9.0, 0, p[1]), p[2], n, col, K.GLOSS)
			K.blob_joint(g, Vector3(9.0, p[0], p[1]), p[2], col)
			K.blob_joint(g, Vector3(-9.0, p[0], p[1]), p[2], col)
	# valve wheel and a warning lamp
	K.tube(g, Vector3(1.5, 4.1, 1.45), Vector3(1.5, 4.1, 1.9), 0.09, 6, K.DARK)
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		K.beam(g, Vector3(1.5 + cos(a) * 0.5, 4.1 + sin(a) * 0.5, 1.9), Vector3(1.5 + cos(b) * 0.5, 4.1 + sin(b) * 0.5, 1.9), 0.1, Color(0.85, 0.12, 0.1))
	K.box(g, Vector3(-7.0, 5.95, 1.5), Vector3(0.3, 0.35, 0.3), Color(1.0, 0.6, 0.1), LAMP)

static func hangar(g: Geo, v: int) -> void:
	var col: Color = [Color(0.72, 0.76, 0.80), Color(0.80, 0.72, 0.58), Color(0.54, 0.66, 0.62)][v % 3]
	var w := 30.0
	var d := 22.0
	var n := 14
	var pts := PackedVector2Array()
	for i in n + 1:
		var a := PI * i / n
		pts.append(Vector2(cos(a) * w * 0.5, 4.0 + sin(a) * 6.5))
	# arched roof and walls
	for i in n:
		var p := pts[i]
		var q := pts[i + 1]
		var c := col.darkened(0.12) if i % 2 == 1 else col
		g.quad(Vector3(p.x, p.y, d * 0.5), Vector3(p.x, p.y, -d * 0.5), Vector3(q.x, q.y, -d * 0.5), Vector3(q.x, q.y, d * 0.5), c, K.METAL)
		for s: float in [-1.0, 1.0]:
			var mid := Vector3(0, 4.0, s * d * 0.5)
			var a3 := Vector3(p.x, p.y, s * d * 0.5)
			var b3 := Vector3(q.x, q.y, s * d * 0.5)
			if s > 0:
				g.tri(mid, a3, b3, col.darkened(0.08), K.METAL)
			else:
				g.tri(mid, b3, a3, col.darkened(0.2), K.METAL)
	for x: float in [-w * 0.5, w * 0.5]:
		K.stand(g, Vector3(x * 0.992, 0, 0), Vector3(0.4, 4.0, d), col.darkened(0.1), K.METAL)
	K.panel(g, Vector3(0, 2.0, -d * 0.5), w, 4.0, col.darkened(0.2), K.METAL, PI)
	# open hangar mouth: lit interior with sliding doors half open
	K.panel(g, Vector3(0, 3.6, d * 0.5 - 1.2), w - 1.0, 7.2, Color(0.20, 0.17, 0.14), Vector2(0.3, 0.8))
	for s: float in [-1.0, 1.0]:
		K.box(g, Vector3(s * 11.2, 3.6, d * 0.5), Vector3(7.4, 7.2, 0.4), col.lightened(0.08), K.METAL)
		K.stand(g, Vector3(s * 14.8, 0, d * 0.5), Vector3(0.6, 4.6, 0.6), col.darkened(0.15))
	K.box(g, Vector3(0, 7.45, d * 0.5), Vector3(28.0, 0.5, 0.6), Color(0.95, 0.70, 0.10), K.METAL)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			K.panel(g, Vector3(s * (8.2 + i * 1.2), 3.6, d * 0.5 + 0.22), 0.12, 7.0, col.darkened(0.2), K.METAL)
		K.panel(g, Vector3(s * 11.2, 5.4, d * 0.5 + 0.24), 6.0, 0.8, Color(1.0, 0.82, 0.52), Vector2(0.6, 0.2))
	for x: float in [-5.0, 0.0, 5.0]:
		K.box(g, Vector3(x, 6.9, d * 0.5 - 1.0), Vector3(1.4, 0.2, 0.5), Color(1.0, 0.93, 0.78), LAMP)
	# a little service cart inside
	K.bblock(g, Vector3(-3.5, 0.35, d * 0.5 - 0.6), Vector3(3.0, 1.1, 1.6), 0.25, Color(0.95, 0.72, 0.1), K.GLOSS)
	for x: float in [-4.5, -2.5]:
		K.tube(g, Vector3(x, 0.38, d * 0.5 - 0.5), Vector3(x, 0.38, d * 0.5 + 0.3), 0.38, 8, K.RUBBER, K.MAT, true)
	K.text(g, ["HANGAR 1", "HANGAR 2", "HANGAR 3"][v % 3], Vector3(0, 9.0, d * 0.5 + 0.1), 1.2, Color(0.10, 0.14, 0.26), Vector2(0.0, 0.5))
	K.box(g, Vector3(0, 10.8, 0), Vector3(0.5, 0.5, 0.5), RED, LAMP)

static func control_tower(g: Geo, v: int) -> void:
	var col: Color = [Color(0.88, 0.88, 0.86), Color(0.84, 0.76, 0.62), Color(0.66, 0.74, 0.80)][v % 3]
	var n := 10
	K.cyl(g, Vector3.ZERO, 3.0, 2.2, 24.0, n, col, K.MAT, false)
	K.cyl(g, Vector3(0, 24.0, 0), 2.2, 4.4, 2.0, n, col.darkened(0.15), K.MAT, false)
	K.cyl(g, Vector3(0, 26.0, 0), 4.6, 4.6, 0.7, n, col)
	K.cyl(g, Vector3(0, 26.7, 0), 3.8, 4.7, 3.0, n, Color(0.30, 0.72, 0.80), Vector2(0.5, 0.08), false)
	K.cyl(g, Vector3(0, 29.7, 0), 5.0, 5.0, 0.7, n, col, K.MAT, false)
	K.cyl(g, Vector3(0, 30.4, 0), 5.0, 2.0, 0.9, n, col.darkened(0.2))
	K.beam(g, Vector3(0, 31.3, 0), Vector3(0, 36.0, 0), 0.22, K.STEEL)
	K.box(g, Vector3(0, 36.2, 0), Vector3(0.6, 0.6, 0.6), RED, LAMP)
	for i in n:
		var a := TAU * i / n
		var d := Vector3(cos(a), 0, -sin(a))
		K.beam(g, d * 3.85 + Vector3(0, 26.7, 0), d * 4.75 + Vector3(0, 29.7, 0), 0.16, col)
		K.beam(g, d * 4.9 + Vector3(0, 26.7, 0), d * 4.9 + Vector3(0, 27.7, 0), 0.07, K.DARK)
		var b := TAU * (i + 1) / n
		K.beam(g, d * 4.9 + Vector3(0, 27.7, 0), Vector3(cos(b), 0, -sin(b)) * 4.9 + Vector3(0, 27.7, 0), 0.07, K.DARK)
	K.beam(g, Vector3(2.2, 30.8, 0), Vector3(2.2, 34.0, 0), 0.12, K.STEEL)
	K.tube(g, Vector3(-2.4, 32.0, 0), Vector3(-2.4, 32.0, 0.4), 0.9, 10, K.WHITE, K.GLOSS, true)
	K.beam(g, Vector3(-2.4, 30.8, 0), Vector3(-2.4, 31.4, 0), 0.14, K.STEEL)
	for i in 5:
		var y := 4.0 + i * 4.2
		var r := lerpf(3.0, 2.2, y / 24.0)
		K.box(g, Vector3(0, y, r * 0.93), Vector3(0.7, 1.4, 0.2), Color(1.0, 0.80, 0.46) if i % 2 == 0 else K.PANE, Vector2(0.8, 0.2) if i % 2 == 0 else K.GLASS)
	K.bblock(g, Vector3(0, 0, -1.0), Vector3(12.0, 4.2, 8.0), 0.4, col.darkened(0.06))
	for i in 7:
		K.panel(g, Vector3(-4.8 + i * 1.6, 2.2, 3.03), 1.1, 1.8, Color(1.0, 0.82, 0.52) if (i + v) % 3 != 0 else K.PANE, Vector2(0.65, 0.2) if (i + v) % 3 != 0 else K.GLASS)

static func _wing(g: Geo, root_x: float, root_chord: float, tip_x: float, tip_chord: float, z0: float, z1: float, y0: float, y1: float, th: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		var a := Vector3(root_x, y0, s * z0)
		var b := Vector3(root_x - root_chord, y0, s * z0)
		var c := Vector3(tip_x - tip_chord, y1, s * z1)
		var d := Vector3(tip_x, y1, s * z1)
		var t := Vector3(0, th, 0)
		var q := [a, b, c, d]
		if s < 0:
			q = [d, c, b, a]
		g.quad(q[0] + t, q[1] + t, q[2] + t, q[3] + t, col, K.GLOSS)
		g.quad(q[3], q[2], q[1], q[0], col.darkened(0.2), K.GLOSS)
		for i in 4:
			var p0: Vector3 = q[i]
			var p1: Vector3 = q[(i + 1) % 4]
			g.quad(p1, p0, p0 + t, p1 + t, col.darkened(0.08), K.GLOSS)

static func airliner(g: Geo, v: int) -> void:
	# nose towards +x
	var white := Color(0.93, 0.94, 0.95)
	var acc: Color = [Color(0.08, 0.34, 0.70), Color(0.80, 0.14, 0.12), Color(0.06, 0.52, 0.48)][v % 3]
	var n := 14
	var st := [[-18.0, 4.7, 0.15, 0.15], [-13.0, 4.3, 1.1, 1.1], [-8.0, 4.0, 1.85, 1.85], [0.0, 3.9, 1.95, 1.95], [11.0, 3.9, 1.95, 1.95], [15.0, 3.8, 1.6, 1.6], [17.0, 3.6, 0.95, 1.0], [18.2, 3.45, 0.1, 0.1]]
	K.hull_x(g, st, n, func(f: float) -> Color: return Color(0.66, 0.69, 0.74) if f > 0.56 and f < 0.94 else white)
	_wing(g, 3.5, 7.0, -4.0, 2.0, 1.5, 17.0, 2.9, 4.2, 0.3, Color(0.78, 0.80, 0.84))
	_wing(g, -13.0, 4.0, -17.6, 1.4, 0.7, 6.5, 4.6, 5.2, 0.2, white)
	# fin
	K.slab(g, PackedVector2Array([Vector2(-16.6, 5.2), Vector2(-11.5, 5.2), Vector2(-16.0, 11.6), Vector2(-18.4, 11.6)]), -0.16, 0.16, acc, K.GLOSS)
	for s: float in [-1.0, 1.0]:
		K.tube(g, Vector3(-0.6, 2.2, s * 6.2), Vector3(3.4, 2.2, s * 6.2), 1.0, 12, acc, K.GLOSS, false, 1.15)
		K.tube(g, Vector3(3.3, 2.2, s * 6.2), Vector3(3.45, 2.2, s * 6.2), 0.98, 12, K.DARK, K.METAL, true)
		K.tube(g, Vector3(-2.2, 2.2, s * 6.2), Vector3(-0.6, 2.2, s * 6.2), 0.45, 9, K.STEEL, K.METAL, true, 0.95)
		K.beam(g, Vector3(0.8, 3.0, s * 6.2), Vector3(0.3, 3.3, s * 6.2), 0.35, white)
		K.slab(g, PackedVector2Array([Vector2(-5.9, 4.3), Vector2(-4.4, 4.3), Vector2(-5.9, 5.9), Vector2(-6.6, 5.9)]), s * 17.0 - 0.06, s * 17.0 + 0.06, acc, K.GLOSS)
	# undercarriage
	for p: Array in [[13.0, 0.0], [-1.5, 2.6], [-1.5, -2.6]]:
		K.beam(g, Vector3(p[0], 0.5, p[1]), Vector3(p[0], 2.6, p[1]), 0.24, K.STEEL)
		for dz: float in [-0.32, 0.32]:
			K.tube(g, Vector3(p[0], 0.55, p[1] + dz - 0.17), Vector3(p[0], 0.55, p[1] + dz + 0.17), 0.55, 10, K.RUBBER, K.MAT, true)
	K.box(g, Vector3(-17.3, 11.85, 0), Vector3(0.4, 0.4, 0.4), RED, LAMP)
	for s: float in [-1.0, 1.0]:
		var yaw := 0.0 if s > 0 else PI
		for i in 24:
			var x := -8.0 + i * 0.86
			K.panel(g, Vector3(x, 4.35, s * 1.955), 0.36, 0.48, Color(1.0, 0.84, 0.56) if (i * 7 + v) % 5 < 3 else Color(0.12, 0.2, 0.32), Vector2(0.7, 0.15) if (i * 7 + v) % 5 < 3 else K.GLASS, yaw)
		K.panel(g, Vector3(1.5, 3.72, s * 1.98), 20.0, 0.3, acc, K.GLOSS, yaw)
		K.panel(g, Vector3(14.9, 4.65, s * 1.5), 1.3, 0.55, Color(0.08, 0.14, 0.24), K.GLASS, yaw + s * -0.2)
		for x: float in [-9.3, 12.6]:
			K.panel(g, Vector3(x, 4.0, s * 1.93), 0.7, 1.5, Color(0.70, 0.73, 0.78), K.METAL, yaw)
		K.box(g, Vector3(-4.6, 4.35, s * 17.0), Vector3(0.3, 0.2, 0.2), Color(0.2, 1.0, 0.4) if s > 0 else RED, LAMP)
		K.text(g, ["MARTI", "POYRAZ", "LODOS"][v % 3], Vector3(5.5, 5.2, s * 1.62), 0.8, acc, Vector2(0.1, 0.4), yaw)

static func jet_small(g: Geo, v: int) -> void:
	var white := Color(0.93, 0.93, 0.94)
	var acc: Color = [Color(0.72, 0.56, 0.20), Color(0.12, 0.30, 0.62), Color(0.70, 0.12, 0.14)][v % 3]
	var n := 12
	var st := [[-7.5, 2.4, 0.1, 0.1], [-5.0, 2.3, 0.62, 0.62], [-2.0, 2.1, 0.95, 0.95], [3.5, 2.1, 0.95, 0.95], [6.0, 1.95, 0.62, 0.64], [7.8, 1.8, 0.04, 0.04]]
	K.hull_x(g, st, n, func(f: float) -> Color: return acc if f > 0.56 and f < 0.94 else white)
	_wing(g, 1.5, 3.2, -1.8, 1.1, 0.7, 7.5, 1.55, 1.95, 0.16, Color(0.80, 0.82, 0.85))
	K.slab(g, PackedVector2Array([Vector2(-6.6, 2.7), Vector2(-4.2, 2.7), Vector2(-6.4, 5.3), Vector2(-7.7, 5.3)]), -0.09, 0.09, acc, K.GLOSS)
	_wing(g, -6.2, 1.6, -7.2, 0.8, 0.05, 2.8, 5.2, 5.3, 0.12, white)
	for s: float in [-1.0, 1.0]:
		K.tube(g, Vector3(-5.0, 2.6, s * 1.35), Vector3(-2.4, 2.6, s * 1.35), 0.46, 10, white, K.GLOSS, false, 0.55)
		K.tube(g, Vector3(-2.45, 2.6, s * 1.35), Vector3(-2.35, 2.6, s * 1.35), 0.5, 10, K.DARK, K.METAL, true)
		K.tube(g, Vector3(-5.7, 2.6, s * 1.35), Vector3(-5.0, 2.6, s * 1.35), 0.22, 8, K.STEEL, K.METAL, true, 0.44)
	for p: Array in [[5.2, 0.0], [-0.8, 1.3], [-0.8, -1.3]]:
		K.beam(g, Vector3(p[0], 0.3, p[1]), Vector3(p[0], 1.5, p[1]), 0.14, K.STEEL)
		K.tube(g, Vector3(p[0], 0.32, p[1] - 0.14), Vector3(p[0], 0.32, p[1] + 0.14), 0.32, 9, K.RUBBER, K.MAT, true)
	K.box(g, Vector3(-7.1, 5.5, 0), Vector3(0.24, 0.24, 0.24), RED, LAMP)
	for s: float in [-1.0, 1.0]:
		var yaw := 0.0 if s > 0 else PI
		for i in 6:
			K.panel(g, Vector3(-1.4 + i * 0.85, 2.4, s * 0.945), 0.38, 0.34, Color(1.0, 0.84, 0.56) if i % 3 != 0 else Color(0.12, 0.2, 0.32), Vector2(0.65, 0.15), yaw)
		K.panel(g, Vector3(5.2, 2.45, s * 0.77), 0.9, 0.34, Color(0.08, 0.14, 0.24), K.GLASS, yaw - s * 0.2)

static func runway_light(g: Geo, v: int, far: bool) -> void:
	var col: Color = [Color(0.25, 0.55, 1.0), Color(1.0, 0.72, 0.18), Color(0.2, 1.0, 0.45)][v % 3]
	K.cyl(g, Vector3.ZERO, 0.22, 0.2, 0.08, 5 if far else 8, Color(0.95, 0.72, 0.1))
	K.cyl(g, Vector3(0, 0.08, 0), 0.055, 0.055, 0.36, 4 if far else 6, K.STEEL, K.METAL, false)
	K.cyl(g, Vector3(0, 0.44, 0), 0.14, 0.15, 0.14, 5 if far else 10, col, Vector2(2.2, 0.4), false)
	K.cyl(g, Vector3(0, 0.58, 0), 0.15, 0.02, 0.08, 5 if far else 10, col.lightened(0.3), Vector2(2.2, 0.4))

static func radar(g: Geo, v: int) -> void:
	var col := Color(0.90, 0.90, 0.88)
	var red := Color(0.85, 0.16, 0.10)
	var yaw := [-0.6, 0.35, 1.2][v % 3] as float
	K.bblock(g, Vector3.ZERO, Vector3(7.0, 3.4, 6.0), 0.35, Color(0.74, 0.72, 0.66))
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		K.beam(g, Vector3(cos(a) * 2.4, 3.4, sin(a) * 2.4), Vector3(cos(a) * 1.0, 10.0, sin(a) * 1.0), 0.28, K.STEEL)
		var b := TAU * (i + 1.5) / 4.0
		K.beam(g, Vector3(cos(a) * 2.0, 5.0, sin(a) * 2.0), Vector3(cos(b) * 1.35, 8.0, sin(b) * 1.35), 0.12, K.STEEL)
	K.cyl(g, Vector3(0, 10.0, 0), 1.3, 1.3, 0.8, 10, K.DARK, K.METAL)
	# curved dish
	var basis := Basis(Vector3.UP, yaw)
	var cx := 8
	var ry := 4
	var pt := func(u: float, t: float) -> Vector3:
		var x := (u - 0.5) * 9.0
		var y := (t - 0.5) * 4.2 * (1.0 - 0.45 * pow(absf(u - 0.5) * 2.0, 2.0))
		return basis * Vector3(x, y, 0.06 * x * x + 0.1 * y * y) + Vector3(0, 13.4, 0)
	for i in cx:
		for j in ry:
			var a: Vector3 = pt.call(float(i) / cx, float(j) / ry)
			var b: Vector3 = pt.call(float(i + 1) / cx, float(j) / ry)
			var c: Vector3 = pt.call(float(i + 1) / cx, float(j + 1) / ry)
			var d: Vector3 = pt.call(float(i) / cx, float(j + 1) / ry)
			var cc := red if j == ry - 1 or j == 0 else col
			g.quad(a, b, c, d, cc, K.GLOSS)
			g.quad(b, a, d, c, K.STEEL, K.METAL)
	K.beam(g, Vector3(0, 10.8, 0), pt.call(0.5, 0.5) - basis * Vector3(0, 0, 0.2), 0.6, K.DARK)
	K.beam(g, pt.call(0.5, 0.0), basis * Vector3(0, -0.2, 3.4) + Vector3(0, 13.4, 0), 0.14, K.STEEL)
	K.box(g, basis * Vector3(0, -0.2, 3.5) + Vector3(0, 13.4, 0), Vector3(0.7, 0.5, 0.5), K.DARK, K.METAL, yaw)
	K.box(g, pt.call(0.5, 1.0) + Vector3(0, 0.4, 0), Vector3(0.4, 0.4, 0.4), RED, LAMP)
	for i in cx + 1:
		K.beam(g, pt.call(float(i) / cx, 0.0), pt.call(float(i) / cx, 1.0), 0.09, K.DARK)
	K.panel(g, Vector3(0, 1.5, 3.03), 1.6, 2.6, K.DARK, K.METAL)
	for x: float in [-2.4, 2.4]:
		K.panel(g, Vector3(x, 2.1, 3.03), 1.4, 1.0, Color(1.0, 0.82, 0.52), Vector2(0.65, 0.2))
