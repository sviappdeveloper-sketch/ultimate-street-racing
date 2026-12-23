extends RefCounted
## Shared shape helpers for PropsUrban (vertex colour "prop" material and facade material).

const Geo := preload("res://scripts/track/geo.gd")

# UV2 = (emission, roughness)
const MAT := Vector2(0.0, 0.82)
const GLOSS := Vector2(0.0, 0.32)
const METAL := Vector2(0.0, 0.45)
const GLASS := Vector2(0.0, 0.08)

const STEEL := Color(0.42, 0.44, 0.48)
const DARK := Color(0.13, 0.14, 0.17)
const WHITE := Color(0.88, 0.89, 0.90)
const CONCRETE := Color(0.62, 0.60, 0.57)
const RUBBER := Color(0.075, 0.075, 0.085)
const PANE := Color(0.16, 0.25, 0.36)

# facade UVs: a wall texel (no glass) high above the street, and a glowing one
const WALL_UV := Vector2(0.02, -199.98)
const GLOW_UV := Vector2(0.02, 3.02)

static func box(g: Geo, c: Vector3, s: Vector3, col: Color, e := MAT, yaw := 0.0) -> void:
	var b := Basis.IDENTITY if yaw == 0.0 else Basis(Vector3.UP, yaw)
	g.box(Transform3D(b, c), s, col, e, c.y - s.y * 0.5 < 0.02)

## Box standing on y = base.y.
static func stand(g: Geo, base: Vector3, s: Vector3, col: Color, e := MAT, yaw := 0.0) -> void:
	box(g, base + Vector3(0, s.y * 0.5, 0), s, col, e, yaw)

## Front face only (towards local +z of the basis): 2 triangles.
static func panel(g: Geo, c: Vector3, w: float, h: float, col: Color, e := MAT, yaw := 0.0) -> void:
	var x := Vector3(cos(yaw), 0, -sin(yaw)) * w * 0.5
	var y := Vector3(0, h * 0.5, 0)
	g.quad(c - x - y, c + x - y, c + x + y, c - x + y, col, e)

## Flat quad facing up, w along x, d along z.
static func top(g: Geo, c: Vector3, w: float, d: float, col: Color, e := MAT) -> void:
	var x := Vector3(w * 0.5, 0, 0)
	var z := Vector3(0, 0, d * 0.5)
	g.quad(c - x + z, c + x + z, c + x - z, c - x - z, col, e)

## Square beam between two points.
static func beam(g: Geo, a: Vector3, b: Vector3, th: float, col: Color, e := METAL, caps := false) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var z := d / l
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x)
	var hx := x * th * 0.5
	var hy := y * th * 0.5
	var p := [-hx - hy, hx - hy, hx + hy, -hx + hy]
	for i in 4:
		var j := (i + 1) % 4
		g.quad(a + p[i], a + p[j], b + p[j], b + p[i], col, e)
	if caps:
		g.quad(b + p[0], b + p[1], b + p[2], b + p[3], col, e)
		g.quad(a + p[1], a + p[0], a + p[3], a + p[2], col, e)

## Round tube between two points.
static func tube(g: Geo, a: Vector3, b: Vector3, r: float, sides: int, col: Color, e := METAL, caps := false, r1 := -1.0) -> void:
	var rb := r if r1 < 0.0 else r1
	var z := (b - a).normalized()
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 0.0001:
		x = Vector3.RIGHT
	x = x.normalized()
	var y := z.cross(x)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := x * cos(a0) + y * sin(a0)
		var d1 := x * cos(a1) + y * sin(a1)
		g.quad(a + d0 * r, a + d1 * r, b + d1 * rb, b + d0 * rb, col, e)
		if caps:
			g.tri(b, b + d0 * rb, b + d1 * rb, col, e)
			g.tri(a, a + d1 * r, a + d0 * r, col, e)

static func disc(g: Geo, c: Vector3, r: float, sides: int, col: Color, e := MAT) -> void:
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		g.tri(c, c + Vector3(cos(a0), 0, -sin(a0)) * r, c + Vector3(cos(a1), 0, -sin(a1)) * r, col, e)

## Vertical (tapered) cylinder with a top cap.
static func cyl(g: Geo, base: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, e := MAT, cap := true) -> void:
	g.prism(base, r0, r1, h, sides, col, e, false)
	if cap and r1 > 0.001:
		disc(g, base + Vector3(0, h, 0), r1, sides, col.lightened(0.06), e)

## Small octahedron that closes a pipe elbow.
static func blob_joint(g: Geo, c: Vector3, r: float, col: Color) -> void:
	var p := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]
	for i in 4:
		var a: Vector3 = c + p[i] * r * 1.25
		var b: Vector3 = c + p[(i + 1) % 4] * r * 1.25
		g.tri(a, b, c + Vector3(0, r * 1.25, 0), col, GLOSS)
		g.tri(b, a, c - Vector3(0, r * 1.25, 0), col, GLOSS)

# ---------------------------------------------------------------- rings and lofts
# A ring is a closed loop, counter-clockwise seen from above.

static func rect_ring(c: Vector3, w: float, d: float, yaw := 0.0) -> PackedVector3Array:
	var b := Basis(Vector3.UP, yaw)
	var hx := w * 0.5
	var hz := d * 0.5
	return PackedVector3Array([c + b * Vector3(-hx, 0, hz), c + b * Vector3(hx, 0, hz), c + b * Vector3(hx, 0, -hz), c + b * Vector3(-hx, 0, -hz)])

## Rectangle with cut corners (8 points).
static func cham_ring(c: Vector3, w: float, d: float, cut: float, yaw := 0.0) -> PackedVector3Array:
	var b := Basis(Vector3.UP, yaw)
	var hx := w * 0.5
	var hz := d * 0.5
	var k := minf(cut, minf(hx, hz) * 0.9)
	var out := PackedVector3Array()
	for p: Vector2 in [Vector2(-hx + k, hz), Vector2(hx - k, hz), Vector2(hx, hz - k), Vector2(hx, -hz + k),
			Vector2(hx - k, -hz), Vector2(-hx + k, -hz), Vector2(-hx, -hz + k), Vector2(-hx, hz - k)]:
		out.append(c + b * Vector3(p.x, 0, p.y))
	return out

static func oval_ring(c: Vector3, rx: float, rz: float, n: int, yaw := 0.0) -> PackedVector3Array:
	var b := Basis(Vector3.UP, yaw)
	var out := PackedVector3Array()
	for i in n:
		var a := TAU * (i + 0.5) / n + PI
		out.append(c + b * Vector3(cos(a) * rx, 0, -sin(a) * rz))
	return out

static func loft(g: Geo, lo: PackedVector3Array, hi: PackedVector3Array, col: Color, e := MAT) -> void:
	var n := lo.size()
	for i in n:
		var j := (i + 1) % n
		g.quad(lo[i], lo[j], hi[j], hi[i], col, e)

static func cap(g: Geo, ring: PackedVector3Array, col: Color, e := MAT, down := false) -> void:
	var c := Vector3.ZERO
	for p in ring:
		c += p
	c /= ring.size()
	for i in ring.size():
		var j := (i + 1) % ring.size()
		if down:
			g.tri(c, ring[j], ring[i], col, e)
		else:
			g.tri(c, ring[i], ring[j], col, e)

## Block with chamfered vertical edges and a chamfered top edge (catches the light).
static func bblock(g: Geo, base: Vector3, s: Vector3, bev: float, col: Color, e := MAT, yaw := 0.0) -> void:
	var lo := cham_ring(base, s.x, s.z, bev, yaw)
	var mid := cham_ring(base + Vector3(0, s.y - bev, 0), s.x, s.z, bev, yaw)
	var hi := cham_ring(base + Vector3(0, s.y, 0), s.x - bev * 2.0, s.z - bev * 2.0, bev, yaw)
	loft(g, lo, mid, col, e)
	loft(g, mid, hi, col.lightened(0.10), e)
	cap(g, hi, col.lightened(0.04), e)
	if base.y > 0.05:
		cap(g, lo, col.darkened(0.3), e, true)

## Extrude an x/y polygon (counter-clockwise seen from +z) from z0 to z1.
## bev > 0 adds inset bevel rings on both faces.
static func slab(g: Geo, poly: PackedVector2Array, z0: float, z1: float, col: Color, e := MAT, bev := 0.0, side_col: Variant = null) -> void:
	var sc: Color = col if side_col == null else side_col
	var ids := Geometry2D.triangulate_polygon(poly)
	var inner := poly
	if bev > 0.0:
		inner = _inset(poly, bev)
	for k in range(0, ids.size(), 3):
		var a := inner[ids[k]]
		var b := inner[ids[k + 1]]
		var c := inner[ids[k + 2]]
		if (b - a).cross(c - a) < 0.0:
			var t := b
			b = c
			c = t
		g.tri(Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(c.x, c.y, z1), col, e)
		g.tri(Vector3(a.x, a.y, z0), Vector3(c.x, c.y, z0), Vector3(b.x, b.y, z0), col, e)
	var n := poly.size()
	for i in n:
		var j := (i + 1) % n
		var p := poly[i]
		var q := poly[j]
		g.quad(Vector3(p.x, p.y, z0 + bev), Vector3(q.x, q.y, z0 + bev), Vector3(q.x, q.y, z1 - bev), Vector3(p.x, p.y, z1 - bev), sc, e)
		if bev > 0.0:
			var pi := inner[i]
			var qi := inner[j]
			g.quad(Vector3(p.x, p.y, z1 - bev), Vector3(q.x, q.y, z1 - bev), Vector3(qi.x, qi.y, z1), Vector3(pi.x, pi.y, z1), sc.lightened(0.08), e)
			g.quad(Vector3(pi.x, pi.y, z0), Vector3(qi.x, qi.y, z0), Vector3(q.x, q.y, z0 + bev), Vector3(p.x, p.y, z0 + bev), sc.darkened(0.1), e)

static func _inset(poly: PackedVector2Array, d: float) -> PackedVector2Array:
	var n := poly.size()
	var out := PackedVector2Array()
	for i in n:
		var a := (poly[i] - poly[(i + n - 1) % n]).normalized()
		var b := (poly[(i + 1) % n] - poly[i]).normalized()
		var na := Vector2(-a.y, a.x)
		var nb := Vector2(-b.y, b.x)
		var m := (na + nb) / maxf(0.35, 1.0 + na.dot(nb))
		out.append(poly[i] + m * d)
	return out

## Body of revolution along x. st = [[x, cy, ry, rz], ...] from -x to +x.
static func hull_x(g: Geo, st: Array, n: int, cols: Callable, e := GLOSS) -> void:
	var prev := PackedVector3Array()
	for s: Array in st:
		var ring := PackedVector3Array()
		for i in n:
			var a := TAU * i / n
			ring.append(Vector3(s[0], s[1] + sin(a) * s[2], cos(a) * s[3]))
		if not prev.is_empty():
			for i in n:
				var j := (i + 1) % n
				g.quad(prev[i], ring[i], ring[j], prev[j], cols.call((i + 0.5) / n), e)
		prev = ring

# ---------------------------------------------------------------- lettering
# Stroke letters on a 2 x 4 grid: polylines as digit pairs.

const FONT := {
	"A": ["00 03 14 23 20", "01 21"], "B": ["00 04 14 23 12 02", "12 21 10 00"], "C": ["24 04 00 20"],
	"D": ["00 04 14 23 21 10 00"], "E": ["24 04 00 20", "02 12"], "F": ["24 04 00", "02 12"],
	"G": ["24 04 00 20 22 12"], "H": ["00 04", "20 24", "02 22"], "I": ["10 14"], "K": ["00 04", "24 02 20"],
	"L": ["04 00 20"], "M": ["00 04 12 24 20"], "N": ["00 04 20 24"], "O": ["00 04 24 20 00"],
	"P": ["00 04 24 22 02"], "R": ["00 04 24 22 02", "12 20"], "S": ["24 04 02 22 20 00"],
	"T": ["04 24", "14 10"], "U": ["04 00 20 24"], "V": ["04 10 24"], "Y": ["04 12 24", "12 10"],
	"Z": ["04 24 00 20"], "0": ["00 04 24 20 00"], "1": ["03 14 10"], "2": ["04 24 22 02 00 20"],
	"3": ["04 24 20 00", "02 22"], "4": ["04 02 22", "24 20"], "5": ["24 04 02 22 20 00"],
	"7": ["04 24 10"], "8": ["00 04 24 20 00", "02 22"], "9": ["22 02 04 24 20"], ">": ["04 22 00"], "-": ["02 22"],
}
const BASE_OF := {"Ç": "C", "Ş": "S", "İ": "I", "Ğ": "G", "Ö": "O", "Ü": "U"}

static func word_width(word: String, h: float) -> float:
	var x := 0.0
	for ch in word:
		x += h * (0.28 if ch == "I" or ch == "İ" else (0.45 if ch == " " else 0.72))
	return x - h * 0.22

## Writes word centred on `c`, reading left to right for a viewer at local +z.
## vertical = one letter under the other.
static func text(g: Geo, word: String, c: Vector3, h: float, col: Color, e: Vector2, yaw := 0.0, vertical := false, weight := 0.15) -> void:
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var x := -word_width(word, h) * 0.5
	var row := (word.length() - 1) * h * 0.65
	for ch in word:
		var narrow: bool = ch == "I" or ch == "İ"
		var adv := h * (0.28 if narrow else (0.45 if ch == " " else 0.72))
		var key: String = BASE_OF.get(ch, ch)
		if FONT.has(key):
			var ox := x
			var oy := -h * 0.5
			if vertical:
				ox = -h * (0.25 if not narrow else 0.0)
				oy = row - h * 0.5
			var unit := Vector2(h * 0.25 if not narrow else 0.0, h * 0.25)
			if narrow:
				ox = ox - 0.0
			var strokes: Array = FONT[key]
			var extra := []
			match ch:
				"İ": extra = [[Vector2(1, 4.9), Vector2(1, 5.15)]]
				"Ö", "Ü": extra = [[Vector2(0.4, 4.9), Vector2(0.4, 5.1)], [Vector2(1.6, 4.9), Vector2(1.6, 5.1)]]
				"Ğ": extra = [[Vector2(0.4, 5.1), Vector2(1.0, 4.8)], [Vector2(1.0, 4.8), Vector2(1.6, 5.1)]]
				"Ç", "Ş": extra = [[Vector2(1.2, -0.2), Vector2(0.8, -0.9)]]
			var segs := []
			for s: String in strokes:
				var pts := s.split(" ")
				for i in pts.size() - 1:
					segs.append([Vector2(int(pts[i][0]), int(pts[i][1])), Vector2(int(pts[i + 1][0]), int(pts[i + 1][1]))])
			segs.append_array(extra)
			var t := h * weight
			var k := 0
			for seg: Array in segs:
				var a: Vector2 = seg[0]
				var b: Vector2 = seg[1]
				if narrow:
					a.x -= 1.0
					b.x -= 1.0
				var p := Vector2(ox + a.x * unit.y, oy + a.y * unit.y)
				var q := Vector2(ox + b.x * unit.y, oy + b.y * unit.y)
				if narrow:
					p.x += h * 0.03
					q.x += h * 0.03
				var d := (q - p).normalized() * t * 0.5
				var nr := Vector2(-d.y, d.x)
				p -= d
				q += d
				var lift := Vector3(-right.z, 0, right.x) * 0.0015 * (k % 3)
				k += 1
				var pts3 := []
				for v: Vector2 in [p - nr, q - nr, q + nr, p + nr]:
					pts3.append(c + right * v.x + Vector3(0, v.y, 0) + lift)
				g.quad(pts3[0], pts3[1], pts3[2], pts3[3], col, e)
		x += adv
		row -= h * 1.3

# ---------------------------------------------------------------- finishing

## Ambient dirt: darken non-emissive vertices close to the ground.
static func ground_shade(g: Geo, height := 2.2, amount := 0.34) -> void:
	for i in g.v.size():
		var y: float = g.v[i].y
		if y < height and g.uv2[i].x <= 0.0:
			var k := 1.0 - amount * (1.0 - clampf(y / height, 0.0, 1.0))
			var c: Color = g.c[i]
			g.c[i] = Color(c.r * k, c.g * k, c.b * k, c.a)

# ---------------------------------------------------------------- facade material helpers
# UV in window units (3 m x 3.2 m, v grows downward), UV2 = (style 0..3, seed).

## Window walls between two rings. base_y = height of floor zero.
static func fwalls(g: Geo, lo: PackedVector3Array, hi: PackedVector3Array, tint: Color, style: int, seed_: float, base_y := 0.0) -> void:
	var n := lo.size()
	var u := 0.0
	for i in n:
		var j := (i + 1) % n
		var wid := maxf(Vector2(lo[j].x - lo[i].x, lo[j].z - lo[i].z).length(), Vector2(hi[j].x - hi[i].x, hi[j].z - hi[i].z).length())
		var cols := maxf(1.0, roundf(wid / 3.0))
		var e := Vector2(style, fposmod(seed_ + i * 0.137, 1.0))
		var v := func(p: Vector3) -> float: return -(p.y - base_y) / 3.2
		g.quad(lo[i], lo[j], hi[j], hi[i], tint, e, Vector2(u, v.call(lo[i])), Vector2(u + cols, v.call(lo[j])),
				Vector2(u + cols, v.call(hi[j])), Vector2(u, v.call(hi[i])))
		u += cols

## Plain (windowless) quad in the facade material.
static func fq(g: Geo, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, uvp := WALL_UV) -> void:
	g.quad(a, b, c, d, tint, Vector2.ZERO, uvp, uvp, uvp, uvp)

static func floft(g: Geo, lo: PackedVector3Array, hi: PackedVector3Array, tint: Color, uvp := WALL_UV) -> void:
	var n := lo.size()
	for i in n:
		var j := (i + 1) % n
		fq(g, lo[i], lo[j], hi[j], hi[i], tint, uvp)

static func fcap(g: Geo, ring: PackedVector3Array, tint: Color, uvp := WALL_UV) -> void:
	var c := Vector3.ZERO
	for p in ring:
		c += p
	c /= ring.size()
	for i in ring.size():
		var j := (i + 1) % ring.size()
		g.tri(c, ring[i], ring[j], tint, Vector2.ZERO, uvp, uvp, uvp)

static func fbox(g: Geo, c: Vector3, s: Vector3, tint: Color, uvp := WALL_UV, yaw := 0.0) -> void:
	var lo := rect_ring(c - Vector3(0, s.y * 0.5, 0), s.x, s.z, yaw)
	var hi := rect_ring(c + Vector3(0, s.y * 0.5, 0), s.x, s.z, yaw)
	floft(g, lo, hi, tint, uvp)
	fcap(g, hi, tint, uvp)
	if lo[0].y > 0.05:
		fq(g, lo[3], lo[2], lo[1], lo[0], tint.darkened(0.3), uvp)
