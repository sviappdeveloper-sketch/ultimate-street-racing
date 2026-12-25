extends Node
## Builds the city graph and saves a top-down plot to /tmp/city_map.png.
func _ready() -> void:
	var m := CityMap.new()
	m.build()
	var deg := {}
	for i in m.nodes.size():
		var d: int = m.adj[i].size()
		deg[d] = deg.get(d, 0) + 1
	print("CITY nodes=%d edges=%d len=%.1fkm build=%dms deg=%s" % [m.nodes.size(), m.ea.size(), m.total_length() / 1000.0, m.build_ms, deg])
	var S := 1000
	var img := Image.create(S, S, false, Image.FORMAT_RGB8)
	var k := S / (2.0 * CityMap.OUTER)
	for y in S:
		for x in S:
			var wx := x / k - CityMap.OUTER
			var wz := y / k - CityMap.OUTER
			var w := CityMap.is_water_at(wx, wz)
			var c := Color(0.1, 0.2, 0.45) if w else Color(0.82, 0.8, 0.74)
			if not w:
				var h := hash(CityMap.district_of(wx, wz)) % 1000 / 1000.0
				c = c.lerp(Color.from_hsv(h, 0.4, 0.9), 0.25)
			img.set_pixel(x, y, c)
	var cols := {"street": Color(0.3, 0.3, 0.3), "avenue": Color(0.1, 0.1, 0.1), "coast": Color(0.6, 0.1, 0.1),
		"bridge": Color(1, 0.5, 0), "lowbridge": Color(1, 0.8, 0), "tunnel": Color(0.6, 0, 0.8), "road": Color(0.45, 0.45, 0.45), "highway": Color(0.0, 0.3, 0.9), "alley": Color(0.9, 0.2, 0.6), "trench": Color(0.3, 0.8, 0.3)}
	for e in m.ea.size():
		var a := m.nodes[m.ea[e]]
		var b := m.nodes[m.eb[e]]
		var n := int(a.distance_to(b) * k * 1.5) + 2
		for i in n + 1:
			var p := a.lerp(b, float(i) / n)
			var px := int((p.x + CityMap.OUTER) * k)
			var pz := int((p.z + CityMap.OUTER) * k)
			var r := 1 if m.ekind[e] == "street" else 2
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if px + dx >= 0 and px + dx < S and pz + dz >= 0 and pz + dz < S:
						img.set_pixel(px + dx, pz + dz, cols[m.ekind[e]])
	var rc := [Color(1, 0, 0), Color(0, 0.8, 0), Color(0, 0.5, 1), Color(1, 0, 1), Color(0, 1, 1), Color(1, 0.5, 0), Color(0.5, 0, 1)]
	for ri in TrackCity.ALL.size():
		var pts: Array = TrackCity.ALL[ri].points
		for i in pts.size():
			var a: Array = pts[i]
			var b: Array = pts[(i + 1) % pts.size()]
			for kk in 12:
				var u := kk / 12.0
				var px := int((lerpf(a[0], b[0], u) + CityMap.OUTER) * k_scale(S))
				var pz := int((lerpf(a[2], b[2], u) + CityMap.OUTER) * k_scale(S))
				for dx in range(-2, 3):
					for dz in range(-2, 3):
						if px + dx >= 0 and px + dx < S and pz + dz >= 0 and pz + dz < S:
							img.set_pixel(px + dx, pz + dz, rc[ri % rc.size()])
	img.save_png("/tmp/city_map.png")
	var t0 := Time.get_ticks_usec()
	var hits := 0
	for i in 20000:
		var q := m.locate(randf_range(-1200, 1200), 0.0, randf_range(-1200, 1200))
		if q[0] >= 0 and q[2] < m.drive_hw(q[0]):
			hits += 1
	print("CITY locate 20000 in %dus, on road %d" % [Time.get_ticks_usec() - t0, hits])
	get_tree().quit()

func k_scale(S: int) -> float:
	return S / (2.0 * CityMap.OUTER)
