extends RefCounted
## Race circuit furniture and police / road-block props (vertex colour material).

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_urban_kit.gd")

const RED := Color(1.0, 0.07, 0.05)
const BLUE := Color(0.10, 0.36, 1.0)
const YELLOW := Color(1.0, 0.82, 0.05)
const LAMP := Vector2(3.6, 0.4)
const NEON := Vector2(1.5, 0.4)
## reflective paint: stays readable at night
const REFL := Vector2(0.45, 0.35)

## One spectator-free seat row colour mix.
const SEATS := [Color(0.82, 0.16, 0.12), Color(0.92, 0.92, 0.90), Color(0.10, 0.36, 0.70), Color(0.95, 0.70, 0.10), Color(0.14, 0.50, 0.32)]

static func police_barrier(g: Geo, v: int) -> void:
	var w := 3.4
	var white := Color(0.96, 0.96, 0.94)
	# main board: red / white chevrons, both faces
	K.box(g, Vector3(0, 0.82, 0), Vector3(w, 0.62, 0.12), white, REFL)
	for face: float in [1.0, -1.0]:
		var z := 0.066 * face
		var n := 6
		for i in n:
			var side := -1.0 if i < n / 2 else 1.0
			var x0 := -w * 0.5 + i * w / n + 0.04
			var sw := w / n * 0.52
			var sl := 0.22 * side * (1.0 if v % 2 == 0 else -1.0)
			var a := Vector3(x0 + maxf(0.0, -sl), 0.53, z)
			var b := Vector3(x0 + maxf(0.0, -sl) + sw, 0.53, z)
			var c := Vector3(x0 + maxf(0.0, sl) + sw, 1.11, z)
			var d := Vector3(x0 + maxf(0.0, sl), 1.11, z)
			if face > 0:
				g.quad(a, b, c, d, RED, Vector2(0.75, 0.35))
			else:
				g.quad(b, a, d, c, RED, Vector2(0.75, 0.35))
	# name board on top
	K.box(g, Vector3(0, 1.39, 0), Vector3(1.9, 0.48, 0.12), Color(0.04, 0.10, 0.36), Vector2(0.25, 0.3))
	for face: float in [0.0, PI]:
		var z := 0.075 if face == 0.0 else -0.075
		K.text(g, ["POLİS", "DUR", "POLİS"][v % 3], Vector3(0, 1.39, z), 0.34, Color.WHITE, Vector2(1.3, 0.3), face, false, 0.2)
	# flashing bar units: red one side, blue the other
	for sx: float in [-1.0, 1.0]:
		var col := RED if (sx < 0) == (v % 2 == 0) else BLUE
		var x := sx * 1.34
		K.box(g, Vector3(x, 1.19, 0), Vector3(0.52, 0.14, 0.34), K.DARK)
		K.bblock(g, Vector3(x, 1.26, 0), Vector3(0.44, 0.30, 0.28), 0.08, col, LAMP)
		for face: float in [1.0, -1.0]:
			K.panel(g, Vector3(x, 1.40, 0.15 * face), 0.20, 0.10, col.lightened(0.55), Vector2(5.0, 0.3), 0.0 if face > 0 else PI)
	# legs and ballast feet
	for x: float in [-1.45, 1.45]:
		K.box(g, Vector3(x, 0.30, 0), Vector3(0.12, 0.50, 0.12), Color(0.55, 0.57, 0.6), K.METAL)
		K.bblock(g, Vector3(x, 0, 0), Vector3(0.34, 0.16, 0.95), 0.06, K.RUBBER)
		K.box(g, Vector3(x, 1.09, 0), Vector3(0.16, 0.1, 0.16), K.DARK)
	K.box(g, Vector3(0, 0.34, 0), Vector3(w - 0.3, 0.16, 0.08), YELLOW, REFL)
	for i in 9:
		for face: float in [1.0, -1.0]:
			K.panel(g, Vector3(-1.4 + i * 0.35, 0.34, 0.043 * face), 0.14, 0.16, K.DARK, K.MAT, 0.0 if face > 0 else PI)
	# cones at both ends
	for x: float in [-2.05, 2.05]:
		_cone(g, Vector3(x, 0, 0.25 * signf(x)), false)

static func spike_strip(g: Geo, v: int) -> void:
	var w := 4.2
	# hazard striped bed
	K.box(g, Vector3(0, 0.035, 0), Vector3(w, 0.07, 0.62), K.RUBBER)
	var n := 14
	for i in n:
		if i % 2 == 0:
			var x0 := -w * 0.5 + i * w / n
			var x1 := x0 + w / n
			for zz: float in [-0.31, 0.19]:
				g.quad(Vector3(x0, 0.074, zz + 0.12), Vector3(x1, 0.074, zz + 0.12), Vector3(x1 + 0.1, 0.074, zz), Vector3(x0 + 0.1, 0.074, zz), YELLOW, Vector2(0.8, 0.4))
	# spikes: two staggered rows of tall steel pyramids with bright tips
	var m := 17
	var steel := Color(0.82, 0.85, 0.90)
	for r in 2:
		for i in m:
			var x := -w * 0.5 + 0.22 + (i + r * 0.5) * (w - 0.55) / m
			var z := (r - 0.5) * 0.24
			var tip := Vector3(x, 0.30, z + (r - 0.5) * 0.08)
			var b := [Vector3(x - 0.07, 0.07, z + 0.07), Vector3(x + 0.07, 0.07, z + 0.07), Vector3(x + 0.07, 0.07, z - 0.07), Vector3(x - 0.07, 0.07, z - 0.07)]
			for k in 4:
				g.tri(b[k], b[(k + 1) % 4], tip, steel.darkened(0.12 * k), Vector2(0.22, 0.25))
	# end units with amber / red warning lamps
	for sx: float in [-1.0, 1.0]:
		var x := sx * (w * 0.5 + 0.2)
		K.bblock(g, Vector3(x, 0, 0), Vector3(0.44, 0.36, 0.75), 0.08, YELLOW, REFL)
		var col := RED if (sx < 0) == (v % 2 == 0) else Color(1.0, 0.55, 0.02)
		K.bblock(g, Vector3(x, 0.36, 0), Vector3(0.28, 0.26, 0.28), 0.07, col, Vector2(5.0, 0.3))
		K.box(g, Vector3(x, 0.20, 0), Vector3(0.46, 0.07, 0.77), K.DARK)

static func _cone(g: Geo, p: Vector3, far: bool) -> void:
	var n := 4 if far else 10
	var orange := Color(1.0, 0.40, 0.04)
	if not far:
		K.stand(g, p, Vector3(0.44, 0.07, 0.44), K.RUBBER)
	K.cyl(g, p + Vector3(0, 0.06, 0), 0.17, 0.12, 0.26, n, orange, REFL, false)
	K.cyl(g, p + Vector3(0, 0.32, 0), 0.12, 0.085, 0.17, n, Color(0.96, 0.96, 0.94), Vector2(0.65, 0.3), false)
	K.cyl(g, p + Vector3(0, 0.49, 0), 0.085, 0.03, 0.24, n, orange, REFL)

static func roadworks(g: Geo, v: int) -> void:
	for i in 3:
		_cone(g, Vector3(-2.2 + i * 0.75, 0, 0.9 - i * 0.25), false)
	# striped barrier
	K.box(g, Vector3(0.6, 0.78, 0), Vector3(2.2, 0.32, 0.08), Color(0.96, 0.96, 0.94), REFL)
	for i in 5:
		var x := -0.4 + i * 0.42
		g.quad(Vector3(x, 0.62, 0.043), Vector3(x + 0.2, 0.62, 0.043), Vector3(x + 0.34, 0.94, 0.043), Vector3(x + 0.14, 0.94, 0.043), RED, Vector2(0.6, 0.4))
	for x: float in [-0.3, 1.5]:
		K.beam(g, Vector3(x, 0, 0.3), Vector3(x, 1.0, 0), 0.08, K.STEEL)
		K.beam(g, Vector3(x, 0, -0.3), Vector3(x, 1.0, 0), 0.08, K.STEEL)
		K.box(g, Vector3(x, 1.08, 0), Vector3(0.18, 0.2, 0.14), Color(1.0, 0.6, 0.05), LAMP)
	# arrow board on a trailer
	var ax := 3.0
	K.stand(g, Vector3(ax, 0.35, -0.5), Vector3(1.5, 0.3, 1.0), YELLOW, K.GLOSS)
	K.box(g, Vector3(ax, 1.25, -0.5), Vector3(0.14, 1.3, 0.14), K.DARK, K.METAL)
	K.box(g, Vector3(ax, 2.35, -0.45), Vector3(2.1, 1.15, 0.14), K.DARK)
	var dir := 1.0 if v % 2 == 0 else -1.0
	var dots := [[-3, 0], [-2, 0], [-1, 0], [0, 0], [1, 0], [2, 0], [3, 0], [1, 2], [2, 1], [1, -2], [2, -1]]
	for d: Array in dots:
		K.panel(g, Vector3(ax + d[0] * 0.24 * dir, 2.35 + d[1] * 0.19, -0.37), 0.15, 0.15, Color(1.0, 0.66, 0.05), LAMP)
	for x: float in [-0.75, 0.75]:
		K.tube(g, Vector3(ax + x * 1.02, 0.28, -0.5), Vector3(ax + x * 1.3, 0.28, -0.5), 0.28, 10, K.RUBBER, K.MAT, true)
	# gravel pile and a warning triangle sign
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		g.tri(Vector3(-2.9 + cos(a) * 0.9, 0, -0.7 - sin(a) * 0.7), Vector3(-2.9 + cos(b) * 0.9, 0, -0.7 - sin(b) * 0.7), Vector3(-2.9, 0.75, -0.7), Color(0.60, 0.50, 0.36).darkened(0.07 * (i % 3)))
	var p := Vector3(-3.0, 0, 0.3)
	K.beam(g, p, p + Vector3(0, 1.2, 0), 0.07, K.STEEL)
	var c := p + Vector3(0, 1.55, 0.03)
	g.tri(c + Vector3(-0.55, -0.4, 0), c + Vector3(0.55, -0.4, 0), c + Vector3(0, 0.55, 0), RED, Vector2(0.7, 0.4))
	g.tri(c + Vector3(-0.37, -0.3, 0.012), c + Vector3(0.37, -0.3, 0.012), c + Vector3(0, 0.34, 0.012), Color(0.96, 0.96, 0.92), Vector2(0.5, 0.4))
	g.tri(c + Vector3(0.55, -0.4, -0.01), c + Vector3(-0.55, -0.4, -0.01), c + Vector3(0, 0.55, -0.01), K.STEEL)
	K.panel(g, c + Vector3(0, -0.03, 0.025), 0.08, 0.3, K.DARK)
	K.panel(g, c + Vector3(0, -0.23, 0.025), 0.08, 0.07, K.DARK)

static func speed_camera(g: Geo, v: int) -> void:
	var col: Color = [Color(0.96, 0.74, 0.06), Color(0.55, 0.57, 0.60), Color(0.95, 0.45, 0.05)][v % 3]
	K.bblock(g, Vector3.ZERO, Vector3(0.7, 0.35, 0.7), 0.08, K.CONCRETE)
	K.cyl(g, Vector3(0, 0.3, 0), 0.14, 0.11, 3.5, 8, K.STEEL, K.METAL, false)
	K.bblock(g, Vector3(0, 3.6, 0), Vector3(1.0, 1.25, 0.75), 0.14, col, Vector2(0.2, 0.35))
	# lens, flash unit
	K.tube(g, Vector3(-0.18, 4.45, 0.33), Vector3(-0.18, 4.45, 0.47), 0.21, 12, K.DARK, K.METAL, true)
	K.panel(g, Vector3(-0.18, 4.45, 0.475), 0.2, 0.2, Color(0.30, 0.65, 1.0), Vector2(1.2, 0.05))
	K.panel(g, Vector3(0.24, 4.45, 0.383), 0.3, 0.3, Color(1.0, 0.95, 0.85), Vector2(1.6, 0.1))
	K.panel(g, Vector3(0, 3.92, 0.384), 0.72, 0.28, K.DARK, K.GLOSS)
	K.box(g, Vector3(0, 4.95, 0), Vector3(0.22, 0.18, 0.22), RED, LAMP)
	K.text(g, "RADAR", Vector3(0, 3.92, 0.40), 0.19, Color(1.0, 0.95, 0.8), Vector2(1.2, 0.3))
	K.box(g, Vector3(0, 4.88, 0.18), Vector3(1.1, 0.07, 0.85), K.DARK, K.METAL)
	K.box(g, Vector3(0, 2.0, 0.14), Vector3(0.62, 0.62, 0.06), Color(0.96, 0.96, 0.92), REFL)
	K.text(g, "110", Vector3(0, 2.0, 0.18), 0.25, K.DARK, Vector2(0.0, 0.5))
	for s: float in [-1.0, 1.0]:
		K.panel(g, Vector3(0, 2.0 + s * 0.27, 0.176), 0.6, 0.07, RED, Vector2(0.6, 0.3))
		K.panel(g, Vector3(s * 0.27, 2.0, 0.176), 0.07, 0.6, RED, Vector2(0.6, 0.3))

static func tyre_wall(g: Geo, v: int, far: bool) -> void:
	var w := 4.0
	var cols := [RED, Color(0.95, 0.95, 0.92), BLUE, YELLOW]
	if far:
		for i in 4:
			var c: Color = cols[(i + v) % 2 * (1 if v % 3 != 2 else 2)]
			K.box(g, Vector3(-w * 0.5 + 0.5 + i, 0.45, 0), Vector3(1.0, 0.9, 0.7), c if i % 2 == 0 else K.RUBBER)
		return
	var n := 6
	for i in n:
		var x := -w * 0.5 + (i + 0.5) * w / n
		for k in 3:
			var band: bool = k == 1
			var c: Color = cols[((i / 2) % 2) * (1 if v % 3 == 0 else (2 if v % 3 == 1 else 3))]
			var y := 0.02 + k * 0.30
			K.cyl(g, Vector3(x, y, 0), 0.33, 0.33, 0.27, 9, c if band else K.RUBBER, K.GLOSS if band else K.MAT, false)
			if k == 2:
				# tyre top ring with a dark centre
				for s in 9:
					var a := TAU * s / 9.0
					var b := TAU * (s + 1) / 9.0
					var p := Vector3(x, y + 0.27, 0)
					var da := Vector3(cos(a), 0, -sin(a))
					var db := Vector3(cos(b), 0, -sin(b))
					g.quad(p + da * 0.17, p + da * 0.33, p + db * 0.33, p + db * 0.17, K.RUBBER.lightened(0.06))
					g.tri(p + Vector3(0, -0.08, 0), p + da * 0.17, p + db * 0.17, Color(0.02, 0.02, 0.02))

static func catch_fence(g: Geo, v: int, far: bool) -> void:
	# 6 m segment along x with the top cranked towards the road
	var post := Color(0.50, 0.53, 0.57)
	for x: float in [-3.0, 0.0, 3.0]:
		if far and x > 0.0:
			pass
		K.beam(g, Vector3(x, 0, 0), Vector3(x, 3.4, 0), 0.14, post)
		K.beam(g, Vector3(x, 3.4, 0), Vector3(x, 4.1, 0.55), 0.12, post)
	for p: Vector2 in ([Vector2(1.2, 0), Vector2(3.3, 0)] if far else [Vector2(1.1, 0), Vector2(1.55, 0), Vector2(2.0, 0), Vector2(2.45, 0), Vector2(2.9, 0), Vector2(3.35, 0), Vector2(3.75, 0.27), Vector2(4.08, 0.53)]):
		var y := p.x
		var z := p.y + 0.08
		g.quad(Vector3(-3, y - 0.018, z), Vector3(3, y - 0.018, z), Vector3(3, y + 0.018, z), Vector3(-3, y + 0.018, z), K.STEEL, K.METAL)
		g.quad(Vector3(3, y - 0.018, z), Vector3(-3, y - 0.018, z), Vector3(-3, y + 0.018, z), Vector3(3, y + 0.018, z), K.STEEL, K.METAL)
	K.box(g, Vector3(0, 0.45, 0), Vector3(6.0, 0.9, 0.28), K.CONCRETE)
	if far:
		return
	var i := 0
	var x := -2.75
	while x < 2.9:
		if i % 6 != 5:
			for f: float in [1.0, -1.0]:
				g.quad(Vector3(x - 0.012 * f, 0.9, 0.075), Vector3(x + 0.012 * f, 0.9, 0.075), Vector3(x + 0.012 * f, 3.4, 0.075), Vector3(x - 0.012 * f, 3.4, 0.075), K.STEEL, K.METAL)
		x += 0.5
		i += 1
	for k in 6:
		K.panel(g, Vector3(-2.5 + k, 0.62, 0.145), 1.0, 0.3, RED if k % 2 == v % 2 else Color(0.94, 0.94, 0.92), K.GLOSS)

static func marshal_post(g: Geo, v: int) -> void:
	var col: Color = [Color(0.95, 0.45, 0.04), Color(0.16, 0.45, 0.74), Color(0.80, 0.14, 0.12)][v % 3]
	K.stand(g, Vector3.ZERO, Vector3(2.8, 1.0, 2.2), Color(0.90, 0.90, 0.88))
	K.panel(g, Vector3(0, 0.55, 1.11), 2.8, 0.45, col, K.GLOSS)
	for x: float in [-1.3, 1.3]:
		for z: float in [-1.0, 1.0]:
			K.beam(g, Vector3(x, 1.0, z), Vector3(x, 2.65, z), 0.1, K.STEEL)
	K.bblock(g, Vector3(0, 2.65, 0), Vector3(3.2, 0.28, 2.6), 0.1, col, K.GLOSS)
	K.panel(g, Vector3(0, 1.8, -1.0), 2.6, 1.5, col.darkened(0.45))
	K.box(g, Vector3(0, 3.1, 0.6), Vector3(0.34, 0.3, 0.34), Color(1.0, 0.65, 0.05), LAMP)
	K.panel(g, Vector3(0, 1.8, -1.02), 2.6, 1.5, col.darkened(0.3), K.MAT, PI)
	K.text(g, "PİST 7" if v == 0 else ("PİST 3" if v == 1 else "PİST 5"), Vector3(0, 0.55, 1.13), 0.3, Color.WHITE, Vector2(0.6, 0.3))
	K.panel(g, Vector3(0, 2.0, -0.97), 1.3, 0.8, Color(0.05, 0.06, 0.08), K.GLOSS)
	K.panel(g, Vector3(0, 2.0, -0.95), 1.05, 0.55, [Color(0.2, 1.0, 0.3), YELLOW, Color(0.2, 1.0, 0.3)][v % 3], Vector2(1.8, 0.3))
	K.beam(g, Vector3(0, 1.0, 1.0), Vector3(1.6, 1.0, 1.0), 0.05, K.STEEL)
	# flags in a rack
	for i in 3:
		var x := -1.1 + i * 0.28
		K.beam(g, Vector3(x, 1.0, 0.95), Vector3(x, 2.3, 1.15), 0.035, K.DARK)
		var fc: Color = [YELLOW, BLUE, RED][i]
		var a := Vector3(x, 1.95, 1.10)
		var b := Vector3(x + 0.26, 1.9, 1.11)
		var c := Vector3(x + 0.26, 2.2, 1.155)
		var d := Vector3(x, 2.28, 1.147)
		g.quad(a, b, c, d, fc, REFL)
		g.quad(b, a, d, c, fc, REFL)
	K.cyl(g, Vector3(1.0, 1.0, 0.4), 0.14, 0.14, 0.55, 8, RED, K.GLOSS)

static func podium(g: Geo, v: int) -> void:
	var base := Color(0.10, 0.12, 0.22)
	K.stand(g, Vector3.ZERO, Vector3(8.0, 0.35, 3.6), Color(0.30, 0.31, 0.36))
	var steps := [[0.0, 1.35, "1", Color(0.95, 0.72, 0.18)], [-2.05, 0.95, "2", Color(0.80, 0.82, 0.86)], [2.05, 0.65, "3", Color(0.80, 0.50, 0.26)]]
	for s: Array in steps:
		K.bblock(g, Vector3(s[0], 0.35, 0.2), Vector3(2.0, s[1], 1.8), 0.1, Color(0.92, 0.92, 0.94), K.GLOSS)
		K.panel(g, Vector3(s[0], 0.35 + s[1] - 0.14, 1.11), 1.8, 0.1, s[3], Vector2(0.5, 0.3))
		K.text(g, s[2], Vector3(s[0], 0.35 + s[1] * 0.46, 1.12), s[1] * 0.55, s[3], Vector2(0.6, 0.3), 0.0, false, 0.2)
	K.stand(g, Vector3(0, 0, -1.7), Vector3(8.0, 4.4, 0.3), base)
	K.panel(g, Vector3(0, 3.75, -1.54), 7.6, 0.85, Color(0.80, 0.10, 0.12) if v % 2 == 0 else Color(0.08, 0.36, 0.66), Vector2(0.35, 0.3))
	K.text(g, ["BOĞAZ KUPASI", "ŞİMŞEK KUPASI", "POYRAZ KUPASI"][v % 3], Vector3(0, 3.75, -1.52), 0.48, Color.WHITE, Vector2(1.0, 0.3))
	for x: float in [-2.7, 0.0, 2.7]:
		K.beam(g, Vector3(x, 0, -3.0), Vector3(x, 3.6, -1.86), 0.16, K.STEEL)
		K.beam(g, Vector3(x, 0, -1.9), Vector3(x, 4.3, -1.9), 0.14, K.STEEL)
	for x: float in [-4.0, 4.0]:
		K.beam(g, Vector3(x, 0, -1.5), Vector3(x, 5.0, -1.5), 0.16, K.STEEL)
		K.box(g, Vector3(x, 5.15, -1.45), Vector3(0.42, 0.3, 0.3), Color(1.0, 0.95, 0.82), LAMP)
	for i in 16:
		for r in 3:
			if (i + r) % 2 == 0:
				K.panel(g, Vector3(-3.75 + i * 0.5, 2.3 + r * 0.3, -1.54), 0.5, 0.3, Color(0.88, 0.88, 0.9))
	# cup on the top step
	var gold := Color(1.0, 0.76, 0.22)
	K.cyl(g, Vector3(0.6, 1.70, 0.5), 0.16, 0.1, 0.12, 8, K.DARK)
	K.cyl(g, Vector3(0.6, 1.82, 0.5), 0.05, 0.05, 0.22, 6, gold, K.GLOSS, false)
	K.cyl(g, Vector3(0.6, 2.04, 0.5), 0.07, 0.24, 0.36, 10, gold, Vector2(0.15, 0.2), false)
	for s: float in [-1.0, 1.0]:
		K.beam(g, Vector3(0.6 + s * 0.2, 2.34, 0.5), Vector3(0.6 + s * 0.36, 2.22, 0.5), 0.04, gold, K.GLOSS)
		K.beam(g, Vector3(0.6 + s * 0.36, 2.22, 0.5), Vector3(0.6 + s * 0.14, 2.1, 0.5), 0.04, gold, K.GLOSS)

static func flood_light(g: Geo, v: int, far: bool) -> void:
	var H := 24.0 + v * 2.0
	var n := 5 if far else 8
	K.cyl(g, Vector3.ZERO, 0.45, 0.22, H, n, K.STEEL, K.METAL, false)
	var rows := 3 if v % 3 != 1 else 4
	var cols := 5
	K.box(g, Vector3(0, H + rows * 0.36, 0), Vector3(cols * 0.82 + 0.3, rows * 0.72 + 0.25, 0.3), K.DARK, K.METAL)
	if far:
		K.panel(g, Vector3(0, H + rows * 0.36, 0.17), cols * 0.8, rows * 0.66, Color(1.0, 0.96, 0.86), Vector2(2.6, 0.4))
		return
	for r in rows:
		for c in cols:
			var p := Vector3((c - (cols - 1) * 0.5) * 0.82, H + 0.36 + r * 0.72, 0.17)
			K.box(g, p, Vector3(0.66, 0.56, 0.1), K.STEEL, K.METAL)
			K.panel(g, p + Vector3(0, 0, 0.06), 0.52, 0.44, Color(1.0, 0.96, 0.86), LAMP)
		K.box(g, Vector3(0, H + 0.02 + r * 0.72, 0.18), Vector3(cols * 0.82 + 0.3, 0.07, 0.35), K.DARK, K.METAL)
	K.bblock(g, Vector3.ZERO, Vector3(1.3, 0.55, 1.3), 0.12, K.CONCRETE)
	K.box(g, Vector3(0, H - 0.6, -0.3), Vector3(2.4, 0.1, 0.7), K.STEEL, K.METAL)
	K.beam(g, Vector3(-1.2, H + 0.2, -0.6), Vector3(1.2, H + 0.2, -0.6), 0.07, K.DARK)
	for x: float in [-1.2, 1.2]:
		K.beam(g, Vector3(x, H - 0.55, -0.6), Vector3(x, H + 0.2, -0.6), 0.07, K.DARK)
	K.beam(g, Vector3(0.36, 0.5, 0), Vector3(0.16, H, 0.1), 0.07, K.DARK)

static func grandstand(g: Geo, v: int, rng: RandomNumberGenerator) -> void:
	var w := 26.0
	var base := Color(0.64, 0.64, 0.66)
	var accent: Color = [Color(0.80, 0.14, 0.12), Color(0.08, 0.36, 0.70), Color(0.95, 0.62, 0.06)][v % 3]
	var tiers := 9
	var depth := 9.0
	var rise := 4.8
	# front wall, stepped tiers
	K.stand(g, Vector3(0, 0, 4.4), Vector3(w, 1.3, 0.35), base)
	K.panel(g, Vector3(0, 0.85, 4.6), w, 0.5, accent, K.GLOSS)
	for i in tiers:
		var z0 := 4.2 - depth * i / tiers
		var z1 := 4.2 - depth * (i + 1) / tiers
		var y0 := 1.2 + rise * i / tiers
		var y1 := 1.2 + rise * (i + 1) / tiers
		g.quad(Vector3(-w * 0.5, y0, z0), Vector3(w * 0.5, y0, z0), Vector3(w * 0.5, y1, z0), Vector3(-w * 0.5, y1, z0), base.darkened(0.28))
		K.top(g, Vector3(0, y1, (z0 + z1) * 0.5), w, z0 - z1, base)
		# blocks of coloured seat backs with a few empty gaps
		for s in 22:
			var x := -w * 0.5 + 0.85 + s * (w - 1.7) / 21.0
			if s == 7 or s == 14:
				continue
			var blockc: Color = SEATS[(int(s / 7) * 2 + v + (1 if i > 5 else 0)) % 5]
			if rng.randf() < 0.07:
				blockc = SEATS[rng.randi() % 5]
			K.panel(g, Vector3(x, y1 + 0.33, (z0 + z1) * 0.5 - 0.1), 0.8, 0.55, blockc, K.GLOSS)
	# side walls and back
	for x: float in [-w * 0.5, w * 0.5]:
		var a := Vector3(x, 0, 4.4)
		var b := Vector3(x, 0, -4.9)
		var c := Vector3(x, 6.0, -4.9)
		var d := Vector3(x, 1.3, 4.4)
		if x > 0:
			g.quad(a, b, c, d, base.darkened(0.1))
			g.quad(b, a, d, c, base.darkened(0.3))
		else:
			g.quad(b, a, d, c, base.darkened(0.1))
			g.quad(a, b, c, d, base.darkened(0.3))
	K.stand(g, Vector3(0, 0, -4.95), Vector3(w, 6.4, 0.3), base.darkened(0.12))
	K.panel(g, Vector3(0, 4.6, -5.12), w, 0.9, accent, K.GLOSS, PI)
	for i in 5:
		K.panel(g, Vector3(-10.0 + i * 5.0, 1.6, -5.12), 1.8, 3.0, K.DARK, K.MAT, PI)
		K.panel(g, Vector3(-10.0 + i * 5.0, 3.35, -5.13), 1.2, 0.2, Color(1.0, 0.95, 0.82), LAMP, PI)
	# cantilever roof
	for x: float in [-12.4, -4.2, 4.2, 12.4]:
		K.beam(g, Vector3(x, 0, -5.2), Vector3(x, 11.2, -5.2), 0.34, K.STEEL)
		K.beam(g, Vector3(x, 11.0, -5.2), Vector3(x, 9.5, 3.4), 0.24, K.STEEL)
		K.beam(g, Vector3(x, 8.0, -5.2), Vector3(x, 10.0, 0.4), 0.14, K.STEEL)
	var r0 := Vector3(-w * 0.5 - 0.6, 10.9, -5.8)
	var r1 := Vector3(w * 0.5 + 0.6, 10.9, -5.8)
	var r2 := Vector3(w * 0.5 + 0.6, 9.4, 4.4)
	var r3 := Vector3(-w * 0.5 - 0.6, 9.4, 4.4)
	g.quad(r3, r2, r1, r0, Color(0.90, 0.91, 0.93), K.GLOSS)
	g.quad(r0, r1, r2, r3, Color(0.40, 0.42, 0.48))
	K.box(g, Vector3(0, 9.2, 4.45), Vector3(w + 1.3, 0.7, 0.25), accent, K.GLOSS)
	K.text(g, ["BOĞAZ GP TRİBÜNÜ", "ŞİMŞEK TRİBÜNÜ", "POYRAZ TRİBÜNÜ"][v % 3], Vector3(0, 9.2, 4.6), 0.46, Color.WHITE if v % 3 != 2 else K.DARK, Vector2(0.9, 0.3) if v % 3 != 2 else Vector2(0.0, 0.5))
	for i in 8:
		var x := -11.0 + i * 22.0 / 7
		K.panel(g, Vector3(x, 8.82, 4.3), 1.4, 0.16, Color(1.0, 0.95, 0.82), LAMP)
	for i in 14:
		K.beam(g, Vector3(-w * 0.5 + i * 2.0, 1.3, 4.45), Vector3(-w * 0.5 + i * 2.0, 2.1, 4.45), 0.07, K.STEEL)
	K.beam(g, Vector3(-w * 0.5, 2.1, 4.45), Vector3(w * 0.5, 2.1, 4.45), 0.07, K.STEEL)
	for i in 5:
		var x := -12.0 + i * 6.0
		K.beam(g, Vector3(x, 10.9, -5.6), Vector3(x, 12.8, -5.6), 0.07, K.STEEL)
		var fc: Color = SEATS[(i + v) % 5]
		var a := Vector3(x, 12.1, -5.6)
		g.quad(a, a + Vector3(1.0, 0.05, 0), a + Vector3(1.0, 0.65, 0), a + Vector3(0, 0.7, 0), fc)
		g.quad(a + Vector3(1.0, 0.05, 0), a, a + Vector3(0, 0.7, 0), a + Vector3(1.0, 0.65, 0), fc)

static func pit_building(g: Geo, v: int) -> void:
	var w := 32.0
	var accent: Color = [Color(0.80, 0.12, 0.12), Color(0.08, 0.34, 0.68), Color(0.06, 0.48, 0.40)][v % 3]
	var white := Color(0.90, 0.90, 0.92)
	K.stand(g, Vector3(0, 0, -0.6), Vector3(w, 4.6, 8.0), white)
	K.box(g, Vector3(0, 4.8, 0.3), Vector3(w + 0.8, 0.45, 10.6), accent, K.GLOSS)
	var bays := 6
	var bw := w / bays
	var z := 3.42
	for i in bays:
		var x := -w * 0.5 + (i + 0.5) * bw
		var open: bool = (i + v) % 3 == 0
		K.panel(g, Vector3(x, 1.9, z), bw - 0.9, 3.8, Color(1.0, 0.84, 0.56) if open else Color(0.22, 0.24, 0.30), Vector2(0.6, 0.3) if open else K.METAL)
		if open:
			K.panel(g, Vector3(x - 1.0, 0.7, z + 0.02), 1.6, 1.4, accent.darkened(0.3))
			K.panel(g, Vector3(x + 1.2, 1.3, z + 0.02), 0.8, 2.6, Color(0.2, 0.2, 0.23))
			K.panel(g, Vector3(x, 3.55, z + 0.02), bw - 0.9, 0.5, Color(0.22, 0.24, 0.30), K.METAL)
		else:
			for k in 7:
				K.panel(g, Vector3(x, 0.4 + k * 0.5, z + 0.02), bw - 0.9, 0.06, K.DARK)
		K.stand(g, Vector3(x - bw * 0.5, 0, z), Vector3(0.5, 4.6, 0.4), white.darkened(0.08))
		K.panel(g, Vector3(x, 4.2, z + 0.03), 0.9, 0.5, K.DARK)
		K.text(g, str((i + 1) % 10) if (i + 1) != 6 else "8", Vector3(x, 4.2, z + 0.06), 0.36, YELLOW, NEON)
	# upper floor: glazed race control with balcony
	K.stand(g, Vector3(0, 5.0, -1.4), Vector3(w, 3.6, 6.0), white)
	var gn := 20
	for i in gn:
		var x := -w * 0.5 + (i + 0.5) * w / gn
		var lit: bool = (i * 7 + v * 3) % 5 < 2
		K.panel(g, Vector3(x, 6.9, 1.63), w / gn - 0.14, 2.3, Color(1.0, 0.82, 0.52) if lit else Color(0.22, 0.42, 0.56), Vector2(0.65, 0.15) if lit else K.GLASS)
	K.box(g, Vector3(0, 8.85, -0.9), Vector3(w + 1.2, 0.4, 8.0), white.darkened(0.05), K.GLOSS)
	K.panel(g, Vector3(0, 8.85, 3.12), w + 1.2, 0.24, accent, Vector2(0.9, 0.3))
	K.stand(g, Vector3(w * 0.5 - 2.5, 9.0, -1.5), Vector3(4.0, 3.2, 4.0), white.darkened(0.1))
	K.panel(g, Vector3(w * 0.5 - 2.5, 10.8, 0.52), 3.6, 1.4, Color(0.30, 0.62, 0.74), Vector2(0.4, 0.1))
	K.text(g, ["BOĞAZ PİSTİ", "ŞİMŞEK PİSTİ", "POYRAZ PİSTİ"][v % 3], Vector3(-4.0, 9.65, 2.8), 1.0, accent.lightened(0.15), NEON)
	K.box(g, Vector3(-4.0, 9.65, 2.65), Vector3(14.0, 1.5, 0.12), Color(0.05, 0.05, 0.1), K.GLOSS)
	K.beam(g, Vector3(-w * 0.5, 6.0, 4.6), Vector3(w * 0.5, 6.0, 4.6), 0.08, K.STEEL)
	for i in 17:
		K.beam(g, Vector3(-w * 0.5 + i * 2.0, 5.0, 4.6), Vector3(-w * 0.5 + i * 2.0, 6.0, 4.6), 0.07, K.STEEL)
	for i in 5:
		K.bblock(g, Vector3(-13.0 + i * 5.0, 9.05, -2.0), Vector3(2.0, 0.8, 1.8), 0.2, K.STEEL, K.METAL)
	K.beam(g, Vector3(w * 0.5 - 2.5, 12.2, -1.5), Vector3(w * 0.5 - 2.5, 15.0, -1.5), 0.1, K.STEEL)
	K.box(g, Vector3(w * 0.5 - 2.5, 15.1, -1.5), Vector3(0.3, 0.3, 0.3), RED, LAMP)
