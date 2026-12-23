extends Node
## The UI against the real app: an easy-scheme solo race, then a Wi-Fi room on this machine.
## godot --headless --path . res://tests/ui_smoke.tscn

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var saved: Dictionary = Game.settings.duplicate()
	var first := Game.first_run
	var saved_race: Dictionary = Game.race_opts.duplicate()
	Game.first_run = false
	Game.settings.control = "easy"
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null:
		await _wait(0.2)
	m.menu.open_quick(false)
	await _wait(0.3)
	(m.menu.screen as RaceSetup).start.emit()
	while m.race == null:
		await _wait(0.2)
	m.race._skip = true
	while m.race.state != "racing":
		await _wait(0.2)
	await _wait(4.0)
	print("solo: lane ", m.race.hud.controls.lane, "  speed %.0f km/h" % m.race.player.kmh())
	m.race.hud.cycle_camera()
	m._to_menu()
	while m.menu == null:
		await _wait(0.2)
	m.open_multiplayer()
	var mp: MultiplayerScreen = m.mp
	await _wait(0.3)
	mp.lan = true
	mp.show_page("choose")
	m.net.create(true)
	if mp.error != "":
		print("no Wi-Fi here (", mp.error.left(30), "...): hosting on localhost instead")
		m.net.server = GameServer.new()
		m.net.server.process_mode = Node.PROCESS_MODE_ALWAYS
		m.net.add_child(m.net.server)
		m.net.server.listen(NetConfig.LAN_PORT, true)
		var hello: Dictionary = m.net._me()
		hello.merge({"t": "create", "o": Game.race_opts})
		m.net._connect("ws://127.0.0.1:%d" % NetConfig.LAN_PORT, hello)
	for i in 30:
		await _wait(0.2)
		if mp.page == "lobby":
			break
	print("lan room: page=", mp.page, " code=", m.net.room.get("code", ""), " error=", mp.error)
	if mp.page == "lobby":
		mp.open_options()
		mp._form.rows.fill.seg.buttons[1].pressed.emit()
		await _wait(1.0)
		print("opts fill=", m.net.room.opts.fill, " blocker='", mp.start_blocker(), "'")
		mp.back()
		mp._start_btn.pressed.emit()
		for i in 60:
			await _wait(0.2)
			if m.race != null and m.race.is_net:
				break
		await _wait(6.0)
		print("net race: ", m.race != null and m.race.is_net, " state=", m.race.state if m.race else "")
		m.pause()
		await _wait(0.5)
		m.net.leave()
		m._to_menu()
		await _wait(1.5)
	Game.settings.merge(saved, true)
	Game.first_run = first
	Game.race_opts.clear()
	Game.race_opts.merge(saved_race)
	Game.save()
	print("ui_smoke done")
	get_tree().quit()
