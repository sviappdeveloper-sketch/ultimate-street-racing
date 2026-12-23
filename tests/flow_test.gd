extends Node
## Headless: menu -> race -> pause/resume -> pause/restart -> finish -> again -> menu
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func fail(m: String) -> void:
	print("FLOW FAIL ", m); get_tree().quit(1)
func find(c: Variant) -> Node:
	for n in get_child(0).get_children():
		if is_instance_of(n, c) and not n.is_queued_for_deletion(): return n
	return null
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.first_run = false
	Game.race_opts = Game.RACE_DEFAULTS.duplicate()
	var races: int = Game.stats.races
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	m.start_race({"track": "bogaz", "mode": "klasik", "laps": 2, "rivals": 3, "level": 1, "weather": "acik", "tod": "aksam", "knock": true, "skills": true, "traffic": true})
	while m.race == null: await frames(1)
	var r: Race = m.race
	r._skip = true
	while r.state != "racing": await frames(1)
	await frames(120)
	r.hud.pause_pressed.emit()
	await frames(5)
	if not get_tree().paused: return fail("not paused")
	var t := r.time
	await frames(60)
	if r.time != t: return fail("time runs in pause")
	find(PauseMenu).resume.emit()
	await frames(30)
	if get_tree().paused or r.time <= t: return fail("resume")
	r.hud.pause_pressed.emit()
	await frames(3)
	find(PauseMenu).restart.emit()
	while m.race == r or m.race == null: await frames(1)
	r = m.race
	r._skip = true
	while r.state != "racing": await frames(1)
	var ai := AiDriver.new(); ai.setup(r.player, 0.80, 3); r.bot = ai   # slow player: must finish last
	while not r._emitted: await frames(1)
	print("place ", r.race_position, " finish ", r.core.finish)
	if r.race_position != 4 or r.core.finish[3] <= 0.0: return fail("result")
	if Game.stats.races != races + 1: return fail("stats")
	await frames(60)
	var res: Node = null
	for n in r.get_children(): if n is ResultsScreen: res = n
	res.again.emit()
	while m.race == r or m.race == null: await frames(1)
	await frames(60)
	m._to_menu()
	while m.menu == null: await frames(1)
	await frames(60)
	print("FLOW PASS nodes=", get_tree().get_node_count(), " orphans=", int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)))
	get_tree().quit()
