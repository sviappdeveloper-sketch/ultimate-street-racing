extends Node
## Headless: hard hits a police car takes before it blows up, and its visual wear stages.
func _ready() -> void:
	var ride := CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": true})
	var tr: CityTraffic = ride.traffic
	tr._wanted("TEST")
	var fails := 0
	for heavy in [false, true]:
		var a: CityTraffic.Agent = null
		for x in tr.agents:
			if x.cop and not x.car.out:
				a = x
				break
		a.heavy = heavy
		a.car.hp = 1.0
		var hits := 0
		var t := 0.0
		while not a.car.out and hits < 12:
			tr._time += 0.6
			tr._ram(a, 14.0)
			# the same bump held over several frames counts once
			tr._ram(a, 14.0)
			tr._ram(a, 14.0)
			hits += 1
		var want: Array = [3, 4] if not heavy else [5, 7]
		var ok: bool = hits >= int(want[0]) and hits <= int(want[1])
		if not ok:
			fails += 1
		print("  %s: blew up after %d hard hits" % ["heavy" if heavy else "patrol", hits])
	# nitro doubles a hit
	var b: CityTraffic.Agent = null
	for x in tr.agents:
		if x.cop and not x.car.out:
			b = x
			break
	b.heavy = false
	b.car.hp = 1.0
	ride.player.nitro_level = 1
	var n := 0
	while not b.car.out and n < 12:
		tr._time += 0.6
		tr._ram(b, 14.0)
		n += 1
	ride.player.nitro_level = 0
	print("  nitro: %d hits" % n)
	if n < 2 or n > 2:
		fails += 1
	print("COPWEAR %s" % ("OK" if fails == 0 else "FAIL"))
	get_tree().quit(0 if fails == 0 else 1)
