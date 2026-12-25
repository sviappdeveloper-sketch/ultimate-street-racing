extends Node
## Open city traffic and police: traffic keeps moving on the roads, a chase starts, patrol cars
## close in, a takedown scores, heat brings backup, and the chase ends. Window: /tmp/cc_*.png.
var ride: CityRide
var t := 0.0
var phase := 0
var shots := 0
var log_t := 0.0

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": true})
	ride.autopilot = true

func stats() -> String:
	var tr := ride.traffic
	var moving := 0
	var off := 0
	var n := 0
	var near := 1.0e9
	for a in tr.agents:
		if a.car.out:
			continue
		var q := ride.map.locate(a.car.pos.x, a.car.pos.y, a.car.pos.z, 6.0)
		if q[0] < 0:
			off += 1
		if not a.cop:
			n += 1
			if a.car.vel.length() > 3.0:
				moving += 1
		elif a.chasing:
			near = minf(near, a.car.pos.distance_to(ride.player.pos))
	return "traffic moving %d/%d off_road=%d cops=%d nearest_chaser=%.0f heat=%d bust=%.2f esc=%.2f score=%d banked=%d" % [moving, n, off,
		tr.agents.filter(func(a: CityTraffic.Agent) -> bool: return a.cop).size(), near, tr.heat, tr.bust, tr.escape, tr.chase_score, tr.banked]

func _process(dt: float) -> void:
	t += dt
	log_t -= dt
	var headless := DisplayServer.get_name() == "headless"
	if log_t <= 0.0:
		log_t = 3.0
		print("  t=%.0f %s phase=%s lost=%.1f parked=%d" % [t, stats(), ride.traffic.phase, ride.traffic.lost_t, ride.traffic.agents.filter(func(a: CityTraffic.Agent) -> bool: return a.parked and not a.car.out).size()])
	if not headless and shots < 4 and t > 4.0 + shots * 2.5:
		get_viewport().get_texture().get_image().save_png("/tmp/cc_%d.png" % shots)
		shots += 1
	if phase == 0 and t > 8.0:
		phase = 1
		ride.traffic._wanted("TEST")
		print("CHASE start")
		# one patrol car right behind, for the picture
		for a in ride.traffic.agents:
			if a.cop:
				var p := ride.player.pos - ride.player.forward() * 14.0
				var q := ride.map.locate(p.x, p.y, p.z, 6.0)
				if q[0] >= 0:
					a.car.place_at(p, ride.player.yaw)
					a.car.vel = ride.player.vel
				break
	if phase == 1 and t > 20.0:
		phase = 2
		for a in ride.traffic.agents:
			if a.cop and not a.car.out:
				ride.traffic._blow_up(a)
				break
		ride.traffic.heat_xp = 2.5
		print("CHASE takedown: score=%d takedowns=%d" % [ride.traffic.chase_score, ride.traffic.takedowns])
	if phase == 2 and t > 32.0:
		phase = 3
		print("CHASE after backup: %s" % stats())
		# every patrol car far away: out of sight, the chase cools down
		var far := ride.map.random_spot(RandomNumberGenerator.new())
		for a in ride.traffic.agents:
			if a.cop and not a.car.out:
				a.car.place_at(ride.player.pos + Vector3(900, 0, 900), 0.0)
				a.car.out = true
				a.out_until = 1.0e9
		ride.traffic._clear_blocks()
		ride.traffic._block_t = 1.0e9
		ride.traffic.escape = 0.97
	if phase == 3 and (t > 60.0 or ride.traffic.heat == 0):
		print("CHASE end: %s mode=%s" % [stats(), ride.mode])
		var ok: bool = ride.traffic.heat == 0 and ride.traffic.banked > 1000
		print("CITYCHASE %s" % ("OK" if ok else "FAIL"))
		get_tree().quit(0 if ok else 1)
