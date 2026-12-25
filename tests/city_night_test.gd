extends Node
## A fugitive's night in the open city: wanted from the start, a roadblock with spike strips,
## heavy units and the helicopter at heat 4, hiding in a tunnel cools the chase down, the night
## ends with an escape and its summary. Window: /tmp/cn_*.png.
var ride: CityRide
var t := 0.0
var step := 0
var log_t := 0.0
var info := {}
var notes := []
var shots := 0
var headless := true

func _ready() -> void:
	headless = DisplayServer.get_name() == "headless"
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "kacak", "chase": "kacak_03", "heat": 2, "goal": "odul", "goal_n": 900000, "title": "Test", "car": "karayel", "tod": "gece"})
	ride.autopilot = true
	ride.finished.connect(func(rows: Array, i: Dictionary) -> void:
		info = i
		var r := ResultsScreen.new()
		add_child(r)
		r.show_results(rows, i))

func shot(name: String) -> void:
	if headless:
		return
	get_viewport().get_texture().get_image().save_png("/tmp/cn_%s.png" % name)

func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		notes.append(what)

func _process(dt: float) -> void:
	t += dt
	log_t -= dt
	var tr := ride.traffic
	if log_t <= 0.0:
		log_t = 2.0
		var cops := tr.agents.filter(func(a: CityTraffic.Agent) -> bool: return a.cop and not a.car.out)
		print("  t=%.0f heat=%d phase=%s bust=%.2f esc=%.2f bounty=%d blocks=%d cops=%d heli=%s hidden=%s tire=%.1f" % [t, tr.heat, tr.phase, tr.bust,
			tr.escape, tr.chase_score, tr._blocks.size(), cops.size(), tr.heli.active, tr.hidden, ride.player.tire_t])
	match step:
		0:
			if t > 2.0:
				check(tr.heat == 2 and tr.phase == "pursuit" and ride.mode == "kacak", "wanted at heat 2 from the start")
				check(ride.objective.contains("900.000"), "objective names the bounty: " + ride.objective)
				tr._block_t = 0.0
				step = 1
		1:
			if not tr._blocks.is_empty():
				var b: Dictionary = tr._blocks[0]
				var parked := tr.agents.filter(func(a: CityTraffic.Agent) -> bool: return a.parked).size()
				check(parked >= 2, "roadblock of %d parked cars" % parked)
				# stop in front of it for a look
				ride.autopilot = false
				ride.player.place_at((b.at as Vector3) - (b.dir as Vector3) * 45.0 + (b.right as Vector3) * float(b.gap) * 0.3, atan2(-(b.dir as Vector3).x, -(b.dir as Vector3).z))
				ride.player.vel = Vector3.ZERO
				tr.heat_xp = 1.2       # heat 2 -> 3: spike strips from now on
				step = 2
				t = 100.0
			elif t > 30.0:
				check(false, "a roadblock was placed")
				step = 3
		2:
			if t > 101.5:
				shot("block")
				# a block at heat 3 carries strips: drive over one
				tr.heat = 3
				tr._clear_blocks()
				tr._block_t = 0.0
				ride.autopilot = true
				step = 3
				t = 200.0
		3:
			var with_strips := tr._blocks.filter(func(b: Dictionary) -> bool: return not (b.strips as Array).is_empty())
			if not with_strips.is_empty():
				var st: Dictionary = (with_strips[0].strips as Array)[0]
				ride.player.place_at(st.at as Vector3, atan2(-(with_strips[0].dir as Vector3).x, -(with_strips[0].dir as Vector3).z))
				step = 4
				t = 300.0
			elif t > 240.0:
				check(false, "a roadblock with spike strips")
				step = 5
		4:
			if t > 300.5:
				check(ride.player.tire_t > 0.0 and tr.spikes_hit >= 1, "spike strip punctures the tyres")
				tr.heat_xp = 3.1
				step = 5
				t = 400.0
		5:
			if t > 401.0:
				check(tr.heat == 4 and tr.heli.active, "heat 4 brings the helicopter")
				# a quiet moment so the helicopter is in the picture
				for a in tr.agents:
					if a.cop and not a.car.out and not a.parked:
						tr._spawn(a, 250.0, 400.0)
				step = 55
		55:
			if t > 406.0:
				shot("heli")
				ride.autopilot = true
				var heavy := tr.agents.filter(func(a: CityTraffic.Agent) -> bool: return a.heavy).size()
				check(heavy >= 1, "heavy units at heat 4 (%d)" % heavy)
				# into the tunnel, every chasing car far away
				var tun := -1
				for e in ride.map.ea.size():
					if ride.map.edead[e] == 0 and ride.map.ekind[e] == "tunnel":
						tun = e
				var p := ride.map.nodes[ride.map.ea[tun]].lerp(ride.map.nodes[ride.map.eb[tun]], 0.5)
				p.y = ride.map.height_at(tun, 0.5)
				var d := ride.map.nodes[ride.map.eb[tun]] - ride.map.nodes[ride.map.ea[tun]]
				ride.autopilot = false
				ride.player.place_at(p, atan2(-d.x, -d.z))
				ride.player.vel = Vector3.ZERO
				for a in tr.agents:
					if a.cop and not a.car.out and not a.parked:
						tr._spawn(a, 600.0, 2000.0)
				tr._clear_blocks()
				ride.opts.goal_n = 1500
				tr.chase_score += 1600
				step = 6
				t = 500.0
		6:
			if t > 504.0 and not notes.has("_c"):
				notes.append("_c")
				check(tr.hidden, "the tunnel hides the player")
				check(tr.phase == "cooldown" and not tr.heli_sees, "out of sight: the chase cools down")
				check(not tr.search_circle().is_empty(), "search area on the map")
			if not info.is_empty():
				check(str(info.get("verdict", "")) == "kactin", "night ends with an escape")
				check(info.get("chase_sum") is Dictionary and int(info.chase_sum.get("bounty", 0)) >= 1500, "summary with the bounty: %s" % str(info.get("chase_sum")))
				check(int(info.get("stars", 0)) >= 1, "stars: %d" % int(info.get("stars", 0)))
				notes.erase("_c")
				step = 7
				t = 600.0
			elif t > 560.0:
				check(false, "night ended")
				step = 8
		7:
			if t > 603.0:
				shot("results")
				step = 8
		8:
			print("CITYNIGHT %s %s" % ["OK" if notes.is_empty() else "FAIL", notes])
			get_tree().quit(0 if notes.is_empty() else 1)
