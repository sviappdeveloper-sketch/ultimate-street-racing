extends Node
## The real way in: menu -> random job / episode -> race -> result, on the main scene.
func _ready() -> void:
	Game.save_enabled = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	for i in 30: await get_tree().process_frame
	for g in ["paket", "yaris", "kac"]:
		var o := ChaseScreen.random_job()
		o.goal = g
		var t0 := Time.get_ticks_msec()
		var worst := 0
		m.start_city(o)
		var last := t0
		while m.city == null or not m.city.is_physics_processing():
			await get_tree().process_frame
			var n := Time.get_ticks_msec()
			worst = maxi(worst, n - last)
			last = n
			if n - t0 > 60000: break
		print(g, " ready in ", Time.get_ticks_msec() - t0, " ms, longest frame ", worst, "  country ", m.city.map.country, " mission ", m.city.mission != null, " objective ", m.city.objective)
		for i in 120: await get_tree().process_frame
		if g == "paket":
			m.city._on_mission("late", "")
		else:
			m.city.traffic._end("done" if g == "yaris" else "escaped")
		for i in 400: await get_tree().process_frame
		print("  results ", m.find_children("*", "ResultsScreen", true, false).size(), " state ", m.city.state if is_instance_valid(m.city) else "-")
	print("JOB FLOW PASS")
	get_tree().quit()
