extends Node
## Headless: a chase night in the open city (wanted from the start, a takedown scores, the escape
## brings the results), then free ride there with the police car, then a race.
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func fail(m: String) -> void:
	print("CHASE FAIL ", m); get_tree().quit(1)
func active(r: Race) -> int:
	var n := 0
	for i in r.total:
		if i != r.me and not r.cars[i].out:
			n += 1
	return n
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.first_run = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	var o: Dictionary = Career.opts_for("kacak_01")
	m.start_race(o)
	while m.city == null or m._busy: await frames(1)
	var night: CityRide = m.city
	print("night: mode=%s heat=%d objective=%s district=%s" % [night.mode, night.traffic.heat, night.objective, night.district])
	if not night.night or night.traffic.heat < 1: return fail("chase night does not start wanted in the open city")
	night.autopilot = true
	await frames(120)
	for a in night.traffic.agents:
		if a.cop and not a.car.out and not a.parked:
			night.traffic._blow_up(a)
			break
	print("chase score after takedown: %d" % night.traffic.chase_score)
	if night.traffic.chase_score < 1000: return fail("no points for the takedown")
	night.traffic._end("escaped")
	var waited := 0
	while waited < 400:
		waited += 1
		await frames(1)
		var shown := false
		for ch in night.get_children():
			if ch is ResultsScreen:
				shown = true
		if shown:
			break
	print("results after %d frames, state=%s" % [waited, night.state])
	if waited >= 400: return fail("no results after the night")
	m._to_menu()
	while m.menu == null or m._busy: await frames(1)
	# free ride, police car, same map
	m._to_menu()
	while m.menu == null or m._busy: await frames(1)
	m.start_race({"track": "istanbul", "mode": "serbest", "car": "devriye", "traffic": true, "weather": "acik", "tod": "gece"})
	while m.city == null or m._busy: await frames(1)
	var c: CityRide = m.city
	print("free ride in the open city: top=%.0f body=%s district=%s" % [c.player.vmax * 3.6, c._look.body, c.district])
	if c._look.body != "devriye": return fail("free ride car not used")
	c.autopilot = true
	await frames(240)
	if c.player.odo < 20.0: return fail("city car did not move")
	c.end_free_ride()
	m._to_menu()
	while m.menu == null or m._busy: await frames(1)
	if not is_instance_valid(m.world): return fail("no track world after the city")
	print("back in the menu: world=%s track=%s" % [m.world.track.id, m.track.id])
	m.start_race({"track": TrackDefs.all()[0].id, "mode": "klasik", "rivals": 2})
	while m.race == null or m._busy: await frames(1)
	while m.race.state != "racing": await frames(1)
	print("a race after the city: total=%d" % m.race.total)
	print("CHASE OK")
	get_tree().quit(0)
