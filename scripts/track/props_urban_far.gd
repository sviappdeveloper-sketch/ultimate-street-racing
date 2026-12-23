extends RefCounted
## Distance versions (<= 80 triangles) of the vertex-colour props: silhouette and key colours only.

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_urban_kit.gd")

const RED := Color(1.0, 0.08, 0.05)
const BLUE := Color(0.10, 0.36, 1.0)
const LAMP := Vector2(3.2, 0.4)
const WARM := Color(1.0, 0.80, 0.50)

static func _b(g: Geo, x: float, y: float, z: float, w: float, h: float, d: float, col: Color, e := K.MAT) -> void:
	K.box(g, Vector3(x, y, z), Vector3(w, h, d), col, e)

static func _p(g: Geo, x: float, y: float, z: float, w: float, h: float, col: Color, e := K.MAT) -> void:
	K.panel(g, Vector3(x, y, z), w, h, col, e)

static func _c(g: Geo, base: Vector3, r0: float, r1: float, h: float, n: int, col: Color, e := K.MAT) -> void:
	g.prism(base, r0, r1, h, n, col, e, false)

## Returns false when the prop builds its own distance version.
static func make(g: Geo, name: String, v: int) -> bool:
	match name:
		"neon_block_d":
			var acc: Color = [Color(0.66, 0.32, 1.0), Color(0.42, 1.0, 0.36), Color(1.0, 0.16, 0.56)][v % 3]
			_b(g, 0, 3.5, 0, 17, 7, 11, Color(0.25, 0.23, 0.36))
			_b(g, -2.5, 10.5, -0.6, 11, 7, 10, Color(0.28, 0.26, 0.40))
			_b(g, 2.0, 17.25, 0.2, 12, 6.5, 9, Color(0.31, 0.29, 0.44))
			for p: Array in [[0.0, 6.7, 5.55, 16.4], [-2.5, 13.7, 4.45, 10.4], [2.0, 20.2, 4.75, 11.4]]:
				_p(g, p[0], p[1], p[2], p[3], 0.5, acc, Vector2(1.7, 0.4))
			_p(g, 0, 1.8, 5.55, 14, 2.6, WARM, Vector2(0.7, 0.3))
			for p: Array in [[-6.0, 10.5, 4.45], [-1.0, 10.5, 4.45], [0.0, 17.2, 4.75], [4.5, 17.2, 4.75]]:
				_p(g, p[0], p[1], p[2], 2.0, 2.4, WARM, Vector2(0.65, 0.2))
		"container_stack":
			var cols := [Color(0.72, 0.20, 0.12), Color(0.10, 0.33, 0.58), Color(0.14, 0.46, 0.34), Color(0.86, 0.56, 0.10)]
			var heights := [[3, 2], [2, 3], [3, 1]]
			for c in 2:
				var h: float = heights[v][c] * 2.62
				_b(g, (c - 0.5) * 6.35, h * 0.5, 1.3, 6.1, h, 2.44, cols[(v + c) % 4], K.METAL)
				h = heights[(v + 1) % 3][c] * 2.62
				_b(g, (c - 0.5) * 6.35, h * 0.5, -1.3, 6.1, h, 2.44, cols[(v + c + 2) % 4], K.METAL)
		"gantry_crane":
			var col: Color = [Color(0.95, 0.70, 0.08), Color(0.90, 0.42, 0.08), Color(0.12, 0.42, 0.72)][v]
			for x: float in [-11.0, 11.0]:
				_b(g, x, 8.5, 1.8, 0.8, 17, 0.8, col)
				_b(g, x, 8.5, -1.8, 0.8, 17, 0.8, col)
			_b(g, 0, 17.6, 0, 27, 1.4, 3.6, col)
			_b(g, 3, 9.3, 0, 2.4, 2.6, 6.1, K.DARK)
		"harbor_crane":
			var col: Color = [Color(0.88, 0.22, 0.12), Color(0.14, 0.38, 0.70), Color(0.95, 0.68, 0.08)][v]
			for x: float in [-8.0, 8.0]:
				for z: float in [-7.0, 7.0]:
					K.beam(g, Vector3(x, 0, z), Vector3(x, 32, z), 1.3, col)
			_b(g, 0, 33.0, -10, 5.6, 1.8, 46, K.WHITE)
			_b(g, 0, 33.9, 9, 7, 3.6, 6, col.darkened(0.15))
			K.beam(g, Vector3(0, 33, -5), Vector3(0, 49, 0), 1.2, col)
		"ship_cargo":
			var hull: Color = [Color(0.10, 0.18, 0.34), Color(0.14, 0.14, 0.16), Color(0.08, 0.32, 0.32)][v]
			K.slab(g, PackedVector2Array([Vector2(-37, 0), Vector2(33, 0), Vector2(39, 9.6), Vector2(-37, 7.4)]), -7, 7, hull, K.GLOSS)
			_b(g, -28, 14, 0, 9, 12, 11, K.WHITE)
			_b(g, -16, 10.5, 0, 12, 6, 11, Color(0.72, 0.20, 0.12))
			_b(g, -2, 9.5, 0, 14, 4, 11, Color(0.14, 0.46, 0.34))
			_b(g, 14, 10.8, 0, 14, 6.6, 11, Color(0.86, 0.56, 0.10))
		"silo":
			var col: Color = [Color(0.82, 0.83, 0.84), Color(0.84, 0.78, 0.64), Color(0.66, 0.72, 0.78)][v]
			for i in 3:
				var x := (i - 1) * 5.6
				_c(g, Vector3(x, 0, 0), 2.7, 2.7, 19.5, 6, col, K.METAL)
				_c(g, Vector3(x, 19.5, 0), 2.75, 0.0, 1.6, 6, col.darkened(0.16), K.METAL)
			_b(g, 8.8, 11.8, 0, 1.4, 23.6, 1.4, Color(0.90, 0.68, 0.14))
		"tank_farm":
			var col: Color = [Color(0.88, 0.89, 0.90), Color(0.80, 0.77, 0.68), Color(0.66, 0.76, 0.72)][v]
			for t: Array in [[-7.0, -2.0, 6.0, 8.5], [6.5, -3.5, 5.0, 10.5], [4.0, 6.0, 3.0, 5.5]]:
				var c := Vector3(t[0], 0, t[1])
				_c(g, c, t[2], t[2], t[3], 8, col, K.GLOSS)
				_c(g, c + Vector3(0, t[3], 0), t[2], 0.0, t[2] * 0.22, 8, col.darkened(0.12), K.METAL)
		"chimney_stack":
			var h := 38.0 + v * 3.0
			for i in 5:
				var r0 := lerpf(2.3, 1.4, i / 5.0)
				var r1 := lerpf(2.3, 1.4, (i + 1) / 5.0)
				_c(g, Vector3(0, h * i / 5.0, 0), r0, r1, h / 5.0, 5, Color(0.80, 0.16, 0.10) if i % 2 == 1 else Color(0.90, 0.89, 0.86))
			_b(g, 0, h + 0.3, 0, 1.6, 0.6, 1.6, RED, LAMP)
			_b(g, 4.2, 2.3, 0, 4.5, 4.6, 5, Color(0.58, 0.42, 0.34))
		"pipes":
			for x: float in [-7.0, 7.0]:
				_b(g, x, 2.8, 0, 0.4, 5.6, 3.2, K.STEEL)
			_b(g, 0, 4.05, -0.9, 18, 0.8, 0.8, Color(0.95, 0.70, 0.10), K.GLOSS)
			_b(g, 0, 4.1, 0.9, 18, 0.9, 0.9, Color(0.16, 0.55, 0.40), K.GLOSS)
			_b(g, 0, 5.85, 0, 18, 0.6, 1.8, Color(0.20, 0.42, 0.72), K.GLOSS)
		"hangar":
			var col: Color = [Color(0.72, 0.76, 0.80), Color(0.80, 0.72, 0.58), Color(0.54, 0.66, 0.62)][v]
			var pts := PackedVector2Array([Vector2(-15, 0), Vector2(15, 0), Vector2(15, 4), Vector2(10.5, 8.6), Vector2(0, 10.5), Vector2(-10.5, 8.6), Vector2(-15, 4)])
			K.slab(g, pts, -11, 11, col, K.METAL)
			_p(g, 0, 3.6, 11.05, 15, 7.2, Color(0.16, 0.14, 0.12))
		"control_tower":
			var col: Color = [Color(0.88, 0.88, 0.86), Color(0.84, 0.76, 0.62), Color(0.66, 0.74, 0.80)][v]
			_c(g, Vector3.ZERO, 3.0, 2.2, 24, 6, col)
			_c(g, Vector3(0, 24, 0), 2.2, 4.6, 2.7, 6, col.darkened(0.15))
			_c(g, Vector3(0, 26.7, 0), 3.8, 4.7, 3.0, 6, Color(0.30, 0.72, 0.80), Vector2(0.5, 0.1))
			_c(g, Vector3(0, 29.7, 0), 5.0, 0.0, 2.2, 6, col)
			_b(g, 0, 2.1, -1.0, 12, 4.2, 8, col.darkened(0.06))
			_b(g, 0, 34, 0, 0.4, 4.4, 0.4, K.STEEL)
		"airliner":
			var acc: Color = [Color(0.08, 0.34, 0.70), Color(0.80, 0.14, 0.12), Color(0.06, 0.52, 0.48)][v]
			var white := Color(0.93, 0.94, 0.95)
			var st := [[-18.0, 4.7, 0.2, 0.2], [-9.0, 4.0, 1.85, 1.85], [13.0, 3.9, 1.95, 1.95], [18.2, 3.4, 0.1, 0.1]]
			K.hull_x(g, st, 6, func(_f: float) -> Color: return white)
			for s: float in [-1.0, 1.0]:
				var a := Vector3(3.5, 3.1, s * 1.5)
				var b := Vector3(-3.5, 3.1, s * 1.5)
				var c := Vector3(-6, 4.3, s * 17)
				var d := Vector3(-4, 4.3, s * 17)
				g.quad(a, b, c, d, white.darkened(0.15), K.GLOSS)
				g.quad(d, c, b, a, white.darkened(0.3), K.GLOSS)
				_b(g, 1.4, 2.2, s * 6.2, 4, 1.9, 1.9, acc, K.GLOSS)
			K.slab(g, PackedVector2Array([Vector2(-16.6, 5), Vector2(-11.5, 5), Vector2(-16, 11.8), Vector2(-18.4, 11.8)]), -0.16, 0.16, acc, K.GLOSS)
		"jet_small":
			var acc: Color = [Color(0.72, 0.56, 0.20), Color(0.12, 0.30, 0.62), Color(0.70, 0.12, 0.14)][v]
			var white := Color(0.93, 0.93, 0.94)
			var st := [[-7.5, 2.4, 0.1, 0.1], [-3.0, 2.1, 0.95, 0.95], [4.0, 2.1, 0.95, 0.95], [7.8, 1.8, 0.04, 0.04]]
			K.hull_x(g, st, 6, func(_f: float) -> Color: return white)
			for z: Array in [[0.6, 7.5], [-0.6, -7.5]]:
				var a := Vector3(1.5, 1.65, z[0])
				var b := Vector3(-1.7, 1.65, z[0])
				var c := Vector3(-2.9, 1.95, z[1])
				var d := Vector3(-1.8, 1.95, z[1])
				g.quad(a, b, c, d, white.darkened(0.15), K.GLOSS)
				g.quad(d, c, b, a, white.darkened(0.3), K.GLOSS)
			K.slab(g, PackedVector2Array([Vector2(-6.6, 2.7), Vector2(-4.2, 2.7), Vector2(-6.4, 5.5), Vector2(-7.7, 5.5)]), -0.09, 0.09, acc, K.GLOSS)
		"radar":
			_b(g, 0, 1.7, 0, 7, 3.4, 6, Color(0.74, 0.72, 0.66))
			_c(g, Vector3(0, 3.4, 0), 2.2, 0.8, 7.4, 4, K.STEEL, K.METAL)
			var yaw: float = [-0.6, 0.35, 1.2][v]
			var b := Basis(Vector3.UP, yaw)
			var p := [b * Vector3(-4.5, -1.6, 0.6), b * Vector3(4.5, -1.6, 0.6), b * Vector3(4.5, 1.6, 0.8), b * Vector3(-4.5, 1.6, 0.8)]
			var up := Vector3(0, 13.4, 0)
			g.quad(p[0] + up, p[1] + up, p[2] + up, p[3] + up, Color(0.90, 0.80, 0.78), K.GLOSS)
			g.quad(p[1] + up, p[0] + up, p[3] + up, p[2] + up, K.STEEL, K.METAL)
			_b(g, 0, 11.4, 0, 0.7, 1.4, 0.7, K.DARK)
		"grandstand":
			var accent: Color = [Color(0.80, 0.14, 0.12), Color(0.08, 0.36, 0.70), Color(0.95, 0.62, 0.06)][v]
			var base := Color(0.64, 0.64, 0.66)
			var seats := [Color(0.82, 0.16, 0.12), Color(0.92, 0.92, 0.90), Color(0.10, 0.36, 0.70)]
			for i in 3:
				var y0 := 1.2 + 1.6 * i
				var z0 := 4.2 - 3.0 * i
				g.quad(Vector3(-13, y0, z0), Vector3(13, y0, z0), Vector3(13, y0 + 1.6, z0 - 3.0), Vector3(-13, y0 + 1.6, z0 - 3.0), seats[(i + v) % 3], K.GLOSS)
			_b(g, 0, 0.65, 4.4, 26, 1.3, 0.35, base)
			_b(g, 0, 3.2, -5.0, 26, 6.4, 0.3, base.darkened(0.12))
			g.quad(Vector3(-13.6, 9.4, 4.4), Vector3(13.6, 9.4, 4.4), Vector3(13.6, 10.9, -5.8), Vector3(-13.6, 10.9, -5.8), K.WHITE, K.GLOSS)
			g.quad(Vector3(-13.6, 10.9, -5.8), Vector3(13.6, 10.9, -5.8), Vector3(13.6, 9.4, 4.4), Vector3(-13.6, 9.4, 4.4), Color(0.40, 0.42, 0.48))
			_p(g, 0, 9.2, 4.45, 27.3, 0.8, accent, K.GLOSS)
			for x: float in [-12.4, 12.4]:
				_b(g, x, 5.6, -5.2, 0.4, 11.2, 0.4, K.STEEL)
		"pit_building":
			var accent: Color = [Color(0.80, 0.12, 0.12), Color(0.08, 0.34, 0.68), Color(0.06, 0.48, 0.40)][v]
			_b(g, 0, 2.3, -0.6, 32, 4.6, 8, K.WHITE)
			_b(g, 0, 4.8, 0.3, 32.8, 0.45, 10.6, accent, K.GLOSS)
			_b(g, 0, 6.8, -1.4, 32, 3.6, 6, K.WHITE)
			_b(g, 13.5, 10.6, -1.5, 4, 3.2, 4, K.WHITE)
			_p(g, 0, 1.9, 3.45, 30, 3.6, Color(0.24, 0.26, 0.32), K.METAL)
			_p(g, 0, 6.9, 1.65, 31, 2.3, WARM.lerp(Color(0.3, 0.55, 0.7), 0.5), Vector2(0.45, 0.15))
		"marshal_post":
			var col: Color = [Color(0.95, 0.45, 0.04), Color(0.16, 0.45, 0.74), Color(0.80, 0.14, 0.12)][v]
			_b(g, 0, 0.5, 0, 2.8, 1.0, 2.2, K.WHITE)
			_b(g, 0, 2.8, 0, 3.2, 0.3, 2.6, col, K.GLOSS)
			_b(g, 0, 1.8, -1.0, 2.6, 1.7, 0.15, col.darkened(0.4))
			_b(g, 0, 3.1, 0.6, 0.34, 0.3, 0.34, Color(1.0, 0.65, 0.05), LAMP)
		"podium":
			_b(g, 0, 1.2, 0.2, 2.0, 1.7, 1.8, K.WHITE)
			_b(g, -2.05, 1.0, 0.2, 2.0, 1.3, 1.8, K.WHITE)
			_b(g, 2.05, 0.85, 0.2, 2.0, 1.0, 1.8, K.WHITE)
			_b(g, 0, 2.2, -1.7, 8, 4.4, 0.3, Color(0.10, 0.12, 0.22))
			_p(g, 0, 3.75, -1.53, 7.6, 0.85, Color(0.80, 0.10, 0.12), Vector2(0.35, 0.3))
		"gas_station":
			var brand: Color = [Color(0.86, 0.16, 0.10), Color(0.08, 0.46, 0.72), Color(0.10, 0.56, 0.34)][v]
			_b(g, 0, 5.3, 2, 14, 1.0, 8, K.WHITE)
			_p(g, 0, 5.3, 6.05, 14, 0.4, brand, Vector2(0.6, 0.3))
			for x: float in [-4.5, 4.5]:
				_b(g, x, 2.4, 2, 0.5, 4.8, 0.5, K.WHITE)
			_b(g, 0, 2.0, -5, 12, 4.0, 4.5, Color(0.82, 0.80, 0.76))
			_p(g, -1.5, 1.55, -2.72, 7.6, 2.6, WARM, Vector2(0.75, 0.2))
			_b(g, 8.6, 3.6, 4.5, 2.0, 7.2, 0.55, brand)
		"roadworks":
			_b(g, 0.6, 0.78, 0, 2.2, 0.32, 0.08, RED, Vector2(0.6, 0.4))
			_b(g, 3.0, 2.35, -0.45, 2.1, 1.15, 0.14, K.DARK)
			_p(g, 3.0, 2.35, -0.36, 1.6, 0.22, Color(1.0, 0.66, 0.05), LAMP)
			_b(g, 3.0, 0.9, -0.5, 1.5, 1.4, 0.5, Color(1.0, 0.82, 0.05))
			for i in 3:
				_c(g, Vector3(-2.2 + i * 0.75, 0, 0.9 - i * 0.25), 0.18, 0.03, 0.75, 4, Color(1.0, 0.40, 0.04), Vector2(0.45, 0.4))
		"yacht":
			var stripe: Color = [Color(0.08, 0.20, 0.45), Color(0.62, 0.10, 0.10), Color(0.08, 0.34, 0.34)][v]
			K.slab(g, PackedVector2Array([Vector2(-8, 0), Vector2(7, 0), Vector2(9.6, 2.1), Vector2(-8, 1.5)]), -2.3, 2.3, K.WHITE, K.GLOSS)
			_p(g, -1, 0.35, 2.34, 13, 0.6, stripe, K.GLOSS)
			_b(g, -0.8, 2.3, 0, 8.6, 1.6, 3.6, K.WHITE, K.GLOSS)
			_b(g, -1.6, 3.7, 0, 3.8, 1.2, 2.7, K.WHITE, K.GLOSS)
			_p(g, -1, 2.4, 1.82, 6.6, 0.6, WARM, Vector2(0.6, 0.1))
		"pier":
			_b(g, 0, 0.9, 0, 4, 0.2, 24, Color(0.50, 0.36, 0.22))
			for z: float in [-10.0, 0.0, 10.0]:
				_b(g, 0, 0.0, z, 3.8, 1.6, 0.4, Color(0.28, 0.20, 0.14))
				_b(g, 1.9, 3.25, z, 0.3, 0.34, 0.3, WARM, LAMP)
		"lighthouse":
			var band: Color = [Color(0.82, 0.12, 0.10), Color(0.10, 0.28, 0.55), Color(0.14, 0.15, 0.18)][v]
			for i in 4:
				_c(g, Vector3(0, 2.0 + 5.0 * i, 0), lerpf(2.9, 1.9, i / 4.0), lerpf(2.9, 1.9, (i + 1) / 4.0), 5.0, 6, K.WHITE if i % 2 == 0 else band)
			_c(g, Vector3.ZERO, 4.4, 4.0, 2.0, 6, K.CONCRETE)
			_c(g, Vector3(0, 22.0, 0), 1.6, 1.6, 2.8, 4, Color(1.0, 0.86, 0.45), LAMP)
			_c(g, Vector3(0, 24.8, 0), 2.1, 0.0, 1.9, 4, band)
		"mosque_small_day":
			var stone := Color(0.90, 0.85, 0.74) if v % 2 == 0 else Color(0.93, 0.92, 0.88)
			var lead := Color(0.40, 0.52, 0.62) if v != 2 else Color(0.33, 0.55, 0.50)
			_b(g, 0, 3.5, 0, 12, 7, 11, stone)
			_c(g, Vector3(0, 7.0, 0), 5.0, 4.4, 2.8, 8, lead, K.METAL)
			_c(g, Vector3(0, 9.8, 0), 4.4, 0.0, 3.4, 8, lead, K.METAL)
			_c(g, Vector3(7.6, 0, 2.5), 0.85, 0.72, 19.0, 4, stone)
			_b(g, 7.6, 15.6, 2.5, 2.2, 0.7, 2.2, stone)
			_c(g, Vector3(7.6, 19.0, 2.5), 0.9, 0.0, 5.4, 4, lead, K.METAL)
		"ferris_wheel":
			var c := Vector3(0, 26, 0)
			var cols := [Color(0.86, 0.16, 0.12), Color(0.95, 0.72, 0.1), Color(0.1, 0.5, 0.78)]
			for i in 10:
				var a := TAU * i / 10.0
				var b := TAU * (i + 1) / 10.0
				var p := c + Vector3(cos(a), sin(a), 0) * 22.0
				var q := c + Vector3(cos(b), sin(b), 0) * 22.0
				g.quad(p * 1.0, q, c + (q - c) * 0.95, c + (p - c) * 0.95, K.WHITE, Vector2(0.4, 0.4))
				g.quad(q, p, c + (p - c) * 0.95, c + (q - c) * 0.95, K.WHITE, Vector2(0.4, 0.4))
				if i % 2 == 0:
					_p(g, p.x, p.y - 1.6, 1.0, 2.4, 2.4, cols[(i / 2 + v) % 3], Vector2(0.4, 0.4))
			for d: Vector3 in [Vector3(22, 0, 0), Vector3(0, 22, 0)]:
				var s := Vector3(-d.y, d.x, 0).normalized() * 0.25
				g.quad(c - d - s, c + d - s, c + d + s, c - d + s, K.WHITE, Vector2(0.4, 0.4))
			for x: float in [-10.0, 10.0]:
				K.beam(g, Vector3(x, 0, 2), c, 1.0, Color(0.34, 0.40, 0.62))
		"stadium":
			var accent: Color = [Color(0.82, 0.14, 0.12), Color(0.10, 0.40, 0.78), Color(0.12, 0.55, 0.36)][v]
			var shell := Color(0.86, 0.87, 0.89)
			var ring := func(k: float, y: float) -> PackedVector3Array: return K.oval_ring(Vector3(0, y, 0), 38.0 * k, 29.0 * k, 8)
			K.loft(g, ring.call(0.93, 0.0), ring.call(1.0, 13.0), shell.darkened(0.22))
			K.loft(g, ring.call(1.0, 13.0), ring.call(1.04, 16.0), accent)
			K.loft(g, ring.call(1.04, 16.0), ring.call(0.74, 18.0), shell, K.GLOSS)
			K.loft(g, ring.call(0.74, 18.0), ring.call(0.6, 4.0), accent.darkened(0.4))
			# lit concourse facing the road
			for i in 8:
				_p(g, -14.0 + i * 4.0, 5.0, 29.2, 2.4, 6.0, WARM, Vector2(0.6, 0.2))
		"water_tower":
			var tank: Color = [Color(0.82, 0.84, 0.86), Color(0.45, 0.62, 0.72), Color(0.80, 0.56, 0.42)][v]
			for i in 4:
				var a := TAU * (i + 0.5) / 4.0
				var d := Vector3(cos(a), 0, sin(a))
				K.beam(g, d * 5.0, d * 2.8 + Vector3(0, 18, 0), 0.5, K.STEEL)
			_c(g, Vector3(0, 17.2, 0), 2.0, 4.8, 2.2, 6, tank.darkened(0.2), K.METAL)
			_c(g, Vector3(0, 19.4, 0), 4.8, 4.8, 4.6, 6, tank, K.METAL)
			_c(g, Vector3(0, 24.0, 0), 5.0, 0.0, 2.2, 6, tank.darkened(0.1), K.METAL)
		"telecom_mast":
			var h := 38.0 + v * 3.0
			for k in 3:
				_c(g, Vector3(0, h * k / 3.0, 0), lerpf(1.9, 0.4, k / 3.0), lerpf(1.9, 0.4, (k + 1) / 3.0), h / 3.0, 3, Color(0.85, 0.14, 0.10) if k != 1 else Color(0.92, 0.92, 0.90))
			_b(g, 0, h + 2.5, 0, 0.25, 5, 0.25, K.STEEL)
			_b(g, 0, h + 5.2, 0, 0.7, 0.7, 0.7, RED, LAMP)
		"wind_turbine":
			var white := Color(0.93, 0.94, 0.95)
			_c(g, Vector3.ZERO, 1.7, 0.9, 46, 6, white, K.GLOSS)
			_b(g, 0, 46.1, -0.4, 2, 2, 4.6, white, K.GLOSS)
			for i in 3:
				var a := 0.25 + v * 0.7 + TAU * i / 3.0
				var d := Vector3(sin(a), cos(a), 0)
				var s := Vector3(d.y, -d.x, 0)
				var hub := Vector3(0, 46.1, 2.8)
				g.tri(hub - s * 0.9, hub + d * 19.0, hub + s * 0.9, white, K.GLOSS)
				g.tri(hub + s * 0.9, hub + d * 19.0, hub - s * 0.9, white.darkened(0.18), K.GLOSS)
		"toll_gate":
			var col: Color = [Color(0.10, 0.42, 0.74), Color(0.86, 0.46, 0.08), Color(0.10, 0.54, 0.40)][v]
			_b(g, 0, 1.45, -0.6, 3, 2.9, 2.4, K.WHITE)
			_b(g, 0, 4.6, 0.1, 8, 1.0, 4.2, col, K.GLOSS)
			for x: float in [-3.6, 3.6]:
				_b(g, x, 2.1, -0.9, 0.4, 4.2, 0.4, K.STEEL)
			_p(g, 0, 1.85, 0.62, 2.3, 1.1, WARM, Vector2(0.7, 0.15))
			_p(g, 0, 5.05, 2.25, 8, 0.12, Color.WHITE, Vector2(1.7, 0.4))
		"police_barrier":
			_b(g, 0, 0.82, 0, 3.4, 0.62, 0.12, Color(0.96, 0.96, 0.94), Vector2(0.45, 0.35))
			for x: float in [-1.15, -0.45, 0.45, 1.15]:
				_p(g, x, 0.82, 0.07, 0.36, 0.56, RED, Vector2(0.75, 0.35))
			_b(g, 0, 1.39, 0, 1.9, 0.48, 0.12, Color(0.04, 0.10, 0.36), Vector2(0.25, 0.3))
			_p(g, 0, 1.39, 0.07, 1.3, 0.16, Color.WHITE, Vector2(1.3, 0.3))
			_b(g, -1.34, 1.34, 0, 0.5, 0.45, 0.3, RED if v % 2 == 0 else BLUE, Vector2(3.6, 0.4))
			_b(g, 1.34, 1.34, 0, 0.5, 0.45, 0.3, BLUE if v % 2 == 0 else RED, Vector2(3.6, 0.4))
		"spike_strip":
			_b(g, 0, 0.05, 0, 4.2, 0.1, 0.62, K.RUBBER)
			_p(g, 0, 0.19, 0, 3.9, 0.2, Color(0.82, 0.85, 0.90), Vector2(0.3, 0.3))
			for s: float in [-1.0, 1.0]:
				_b(g, s * 2.3, 0.3, 0, 0.44, 0.6, 0.6, Color(1.0, 0.82, 0.05) if s > 0 else RED, Vector2(2.0, 0.35))
		"speed_camera":
			var col: Color = [Color(0.96, 0.74, 0.06), Color(0.55, 0.57, 0.60), Color(0.95, 0.45, 0.05)][v]
			_b(g, 0, 1.8, 0, 0.22, 3.6, 0.22, K.STEEL)
			_b(g, 0, 4.22, 0, 1.0, 1.25, 0.75, col, Vector2(0.2, 0.35))
			_p(g, 0.2, 4.45, 0.39, 0.32, 0.3, Color(1.0, 0.95, 0.85), Vector2(1.6, 0.1))
			_b(g, 0, 4.95, 0, 0.24, 0.2, 0.24, RED, LAMP)
		_:
			return false
	return true
