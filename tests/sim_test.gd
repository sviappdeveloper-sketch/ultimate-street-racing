extends SceneTree
## Headless physics and rules test on RaceCore: AI laps, tricks, knockdown, elimination, state round trip.
const ST := {"top_kmh": 312.0, "accel": 15.0, "grip": 7.5, "handling": 1.0, "nitro": 1.0}
var bad := 0
func check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok: bad += 1
func run(t: TrackData, n: int, opts: Dictionary, skills: Array, limit: float) -> Dictionary:
	var c := RaceCore.new()
	var stats := []
	for i in n: stats.append(ST)
	c.setup(t, n, opts, stats)
	var ais: Array[AiDriver] = []
	for i in n:
		var a := AiDriver.new(); a.setup(c.cars[i], skills[i], 100 + i); a.perfect = 0.6; ais.append(a)
	c.go()
	var ev := {"hit": 0, "roll": 0, "spin": 0, "bottle": 0, "perfect": 0, "wreck": 0, "vmax": 0.0, "air": 0.0}
	var t0 := Time.get_ticks_usec()
	while not c.all_done() and c.time < limit:
		for i in n: c.inputs[i].unpack(ais[i].tick(c.cars, RaceCore.TICK).pack())
		c.step()
		for k in c.cars:
			if k.ev_hit > 3.0: ev.hit += 1
			if k.ev_trick == 1: ev.roll += 1
			if k.ev_bottle: ev.bottle += 1
			if k.ev_nitro_up == 2: ev.perfect += 1
			if k.ev_wreck: ev.wreck += 1
			ev.vmax = maxf(ev.vmax, k.kmh()); ev.air = maxf(ev.air, k.air_time if k.airborne else 0.0)
	ev["us_per_tick"] = (Time.get_ticks_usec() - t0) / maxi(c.tick, 1)
	ev["finish"] = c.finish; ev["out"] = c.out_time; ev["core"] = c
	return ev
func _init() -> void:
	var t := TrackData.create(TrackDefs.get_def("bogaz"))
	for w in ["acik", "yagmur"]:
		var r := run(t, 4, {"laps": 2, "weather": w}, [0.985, 0.955, 0.925, 1.0], 300.0)
		r.erase("core"); print(w, " ", r)
		check(r.finish.size() == 4 and Array(r.finish).min() > 0.0, "all finish (%s)" % w)
	var e := run(t, 4, {"mode": "eleme"}, [0.985, 0.955, 0.925, 1.0], 200.0)
	check(Array(e.out).count(-1.0) == 1, "elimination leaves one car %s" % [e.out])
	# ramp + barrel roll
	var c := CarSim.new(); c.setup(ST, t); c.frozen = false
	var rolled := false; var maxh := 0.0; var land_ok := true
	for ramp in t.ramps:
		c.place(ramp.s - 60.0, ramp.lat); c.vel = c.forward() * 72.0
		var inp := CarInput.new(); inp.throttle = 1.0
		for k in 200:
			c.step(inp, RaceCore.TICK)
			maxh = maxf(maxh, c.pos.y - t.frame(c.s, c.lateral).origin.y)
			if c.ev_trick == 1: rolled = true
			if c.ev_hit > 6.0: land_ok = false; print("   hit ", c.ev_hit, " s=", int(c.s))
			if c.ev_land > 0.0 and k > 20: break
		print("  ramp jump: s=", int(ramp.s), " height ", snappedf(maxh, 0.1), " air ", snappedf(c.air_time, 0.01))
	check(rolled and maxh > 2.0 and land_ok, "ramps launch and barrel roll lands")
	# drift, flat spin, storm nitro
	c.place(40.0, 0.0); c.vel = c.forward() * 60.0; c.nitro = 100.0
	var q := CarInput.new(); q.throttle = 1.0
	var seen := {"storm": false, "spin": false, "drift": false}
	for k in 60:
		q.nitro = k in [2, 14]
		c.step(q, RaceCore.TICK)
		if c.ev_nitro_up == 3: seen.storm = true
	c.nitro_level = 0
	for k in 80:
		q.nitro = false; q.brake = 1.0 if k in [1, 2, 3, 9, 10] else 0.0
		c.step(q, RaceCore.TICK)
		if c.ev_trick == 2: seen.spin = true
	c.place(40.0, 0.0); c.vel = c.forward() * 60.0
	for k in 40:
		q.steer = 1.0; q.brake = 1.0 if k < 15 else 0.0
		c.step(q, RaceCore.TICK)
		if c.drifting: seen.drift = true
	check(seen.storm and seen.spin and seen.drift, "storm nitro, flat spin, drift %s" % seen)
	# knockdown
	var a := CarSim.new(); a.setup(ST, t); a.place(300.0, 0.0); a.frozen = false
	var b := CarSim.new(); b.setup(ST, t); b.place(304.2, 0.0); b.frozen = false
	a.vel = a.forward() * 70.0; b.vel = b.forward() * 50.0; a.nitro_level = 2
	CarSim.collide(a, b)
	check(b.wreck_t > 0.0 and a.ev_knock, "powered hit wrecks the other car")
	# state round trip: continue from a snapshot and compare after 1 s
	var r1 := run(t, 4, {"laps": 3}, [0.985, 0.955, 0.925, 1.0], 47.0)
	var c1: RaceCore = r1.core
	var c2 := RaceCore.new(); c2.setup(t, 4, {"laps": 3}, [ST, ST, ST, ST])
	var buf := StreamPeerBuffer.new(); c1.write_state(buf); buf.seek(0); c2.read_state(buf)
	for k in 60: c1.step(); c2.step()
	var err := 0.0
	for i in 4: err = maxf(err, c1.cars[i].pos.distance_to(c2.cars[i].pos))
	check(err < 0.05, "snapshot continues the same simulation, error %.4f m, %d bytes" % [err, buf.get_size()])
	print("RESULT ", "PASS" if bad == 0 else "FAIL")
	quit(bad)
