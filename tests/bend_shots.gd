extends Node3D
## Guides on the circuits: driver's view before the first guided bend of each: -- id id ...  -> shots/bend_<id>.png
func _ready() -> void:
	Quality.apply(2)
	var cam := Camera3D.new()
	cam.far = 2500.0
	add_child(cam)
	for id in OS.get_cmdline_user_args():
		var def := TrackDefs.get_def(id)
		var t := TrackData.create(def)
		var w := TrackWorld.new()
		add_child(w)
		w.build(t)
		w.set_conditions("acik", def.tod)
		var q := GuideRail.join(GuideRail.bends(t))
		print(id, " guides ", q.size())
		if q.is_empty(): continue
		cam.current = true
		var s: float = q[q.size() / 2][1] - 6.0
		cam.global_position = t.frame(s, 0.0).origin + Vector3(0, 2.3, 0)
		cam.look_at(t.frame(s + 22.0, 0.0).origin + Vector3(0, 1.2, 0))
		cam.fov = 66
		for f in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/bend_%s.png" % id)
		remove_child(w)
		w.free()
	get_tree().quit()
