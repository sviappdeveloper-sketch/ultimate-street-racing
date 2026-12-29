extends Node3D
## Country roads at chosen places: -- <tod> -> shots/country_<n>.png
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Quality.apply(2)
	var m := CityMap.new()
	if a.size() > 1 and a[1] == "city": m.build()
	else: m.build_country()
	var w := CityWorld.new()
	w.build(m, a[0])
	add_child(w)
	print("world ms ", w.build_ms, " guides ", w.stats.get("street_guides"), " ", w.stats)
	var cam := Camera3D.new()
	cam.far = 3000.0
	add_child(cam)
	cam.current = true
	var car := CarVisual.new()
	add_child(car)
	car.setup_car({"body": "falkon", "paint": Color(0.35, 0.05, 0.6)}, true)
	car.set_headlights(true)
	var k := 0
	var want := [2, 3, 4, 2, 2, 2]
	var r := RandomNumberGenerator.new()
	r.seed = 4
	while k < 6:
		var i := r.randi() % m.nodes.size()
		if m.adj[i].size() != want[k] or m.nodes[i].y != 0.0: continue
		var e: int = m.adj[i][0]
		if m.ekind[e] in CityMap.SPECIAL or m.edge_len(e) < 40.0: continue
		if k == 0 or k == 3:
			var g := w._gaps(i)
			if absf(float(g[0][2]) - PI) < 0.35: continue
		var d := w._dir(e, m.ea[e] == i)
		var p := m.nodes[i] + d * minf(m.edge_len(e) - 1.0, 40.0) + Vector3(d.z, 0, -d.x) * 2.5
		car.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), p)
		cam.global_position = p + d * 6.2 + Vector3(0, 2.3, 0)
		cam.look_at(p - d * 9.0 + Vector3(0, 1.0, 0))
		cam.fov = 66
		for f in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/country_%d.png" % k)
		k += 1
	get_tree().quit()
