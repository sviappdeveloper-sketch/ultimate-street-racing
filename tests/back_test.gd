extends Node
## Android back in the running app: hub question, garage, pause, race, city. godot --headless --path . res://tests/back_test.tscn
var fails := 0
var m: Node
func ok(c: bool, t: String) -> void:
	print("ok   " if c else "FAIL ", t)
	fails += int(not c)
func secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout
func back() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	await secs(0.4)
func pauses() -> Array:
	return m.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is PauseMenu and not n.is_queued_for_deletion())
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.save_enabled = false
	Game.first_run = false
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await secs(0.1)
	await secs(1.5)
	await back()
	ok(ConfirmBox.current != null, "hub: back asks before quitting")
	await back()
	ok(ConfirmBox.current == null, "hub: back again only closes the question")
	await back()
	ok(ConfirmBox.current != null, "hub: asks again")
	ConfirmBox.current.no_button.pressed.emit()
	await secs(0.3)
	ok(ConfirmBox.current == null and is_instance_valid(m.menu), "HAYIR stays in the game")
	m.menu.open_garage()
	await secs(0.3)
	await back()
	ok(m.menu.screen == null and ConfirmBox.current == null, "garage: back returns to the hub, no question")
	for o: Dictionary in [{"track": str(TrackDefs.all()[3].id), "mode": "klasik", "laps": 2}, {"track": "istanbul", "mode": "serbest"}]:
		m.start_race(o)
		await secs(1.0)
		while m._busy or (m.race == null and not is_instance_valid(m.city)): await secs(0.2)
		await secs(2.0)
		await back()
		ok(get_tree().paused and pauses().size() == 1, "%s: back pauses" % o.mode)
		await back()
		ok(not get_tree().paused and pauses().is_empty(), "%s: back resumes" % o.mode)
		await back()
		pauses()[0]._ask_quit()
		await secs(0.3)
		await back()
		ok(ConfirmBox.current == null and get_tree().paused, "%s: back closes the leave question, still paused" % o.mode)
		pauses()[0]._ask_quit()
		await secs(0.2)
		ConfirmBox.current.yes_button.pressed.emit()
		await secs(1.0)
		while m._busy or m.menu == null: await secs(0.2)
		await secs(0.5)
		ok(m.race == null and is_instance_valid(m.menu) and not get_tree().paused, "%s: EVET goes to the hub" % o.mode)
	print("BACK ", "PASS" if fails == 0 else "FAIL", " ", fails)
	get_tree().quit(fails)
