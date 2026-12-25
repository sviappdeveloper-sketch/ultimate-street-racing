extends Node
## Window: pictures of the new parts of the city, /tmp/cp_*.png.
var ride: CityRide
var t := 0.0
var i := 0
var spots := []

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": true})
	var m := ride.map
	var first := {}
	for e in m.ea.size():
		var k: String = m.ekind[e]
		if not first.has(k) and m.edge_len(e) > 60.0:
			if k == "highway" and m.nodes[m.ea[e]].x > -2500.0:
				continue
			if k == "bridge" and m.nodes[m.ea[e]].z > -1500.0:
				continue
			if k == "tunnel" and m.nodes[m.ea[e]].y > -10.0:
				continue
			first[k] = e
	for k: String in ["highway", "bridge", "trench", "tunnel", "road", "alley"]:
		if first.has(k):
			var e: int = first[k]
			spots.append([k, e])
	print("spots ", spots)

func _process(dt: float) -> void:
	t += dt
	if i < spots.size() and t > 0.5 and abs(t - 0.5) < 0.2:
		var e: int = spots[i][1]
		var m := ride.map
		var a := m.nodes[m.ea[e]]
		var b := m.nodes[m.eb[e]]
		var u := 0.35 if spots[i][0] != "trench" else 0.05
		var p := a.lerp(b, u)
		p.y = m.height_at(e, u)
		var d := b - a
		var right := Vector3(-d.z, 0, d.x).normalized()
		ride.player.place_at(p + right * m.ehw[e] * 0.4, atan2(-d.x, -d.z))
		ride.player.vel = Vector3.ZERO
	if i < spots.size() and t > 2.5:
		get_viewport().get_texture().get_image().save_png("/tmp/cp_%s.png" % spots[i][0])
		print("shot ", spots[i][0], " place=", ride.place_name)
		i += 1
		t = 0.0
	if i >= spots.size() and t > 0.3:
		get_tree().quit()
