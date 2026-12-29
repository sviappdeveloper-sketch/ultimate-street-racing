class_name GuideRail
extends RefCounted
## The unbroken guiding ribbon used on every map: past closed side streets, round the outside of sharp bends
## and across dead ends. A low graphite barrier, slim posts and one lit band whose arrows flow the right way.

const LOW := 1.02       # ribbon from here ...
const HIGH := 1.86      # ... to here

static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/guide.gdshader")
	return _mat

## Collects ribbons and draws them as one mesh per map square.
class Batch:
	var cells := {}

	func add(points: PackedVector3Array, road: float, barrier := true) -> void:
		var m := points[points.size() / 2]
		var k := Vector2i(floori(m.x / 330.0), floori(m.z / 330.0))
		if not cells.has(k):
			cells[k] = Sheet.new()
		cells[k].ribbon(points, road, barrier)

	func commit(parent: Node3D) -> void:
		for k: Vector2i in cells:
			GuideRail.place(parent, cells[k].mesh())
		cells.clear()

class Sheet:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t4 := PackedFloat32Array()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var ix := PackedInt32Array()

	func _put(p: Vector3, nn: Vector3, t: Vector3, uv: Vector2, kind: float) -> void:
		v.push_back(p)
		n.push_back(nn)
		t4.push_back(t.x)
		t4.push_back(t.y)
		t4.push_back(t.z)
		t4.push_back(1.0)
		u.push_back(uv)
		u2.push_back(Vector2(kind, 0))

	## road: on which side of the points the road lies (+1 = right when walking along them).
	func ribbon(points: PackedVector3Array, road: float, barrier := true) -> void:
		# [lateral towards the road, height, v, kind]; pairs make one sheet
		var prof := [[0.10, LOW, 0.0, 0], [0.02, HIGH, 1.0, 0], [0.02, HIGH, 0.0, 2], [-0.06, HIGH, 0.0, 2]]
		if barrier:
			prof += [[0.34, 0.0, 0.0, 1], [0.14, 0.84, 1.0, 1], [0.14, 0.84, 0.0, 2], [-0.14, 0.84, 0.0, 2], [-0.14, 0.84, 0.0, 2], [-0.34, 0.0, 0.0, 2]]
		var w := prof.size()
		var along := 0.0
		var count := points.size()
		var first := v.size()
		for i in count:
			var t := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
			var side := t.cross(Vector3.UP).normalized() * road
			if i > 0:
				along += points[i].distance_to(points[i - 1])
			for k in w:
				var a: Array = prof[k]
				var b: Array = prof[k + 1 if k % 2 == 0 else k - 1]
				var d := Vector2(b[0] - a[0], b[1] - a[1]) * (1.0 if k % 2 == 0 else -1.0)
				_put(points[i] + side * a[0] + Vector3.UP * a[1], (side * d.y - Vector3.UP * d.x).normalized(), t, Vector2(along, a[2]), a[3])
		for i in count - 1:
			for k in range(0, w, 2):
				var a := first + i * w + k
				var b := a + w
				if road > 0.0:
					ix.append_array(PackedInt32Array([a, a + 1, b, b, a + 1, b + 1]))
				else:
					ix.append_array(PackedInt32Array([a, b, a + 1, b, b + 1, a + 1]))
		# slim posts behind the band
		var gone := 0.0
		for i in count:
			if i > 0:
				gone += points[i].distance_to(points[i - 1])
			if gone < 3.0 and i > 0 and i < count - 1:
				continue
			gone = 0.0
			var t := (points[mini(i + 1, count - 1)] - points[maxi(i - 1, 0)]).normalized()
			var side := t.cross(Vector3.UP).normalized() * road
			var c := points[i] - side * 0.05
			for f in 4:
				var o := [side, t, -side, -t][f] as Vector3
				var q := o.cross(Vector3.UP) * 0.05
				var s := v.size()
				for p: Vector3 in [c + o * 0.05 - q, c + o * 0.05 + q]:
					for y: float in [0.0, HIGH]:
						_put(p + Vector3.UP * y, o, t, Vector2.ZERO, 2.0)
				ix.append_array(PackedInt32Array([s, s + 1, s + 2, s + 2, s + 1, s + 3]))

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = t4
		arr[Mesh.ARRAY_TEX_UV] = u
		arr[Mesh.ARRAY_TEX_UV2] = u2
		arr[Mesh.ARRAY_INDEX] = ix
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(0, GuideRail.material())
		return m

static func ribbon(points: PackedVector3Array, road: float, barrier := true) -> ArrayMesh:
	var s := Sheet.new()
	s.ribbon(points, road, barrier)
	return s.mesh()

static func place(parent: Node3D, m: ArrayMesh) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 480.0
	parent.add_child(mi)

## Along the edge of the track from s0 to s1; side +1 = right edge.
static func along(parent: Node3D, t: TrackData, side: float, s0: float, s1: float, out := 0.55, barrier := true) -> void:
	var parts := maxi(3, int(ceil((s1 - s0) / 1.5)))
	var pts := PackedVector3Array()
	for k in parts + 1:
		var s := s0 + (s1 - s0) * k / parts
		pts.push_back(t.frame(s, side * (t.half_width(s) + out)).origin)
	place(parent, ribbon(pts, -side, barrier))

## [side, from, to] past the outside of every sharp bend.
static func bends(t: TrackData, max_radius := 130.0, min_angle := 0.42) -> Array:
	var out := []
	var st := t.step_len()
	var i := 0
	while i < t.count:
		var k := t.curv[i]
		if absf(k) < 1.0 / max_radius:
			i += 1
			continue
		var sg := signf(k)
		var j := i
		var ang := 0.0
		while j < i + t.count and absf(t.curv[j % t.count]) > 1.0 / (max_radius * 1.4) and signf(t.curv[j % t.count]) == sg:
			ang += absf(t.curv[j % t.count]) * st
			j += 1
		if ang > min_angle:
			out.append([-sg, i * st - 8.0, j * st - 4.0])
		i = j + 1
	return out

## Joins spans on the same side that nearly touch, so that each guide is one piece.
static func join(spans: Array, gap := 14.0) -> Array:
	spans.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var out := []
	for q: Array in spans:
		if not out.is_empty() and out[-1][0] == q[0] and q[1] <= out[-1][2] + gap:
			out[-1][2] = maxf(out[-1][2], q[2])
		else:
			out.append(q.duplicate())
	return out
