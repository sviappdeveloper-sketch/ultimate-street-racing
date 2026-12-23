extends Node
## Clearance check: nothing may sit on the drivable road below 6 m; road mesh must lie on t.frame.
## Needs a real renderer (headless drops MultiMesh data): xvfb-run -a godot --path . res://tests/world_check.tscn

func _ready() -> void:
	var t := TrackData.create(TrackDefs.BOGAZ)
	var w := TrackWorld.new()
	add_child(w)
	w.build(t)
	var bad := {}
	var tris := 0
	_check_ramps(t, w)
	_check_conditions(w)
	# ramps and canisters are meant to be on the road: they are checked above
	for c in w.get_children():
		if c is MeshInstance3D and c.mesh is ArrayMesh:
			tris += _scan(t, w, c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], c.transform, c.mesh.surface_get_material(0), bad)
		elif c is MultiMeshInstance3D:
			var before := bad.size()
			var v: PackedVector3Array = c.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in c.multimesh.instance_count:
				tris += _scan(t, w, v, c.multimesh.get_instance_transform(i), null, bad)
				if bad.size() > before:
					print("multimesh intrusion, verts ", v.size(), " at ", c.multimesh.get_instance_transform(i).origin)
					before = bad.size()
	print("build ms ", w.build_ms, "  total triangles ", tris, "  nodes ", w.get_child_count())
	print("intrusions: ", bad.size())
	var by := {}
	for k in bad:
		var key: String = bad[k].get_slice("mat ", 1)
		if not by.has(key):
			by[key] = []
		by[key].append("s=%d %s" % [k, bad[k].get_slice(" mat", 0)])
	for key in by:
		print(key, " ", by[key].size(), " ", by[key].slice(0, 6))
	get_tree().quit()

## The drivable deck must sit on t.frame(s, lat) + t.ramp_height(s, lat).
func _check_ramps(t: TrackData, w: TrackWorld) -> void:
	var lift: float = w.stunts.DECK_LIFT
	for i in t.ramps.size():
		var r: Dictionary = t.ramps[i]
		var v: PackedVector3Array = w.stunts.decks[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = w.stunts.decks[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		var worst := 0.0
		var samples := 0
		for k in range(0, v.size(), 3):
			if uv[k].x > 1.02 or uv[k + 1].x > 1.02 or uv[k + 2].x > 1.02:
				continue
			# corners and interior points of every deck triangle
			for b: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.34, 0.33, 0.33), Vector3(0.5, 0.5, 0), Vector3(0, 0.5, 0.5)]:
				var p := v[k] * b.x + v[k + 1] * b.y + v[k + 2] * b.z
				var q := uv[k] * b.x + uv[k + 1] * b.y + uv[k + 2] * b.z
				var s: float = r.s + clampf(q.y, 0.001, r.len - 0.001)
				var lat: float = r.lat + clampf(q.x, -0.999, 0.999) * r.width * 0.5
				var want := t.frame(s, lat).origin + Vector3(0, t.ramp_height(s, lat) + lift, 0)
				worst = maxf(worst, absf(p.y - want.y))
				samples += 1
		print("ramp ", i, " s=", snappedf(r.s, 0.1), " roll ", r.roll, " samples ", samples, " max height error ", snappedf(worst, 0.0001), " m")

func _check_conditions(w: TrackWorld) -> void:
	for c: Array in [["yagmur", "gece"], ["acik", "gece"], ["yagmur", "aksam"], ["acik", "aksam"]]:
		var t0 := Time.get_ticks_usec()
		w.set_conditions(c[0], c[1])
		print("set_conditions ", c, " ", (Time.get_ticks_usec() - t0) / 1000.0, " ms")
	w.update_bottles(1.0, 0.0)
	w.hide_bottle(0, 2.0)
	assert(not w.stunts.visible_bottle(0))
	w.update_bottles(3.5, 0.0)
	assert(w.stunts.visible_bottle(0))

func _scan(t: TrackData, w: TrackWorld, v: PackedVector3Array, xf: Transform3D, mat: Material, bad: Dictionary) -> int:
	if v.is_empty():
		return 0
	var indexed := v.size() % 3 != 0
	if mat == w.mats.get("road") or mat == w.mats.get("water") or indexed:
		return v.size() / 3
	for i in range(0, v.size(), 3):
		var a := xf * v[i]
		var b := xf * v[i + 1]
		var c := xf * v[i + 2]
		for p: Vector3 in [a, b, c, (a + b + c) / 3.0, (a + b) * 0.5, (b + c) * 0.5, (c + a) * 0.5]:
			var q := w.nearest_xz(p.x, p.z, 14.0)
			var k: int = q[1]
			if k < 0:
				continue
			var pr := t.project(p, k)
			var s: float = pr[0]
			var fr := w.flat_right(s)
			var lat: float = (p - t.frame(s).origin).dot(fr)
			if absf(lat) > t.half_width(s) - 0.05:
				continue
			var h := p.y - t.frame(s, lat).origin.y
			if h > 0.06 and h < 6.0:
				bad[int(s)] = "lat %.1f h %.2f mat %s" % [lat, h, mat.shader.resource_path.get_file() if mat else "multimesh"]
	return v.size() / 3
