extends Node
## Headless: a chase night on the big Istanbul map (patrol car blows up, heat rises, backup joins),
## then free ride there with the police car.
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
	if o.track != "istanbul": return fail("chase is not on the Istanbul map")
	m.start_race(o)
	while m.race == null: await frames(1)
	var r: Race = m.race
	print("start s=%.0f district=%s total=%d active=%d heat=%d" % [r.player.s, r.track.district_at(r.player.s), r.total, active(r), r.core.heat])
	if r.total != 7: return fail("pool is not 6 patrol cars")
	while r.state != "racing": await frames(1)
	r.bot = AiDriver.new()
	r.bot.setup(r.player, 1.0, 3)
	r.bot.core = r.core
	await frames(240)
	var a0 := active(r)
	var victim := -1
	for i in r.total:
		if i != r.me and not r.cars[i].out:
			victim = i
			break
	r.cars[victim].hp = 0.0
	await frames(3)
	var booms := 0
	for c in r.get_children():
		if c is Explosion:
			booms += 1
	print("after takedown: takedowns=%d out=%s explosions=%d active=%d visible=%s" % [r.core.takedowns, r.cars[victim].out, booms, active(r), r.visuals[victim].visible])
	if r.core.takedowns != 1 or not r.cars[victim].out or booms != 1: return fail("no blow-up")
	print("chase score after takedown: %d" % r.core.chase_score)
	if r.core.chase_score < 1000: return fail("no points for the takedown")
	r.core.heat_xp += 2.2
	await frames(60)
	print("heat now %d (start %d), active=%d" % [r.core.heat, r.core.start_heat, active(r)])
	if r.core.heat < r.core.start_heat + 2: return fail("heat did not rise")
	await frames(600)
	print("after backup: active=%d want=%d verdict=%s district=%s" % [active(r), r.core.COPS_AT_HEAT[r.core.heat - 1], r.core.verdict, r.district])
	if active(r) <= a0 and r.core.verdict == "": return fail("no backup came")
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
