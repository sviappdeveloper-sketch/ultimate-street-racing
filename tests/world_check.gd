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
