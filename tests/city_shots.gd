extends Node
## Puts the city car at the bridge, the tunnel, the Haliç bridge and a few districts; saves /tmp/cs_*.png.
var ride: CityRide
var spots := []
var i := -1
var t := 0.0

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": OS.get_environment("TOD") if OS.get_environment("TOD") != "" else "aksam"})
	ride.autopilot = true
	var m := ride.map
	for kind in ["bridge", "tunnel", "lowbridge"]:
		for e in m.ea.size():
			if m.ekind[e] == kind and m.nodes[m.ea[e]].y < 1.0:
				var a := m.nodes[m.ea[e]]
				var b := m.nodes[m.eb[e]]
				var d := (b - a)
				d.y = 0
				# start 70 m before the road, heading onto it
				if kind == "bridge":
					spots.append([a.lerp(b, 0.55), atan2(-d.x, -d.z), kind])
					var e2 := e + 1
					var a2 := m.nodes[m.ea[e2]]
					var b2 := m.nodes[m.eb[e2]]
					spots.append([a2.lerp(b2, 0.4), atan2(-(b2 - a2).x, -(b2 - a2).z), "span"])
				else:
					spots.append([a - d.normalized() * 60.0, atan2(-d.x, -d.z), kind])
				break
	for at: Vector2 in [Vector2(-300, 760), Vector2(-700, -1000), Vector2(900, 900)]:
		var q := m.locate(at.x, 0.0, at.y, 3.0)
		var best := -1
		var bd := 1e9
		for e in m.ea.size():
			var c := (m.nodes[m.ea[e]] + m.nodes[m.eb[e]]) * 0.5
			var dd := Vector2(c.x, c.z).distance_to(at)
			if dd < bd and m.ekind[e] != "bridge":
				bd = dd
				best = e
		var a := m.nodes[m.ea[best]]
		var b := m.nodes[m.eb[best]]
		var d := b - a
		spots.append([a.lerp(b, 0.3), atan2(-d.x, -d.z), "district"])
	q_next()

func q_next() -> void:
	i += 1
	t = 0.0
	if i >= spots.size():
		get_tree().quit()
		return
	var p: Vector3 = spots[i][0]
	var q := ride.map.locate(p.x, p.y, p.z, 3.0)
	if q[0] >= 0:
		p.y = q[3]
	ride.player.place_at(p, spots[i][1])
	ride.player.vel = ride.player.forward() * 22.0
	ride._ap_node = -1
	ride.cam.snap()
	print("SHOT %d %s at %s" % [i, spots[i][2], p])

func _process(dt: float) -> void:
	t += dt
	if t > 2.6:
		get_viewport().get_texture().get_image().save_png("/tmp/cs_%d.png" % i)
		q_next()
