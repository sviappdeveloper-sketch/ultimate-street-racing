extends Node
## Chase nights with a target, driven by a careful autopilot: -- [runs per setting]. Prints how often it gets there.
var ride: CityRide
var cases := []
var cur := {}
var res := {}
var t := 0.0
var map: CityMap
var world: CityWorld
func _ready() -> void:
	Engine.time_scale = 1.0
	Game.save_enabled = false
	var n := int(OS.get_cmdline_user_args()[0]) if not OS.get_cmdline_user_args().is_empty() else 2
	var args := OS.get_cmdline_user_args()
	for h in ([int(args[1])] if args.size() > 1 else [1, 2, 3, 4, 5]):
		for g in [["paket", 1], ["paket", 2], ["yaris", 0]]:
			for k in n:
				cases.append({"mode": "kacak", "goal": g[0], "goal_n": g[1], "heat": h, "seed": 100 + k * 7 + h, "car": ["poyraz", "doruk", "falkon", "karayel", "yildirim"][h - 1], "tod": "gece", "weather": "acik"})
	map = CityMap.new()
	map.build_country()
	set_physics_process(false)
	_next()
func _next() -> void:
	if ride:
		remove_child(ride)
		ride.free()
	if cases.is_empty():
		print("---")
		for k: String in res: print(k, "  ", res[k])
		get_tree().quit()
		return
	cur = cases.pop_front()
	t = 0.0
	world = CityWorld.new()      # no scenery: only the driving counts
	world.mats.prop = StandardMaterial3D.new()
	world.mats.lamp = world.mats.prop
	ride = CityRide.new()
	add_child(ride)
	ride.setup(cur, map, world)
	ride.autopilot = true
	ride.ap_pace = 0.92
	ride.set_process(false)
	ride.set_physics_process(false)
	_run()
func _run() -> void:
	var dist := ride.mission._full
	var log_ := []
	ride.mission.event.connect(func(k: String, x: String) -> void:
		if k != "beep": log_.append("%s%s@%d(%ds left)" % [k, x, ride.time, ride.mission.time_left]))
	var verdict := "?"
	var minhp := 1.0
	var step := 0
	while ride.state == "racing" and ride.time < 600.0:
		ride._physics_process(1.0 / 60.0)
		minhp = minf(minhp, ride.player.hp)
		step += 1
		if step % 600 == 0: await get_tree().process_frame
	verdict = "WIN" if ride.traffic.summary().get("how", "") == "done" else ("caught" if ride.traffic.summary().get("how", "") == "caught" else "late")
	var key := "%s%d heat%d" % [cur.goal, cur.goal_n, cur.heat]
	if not res.has(key): res[key] = []
	res[key].append(verdict)
	print(key, " seed ", cur.seed, " first leg ", int(dist), " m  ", verdict, "  ", int(ride.time), " s  hp ", snappedf(minhp, 0.01), "  ", ", ".join(log_), ("  place %d" % ride.mission.place) if cur.goal == "yaris" else "")
	_next.call_deferred()
