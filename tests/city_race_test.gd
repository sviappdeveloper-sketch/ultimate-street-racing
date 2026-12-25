extends Node
## Races on the city routes through the main scene. Headless: each route starts, the bot drives
## a while and gains progress. With a window (ROUTE=id): screenshots /tmp/cr_*.png.
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.first_run = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	var headless := DisplayServer.get_name() == "headless"
	var ids := []
	for d in TrackCity.ALL:
		ids.append(d.id)
	if OS.get_environment("ROUTE") != "":
		ids = [OS.get_environment("ROUTE")]
	var modes := ["klasik", "eleme", "drift"]
	var bad := 0
	for k in ids.size():
		var mode: String = modes[k % 3] if headless else "klasik"
		var t0 := Time.get_ticks_msec()
		m.start_race({"track": ids[k], "mode": mode, "rivals": 3, "laps": 1, "traffic": true, "weather": "acik", "tod": "aksam"})
		while m.race == null or m._busy: await frames(1)
		var r: Race = m.race
		var load_ms := Time.get_ticks_msec() - t0
		while r.state != "racing": await frames(1)
		r.bot = AiDriver.new()
		r.bot.setup(r.player, 1.0, 3)
		r.bot.core = r.core
		var shot := 0
		for f in (600 if headless else 900):
			await frames(1)
			if not headless and shot < 3 and r.hud._turn.visible and int(r.hud._turn.data.get("m", 999)) <= 60 and f > 60:
				get_viewport().get_texture().get_image().save_png("/tmp/cr_turn%d.png" % shot)
				shot += 1
				await frames(40)
			if false and not headless and f % 180 == 120:
				get_viewport().get_texture().get_image().save_png("/tmp/cr_%d.png" % shot)
				shot += 1
		var rivals := 0.0
		for i in r.total:
			if i != r.me:
				rivals = maxf(rivals, r.cars[i].progress)
		var ok: bool = r.player.progress > 150.0 and (rivals > 150.0 or mode == "drift")
		if not ok:
			bad += 1
		print("CITYRACE %s %s load=%dms len=%.0f me=%.0f best_rival=%.0f barred=%s %s" % [ids[k], mode, load_ms, r.track.length, r.player.progress, rivals,
			m.world.stats.get("barred_streets", -1), "OK" if ok else "SLOW"])
		get_tree().paused = false
		m._to_menu()
		while m.menu == null or m._busy: await frames(1)
	print("CITYRACE DONE bad=%d" % bad)
	get_tree().quit(0 if bad == 0 else 1)
