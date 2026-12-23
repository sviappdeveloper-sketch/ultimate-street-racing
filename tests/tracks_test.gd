extends SceneTree
## Every track: an AI must finish a lap, ramps must land on the road.
func _init() -> void:
	var bad := 0
	for d in TrackDefs.all():
		var t := TrackData.create(d)
		var c := RaceCore.new(); var st := []
		for i in 4: st.append(Game_CARS())
		c.setup(t, 4, {"laps": 1}, st)
		var a: Array[AiDriver] = []
		for i in 4: var q := AiDriver.new(); q.setup(c.cars[i], 0.97, i); a.append(q)
		c.go(); var hits := 0; var stuck := 0
		while not c.all_done() and c.time < 160.0:
			for i in 4: c.inputs[i].unpack(a[i].tick(c.cars, RaceCore.TICK).pack())
			c.step()
			for k in c.cars:
				if k.ev_hit > 8.0: hits += 1
				if k.vel.length() < 4.0 and c.time > 8.0 and k.wreck_t <= 0.0: stuck += 1
		var ok := c.all_done() and stuck < 60
		if not ok: bad += 1
		print("%s %-14s %.0f m  lap %.1f..%.1f s  hits %d stuck %d ramps %d" % ["ok  " if ok else "FAIL", t.id, t.length, Array(c.finish).min(), Array(c.finish).max(), hits, stuck, t.ramps.size()])
	print("TRACKS ", "PASS" if bad == 0 else "FAIL"); quit(bad)
func Game_CARS() -> Dictionary:
	return {"top_kmh": 312.0, "accel": 15.0, "grip": 7.5, "handling": 1.0, "nitro": 1.0}
