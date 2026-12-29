class_name CityMinimap
extends Control
## Round map in the corner: the streets around the car, turned so the car always points up.

const SIZE := 210.0
const RANGE := 260.0          # metres from the centre to the edge

var map: CityMap
var car: CarSim
var traffic: CityTraffic
var friends: Callable          # online: the other players in the city
var repairs: Array = []        # repair stops, drawn as green crosses
var mission: CityMission       # the way to its place is drawn on the roads
var _clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(SIZE, SIZE)

func _process(dt: float) -> void:
	_clock -= dt
	if _clock <= 0.0:
		_clock = 1.0 / 20.0
		queue_redraw()

func _draw() -> void:
	if map == null or car == null:
		return
	var c := Vector2(SIZE, SIZE) * 0.5
	var r := SIZE * 0.5
	draw_circle(c, r, Color(0.035, 0.047, 0.085, 0.72))
	var k := (r - 6.0) / RANGE
	var at := Vector2(car.pos.x, car.pos.z)
	var rot := -car.yaw
	# land/sea: a few samples are enough at this size
	var sea := Color(0.10, 0.22, 0.42, 0.85)
	for gy in range(-6, 7):
		for gx in range(-6, 7):
			var v := Vector2(gx, gy) * (r / 6.5)
			if v.length() > r - 4.0:
				continue
			var w := at + (v / k).rotated(-rot)
			if CityMap.is_water_at(w.x, w.y):
				draw_rect(Rect2(c + v - Vector2(9, 9), Vector2(18, 18)), sea)
	var seen := {}
	var cell := int(ceil(RANGE / CityMap.CELL)) + 1
	var cx := floori(at.x / CityMap.CELL)
	var cz := floori(at.y / CityMap.CELL)
	for dz in range(-cell, cell + 1):
		for dx in range(-cell, cell + 1):
			for e: int in map._hash.get(Vector2i(cx + dx, cz + dz), PackedInt32Array()):
				if seen.has(e):
					continue
				seen[e] = true
				var a := map.nodes[map.ea[e]]
				var b := map.nodes[map.eb[e]]
				var pa := c + (Vector2(a.x, a.z) - at).rotated(rot) * k
				var pb := c + (Vector2(b.x, b.z) - at).rotated(rot) * k
				var clip: Variant = _clip(pa, pb, c, r - 4.0)
				if clip == null:
					continue
				var kind: String = map.ekind[e]
				var w := 3.0 if kind == "street" else 5.0
				var col := Color(0.88, 0.90, 0.96, 0.85)
				if kind == "bridge" or kind == "lowbridge":
					col = Color(1.0, 0.78, 0.35, 0.95)
				elif kind == "tunnel":
					col = Color(0.75, 0.65, 1.0, 0.95)
				draw_line(clip[0], clip[1], col, w, true)
	if mission and mission.active:
		var col := UiTheme.ACCENT if mission.kind == "yaris" or mission.stage == 0 else UiTheme.GOOD
		var way := mission.route(RANGE * 2.2)
		for i in way.size() - 1:
			var p0 := c + (Vector2(way[i].x, way[i].z) - at).rotated(rot) * k
			var p1 := c + (Vector2(way[i + 1].x, way[i + 1].z) - at).rotated(rot) * k
			var cut: Variant = _clip(p0, p1, c, r - 4.0)
			if cut != null:
				draw_line(cut[0], cut[1], col, 7.0, true)
		var sv := ((Vector2(mission.spot.x, mission.spot.z) - at).rotated(rot) * k).limit_length(r - 13.0)
		draw_circle(c + sv, 11.0, Color(0.03, 0.04, 0.07))
		draw_circle(c + sv, 8.5, col)
		draw_circle(c + sv, 3.5, Color.WHITE)
	# the police search area while the chase cools down, and the helicopter
	if traffic:
		var sc: Array = traffic.search_circle()
		if not sc.is_empty():
			var sp: Vector3 = sc[0]
			var sv := c + (Vector2(sp.x, sp.z) - at).rotated(rot) * k
			var sr: float = float(sc[1]) * k
			for i in 48:
				var q0 := sv + Vector2.RIGHT.rotated(TAU * i / 48.0) * sr
				var q1 := sv + Vector2.RIGHT.rotated(TAU * (i + 1) / 48.0) * sr
				var cl: Variant = _clip(q0, q1, c, r - 4.0)
				if cl != null:
					draw_line(cl[0], cl[1], Color(1.0, 0.2, 0.15, 0.9), 3.0, true)
		var hp: Variant = traffic.heli_pos()
		if hp != null:
			var hv := ((Vector2((hp as Vector3).x, (hp as Vector3).z) - at).rotated(rot) * k).limit_length(r - 12.0)
			draw_circle(c + hv, 8.0, Color(0.05, 0.06, 0.1, 0.9))
			draw_line(c + hv - Vector2(7, 0), c + hv + Vector2(7, 0), Color(1, 0.3, 0.2), 2.0)
			draw_line(c + hv - Vector2(0, 7), c + hv + Vector2(0, 7), Color(1, 0.3, 0.2), 2.0)
	# cars around: patrol cars stand out, blinking while they chase
	if traffic:
		for d: Array in traffic.dots():
			var p: Vector3 = d[0]
			var v := (Vector2(p.x, p.z) - at).rotated(rot) * k
			if v.length() > r - 8.0:
				continue
			draw_circle(c + v, 6.0 if d[2] else 3.5, d[1])
	# repair stops: a green cross, kept on the rim when it is out of range
	var nearest_far := -1
	var nd := 1.0e12
	for i in repairs.size():
		var q: Vector3 = repairs[i]
		var dd := Vector2(q.x, q.z).distance_squared_to(at)
		if dd < nd:
			nd = dd
			nearest_far = i
	for i in repairs.size():
		var p: Vector3 = repairs[i]
		var v := (Vector2(p.x, p.z) - at).rotated(rot) * k
		var edge := v.length() > r - 12.0
		if edge and i != nearest_far:
			continue      # only the nearest stop is pointed at from the rim
		v = v.limit_length(r - 12.0)
		var col := Color(0.15, 0.95, 0.5, 0.55 if edge else 1.0)
		draw_circle(c + v, 7.5, Color(0.03, 0.05, 0.06, 0.85))
		draw_rect(Rect2(c + v - Vector2(4.5, 1.4), Vector2(9.0, 2.8)), col)
		draw_rect(Rect2(c + v - Vector2(1.4, 4.5), Vector2(2.8, 9.0)), col)
	# friends driving in the same city, online
	if friends.is_valid():
		for d: Array in friends.call():
			var p: Vector3 = d[0]
			var v := ((Vector2(p.x, p.z) - at).rotated(rot) * k).limit_length(r - 10.0)
			draw_circle(c + v, 8.0, Color(0.04, 0.05, 0.09))
			draw_circle(c + v, 6.0, d[1])
	# north marker
	var north := c + Vector2(0, -(r - 14.0)).rotated(rot)
	draw_circle(north, 11.0, Color(0.035, 0.047, 0.085, 0.9))
	draw_string(UiTheme.font(true), north + Vector2(-6, 7), "K", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, UiTheme.TEXT)
	# the car
	var tip := c + Vector2(0, -13)
	draw_colored_polygon(PackedVector2Array([tip, c + Vector2(9, 9), c + Vector2(0, 4), c + Vector2(-9, 9)]), UiTheme.ACCENT)
	draw_arc(c, r - 1.0, 0, TAU, 48, Color(1, 1, 1, 0.25), 2.0, true)

## Clip a segment to the circle; null when it is all outside.
func _clip(a: Vector2, b: Vector2, c: Vector2, r: float) -> Variant:
	var ia := a.distance_to(c) <= r
	var ib := b.distance_to(c) <= r
	if ia and ib:
		return [a, b]
	var d := b - a
	var f := a - c
	var A := d.dot(d)
	var B := 2.0 * f.dot(d)
	var C := f.dot(f) - r * r
	var disc := B * B - 4.0 * A * C
	if disc < 0.0 or A < 0.0001:
		return null
	var sq := sqrt(disc)
	var t0 := (-B - sq) / (2.0 * A)
	var t1 := (-B + sq) / (2.0 * A)
	var lo := maxf(t0, 0.0)
	var hi := minf(t1, 1.0)
	if lo >= hi:
		return null
	return [a + d * lo, a + d * hi]
