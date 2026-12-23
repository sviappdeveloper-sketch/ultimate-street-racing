extends Node
## Plays every story event and chase episode with a decent AI in the player's seat and derives fair targets.
## godot --headless res://tests/balance.tscn  (writes scripts/core/balance.gd with -- write)
class DriftBot:
	var ai: AiDriver
	func tick(c: CarSim, cars: Array[CarSim], dt: float) -> CarInput:
		var i := ai.tick(cars, dt)
		var k := c.track.curv[int(c.track.wrap_s(c.s + 18.0) / c.track.step_len()) % c.track.count]
		i.nitro = false
		if not c.drifting and absf(k) > 0.0045 and c.vel.length() > 26.0:
			i.steer = signf(k) * maxf(absf(i.steer), 0.7); i.brake = 1.0
		elif c.drifting:
			i.steer = clampf(i.steer * 1.2, -1.0, 1.0); i.brake = 0.0; i.throttle = 1.0
			if absf(i.steer) < 0.15 and absf(k) > 0.003: i.steer = signf(k) * 0.2
		return i
func player_stats(id: String) -> Dictionary:
	# somebody who upgrades normally is about as strong as the event's rivals
	var d: Dictionary = Career.rival_stats(id)
	return d
func run(id: String, o: Dictionary, sk: float) -> Dictionary:
	var t := TrackData.create(TrackDefs.get_def(o.track))
	var m: String = o.mode
	var n: int = {"kacak": [2, 2, 3, 3, 4][int(o.get("heat", 1)) - 1], "polis": int(o.get("targets", 1)), "klasik": int(o.rivals), "eleme": 3}.get(m, 0)
	var c := RaceCore.new(); var st := []
	var mine := player_stats(id)
	if m == "polis": mine = Game.car_stats("devriye")
	elif m == "kacak": mine = Game.car_stats("kivilcim", {"motor": 2, "sanziman": 2})
	for i in n:
		var f: Dictionary = Career.rival_stats(id) if m in ["klasik", "eleme"] else mine.duplicate()
		if m in ["kacak", "polis"]:
			var u: float = (0.985 + 0.014 * int(o.get("heat", 1))) if m == "kacak" else (0.86 + 0.022 * int(o.get("heat", 1)))
			for k in ["top_kmh", "accel", "grip", "nitro"]: f[k] = mine[k] * u
		st.append(f)
	st.append(mine)
	c.setup(t, n + 1, o, st); c.hero = n
	var a := []
	for i in n + 1:
		var q := AiDriver.new()
		q.setup(c.cars[i], sk if i == n else (1.0 - 0.025 * i) * Career.rival_skill(id), hash(id) + i); q.core = c; q.perfect = 0.3
		if m == "kacak" and i < n: q.hunt = c.cars[n]
		a.append(q)
	c.set_ability(n, "turbo" if m != "polis" else "civi")
	if c.chase(): c.setup_chase(n)
	var db := DriftBot.new(); db.ai = a[n]
	if m == "polis": a[n].hunt = c.cars[0]
	c.go()
	while not c.car_done(n) and c.time < 420.0:
		for i in n + 1:
			var gap := c.cars[i].progress - c.cars[n].progress
			if i < n: a[i].pace = clampf(1.0 - gap * 0.0011, 0.94, 1.09) if m == "kacak" else (clampf(1.0 - gap * 0.0013, 0.82, 1.04) if m == "polis" else clampf(1.0 - gap * 0.00045, 0.95, 1.05))
			if m == "polis" and i == n:
				for j in n: if not c.cars[j].out: a[n].hunt = c.cars[j]; break
			var inp: CarInput = db.tick(c.cars[i], c.cars, RaceCore.TICK) if m == "drift" and i == n else a[i].tick(c.cars, RaceCore.TICK)
			c.inputs[i].unpack(inp.pack())
		c.step()
	return {"time": c.finish[n], "place": c.rank().find(n) + 1, "drift": c.cars[n].drift_score, "cams": c.cam_score(), "verdict": c.verdict, "hp": c.cars[n].hp, "esc": c.escape, "left": c.time_left, "t": c.time}
func _ready() -> void:
	var out := {}; var bad := 0
	for ch in StoryData.CHAPTERS:
		for e in ch.events:
			if "chase" in OS.get_cmdline_user_args() and e.mode != "kacak": continue
			var o := Career.opts_for(e.id); var u: float = Career._curve(e.id)
			var r := run(e.id, o, 0.97)
			var line := "%-6s %-7s %-12s L%d " % [e.id, o.mode, o.track, o.laps]
			match o.mode:
				"zaman": out[e.id] = snappedf(r.time * lerpf(1.10, 1.035, u), 0.5); line += "ai %.1f story %.1f -> %.1f" % [r.time, e.target, out[e.id]]
				"drift": out[e.id] = int(snappedf(r.drift * lerpf(0.45, 0.8, u), 500.0)); line += "bot %d story %d -> %d" % [r.drift, e.target, out[e.id]]
				"hiz": out[e.id] = int(snappedf(r.cams * lerpf(0.90, 0.97, u), 10.0)); line += "ai %d story %d -> %d" % [r.cams, e.target, out[e.id]]
				"kacak": line += "%s hp %.2f t %.0f" % [r.verdict, r.hp, r.t]
				_: line += "place %d (needs %d) time %.1f" % [r.place, e.target, r.time]
			print(line)
			if r.t >= 419.0: bad += 1
	for side in ["kacak", "polis"]:
		for e in StoryData.CHASE[side]:
			var o := Career.opts_for(e.id); var w := 0; var s := ""
			for k in 3:
				var r := run(e.id, o, [0.93, 0.97, 1.0][k])
				if r.verdict in ["kactin", "tamam"]: w += 1
				s += " %s/hp%.1f/t%.0f" % [r.verdict, r.hp, r.t]
			print("%-9s heat %d %s s, targets %s: AI wins %d/3 %s" % [e.id, o.heat, o.seconds, o.get("targets", "-"), w, s])
	if "write" in OS.get_cmdline_user_args():
		var f := FileAccess.open("res://scripts/core/balance.gd", FileAccess.WRITE)
		f.store_string("class_name Balance\nextends RefCounted\n## Targets measured with tests/balance.tscn. They override StoryData, whose numbers are only the writer's guess.\nconst TARGETS := %s\n" % JSON.stringify(out, "\t"))
	print("BALANCE bad ", bad); get_tree().quit(bad)
