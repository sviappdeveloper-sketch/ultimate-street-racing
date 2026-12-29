extends Node
## Map of the country roads: shots/country.png, plus lengths and checks.
func _ready() -> void:
	var m := CityMap.new()
	m.build_country()
	var deg := {}
	for i in m.nodes.size(): deg[m.adj[i].size()] = deg.get(m.adj[i].size(), 0) + 1
	print("ms ", m.build_ms, " nodes ", m.nodes.size(), " km ", m.total_length() / 1000.0, " degrees ", deg)
	var short := 0
	var worst := 0.0
	for i in m.nodes.size():
		if m.adj[i].size() == 2:
			var d := []
			for e: int in m.adj[i]:
				var o := m.eb[e] if m.ea[e] == i else m.ea[e]
				d.append((m._flat(o) - m._flat(i)).normalized())
			var tt := PI - acos(clampf(d[0].dot(d[1]), -1, 1))
			worst = maxf(worst, tt)
			if tt > 0.9: print("  corner ", roundi(rad_to_deg(tt)), " at ", m._flat(i).round())
	print("sharpest bend on a road ", rad_to_deg(worst))
	var im := Image.create(1200, 1200, false, Image.FORMAT_RGB8)
	for y in 1200:
		for x in 1200:
			var p := Vector2(x, y) * 5.0 - Vector2(3000, 3000)
			im.set_pixel(x, y, Color(0.15, 0.3, 0.55) if CityMap.is_water_at(p.x, p.y) else Color(0.2, 0.3, 0.18))
	for e in m.ea.size():
		var a := (m._flat(m.ea[e]) + Vector2(3000, 3000)) / 5.0
		var b := (m._flat(m.eb[e]) + Vector2(3000, 3000)) / 5.0
		var col: Color = {"highway": Color.ORANGE, "bridge": Color.RED, "tunnel": Color.MAGENTA, "trench": Color.MAGENTA}.get(m.ekind[e], Color.WHITE)
		for k in 60:
			var q := a.lerp(b, k / 59.0)
			im.fill_rect(Rect2i(Vector2i(q) - Vector2i(1, 1), Vector2i(4, 4)), col)
	im.save_png("res://shots/country.png")
	get_tree().quit()
