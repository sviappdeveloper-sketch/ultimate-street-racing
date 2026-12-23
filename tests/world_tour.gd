extends Node3D
## Chase views of many tracks: xvfb-run -a godot --path . --resolution 960x432 res://tests/world_tour.tscn -- t=alp,ege
## x=1 places a roadblock, a spike strip and a flashing speed camera just ahead of each view.
## Options: n=views per track, s=fractions, w=weather, tod=, q=level, out=dir. Images go to out/<id>_<k>.png.

func _ready() -> void:
	var ids := []
	var n_views := 3
	var fr := []
	var weather := ""
	var tod := ""
	var q := 1
	var out := "/tmp/w1shots"
	var high := 2.2
	var back := 6.0
	var extras := false
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"t": ids = Array(kv[1].split(",", false))
			"n": n_views = int(kv[1])
			"s": fr = Array(kv[1].split_floats(",", false))
			"w": weather = kv[1]
			"tod": tod = kv[1]
			"q": q = int(kv[1])
			"out": out = kv[1]
			"h": high = float(kv[1])
			"back": back = float(kv[1])
			"x": extras = kv[1] == "1"
	if ids.is_empty():
		for d: Dictionary in TrackDefs.all():
			ids.append(d.id)
	DirAccess.make_dir_recursive_absolute(out)
	Quality.apply(q)
	var world := TrackWorld.new()
	add_child(world)
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 3000
	add_child(cam)
	cam.current = true
	var car := _dummy_car()
	add_child(car)
	for id: String in ids:
		var def := TrackDefs.get_def(id)
		var t := TrackData.create(def)
		var t0 := Time.get_ticks_msec()
		world.build(t)
		var ms := Time.get_ticks_msec() - t0
		var w: String = weather if weather != "" else def.get("weather", "acik")
		var d: String = tod if tod != "" else def.get("tod", "aksam")
		world.set_conditions(w, d)
		world.update_bottles(0.6)
		world.set_start_lights(2)
		var views := fr.duplicate()
		if views.is_empty():
			var seen := []
			for z: Dictionary in t.zones:
				if not seen.has(z.name) and seen.size() < n_views:
					seen.append(z.name)
					views.append((z.from + (z.to - z.from) * 0.35) / t.length)
			var k := 0
			while views.size() < n_views:
				views.append([0.88, 0.62, 0.16, 0.45][k % 4])
				k += 1
		var draws := 0
		var tris := 0
		for i in views.size():
			var s: float = views[i] * t.length
			var f := t.frame(s - back)
			cam.global_position = f.origin + Vector3(0, high, 0)
			cam.look_at(t.frame(s + 14.0).origin + Vector3(0, 1.1, 0))
			car.global_transform = t.frame(s + 4.0, 2.6)
			if extras:
				world.set_roadblocks([{"s": s + 24.0, "lat": -3.5}, {"s": s + 24.0, "lat": 3.5}])
				world.set_strips([{"s": s + 12.0, "lat": -3.0}])
				var u0 := Time.get_ticks_usec()
				world.set_speed_cams([t.wrap_s(s + 30.0)])
				world.flash_cam(0)
				print("extras us ", Time.get_ticks_usec() - u0)
			for j in 3:
				await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.resize(480, 216, Image.INTERPOLATE_LANCZOS)
			img.save_png("%s/%s_%d.png" % [out, id, i])
			draws = maxi(draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			tris = maxi(tris, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		print("TRACK ", id, " theme ", t.theme, " build ", ms, " ms  draws ", draws, "  tris ", tris, "  props ", world.used_props.size())
	get_tree().quit()

func _dummy_car() -> Node3D:
	var n := Node3D.new()
	for part: Array in [[Vector3(2.0, 0.55, 4.5), Vector3(0, 0.6, 0), Color(0.6, 0.02, 0.02), 0.0],
			[Vector3(1.7, 0.45, 2.0), Vector3(0, 1.05, 0.3), Color(0.03, 0.03, 0.05), 0.0],
			[Vector3(1.7, 0.1, 0.05), Vector3(0, 0.75, 2.27), Color(1, 0.02, 0.01), 2.5]]:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = part[0]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[2]
		mat.roughness = 0.25
		mat.metallic = 0.4
		if part[3] > 0.0:
			mat.emission_enabled = true
			mat.emission = part[2]
			mat.emission_energy_multiplier = part[3]
		b.material = mat
		m.mesh = b
		m.position = part[1]
		n.add_child(m)
	return n
