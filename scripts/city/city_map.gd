class_name CityMap
extends RefCounted
## The open city: one Istanbul on a road graph (junctions, avenues, coast roads, bridges, a tunnel).
## Pure data and queries, built the same way every time from a fixed seed. CityWorld draws it,
## CityCar drives on it.

const HALF := 1250.0          # the dense city spans -HALF..HALF on x and z
const OUTER := 3000.0         # the outskirts, highways and coasts reach this far
const SEA := -1.4             # water level
const GRID := 138.0
const CELL := 50.0            # spatial hash cell
const WALK := 3.2             # pavement width beside ordinary roads
const DECK_Y := 22.0          # Boğaziçi Köprüsü deck
const DEAD_END_STOP := 3.4    # a car's centre stops this far before a road's end

const HW := {"street": 5.6, "avenue": 7.6, "coast": 7.6, "bridge": 8.6, "lowbridge": 7.6, "tunnel": 7.0,
	"road": 5.4, "country": 8.0, "highway": 10.6, "alley": 3.6, "trench": 7.0}
const SPECIAL := ["bridge", "tunnel", "lowbridge", "trench"]
const RAILED := ["highway", "country"]
const NORTH_Z := -2350.0      # the northern highway
const DECK_N := 30.0          # its bridge deck over the strait

# graph
var nodes := PackedVector3Array()      # x, height, z
var ea := PackedInt32Array()
var eb := PackedInt32Array()
var ehw := PackedFloat32Array()
var ekind: Array[String] = []
var edead := PackedByteArray()          # removed edges (kept so ids stay stable while building)
var adj: Array = []                     # node -> Array[edge id]
var districts: Array = []               # {name, side}
var _hash := {}                         # Vector2i -> PackedInt32Array of edges
var rng := RandomNumberGenerator.new()
var build_ms := 0
var country := false        # the long roads outside the city: chase nights run there

const DISTRICT_NAMES := ["Sultanahmet", "Fatih", "Karaköy", "Beyoğlu", "Taksim", "Beşiktaş", "Levent", "Ortaköy",
	"Beylerbeyi", "Üsküdar", "Çamlıca", "Kadıköy", "Sarıyer", "Esenler", "Bakırköy", "Beykoz", "Ataşehir", "Maltepe"]
const OUTSKIRTS := ["Sarıyer", "Esenler", "Bakırköy", "Beykoz", "Ataşehir", "Maltepe"]

# ---------------------------------------------------------------- water and districts

static func strait_x(z: float) -> float:
	return 160.0 + 110.0 * sin(z / 700.0 + 0.6)

static func strait_hw(z: float) -> float:
	return 205.0 - 70.0 * exp(-pow((z + 650.0) / 260.0, 2.0))

static func horn_z(x: float) -> float:
	return 380.0 + 45.0 * sin(x / 260.0)

static func horn_hw(x: float) -> float:
	return 64.0 * smoothstep(-1300.0, -1050.0, x)

static func marmara_z(x: float) -> float:
	return 1215.0 + 35.0 * sin(x / 210.0 + 1.3)

## Roughly the distance to the nearest shore: positive on land, negative in the water.
static func shore(x: float, z: float) -> float:
	var sx := strait_x(z)
	var d := absf(x - sx) - strait_hw(z)
	if x < sx:
		d = minf(d, absf(z - horn_z(x)) - horn_hw(x))
	d = minf(d, marmara_z(x) - z)
	return d

static func is_water_at(x: float, z: float) -> bool:
	return shore(x, z) < 0.0

static func europe(x: float, z: float) -> bool:
	return x < strait_x(z)

static func district_of(x: float, z: float) -> String:
	if absf(x) > HALF or absf(z) > HALF:
		if europe(x, z):
			if z < -HALF:
				return "Sarıyer"
			return "Bakırköy" if z > 0.0 else "Esenler"
		if z < -HALF:
			return "Beykoz"
		return "Maltepe" if z > 0.0 else "Ataşehir"
	if europe(x, z):
		if z > horn_z(x):
			return "Sultanahmet" if x > -640.0 else "Fatih"
		if z > -330.0:
			return "Karaköy" if x > -520.0 else "Beyoğlu"
		if z > -820.0:
			return "Beşiktaş" if x > -330.0 else "Taksim"
		return "Ortaköy" if x > -380.0 else "Levent"
	if z < -380.0:
		return "Beylerbeyi"
	if z < 560.0:
		return "Üsküdar" if x < 760.0 else "Çamlıca"
	return "Kadıköy"

## What to call where the car is: the district, or the name of the road when it has one.
func place_at(e: int, p: Vector3) -> String:
	if e >= 0:
		match ekind[e]:
			"bridge":
				return "Yavuz Sultan Selim Köprüsü" if p.z < -1500.0 else "Boğaziçi Köprüsü"
			"tunnel", "trench":
				return "Marmaray Tüneli" if p.z > 300.0 else "Dolmabahçe Tüneli"
			"lowbridge":
				return "Galata Köprüsü" if p.x > -650.0 else "Atatürk Köprüsü"
			"highway":
				return "Kuzey Marmara Otoyolu" if p.z < -1800.0 else "Çevre Yolu"
	if country:
		return country_name(p.x, p.z)
	return district_of(p.x, p.z)

static func country_name(x: float, z: float) -> String:
	if europe(x, z):
		if z < -1500.0:
			return "Terkos Gölü Yolu"
		if x < -1500.0:
			return "Çatalca" if z < 0.0 else "Silivri"
		return "Kemerburgaz Ormanı" if z < -300.0 else "Trakya Kırları"
	if z < -1500.0:
		return "Şile Yolu"
	if x > 1700.0:
		return "Ömerli Barajı" if z < 0.0 else "Gebze Yolu"
	return "Polonezköy" if z < 0.0 else "Aydos Ormanı"

# ---------------------------------------------------------------- building

func build() -> void:
	var t0 := Time.get_ticks_msec()
	rng.seed = 41453
	_grid()
	_alleys()
	_outskirts()
	_coasts()
	_landmark_roads()
	_highways()
	_marmaray()
	_split_crossings()
	_prune_short()
	_finish()
	build_ms = Time.get_ticks_msec() - t0

## The country outside Istanbul: a few very long, winding roads, the highways with their bridge, the shore
## roads and the undersea tunnel. Hardly any junctions, no dead ends, no city.
func build_country() -> void:
	var t0 := Time.get_ticks_msec()
	country = true
	rng.seed = 7734
	# [along x?, fixed coordinate, from, to, swing, wave length, phase]
	for r: Array in [
			[true, -1640.0, -2880.0, 100.0, 120.0, 1250.0, 0.4], [true, -820.0, -2880.0, 100.0, 150.0, 1050.0, 2.0], [true, 40.0, -2880.0, 100.0, 120.0, 1400.0, 4.1],
			[true, 908.0, -2880.0, 100.0, 105.0, 1150.0, 1.0],
			[false, -2050.0, -2480.0, 1200.0, 130.0, 1300.0, 0.0], [false, -1420.0, -2480.0, 1200.0, 150.0, 1150.0, 2.6],
			[true, -1500.0, 300.0, 2880.0, 130.0, 1150.0, 1.3], [true, -640.0, 300.0, 2880.0, 150.0, 1300.0, 3.0], [true, 200.0, 300.0, 2880.0, 140.0, 1050.0, 5.0], [true, 840.0, 300.0, 2880.0, 90.0, 1200.0, 0.8],
			[false, 1330.0, -2480.0, 1200.0, 140.0, 1250.0, 1.7], [false, 2130.0, -2480.0, 1200.0, 120.0, 1400.0, 3.6]]:
		var pts := []
		var u: float = r[2]
		while u <= r[3]:
			var w: float = r[1] + r[4] * sin(u / r[5] * TAU + r[6]) + r[4] * 0.35 * sin(u / r[5] * TAU * 2.3 + r[6] * 2.0)
			pts.append(Vector2(u, w) if r[0] else Vector2(w, u))
			u += 58.0
		_polyline(pts, "country")
	_coasts()
	_highways()
	_marmaray()
	_split_crossings()
	_prune_short()
	for e in ea.size():
		if not edead[e] and ekind[e] in ["coast", "street", "road", "avenue"]:
			ekind[e] = "country"
			ehw[e] = HW.country
	# a road that leads nowhere is taken away back to its last junction
	var again := true
	while again:
		again = false
		for i in nodes.size():
			if adj[i].size() == 1:
				kill_edge(adj[i][0])
				again = true
	_finish()
	_round_off()
	build_ms = Time.get_ticks_msec() - t0

## Turns the kinks of the country roads into sweeping bends.
func _round_off() -> void:
	for pass_ in 14:
		var next := nodes.duplicate()
		for i in nodes.size():
			if adj[i].size() != 2 or nodes[i].y != 0.0:
				continue
			var e0: int = adj[i][0]
			var e1: int = adj[i][1]
			if ekind[e0] in SPECIAL or ekind[e1] in SPECIAL:
				continue
			var a := nodes[eb[e0] if ea[e0] == i else ea[e0]]
			var b := nodes[eb[e1] if ea[e1] == i else ea[e1]]
			var turn := PI - Vector2(a.x - nodes[i].x, a.z - nodes[i].z).angle_to(Vector2(b.x - nodes[i].x, b.z - nodes[i].z))
			turn = absf(wrapf(turn, -PI, PI))
			if turn < 0.16 and pass_ > 1:
				continue
			var p := nodes[i].lerp((a + b) * 0.5, 0.45)
			if shore(p.x, p.z) > 14.0:
				next[i] = p
		nodes = next
	_rehash()

func add_node(p: Vector3) -> int:
	nodes.append(p)
	adj.append([])
	return nodes.size() - 1

func add_edge(a: int, b: int, kind: String) -> int:
	if a == b:
		return -1
	for e: int in adj[a]:
		if not edead[e] and (ea[e] == b or eb[e] == b):
			return e
	ea.append(a)
	eb.append(b)
	ehw.append(HW[kind])
	ekind.append(kind)
	edead.append(0)
	var id := ea.size() - 1
	adj[a].append(id)
	adj[b].append(id)
	return id

func kill_edge(e: int) -> void:
	if edead[e]:
		return
	edead[e] = 1
	adj[ea[e]].erase(e)
	adj[eb[e]].erase(e)

func _flat(i: int) -> Vector2:
	return Vector2(nodes[i].x, nodes[i].z)

## The road's centre line stays on land, clear of the shore by `margin`.
func _on_land(a: Vector2, b: Vector2, margin: float) -> bool:
	var n := maxi(2, int(a.distance_to(b) / 12.0))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		if shore(p.x, p.y) < margin:
			return false
	return true

func _grid() -> void:
	# two street grids, one per continent, each a little turned and jittered
	for side in 2:
		var ang := deg_to_rad(9.0 if side == 0 else -13.0)
		var rot := Transform2D(ang, Vector2(-40.0 if side == 0 else 620.0, 70.0))
		var ids := {}
		var n := int(HALF * 1.6 / GRID)
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var p := rot * Vector2(i * GRID, j * GRID)
				if absf(p.x) > HALF - 40.0 or absf(p.y) > HALF - 40.0:
					continue
				if europe(p.x, p.y) != (side == 0):
					continue
				var jit := 26.0 if district_of(p.x, p.y) in ["Sultanahmet", "Fatih", "Üsküdar"] else 14.0
				p += Vector2(rng.randf_range(-jit, jit), rng.randf_range(-jit, jit))
				if shore(p.x, p.y) < 58.0:
					continue
				ids[Vector2i(i, j)] = add_node(Vector3(p.x, 0.0, p.y))
		for key: Vector2i in ids:
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var other: Vector2i = key + d
				if not ids.has(other):
					continue
				var a: int = ids[key]
				var b: int = ids[other]
				if not _on_land(_flat(a), _flat(b), 40.0):
					continue
				var line := key.y if d.x == 1 else key.x
				var kind := "avenue" if posmod(line, 3) == 0 else "street"
				if kind == "street" and rng.randf() < 0.13:
					continue
				add_edge(a, b, kind)

## A road along a curve of points: drops points in the water and joins the rest.
func _polyline(pts: Array, kind: String) -> Array:
	var out := []
	var prev := -1
	for p: Vector2 in pts:
		if country and prev >= 0 and shore(p.x, p.y) < 10.0:
			# run on to the water's edge, across the shore road
			var good := _flat(prev)
			var bad := p
			for k in 12:
				var m := good.lerp(bad, 0.5)
				if shore(m.x, m.y) > 11.0:
					good = m
				else:
					bad = m
			if good.distance_to(_flat(prev)) > 3.0:
				var last := add_node(Vector3(good.x, 0.0, good.y))
				add_edge(prev, last, kind)
				out.append(last)
		if absf(p.x) > OUTER - 15.0 or absf(p.y) > OUTER - 15.0 or shore(p.x, p.y) < 10.0:
			prev = -1
			continue
		var id := add_node(Vector3(p.x, 0.0, p.y))
		if prev >= 0:
			add_edge(prev, id, kind)
		out.append(id)
		prev = id
	return out

func _coasts() -> void:
	var step := 46.0
	var off := 26.0
	# European Bosphorus shore down to the Golden Horn, then along its north bank
	var a := []
	var z := -OUTER + 60.0
	var hz := horn_z(strait_x(380.0) - strait_hw(380.0))
	while z < hz - horn_hw(0.0) - off:
		a.append(Vector2(strait_x(z) - strait_hw(z) - off, z))
		z += step
	var x: float = a[-1].x - step
	while x > -HALF:
		a.append(Vector2(x, horn_z(x) - horn_hw(x) - off))
		x -= step
	# Golden Horn south bank, the Bosphorus mouth, then the Marmara shore going west
	var b := []
	x = -HALF + 20.0
	while x < strait_x(450.0) - strait_hw(450.0) - off:
		b.append(Vector2(x, horn_z(x) + horn_hw(x) + off))
		x += step
	z = b[-1].y + step
	while z < marmara_z(0.0) - off - 10.0:
		var sx := strait_x(z) - strait_hw(z) - off
		b.append(Vector2(sx, z))
		z += step
	x = b[-1].x - step
	while x > -OUTER + 60.0:
		b.append(Vector2(x, marmara_z(x) - off))
		x -= step
	# Asian shore, then the Marmara east of Kadıköy
	var c := []
	z = -OUTER + 60.0
	while z < marmara_z(400.0) - off:
		c.append(Vector2(strait_x(z) + strait_hw(z) + off, z))
		z += step
	x = c[-1].x + step
	while x < OUTER - 60.0:
		c.append(Vector2(x, marmara_z(x) - off))
		x += step
	var coast_nodes := []
	for line: Array in [a, b, c]:
		coast_nodes.append_array(_polyline(line, "coast"))
	if country:
		return
	# the city grid meets the coast roads: drop grid pieces that would crowd them, then link up
	var coast_edges := []
	for e in ea.size():
		if ekind[e] == "coast":
			coast_edges.append(e)
	for e in ea.size():
		if edead[e] or ekind[e] == "coast":
			continue
		for ce: int in coast_edges:
			if _seg_dist(_flat(ea[e]), _flat(eb[e]), _flat(ea[ce]), _flat(eb[ce])) < 30.0:
				kill_edge(e)
				break
	# each grid node near the shore gets a street down to the closest coast-road node
	var linked := {}
	for i in nodes.size():
		if adj[i].is_empty() or linked.has(i):
			continue
		var coastal := false
		for e: int in adj[i]:
			if ekind[e] == "coast":
				coastal = true
		if coastal:
			continue
		var best := -1
		var bd := 245.0
		for cn: int in coast_nodes:
			var d := _flat(i).distance_to(_flat(cn))
			if d < bd and d > 30.0 and _on_land(_flat(i), _flat(cn), 6.0):
				bd = d
				best = cn
		if best >= 0 and not linked.has(best):
			linked[best] = true
			add_edge(i, best, "street")

func _nearest_node(p: Vector2, reach: float, need_y := 0.0) -> int:
	var best := -1
	var bd := reach
	for i in nodes.size():
		if adj[i].is_empty() or absf(nodes[i].y - need_y) > 1.0:
			continue
		var special := false
		for e: int in adj[i]:
			if ekind[e] in SPECIAL:
				special = true
		if special:
			continue
		var d := _flat(i).distance_to(p)
		if d < bd:
			bd = d
			best = i
	return best

## Kill ground roads that would run into a raised or covered road where it is low.
func _clear_corridor(a: Vector3, b: Vector3, width: float) -> void:
	var fa := Vector2(a.x, a.z)
	var fb := Vector2(b.x, b.z)
	for e in ea.size():
		if edead[e] or ekind[e] in SPECIAL:
			continue
		if _seg_dist(fa, fb, _flat(ea[e]), _flat(eb[e])) < width:
			kill_edge(e)

func _landmark_roads() -> void:
	# Boğaziçi Köprüsü: raised deck over the strait, ramps down into Ortaköy and Beylerbeyi
	var bz := -650.0
	var sx := strait_x(bz)
	var shw := strait_hw(bz)
	var e_top := Vector3(sx - shw - 30.0, DECK_Y, bz)
	var a_top := Vector3(sx + shw + 30.0, DECK_Y, bz - 18.0)
	var e_base := e_top + Vector3(-300.0, 0.0, 24.0)
	e_base.y = 0.0
	var a_base := a_top + Vector3(300.0, 0.0, -30.0)
	a_base.y = 0.0
	_clear_corridor(e_base.lerp(e_top, 0.0), e_base.lerp(e_top, 0.45), 26.0)
	_clear_corridor(a_base, a_base.lerp(a_top, 0.45), 26.0)
	var ids := [add_node(e_base), add_node(e_top), add_node(a_top), add_node(a_base)]
	for k in 3:
		add_edge(ids[k], ids[k + 1], "bridge")
	for end: int in [ids[0], ids[3]]:
		var f := _flat(end)
		var n := _nearest_node(f + (f - Vector2(sx, bz)).normalized() * 40.0, 170.0)
		if n >= 0 and n != end:
			add_edge(end, n, "avenue")
	# Golden Horn: Galata Köprüsü and Atatürk Köprüsü, low decks on piers
	for bx: float in [-430.0, -900.0]:
		var hz := horn_z(bx)
		var hw := horn_hw(bx)
		var p0 := Vector3(bx, 0.0, hz - hw - 26.0)
		var p1 := Vector3(bx + 18.0, 0.0, hz + hw + 26.0)
		var n0 := _nearest_node(Vector2(p0.x, p0.z), 60.0)
		var n1 := _nearest_node(Vector2(p1.x, p1.z), 60.0)
		if n0 < 0:
			n0 = add_node(p0)
		if n1 < 0:
			n1 = add_node(p1)
		add_edge(n0, n1, "lowbridge")
	# Dolmabahçe Tüneli: a covered avenue from the Beşiktaş shore up towards Taksim
	var tz := -560.0
	var t0 := Vector3(strait_x(tz) - strait_hw(tz) - 26.0, 0.0, tz)
	var t1 := t0 + Vector3(-330.0, 0.0, 60.0)
	var t_in := t0.lerp(t1, 0.2)
	var t_out := t0.lerp(t1, 0.85)
	_clear_corridor(t_in.lerp(t0, -0.1), t_out.lerp(t1, -0.1), 32.0)
	var n_shore := _nearest_node(Vector2(t0.x, t0.z), 55.0)
	if n_shore < 0:
		n_shore = add_node(t0)
	var ti := add_node(t_in)
	var to := add_node(t_out)
	var n_top := _nearest_node(Vector2(t1.x, t1.z), 70.0)
	if n_top < 0:
		n_top = add_node(t1)
	add_edge(n_shore, ti, "avenue")
	add_edge(ti, to, "tunnel")
	add_edge(to, n_top, "avenue")

## Shortcuts: narrow alleys straight across some blocks of the old town, corner to corner.
func _alleys() -> void:
	var cells := {}
	for e in ea.size():
		if edead[e]:
			continue
		cells[Vector2i(roundi(nodes[ea[e]].x), roundi(nodes[ea[e]].z))] = ea[e]
	var count := 0
	for i in nodes.size():
		if count >= 46 or adj[i].size() < 3 or rng.randf() > 0.16:
			continue
		# the node across the block: two steps along two different roads
		var best := -1
		for e1: int in adj[i]:
			var n1 := eb[e1] if ea[e1] == i else ea[e1]
			for e2: int in adj[n1]:
				var n2 := eb[e2] if ea[e2] == n1 else ea[e2]
				if n2 == i:
					continue
				var d1 := (_flat(n1) - _flat(i)).normalized()
				var d2 := (_flat(n2) - _flat(n1)).normalized()
				if absf(d1.dot(d2)) < 0.35 and _flat(i).distance_to(_flat(n2)) < 230.0 and _on_land(_flat(i), _flat(n2), 30.0):
					best = n2
		if best >= 0:
			add_edge(i, best, "alley")
			count += 1

## The outskirts: a wide grid of suburban roads around the old city, on both continents.
func _outskirts() -> void:
	const G := 300.0
	var ids := {}
	var n := int(OUTER / G)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var p := Vector2(i * G + rng.randf_range(-45.0, 45.0), j * G + rng.randf_range(-45.0, 45.0))
			if absf(p.x) < HALF + 60.0 and absf(p.y) < HALF + 60.0:
				continue
			if absf(p.x) > OUTER - 80.0 or absf(p.y) > OUTER - 80.0 or shore(p.x, p.y) < 80.0:
				continue
			ids[Vector2i(i, j)] = add_node(Vector3(p.x, 0.0, p.y))
	for key: Vector2i in ids:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
			var other: Vector2i = key + d
			if ids.has(other) and rng.randf() > 0.2 and _on_land(_flat(ids[key]), _flat(ids[other]), 40.0):
				add_edge(ids[key], ids[other], "road")
	# join them to the city: each edge node of the old grid meets the nearest suburb node
	for key: Vector2i in ids:
		var a: int = ids[key]
		var pa := _flat(a)
		var best := -1
		var bd := 340.0
		for i in nodes.size():
			if adj[i].is_empty() or i == a:
				continue
			var q := _flat(i)
			if absf(q.x) > HALF or absf(q.y) > HALF:
				continue
			var d := pa.distance_to(q)
			if d < bd and _on_land(pa, q, 30.0):
				bd = d
				best = i
		if best >= 0:
			add_edge(a, best, "road")

## A road along points, every point a node; returns the node ids.
func _chain(pts: Array, kind: String) -> Array:
	var out := []
	for k in pts.size():
		var p: Vector3 = pts[k]
		out.append(add_node(p))
		if k > 0:
			add_edge(out[k - 1], out[k], kind)
	return out

func _link_end(node: int, reach: float, own: Array = [], kind := "highway") -> void:
	var p := _flat(node)
	var best := -1
	var bd := reach
	for i in nodes.size():
		if i == node or adj[i].is_empty() or nodes[i].y != 0.0 or own.has(i):
			continue
		var special := false
		for e: int in adj[i]:
			special = special or ekind[e] in SPECIAL
		if special:
			continue
		var d := _flat(i).distance_to(p)
		if d < bd and d > 20.0:
			bd = d
			best = i
	if best >= 0:
		add_edge(node, best, kind)

## Long fast roads: a northern highway with its own bridge over the strait, two long legs down
## the west and the east, two straight radials into the city from the north and two from the sides.
func _highways() -> void:
	var sx := strait_x(NORTH_Z)
	var shw := strait_hw(NORTH_Z)
	var w_top := sx - shw - 40.0
	var e_top := sx + shw + 40.0
	var w_base := w_top - 380.0
	var e_base := e_top + 380.0
	# keep the ground clear where the bridge ramps are still low
	var wz := NORTH_Z + 70.0 * sin(w_base / 650.0)
	var ez := NORTH_Z + 70.0 * sin(e_base / 650.0)
	_clear_corridor(Vector3(w_base, 0, wz), Vector3(w_base, 0, wz).lerp(Vector3(w_top, 0, wz), 0.5), 28.0)
	_clear_corridor(Vector3(e_base, 0, ez), Vector3(e_base, 0, ez).lerp(Vector3(e_top, 0, ez), 0.5), 28.0)
	var west := []
	var x := -OUTER + 220.0
	while x < w_base:
		west.append(Vector3(x, 0.0, NORTH_Z + 70.0 * sin(x / 650.0)))
		x += 125.0
	west.append(Vector3(w_base, 0.0, NORTH_Z + 70.0 * sin(w_base / 650.0)))
	var wn := _chain(west, "highway")
	var east := []
	east.append(Vector3(e_base, 0.0, NORTH_Z + 70.0 * sin(e_base / 650.0)))
	x = e_base + 125.0
	while x < OUTER - 220.0:
		east.append(Vector3(x, 0.0, NORTH_Z + 70.0 * sin(x / 650.0)))
		x += 125.0
	var en := _chain(east, "highway")
	var deck := [add_node(Vector3(w_top, DECK_N, NORTH_Z + 70.0 * sin(w_top / 650.0))), add_node(Vector3(e_top, DECK_N, NORTH_Z + 70.0 * sin(e_top / 650.0)))]
	add_edge(wn[-1], deck[0], "bridge")
	add_edge(deck[0], deck[1], "bridge")
	add_edge(deck[1], en[0], "bridge")
	# the two long legs, almost straight
	for side: float in [-1.0, 1.0]:
		var leg := []
		var z := NORTH_Z + 125.0
		var xl := side * (OUTER - 220.0)
		while z < (980.0 if not country else 1230.0) and (not country or shore(xl, z) > 12.0):
			leg.append(Vector3(xl + 30.0 * sin(z / 900.0), 0.0, z))
			z += 130.0
		var ln := _chain(leg, "highway")
		add_edge((wn[0] if side < 0.0 else en[-1]), ln[0], "highway")
		if not country:
			_link_end(ln[-1], 420.0, ln)
	if country:
		return
	# straight radials from the north into the city
	for rx: float in [-760.0, 1080.0]:
		var line := []
		var z := NORTH_Z + 150.0
		while z < -HALF - 20.0:
			line.append(Vector3(rx, 0.0, z))
			z += 140.0
		var ln := _chain(line, "highway")
		_link_end(ln[0], 300.0, ln)
		_link_end(ln[-1], 420.0, ln)
	# and straight from the west and the east legs into the city
	for spec: Vector2 in [Vector2(-1.0, 140.0), Vector2(1.0, 300.0)]:
		var line := []
		var xx := spec.x * (OUTER - 380.0)
		while absf(xx) > HALF + 30.0:
			line.append(Vector3(xx, 0.0, spec.y))
			xx -= spec.x * 140.0
		var ln := _chain(line, "highway")
		_link_end(ln[0], 320.0, ln)
		_link_end(ln[-1], 360.0, ln)

## Marmaray Tüneli: a straight tunnel deep under the strait, from Sultanahmet to Üsküdar, with an
## open ramp down to each portal.
func _marmaray() -> void:
	var p0 := Vector3(-330.0, 0.0, 805.0)
	var p1 := Vector3(880.0, 0.0, 735.0)
	var L := Vector2(p0.x, p0.z).distance_to(Vector2(p1.x, p1.z))
	var profile := [[0.0, 0.0, "trench"], [95.0, -7.0, "tunnel"], [210.0, -17.0, "tunnel"], [L * 0.38, -18.0, "tunnel"],
		[L * 0.62, -18.0, "tunnel"], [L - 210.0, -17.0, "tunnel"], [L - 95.0, -7.0, "trench"], [L, 0.0, ""]]
	_clear_corridor(p0.lerp(p1, -0.02), p0.lerp(p1, 95.0 / L + 0.03), 24.0)
	_clear_corridor(p0.lerp(p1, 1.0 - 95.0 / L - 0.03), p0.lerp(p1, 1.02), 24.0)
	var ids := []
	for k in profile.size():
		var u: float = float(profile[k][0]) / L
		var p := p0.lerp(p1, u)
		p.y = float(profile[k][1])
		var id := -1
		if k == 0 or k == profile.size() - 1:
			id = _nearest_node(Vector2(p.x, p.z), 60.0)
		if id < 0:
			id = add_node(p)
		ids.append(id)
		if k > 0:
			var kind: String = profile[k - 1][2]
			add_edge(ids[k - 1], id, kind)
	for end: int in [ids[0], ids[-1]]:
		if adj[end].size() < 2:
			_link_end(end, 200.0, ids, "avenue")

static func _seg_dist(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> float:
	if Geometry2D.segment_intersects_segment(a, b, c, d) != null:
		return 0.0
	return minf(minf(_pt_seg(a, c, d), _pt_seg(b, c, d)), minf(_pt_seg(c, a, b), _pt_seg(d, a, b)))

static func _pt_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))

## Height of edge e at t (0 at ea, 1 at eb): eased so ramps start and end flat.
func height_at(e: int, t: float) -> float:
	var ya := nodes[ea[e]].y
	var yb := nodes[eb[e]].y
	if ya == yb:
		return ya
	return lerpf(ya, yb, smoothstep(0.0, 1.0, clampf(t, 0.0, 1.0)))

## Roads that cross without a junction get one, unless one passes well above the other.
func _split_crossings() -> void:
	var changed := true
	var guard := 0
	while changed and guard < 6:
		changed = false
		guard += 1
		_rehash()
		var done := {}
		for e in ea.size():
			if edead[e]:
				continue
			for f: int in _candidates(_flat(ea[e]), _flat(eb[e]), 0.0):
				if f == e or edead[f] or done.has(Vector2i(mini(e, f), maxi(e, f))):
					continue
				done[Vector2i(mini(e, f), maxi(e, f))] = true
				if ea[e] == ea[f] or ea[e] == eb[f] or eb[e] == ea[f] or eb[e] == eb[f]:
					continue
				var a := _flat(ea[e])
				var b := _flat(eb[e])
				var hit: Variant = Geometry2D.segment_intersects_segment(a, b, _flat(ea[f]), _flat(eb[f]))
				if hit == null:
					continue
				var te := a.distance_to(hit) / maxf(a.distance_to(b), 0.01)
				var tf := _flat(ea[f]).distance_to(hit) / maxf(_flat(ea[f]).distance_to(_flat(eb[f])), 0.01)
				var ye := height_at(e, te)
				var yf := height_at(f, tf)
				if absf(ye - yf) > 7.0:
					continue   # an overpass
				if ekind[e] in SPECIAL or ekind[f] in SPECIAL:
					# never put a junction on a bridge or in the tunnel: the smaller road gives way
					kill_edge(f if ekind[e] in SPECIAL else e)
					changed = true
					break
				var hit2: Vector2 = hit
				var m := add_node(Vector3(hit2.x, 0.0, hit2.y))
				var parts := [[ea[e], eb[e], ekind[e]], [ea[f], eb[f], ekind[f]]]
				kill_edge(e)
				kill_edge(f)
				for p: Array in parts:
					add_edge(p[0], m, p[2])
					add_edge(m, p[1], p[2])
				changed = true
				break

## Merge junctions that ended up almost on top of each other.
func _prune_short() -> void:
	for e in ea.size():
		if edead[e] or ekind[e] in SPECIAL:
			continue
		var a := ea[e]
		var b := eb[e]
		if _flat(a).distance_to(_flat(b)) > 24.0 or nodes[a].y != nodes[b].y:
			continue
		# move b's roads onto a
		kill_edge(e)
		for f: int in adj[b].duplicate():
			var other := eb[f] if ea[f] == b else ea[f]
			var kind := ekind[f]
			kill_edge(f)
			add_edge(a, other, kind)

func _finish() -> void:
	# keep only the biggest connected piece, so every road can be reached
	var comp := PackedInt32Array()
	comp.resize(nodes.size())
	comp.fill(-1)
	var sizes := []
	for s0 in nodes.size():
		if comp[s0] >= 0 or adj[s0].is_empty():
			continue
		var id := sizes.size()
		var stack := [s0]
		comp[s0] = id
		var count := 0
		while not stack.is_empty():
			var i: int = stack.pop_back()
			count += 1
			for e: int in adj[i]:
				var o := eb[e] if ea[e] == i else ea[e]
				if comp[o] < 0:
					comp[o] = id
					stack.append(o)
		sizes.append(count)
	var main := 0
	for k in sizes.size():
		if sizes[k] > sizes[main]:
			main = k
	for e in ea.size():
		if not edead[e] and comp[ea[e]] != main:
			kill_edge(e)
	# drop dead edges and lonely nodes, renumber
	var keep_node := PackedInt32Array()
	keep_node.resize(nodes.size())
	keep_node.fill(-1)
	var nn := PackedVector3Array()
	for i in nodes.size():
		if not adj[i].is_empty():
			keep_node[i] = nn.size()
			nn.append(nodes[i])
	var na := PackedInt32Array()
	var nb := PackedInt32Array()
	var nh := PackedFloat32Array()
	var nk: Array[String] = []
	for e in ea.size():
		if edead[e]:
			continue
		na.append(keep_node[ea[e]])
		nb.append(keep_node[eb[e]])
		nh.append(ehw[e])
		nk.append(ekind[e])
	nodes = nn
	ea = na
	eb = nb
	ehw = nh
	ekind = nk
	edead = PackedByteArray()
	edead.resize(ea.size())
	adj = []
	for i in nodes.size():
		adj.append([])
	for e in ea.size():
		adj[ea[e]].append(e)
		adj[eb[e]].append(e)
	_rehash()

func _rehash() -> void:
	_hash.clear()
	for e in ea.size():
		if edead[e]:
			continue
		var a := _flat(ea[e])
		var b := _flat(eb[e])
		var pad := ehw[e] + 12.0
		var lo := Vector2(minf(a.x, b.x) - pad, minf(a.y, b.y) - pad)
		var hi := Vector2(maxf(a.x, b.x) + pad, maxf(a.y, b.y) + pad)
		for cx in range(floori(lo.x / CELL), floori(hi.x / CELL) + 1):
			for cz in range(floori(lo.y / CELL), floori(hi.y / CELL) + 1):
				var c := Vector2(cx * CELL + CELL * 0.5, cz * CELL + CELL * 0.5)
				if _pt_seg(c, a, b) > pad + CELL * 0.72:
					continue
				var k := Vector2i(cx, cz)
				if not _hash.has(k):
					_hash[k] = PackedInt32Array()
				_hash[k].append(e)

func _candidates(a: Vector2, b: Vector2, pad: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var seen := {}
	for cx in range(floori((minf(a.x, b.x) - pad) / CELL), floori((maxf(a.x, b.x) + pad) / CELL) + 1):
		for cz in range(floori((minf(a.y, b.y) - pad) / CELL), floori((maxf(a.y, b.y) + pad) / CELL) + 1):
			for e: int in _hash.get(Vector2i(cx, cz), PackedInt32Array()):
				if not seen.has(e):
					seen[e] = true
					out.append(e)
	return out

# ---------------------------------------------------------------- queries

## Edges whose hash cell holds p.
func near(x: float, z: float) -> PackedInt32Array:
	return _hash.get(Vector2i(floori(x / CELL), floori(z / CELL)), PackedInt32Array())

func edge_len(e: int) -> float:
	return _flat(ea[e]).distance_to(_flat(eb[e]))

## Width that cars may use on edge e (half): the road plus its pavement, bridges only the deck.
func drive_hw(e: int) -> float:
	# where a parapet or rail stands beside the road, that is the wall; in town it is the building line
	return ehw[e] + (0.3 if ekind[e] in SPECIAL or ekind[e] in RAILED else WALK - 0.6)

## The road under (x, y, z): [edge, t, distance from the centre line, height] of the road that
## holds the point best, edge -1 when none is near. `reach` limits the height difference.
func locate(x: float, y: float, z: float, reach := 4.5) -> Array:
	var p := Vector2(x, z)
	var best := -1
	var best_in := 1.0e9
	var bt := 0.0
	var bd := 0.0
	var by := 0.0
	for e: int in near(x, z):
		var a := _flat(ea[e])
		var b := _flat(eb[e])
		var ab := b - a
		var l2 := ab.length_squared()
		var t := clampf((p - a).dot(ab) / maxf(l2, 0.0001), 0.0, 1.0)
		var h := height_at(e, t)
		if absf(h - y) > reach:
			continue
		var d := p.distance_to(a + ab * t)
		var inside := d - drive_hw(e)
		if inside < best_in:
			best_in = inside
			best = e
			bt = t
			bd = d
			by = h
	return [best, bt, bd, by]

## True when nothing drivable (or its pavement) is within `margin` of the point: room to build.
func clear_of_road(x: float, z: float, margin: float) -> bool:
	var p := Vector2(x, z)
	for e: int in near(x, z):
		if ekind[e] == "tunnel" and nodes[ea[e]].y < -6.0 and nodes[eb[e]].y < -6.0:
			continue
		if ekind[e] == "bridge" and height_at(e, 0.5) > 6.0:
			var a := _flat(ea[e])
			var b := _flat(eb[e])
			var t := clampf((p - a).dot(b - a) / maxf((b - a).length_squared(), 0.0001), 0.0, 1.0)
			if height_at(e, t) > 9.0:
				if _pt_seg(p, a, b) < ehw[e] + 6.0:
					return false
				continue
		if _pt_seg(p, _flat(ea[e]), _flat(eb[e])) < ehw[e] + WALK + margin:
			return false
	return true

## A start somewhere on an ordinary road, pointing along it: [position, yaw].
func random_spot(r: RandomNumberGenerator) -> Array:
	for tries in 200:
		var e := r.randi() % ea.size()
		if ekind[e] in SPECIAL or edge_len(e) < 70.0:
			continue
		var a := nodes[ea[e]]
		var b := nodes[eb[e]]
		var t := r.randf_range(0.3, 0.7)
		var d := (b - a)
		d.y = 0.0
		d = d.normalized()
		if r.randf() < 0.5:
			d = -d
		var right := Vector3(-d.z, 0.0, d.x)
		var p := a.lerp(b, t) + right * ehw[e] * 0.45
		p.y = height_at(e, t)
		return [p, atan2(-d.x, -d.z)]
	return [nodes[0], 0.0]

func total_length() -> float:
	var s := 0.0
	for e in ea.size():
		s += edge_len(e)
	return s
