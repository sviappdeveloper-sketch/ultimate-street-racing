extends Node
## Walks through the whole game with screenshots: story race, both chase sides, drift, cameras, free ride. Args: list of stops
var m: Node
var fails := 0
func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/tour_%s.png" % n)
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func go(o: Dictionary, name_: String, marks: Array, limit := 200.0) -> void:
	var t0 := Time.get_ticks_msec()
	m.start_race(o)
	while m.race == null or m._busy: await frames(1)
	var r: Race = m.race
	print("%s: load %d ms, track %s, cars %d, traffic %d, objective '%s'" % [name_, Time.get_ticks_msec() - t0, r.track.id, r.total, r.core.traffic.size(), r.objective])
	r._skip = true
	while r.state != "racing": await get_tree().physics_frame
	m.fade.modulate.a = 0.0
	var b := AiDriver.new(); b.setup(r.player, 0.97, 5); b.core = r.core; b.perfect = 0.5
	if r.mode == "polis": b.hunt = r.cars[0]
	r.bot = b
	var ds := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	for k in marks:
		while r.time < k and r.state == "racing": await get_tree().physics_frame
		if r.state != "racing": break
		await shot("%s_%d" % [name_, int(k)])
		ds = maxf(ds, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if "short" in OS.get_cmdline_user_args() or r.mode == "serbest":
		print("  draws max ", ds, "  score ", int(r.score), " hp ", snappedf(r.player.hp, 0.01)); return
	while is_instance_valid(r) and not r._emitted and r.time < limit: await get_tree().physics_frame
	if not r._emitted: fails += 1; print("  FAIL never finished, state ", r.state, " time ", r.time, " verdict ", r.core.verdict); return
	await get_tree().create_timer(1.5).timeout
	await shot(name_ + "_result")
	print("  ok, verdict '%s' place %d money %d xp %d stars %s draws %d" % [r.core.verdict, r.race_position, Game.money, Game.xp, Game.story, ds])
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.first_run = false; Game.settings = Game.DEFAULTS.duplicate()
	Game.save_enabled = false
	m = load("res://scenes/main.tscn").instantiate(); add_child(m)
	while m.menu == null: await frames(1)
	await frames(10); m.fade.modulate.a = 0.0
	await shot("menu")
	var q := {"mode": "klasik", "laps": 1, "rivals": 3, "level": 1, "weather": "acik", "tod": "gunduz", "knock": true, "skills": true, "traffic": true}
	Game.give_car("yildirim"); Game.car_id = "yildirim"; Game.paint = 6; Game.owned.yildirim.paint = 6
	var stops := {
		"story": [Career.opts_for("b1_1"), [2.0, 20.0]],
		"kacak": [Career.opts_for("kacak_04"), [3.0, 14.0, 30.0]],
		"polis": [Career.opts_for("polis_05"), [3.0, 14.0, 30.0]],
		"kapadokya": [q.merged({"track": "peribacalari"}, true), [6.0, 24.0]],
		"drift": [Career.opts_for("b2_4"), [12.0]],
		"hiz": [Career.opts_for("b1_2"), [14.0]],
		"serbest": [q.merged({"track": "neon", "mode": "serbest", "tod": "gece", "weather": "yagmur"}, true), [8.0, 20.0]],
		"boss": [Career.opts_for("b3_7"), [10.0]],
		"kutup": [q.merged({"track": "kutup", "tod": "gece"}, true), [12.0]],
	}
	var want := OS.get_cmdline_user_args()
	for s in stops:
		if want.is_empty() or s in want or want == PackedStringArray(["short"]): await go(stops[s][0], s, stops[s][1])
	print("TOUR ", "PASS" if fails == 0 else "FAIL"); get_tree().quit(fails)
