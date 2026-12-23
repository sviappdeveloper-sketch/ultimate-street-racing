extends Node
## Every track: nothing may sit on the drivable road below 6 m, ramps must match TrackData, build
## time, size, run-time props, all conditions, and memory must return when tracks are switched.
## Needs a real renderer (headless drops MultiMesh data):
## xvfb-run -a godot --path . res://tests/world_check.tscn [-- t=halic,alp]

func _ready() -> void:
	var ids := []
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv[0] == "t":
			ids = Array(kv[1].split(",", false))
	if ids.is_empty():
		for d: Dictionary in TrackDefs.all():
			ids.append(d.id)
	var w := TrackWorld.new()
	add_child(w)
	var failures := 0
	var base := await _memory(w, ids[0])
	for id: String in ids:
		var def := TrackDefs.get_def(id)
		var t := TrackData.create(def)
		w.build(t)
		var bad := {}
		var tris := 0
		var ramp_err := _check_ramps(t, w)
		for c in w.get_children():
			if c is MeshInstance3D and c.mesh is ArrayMesh:
				tris += _scan(t, w, c.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX], c.transform, c.mesh.surface_get_material(0), bad)
			elif c is MultiMeshInstance3D:
				var v: PackedVector3Array = c.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for i in c.multimesh.instance_count:
					tris += _scan(t, w, v, c.multimesh.get_instance_transform(i), null, bad)
		var slow := _check_conditions(w)
		_check_extras(t, w)
		print("CHECK ", id, " theme ", t.theme, " len ", int(t.length), " build ", w.build_ms, " ms  scene tris ", tris, "  nodes ", w.get_child_count(),
			"  intrusions ", bad.size(), "  ramp err ", snappedf(ramp_err, 0.0001), "  conditions max ", snappedf(slow, 0.1), " ms  props ", w.used_props.size())
		if not bad.is_empty():
			failures += 1
			var by := {}
			for k in bad:
				var key: String = bad[k].get_slice("mat ", 1)
				if not by.has(key):
					by[key] = []
				by[key].append("s=%d %s" % [k, bad[k].get_slice(" mat", 0)])
			for key in by:
				print("   ", key, " ", by[key].size(), " ", by[key].slice(0, 5))
	var after := await _memory(w, ids[0])
	print("MEMORY first build: static %.1f MB, video %.1f MB, objects %d, nodes %d" % base)
	print("MEMORY after all %d tracks, first rebuilt: static %.1f MB, video %.1f MB, objects %d, nodes %d" % ([ids.size()] + after))
	print("tracks with intrusions: ", failures)
	get_tree().quit()

func _memory(w: TrackWorld, id: String) -> Array:
	w.build(TrackData.create(TrackDefs.get_def(id)))
	w.set_conditions("acik", "aksam")
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))]

## The drivable deck must sit on t.frame(s, lat) + t.ramp_height(s, lat).
func _check_ramps(t: TrackData, w: TrackWorld) -> float:
	var lift: float = w.stunts.DECK_LIFT
	var worst := 0.0
	for i in t.ramps.size():
		var r: Dictionary = t.ramps[i]
		var v: PackedVector3Array = w.stunts.decks[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = w.stunts.decks[i].mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		for k in range(0, v.size(), 3):
			if uv[k].x > 1.02 or uv[k + 1].x > 1.02 or uv[k + 2].x > 1.02:
				continue
			for b: Vector3 in [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(0.34, 0.33, 0.33)]:
				var p := v[k] * b.x + v[k + 1] * b.y + v[k + 2] * b.z
				var q := uv[k] * b.x + uv[k + 1] * b.y + uv[k + 2] * b.z
				var s: float = r.s + clampf(q.y, 0.001, r.len - 0.001)
				var lat: float = r.lat + clampf(q.x, -0.999, 0.999) * r.width * 0.5
				var want := t.frame(s, lat).origin + Vector3(0, t.ramp_height(s, lat) + lift, 0)
				worst = maxf(worst, absf(p.y - want.y))
	return worst

func _check_conditions(w: TrackWorld) -> float:
	var slow := 0.0
	for weather: String in ["yagmur", "kar", "sis", "firtina", "acik"]:
		for tod: String in ["gunduz", "gece", "aksam"]:
			var t0 := Time.get_ticks_usec()
			w.set_conditions(weather, tod)
			slow = maxf(slow, (Time.get_ticks_usec() - t0) / 1000.0)
	w.update_bottles(1.0, 0.0)
	if not w.track.bottles.is_empty():
		w.hide_bottle(0, 2.0)
		assert(not w.stunts.visible_bottle(0))
		w.update_bottles(3.5, 0.0)
		assert(w.stunts.visible_bottle(0))
	return slow

func _check_extras(t: TrackData, w: TrackWorld) -> void:
	for round_ in 2:
		w.set_roadblocks([{"s": t.length * 0.3, "lat": -3.0}, {"s": t.length * 0.3, "lat": 3.0}])
		w.set_strips([{"s": t.length * 0.55, "lat": 0.0}])
		w.set_speed_cams([t.length * 0.2, t.length * 0.7])
		w.flash_cam(1)
		w.flash_cam(7)
	w.set_roadblocks([])
	w.set_strips([])
	w.set_speed_cams([])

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
			if k < 0 or q[0] > t.hw[k] + 2.0:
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
				if OS.has_environment("WC_DEBUG") and mat == w.mats.get("land"):
					print("      DBG s=%d zone=%s roady=%.2f hw=%.1f tri=" % [s, t.zone_at(s), t.frame(s, lat).origin.y, t.half_width(s)], a, b, c)
	return v.size() / 3
