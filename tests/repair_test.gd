extends Node
## Headless: repair stops are spread over the city and mend a damaged car that rolls through slowly.
var ride: CityRide
var t := 0.0
var stage := 0
var fixed_at := -1.0

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": false})
	var r := ride.repair
	print("  stops: %d" % r.spots.size())
	var mind := 1.0e9
	for a: Array in r.spots:
		for b: Array in r.spots:
			if a != b:
				mind = minf(mind, (a[0] as Vector3).distance_to(b[0]))
	print("  closest two stops: %.0f m" % mind)
	var s: Array = r.spots[3]
	var p: Vector3 = s[0]
	var d: Vector3 = s[1]
	ride.player.place_at(p - d * 30.0, atan2(-d.x, -d.z))
	ride.player.vel = Vector3.ZERO
	ride.player.hp = 0.2
	ride.player.tire_t = 6.0
	ride.autopilot = false

func _physics_process(dt: float) -> void:
	t += dt
	var p := ride.player
	# roll in at about 30 km/h and hold the speed
	var v := p.vel.length()
	var s: Array = ride.repair.spots[3]
	var dir: Vector3 = s[1]
	v = v
	# slide the car through the stop at 30 km/h
	var at := p.pos + dir * 8.5 * dt
	p.place_at(Vector3(at.x, (s[0] as Vector3).y, at.z), atan2(-dir.x, -dir.z))
	p.vel = dir * 8.5
	if fixed_at < 0.0 and p.hp >= 0.999 and p.tire_t <= 0.0:
		fixed_at = t
	if t > 9.0:
		var ok := ride.repair.spots.size() >= 10 and fixed_at > 0.0
		print("REPAIR %s hp=%.2f tire=%.1f fixed_at=%.1f" % ["OK" if ok else "FAIL", p.hp, p.tire_t, fixed_at])
		get_tree().quit(0 if ok else 1)
