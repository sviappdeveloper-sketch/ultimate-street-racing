extends Node
## Draw calls / triangles at some spots with each kind of geometry hidden in turn.
## ... res://tests/world_stats.tscn -- t=gecit s=0.1,0.5 (fractions of a lap)
func _ready() -> void:
	var id := "bogaz"
	var fr := [0.1]
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv[0] == "t":
			id = kv[1]
		elif kv[0] == "s":
			fr = Array(kv[1].split_floats(",", false))
	var t := TrackData.create(TrackDefs.get_def(id))
	var w := TrackWorld.new()
	add_child(w)
	Quality.apply(1)
	w.build(t)
	w.set_conditions(TrackDefs.get_def(id).weather, TrackDefs.get_def(id).tod)
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 3000
	add_child(cam)
	cam.current = true
	var groups := {}
	for c in w.get_children():
		if c is GeometryInstance3D:
			var k := "multimesh"
			if c is MeshInstance3D:
				var m: Material = c.mesh.surface_get_material(0)
				if m == null:
					m = c.mesh.material
				k = (m as ShaderMaterial).shader.resource_path.get_file().get_slice(".", 0)
				k += "@%d%s" % [int(c.visibility_range_end), "s" if c.cast_shadow else ""]
			if not groups.has(k):
				groups[k] = []
			groups[k].append(c)
	for f: float in fr:
		var s := f * t.length
		cam.global_position = t.frame(s - 6.0).origin + Vector3(0, 2.2, 0)
		cam.look_at(t.frame(s + 14.0).origin + Vector3(0, 1.1, 0))
		var all: Array = await _measure()
		print(id, " s=", f, " all draws ", all[0], " tris ", all[1])
		for k: String in groups:
			for c in groups[k]:
				c.visible = false
			var m: Array = await _measure()
			if all[1] - m[1] > 3000:
				print("    ", k, ": draws ", all[0] - m[0], " tris ", all[1] - m[1])
			for c in groups[k]:
				c.visible = true
	get_tree().quit()

func _measure() -> Array:
	for i in 3:
		await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
