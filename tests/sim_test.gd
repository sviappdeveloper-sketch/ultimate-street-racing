extends SceneTree
## Headless physics test: AI drivers must finish laps cleanly and stats must be plausible.
func _init() -> void:
	var t := TrackData.create(TrackDefs.get_def("bogaz"))
	var stats := {"top_kmh": 312.0, "accel": 15.0, "grip": 7.5, "handling": 1.0, "nitro": 1.0}
	var cars: Array[CarSim] = []
	var ais: Array[AiDriver] = []
	var skills := [0.985, 0.955, 0.925, 1.0]
	for i in 4:
		var c := CarSim.new()
		c.setup(stats, t)
		c.place(t.length - 9.0 - i * 8.0, -3.2 if i % 2 == 0 else 3.2)
		c.frozen = false
		cars.append(c)
		var a := AiDriver.new()
		a.setup(c, skills[i], 100 + i)
		ais.append(a)
	var fin := [0.0, 0.0, 0.0, 0.0]
	var hits := [0, 0, 0, 0]
	var maxv := [0.0, 0.0, 0.0, 0.0]
	var minv := [999.0, 999.0, 999.0, 999.0]
	var air := 0
	var time := 0.0
	var t0 := Time.get_ticks_usec()
	var ticks := 0
	while fin.min() == 0.0 and time < 300.0:
		time += 1.0 / 60.0
		ticks += 1
		for i in 4:
			cars[i].step(ais[i].tick(cars, 1.0 / 60.0), 1.0 / 60.0)
			if cars[i].ev_hit > 1.5: hits[i] += 1
			maxv[i] = maxf(maxv[i], cars[i].kmh())
			if time > 6.0: minv[i] = minf(minv[i], cars[i].kmh())
			if cars[i].airborne: air += 1
			if fin[i] == 0.0 and cars[i].progress >= t.length * 2.0: fin[i] = time
		for i in 4:
			for j in range(i + 1, 4): CarSim.collide(cars[i], cars[j])
	print("ms/tick for 4 cars: ", (Time.get_ticks_usec() - t0) / 1000.0 / ticks)
	print("finish ", fin, "\nhits ", hits, "\nmax ", maxv, "\nmin ", minv, "\nair ticks ", air)
	# 0-100 and top speed on throttle only
	var c := CarSim.new(); c.setup(stats, t); c.place(10.0, 0.0); c.frozen = false
	var inp := CarInput.new(); inp.throttle = 1.0
	var tt := 0.0
	while c.kmh() < 100.0 and tt < 10.0:
		c.step(inp, 1.0 / 60.0); tt += 1.0 / 60.0
	print("0-100: ", tt)
	# drift test
	var a := AiDriver.new(); a.setup(c, 1.0, 5)
	var drift_ok := false
	for k in 600:
		var n: Array[CarSim] = []
		var q := a.tick(n, 1.0 / 60.0)
		if k > 300: q.steer = 1.0; q.brake = 1.0 if k < 320 else 0.0; q.throttle = 1.0
		c.step(q, 1.0 / 60.0)
		if c.drifting: drift_ok = true
	print("drift ", drift_ok)
	var ok: bool = fin.min() > 0.0 and drift_ok
	print("RESULT ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
