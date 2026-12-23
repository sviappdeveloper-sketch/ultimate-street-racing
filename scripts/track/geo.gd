extends RefCounted
## Small mesh builder: non-indexed triangle soup appended with native array ops.
## Vertex data: position, normal, color, uv, uv2 (+ optional tangent).

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var tg := PackedFloat32Array()

func empty() -> bool:
	return v.is_empty()

## One triangle, a-b-c counter-clockwise seen from the front.
func tri(a: Vector3, b: Vector3, cc: Vector3, col: Color, e := Vector2(0, 0.8), ua := Vector2.ZERO, ub := Vector2.ZERO, uc := Vector2.ZERO) -> void:
	var nn := (b - a).cross(cc - a).normalized()
	v.push_back(a)
	v.push_back(cc)
	v.push_back(b)
	for k in 3:
		n.push_back(nn)
		c.push_back(col)
		uv2.push_back(e)
	uv.push_back(ua)
	uv.push_back(uc)
	uv.push_back(ub)

## Quad p0..p3 counter-clockwise seen from the front (bl, br, tr, tl).
func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, col: Color, e := Vector2(0, 0.8),
		u0 := Vector2.ZERO, u1 := Vector2.ZERO, u2 := Vector2.ZERO, u3 := Vector2.ZERO) -> void:
	tri(p0, p1, p2, col, e, u0, u1, u2)
	tri(p0, p2, p3, col, e, u0, u2, u3)

## Append another builder (a template) under a transform, optionally recoloured.
func add(t: RefCounted, xf: Transform3D, tint: Variant = null) -> void:
	var count: int = t.v.size()
	v.append_array(xf * t.v)
	var nb := xf.basis.inverse().transposed()
	n.append_array(Transform3D(nb, Vector3.ZERO) * t.n)
	if tint == null:
		c.append_array(t.c)
	else:
		var cc := PackedColorArray()
		cc.resize(count)
		cc.fill(tint)
		c.append_array(cc)
	uv.append_array(t.uv)
	uv2.append_array(t.uv2)

## Axis box given by a frame (origin = centre) and size. skip_bottom saves triangles.
func box(xf: Transform3D, size: Vector3, col: Color, e := Vector2(0, 0.8), skip_bottom := true) -> void:
	var x := xf.basis.x * size.x * 0.5
	var y := xf.basis.y * size.y * 0.5
	var z := xf.basis.z * size.z * 0.5
	var o := xf.origin
	quad(o - x - y + z, o + x - y + z, o + x + y + z, o - x + y + z, col, e)
	quad(o + x - y - z, o - x - y - z, o - x + y - z, o + x + y - z, col, e)
	quad(o + x - y + z, o + x - y - z, o + x + y - z, o + x + y + z, col, e)
	quad(o - x - y - z, o - x - y + z, o - x + y + z, o - x + y - z, col, e)
	quad(o - x + y + z, o + x + y + z, o + x + y - z, o - x + y - z, col, e)
	if not skip_bottom:
		quad(o - x - y - z, o + x - y - z, o + x - y + z, o - x - y + z, col, e)

## Vertical tapered prism standing at base.
func prism(base: Vector3, r0: float, r1: float, h: float, sides: int, col: Color, e := Vector2(0, 0.8), cap := false) -> void:
	var top := base + Vector3(0, h, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var d0 := Vector3(cos(a0), 0, -sin(a0))
		var d1 := Vector3(cos(a1), 0, -sin(a1))
		if r1 > 0.001:
			quad(base + d0 * r0, base + d1 * r0, top + d1 * r1, top + d0 * r1, col, e)
			if cap:
				tri(top, top + d0 * r1, top + d1 * r1, col, e)
		else:
			tri(base + d0 * r0, base + d1 * r0, top, col, e)

## Low-poly lumpy ball (octahedron subdivided once: 32 triangles).
func blob(center: Vector3, r: Vector3, col: Color, seed_: int, e := Vector2(0, 0.9), lump := 0.22) -> void:
	var p := [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 0, 1)]
	var faces := []
	for i in 4:
		faces.append([p[i], p[(i + 1) % 4], Vector3.UP])
		faces.append([p[(i + 1) % 4], p[i], Vector3.DOWN])
	for f in faces:
		var a: Vector3 = f[0]
		var b: Vector3 = f[1]
		var d: Vector3 = f[2]
		var ab := (a + b).normalized()
		var bd := (b + d).normalized()
		var da := (d + a).normalized()
		for t in [[a, ab, da], [ab, b, bd], [da, bd, d], [ab, bd, da]]:
			var q := []
			for w: Vector3 in t:
				var h := fposmod(sin(w.dot(Vector3(12.9898, 78.233, 37.719)) + seed_) * 43758.5453, 1.0)
				q.append(center + w * r * (1.0 + (h - 0.5) * 2.0 * lump))
			var shade: float = 0.75 + 0.35 * ((q[0].y + q[1].y + q[2].y) / 3.0 - center.y) / r.y
			tri(q[0], q[1], q[2], Color(col.r * shade, col.g * shade, col.b * shade, col.a), e)

func arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	if not tg.is_empty():
		a[Mesh.ARRAY_TANGENT] = tg
	return a

func mesh(mat: Material) -> ArrayMesh:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays())
	m.surface_set_material(0, mat)
	return m
