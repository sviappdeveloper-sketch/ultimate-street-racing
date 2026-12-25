extends Node3D
## World renders: godot --path . res://tests/world_shot.tscn -- s=20,300 q=1 (free=x,y,z,tx,ty,tz)

func _ready() -> void:
	var shots := [20.0, 250.0, 560.0, 1120.0, 1350.0, 1800.0, 2150.0, 2600.0, 3050.0]
	var q := 1
	var free := []
	var car := true
	var peeks := []
	var weather := "acik"
	var tod := "aksam"
	var time := 0.6
	var prefix := "world"
	var tid := "bogaz"
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"s":
				shots = Array(kv[1].split_floats(",", false))
			"q":
				q = int(kv[1])
			"free":
				free.append(Array(kv[1].split_floats(",")))
			"peek":          # peek=s,lat: close look from 9 m back, a little to the side
				peeks.append(Array(kv[1].split_floats(",")))
			"nocar":
				car = false
			"w":
				weather = kv[1]
			"tod":
				tod = kv[1]
			"time":
				time = float(kv[1])
			"t":
				tid = kv[1]
			"prefix":
				prefix = kv[1]
	var t := TrackData.create(TrackDefs.get_def(tid))
	var world := TrackWorld.new()
	add_child(world)
	Quality.apply(q)
	world.build(t)
	print("build ms ", world.build_ms)
	world.set_start_lights(2)
	world.set_conditions(weather, tod)
	world.update_bottles(time)
	var cam := Camera3D.new()
	cam.fov = 70
	cam.far = 4000
	add_child(cam)
	cam.current = true
	var dummy := _dummy_car()
	add_child(dummy)
	var views := []
	for s: float in shots:
		views.append(["s%04d" % int(s), s])
	for i in free.size():
		views.append(["free%d" % i, free[i]])
	for i in peeks.size():
		var p: Array = peeks[i]
		var eye := t.frame(p[0] - 9.0, -p[1] * 0.6).origin + Vector3(0, 2.4, 0)
		var at := t.frame(p[0] + 2.0, p[1]).origin + Vector3(0, 0.9, 0)
		views.append(["peek%d" % i, [eye.x, eye.y, eye.z, at.x, at.y, at.z]])
	var tris := 0
	for v: Array in views:
		if v[1] is float:
			var s: float = v[1]
			var f := t.frame(s - 6.0, 0.0)
			cam.global_position = f.origin + Vector3(0, 2.2, 0)
			var look := t.frame(s + 14.0, 0.0).origin + Vector3(0, 1.1, 0)
			cam.look_at(look)
			dummy.visible = car
			dummy.global_transform = t.frame(s + 5.0, 2.8)
		else:
			var p: Array = v[1]
			cam.global_position = Vector3(p[0], p[1], p[2])
			cam.look_at(Vector3(p[3], p[4], p[5]))
			dummy.visible = false
		for i in 3:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/%s_%s.png" % [prefix, v[0]])
		print(v[0], " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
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
