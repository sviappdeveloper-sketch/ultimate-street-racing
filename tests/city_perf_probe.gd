extends Node
## Window: draw calls, objects and triangles seen from a few places in the city.
var ride: CityRide
var t := 0.0
var i := 0
var spots := [Vector3(-300, 0, 200), Vector3(600, 0, 0), Vector3(-700, 0, -900), Vector3(-2780, 0, -600), Vector3(-1800, 0, -1800)]
var frames := []
var placed := false

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "gece", "traffic": true})

func _process(dt: float) -> void:
	t += dt
	if i >= spots.size():
		get_tree().quit()
		return
	if not placed:
		placed = true
		t = 0.0
		var p: Vector3 = spots[i]
		var q := ride.map.locate(p.x, 0.0, p.z, 400.0)
		var best := -1
		var bd := 1e9
		for e in ride.map.ea.size():
			var a := ride.map.nodes[ride.map.ea[e]]
			var d := Vector2(a.x, a.z).distance_to(Vector2(p.x, p.z))
			if d < bd and not ride.map.ekind[e] in CityMap.SPECIAL:
				bd = d
				best = e
		var a2 := ride.map.nodes[ride.map.ea[best]]
		var b2 := ride.map.nodes[ride.map.eb[best]]
		var d2 := b2 - a2
		ride.player.place_at(a2.lerp(b2, 0.5), atan2(-d2.x, -d2.z))
		frames = []
	elif t > 1.5:
		frames.append([Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	if t > 2.5:
		var dc := 0.0
		var ob := 0.0
		var pr := 0.0
		for f in frames:
			dc += f[0]; ob += f[1]; pr += f[2]
		var n := maxf(frames.size(), 1)
		print("PERF %s %s draws=%d objects=%d tris=%dk" % [str(spots[i]), ride.place_name, dc / n, ob / n, pr / n / 1000])
		i += 1
		t = 0.0
		placed = false
