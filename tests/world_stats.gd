extends Node
## Draw calls / triangles at one spot with each kind of geometry hidden in turn.
func _ready() -> void:
	var t := TrackData.create(TrackDefs.BOGAZ)
	var w := TrackWorld.new()
	add_child(w)
	Quality.apply(1)
	w.build(t)
	var s := float(OS.get_cmdline_user_args()[0])
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 4000
	add_child(cam)
	cam.current = true
	cam.global_position = t.frame(s - 6.0).origin + Vector3(0, 2.2, 0)
	cam.look_at(t.frame(s + 14.0).origin + Vector3(0, 1.1, 0))
	var groups := {}
	for c in w.get_children():
		if c is GeometryInstance3D:
			var k := "multimesh"
			if c is MeshInstance3D:
				var m: Material = c.mesh.surface_get_material(0)
				if m == null:
					m = c.mesh.material
				k = (m as ShaderMaterial).shader.resource_path.get_file().get_slice(".", 0)
			if not groups.has(k):
				groups[k] = []
			groups[k].append(c)
	var all: Array = await _measure()
	print("all draws ", all[0], " tris ", all[1])
	for k: String in groups:
		for c in groups[k]:
			c.visible = false
		var m: Array = await _measure()
		print("  ", k, ": draws ", all[0] - m[0], " tris ", all[1] - m[1])
		for c in groups[k]:
			c.visible = true
	get_tree().quit()

func _measure() -> Array:
	for i in 3:
		await RenderingServer.frame_post_draw
	return [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)]
