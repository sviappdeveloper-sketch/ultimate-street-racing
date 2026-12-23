extends Node
## Headless smoke test of the CarVisual API, including calls made before the node is in the tree.
func _ready() -> void:
	var cars: Array[CarVisual] = []
	for player in [true, false]:
		var c := CarVisual.new()
		c.set_headlights(true)
		c.setup(Color.RED, player)
		add_child(c)
		c.set_paint(Color.BLACK)
		cars.append(c)
	var sim := CarSim.new()
	var inp := CarInput.new()
	sim.nitro_on = true
	sim.drifting = true
	sim.vel = Vector3(0, 0, -50)
	for i in 700:  # long enough to wrap both skid ring buffers
		for c in cars:
			c.position.z -= 0.8
			sim.ev_hit = 4.0 if i % 100 == 0 else 0.0
			sim.ev_land = 5.0 if i % 130 == 0 else 0.0
			c.sync(sim, inp, 1.0 / 60.0)
	# stage 2: events with dt 0, levels, tricks, wreck, ghost, elimination
	var ok := true
	for c in cars:
		sim.nitro_level = 3
		sim.ev_nitro_up = 3
		sim.ev_wreck = true
		sim.wreck_t = 1.0
		c.sync(sim, inp, 0.0)
		ok = ok and c._level == 3 and c._ring_t[0] >= 0.0
		c.set_trick(Vector2(PI, 0.4))
		for i in 30:
			c.sync(sim, inp, 1.0 / 60.0)
		ok = ok and c._wreck_smoke.emitting
		sim.wreck_t = 0.0
		sim.clear_events()
		sim.nitro_level = 0
		sim.ghost_t = 1.0
		for i in 12:
			c.sync(sim, inp, 1.0 / 60.0)
		sim.ghost_t = 0.0
		c.set_ghost(true)
		ok = ok and c._meshes[0].material_override == c._ghost
		c.set_ghost(false)
		sim.out = true
		for i in 70:
			c.sync(sim, inp, 1.0 / 60.0)
		ok = ok and not c._trick.visible
		sim.out = false
		c.sync(sim, inp, 1.0 / 60.0)
		ok = ok and c._trick.visible and c._meshes[0].material_override == null
		c.set_trick(Vector2.ZERO)
	for c in cars:
		c.set_showroom(true)
		c.sync(sim, inp, 1.0 / 60.0)
		c.set_showroom(false)
		c.set_headlights(false)
	# stage 3: every body, option and state through set_look; traffic and portrait
	var c3 := CarVisual.new()
	add_child(c3)
	c3.setup_car({"body": "poyraz", "paint": Color.RED}, true)
	var bodies := ["poyraz", "yagiz", "doruk", "kivilcim", "karayel", "falkon", "golge", "atmaca", "yildirim", "zirve"]
	for i in 24:
		c3.set_look({"body": bodies[i % bodies.size()], "paint": Color.BLUE, "rim": i % 5, "stripe": i % 6, "wing": i % 3, "helmet": Color.WHITE, "police": i % 7 == 6})
		sim.hp = 1.0 - (i % 4) * 0.3
		sim.shield_t = 1.0 if i % 3 == 0 else 0.0
		sim.emp_t = 1.0 if i % 5 == 0 else 0.0
		sim.ev_ability = "sok" if i % 6 == 0 else ""
		c3.set_siren(i % 7 == 6)
		for k in 4:
			c3.sync(sim, inp, 1.0 / 60.0)
		await get_tree().process_frame
	var t := TrafficVisual.new()
	add_child(t)
	for i in 6:
		t.setup(i, Color.GREEN)
		t.roll(3.0)
		t.set_brake(true)
		t.set_indicator(1)
		await get_tree().process_frame
		t.set_brake(false)
		t.set_indicator(0)
	var h := HelmetPortrait.new()
	h.setup(Color.WHITE, Color.BLACK, Color.RED, 0)
	add_child(h)
	h.talk(true)
	for i in 6:
		h.setup(Color.WHITE, Color.BLACK, Color.RED, i)
		await get_tree().process_frame
	print("car api ", "ok" if ok else "FAIL")
	get_tree().quit(0 if ok else 1)
