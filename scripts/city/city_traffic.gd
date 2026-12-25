class_name CityTraffic
extends Node3D
## Life in the open city: traffic in its lane on every street, patrol cars, and a police chase
## when the player rams a patrol car or races past one. Heat rises with time and takedowns,
## backup comes, the player is caught when boxed in, or escapes by getting far away.

const TRAFFIC := 22
const PATROLS := 3
const COPS_AT_HEAT := [2, 3, 4, 5, 6]
const NEAR := 290.0             # agents live within this radius of the player
const BACKUP_DELAY := 6.0

class Agent:
	var car: CityCar
	var cop := false
	var chasing := false
	var node := -1              # junction it is heading for
	var prev := -1              # junction it came from
	var speed := 12.0           # cruise speed, m/s
	var lane := 2.4
	var vis: Node3D
	var audio: CarAudio
	var prev_xf := Transform3D.IDENTITY
	var curr_xf := Transform3D.IDENTITY
	var out_until := -1.0       # blown up: back at this time
	var inp := CarInput.new()
	var odo := 0.0

var map: CityMap
var player: CityCar
var ride: Node                  # CityRide, for toasts and effects
var agents: Array[Agent] = []
var rng := RandomNumberGenerator.new()

# chase state, read by the HUD through CityRide
var heat := 0                   # 0 = not wanted
var heat_xp := 0.0
var bust := 0.0
var escape := 0.0
var chase_score := 0            # points of the running chase, banked on escape
var banked := 0
var takedowns := 0
var _hit_cd := {}
var _dist := PackedFloat32Array() # Dijkstra distance to the player, per junction
var _dist_t := 0.0
var _time := 0.0
var _backup_t := 0.0

func setup(m: CityMap, p: CityCar, r: Node) -> void:
	map = m
	player = p
	ride = r
	rng.randomize()
	for i in TRAFFIC:
		agents.append(_make(false))
	for i in PATROLS:
		agents.append(_make(true))
	for a in agents:
		_spawn(a, 40.0, NEAR * 0.85)

func _make(cop: bool) -> Agent:
	var a := Agent.new()
	a.cop = cop
	a.car = CityCar.new()
	var st := Game.car_stats("devriye") if cop else Game.car_stats("poyraz")
	a.car.setup_city(st, map)
	a.car.frozen = false
	a.car.knock = false
	a.car.is_cop = cop
	if cop:
		var v := CarVisual.new()
		add_child(v)
		v.call("setup_car", {"body": "devriye", "paint": Color(0.02, 0.05, 0.25), "rim": 0, "stripe": 0, "wing": 0, "helmet": Color(0.9, 0.92, 0.95), "police": true}, false)
		v.set_headlights(true)
		if v.has_method("set_siren"):
			v.set_siren(false)
		a.vis = v
		a.audio = CarAudio.new()
		v.add_child(a.audio)
		a.audio.callv("setup", [false, "v8m", true])
		a.audio.set_siren(false)
	else:
		var t := TrafficVisual.new()
		add_child(t)
		t.setup(rng.randi() % 4, Game.PAINTS[rng.randi() % Game.PAINTS.size()])
		a.vis = t
	a.speed = rng.randf_range(10.0, 15.0) if not cop else 13.0
	return a

## Put an agent on a road somewhere between `lo` and `hi` metres from the player.
func _spawn(a: Agent, lo: float, hi: float) -> void:
	for tries in 60:
		var e := rng.randi() % map.ea.size()
		if map.ekind[e] in ["bridge", "tunnel"] or map.edge_len(e) < 40.0:
			continue
		var t := rng.randf_range(0.2, 0.8)
		var pa := map.nodes[map.ea[e]]
		var pb := map.nodes[map.eb[e]]
		var p := pa.lerp(pb, t)
		var d := Vector2(p.x - player.pos.x, p.z - player.pos.z).length()
		if d < lo or d > hi:
			continue
		var fwd_a := rng.randf() < 0.5
		var from := map.ea[e] if fwd_a else map.eb[e]
		var to := map.eb[e] if fwd_a else map.ea[e]
		var dir := (map.nodes[to] - map.nodes[from])
		dir.y = 0.0
		dir = dir.normalized()
		a.lane = map.ehw[e] * 0.45
		p += Vector3(-dir.z, 0, dir.x) * a.lane
		p.y = map.height_at(e, t)
		a.car.place_at(p, atan2(-dir.x, -dir.z))
		a.car.vel = dir * a.speed * 0.8
		a.car.hp = 1.0
		a.car.out = false
		a.prev = from
		a.node = to
		a.prev_xf = _pose(a.car)
		a.curr_xf = a.prev_xf
		a.vis.visible = true
		return

func _pose(c: CityCar) -> Transform3D:
	var f := c.forward()
	var n := (Vector3.UP - f * clampf(c.slope, -0.4, 0.4)).normalized()
	f = (f - n * f.dot(n)).normalized()
	return Transform3D(Basis(f.cross(n).normalized(), n, -f), c.pos)

# ---------------------------------------------------------------- one tick

func step(dt: float) -> void:
	_time += dt
	if heat > 0:
		_dist_t -= dt
		if _dist_t <= 0.0:
			_dist_t = 0.7
			_route_field()
	for a in agents:
		if a.car.out:
			if a.out_until >= 0.0 and _time >= a.out_until:
				a.out_until = -1.0
				_spawn(a, 180.0, 320.0)
				if heat > 0 and a.cop:
					a.chasing = true
			continue
		_drive(a, dt)
		a.car.step(a.inp, dt)
		a.prev_xf = a.curr_xf
		a.curr_xf = _pose(a.car)
		# far away and not chasing: reappear somewhere near the player
		var d := Vector2(a.car.pos.x - player.pos.x, a.car.pos.z - player.pos.z).length()
		if d > NEAR * 1.1 and not a.chasing:
			_spawn(a, 120.0, NEAR * 0.9)
		elif d > NEAR * 1.6:
			_spawn(a, 200.0, 320.0)
	_contacts()
	_chase(dt)

func _next_node(a: Agent) -> int:
	var opts := []
	for e: int in map.adj[a.node]:
		var o := map.eb[e] if map.ea[e] == a.node else map.ea[e]
		if o == a.prev and map.adj[a.node].size() > 1:
			continue
		opts.append(o)
	if opts.is_empty():
		return a.prev
	if a.chasing and not _dist.is_empty():
		var best: int = opts[0]
		for o: int in opts:
			if _dist[o] < _dist[best]:
				best = o
		# heading the other way is allowed when chasing
		if _dist[a.prev] < _dist[best] and map.adj[a.node].size() > 1:
			best = a.prev
		return best
	return opts[rng.randi() % opts.size()]

func _edge_between(u: int, v: int) -> int:
	for e: int in map.adj[u]:
		if map.ea[e] == v or map.eb[e] == v:
			return e
	return -1

func _drive(a: Agent, dt: float) -> void:
	var c := a.car
	var target := map.nodes[a.node]
	var from := map.nodes[a.prev]
	var flat := Vector2(target.x - c.pos.x, target.z - c.pos.z)
	if flat.length() < 9.0 + c.vel.length() * 0.25:
		var nn := _next_node(a)
		a.prev = a.node
		a.node = nn
		target = map.nodes[a.node]
		from = map.nodes[a.prev]
	var dir := Vector3(target.x - from.x, 0, target.z - from.z).normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	var e := _edge_between(a.prev, a.node)
	var hw: float = map.ehw[e] if e >= 0 else 6.0
	a.lane = hw * (0.42 if not a.chasing else 0.0)
	# aim at a point ahead on the lane
	var along := Vector3(c.pos.x - from.x, 0, c.pos.z - from.z).dot(dir)
	var look := along + 10.0 + c.vel.length() * 0.5
	var L := Vector2(target.x - from.x, target.z - from.z).length()
	var aim := from + dir * minf(look, L) + right * a.lane
	var want_speed := a.speed
	var near_player := Vector2(player.pos.x - c.pos.x, player.pos.z - c.pos.z)
	if a.chasing:
		want_speed = maxf(player.vel.length() * 1.08 + 4.0, 30.0)
		if near_player.length() < 70.0 and absf(player.pos.y - c.pos.y) < 4.0:
			aim = player.pos + player.vel * 0.35
			want_speed = player.vel.length() + 12.0
	# slow for the turn at the junction ahead
	var to_node := Vector2(target.x - c.pos.x, target.z - c.pos.z).length()
	if not a.chasing or near_player.length() > 70.0:
		var turn := 0.0
		var after := -1
		for o: int in map.adj[a.node]:
			var other := map.eb[o] if map.ea[o] == a.node else map.ea[o]
			if other != a.prev:
				after = other
				break
		if after >= 0:
			var d2 := Vector3(map.nodes[after].x - target.x, 0, map.nodes[after].z - target.z).normalized()
			turn = acos(clampf(d2.dot(dir), -1.0, 1.0))
		var corner := 9.0 + 26.0 * (1.0 - turn / PI) if not a.chasing else 16.0 + 30.0 * (1.0 - turn / PI)
		if to_node < 45.0:
			want_speed = minf(want_speed, lerpf(corner, want_speed, to_node / 45.0))
	# keep a gap to whatever is ahead in the lane
	if not a.chasing:
		var f := c.forward()
		for o in agents:
			if o == a or o.car.out:
				continue
			var rel := o.car.pos - c.pos
			var ahead := rel.dot(f)
			if ahead > 0.0 and ahead < 16.0 and absf(rel.dot(Vector3(-f.z, 0, f.x))) < 2.2:
				want_speed = minf(want_speed, o.car.vel.length() * 0.8)
		var rp := player.pos - c.pos
		var pa := rp.dot(f)
		if pa > 0.0 and pa < 14.0 and absf(rp.dot(Vector3(-f.z, 0, f.x))) < 2.4:
			want_speed = minf(want_speed, 2.0)
	var to_aim := aim - c.pos
	var want := atan2(-to_aim.x, -to_aim.z)
	var diff := wrapf(want - c.yaw, -PI, PI)
	a.inp.steer = clampf(-diff * 2.4, -1.0, 1.0)
	var v := c.vel.length()
	a.inp.throttle = clampf((want_speed - v) * 0.4, 0.0, 1.0)
	a.inp.brake = clampf((v - want_speed) * 0.25, 0.0, 1.0)
	if not a.chasing:
		a.inp.brake = minf(a.inp.brake, 0.28)   # never a drift: traffic just slows
	a.inp.nitro = a.chasing and near_player.length() > 90.0 and absf(diff) < 0.15 and c.nitro > 50.0
	a.inp.reset = false

# ---------------------------------------------------------------- contacts and the chase

func _contacts() -> void:
	for a in agents:
		if a.car.out:
			continue
		CarSim.collide(player, a.car)
		var rel := CarSim.contact
		if rel <= 0.0:
			continue
		if a.cop:
			if heat == 0 and rel > 3.0:
				_wanted("POLİSE ÇARPTIN!")
			if heat > 0:
				_ram(a, rel)
		elif rel > 8.0 and heat == 0 and _cop_near(player.pos, 70.0):
			_wanted("POLİS KAZAYI GÖRDÜ!")
	# racing past a patrol car
	if heat == 0 and player.vel.length() > 38.0 and _cop_near(player.pos, 30.0):
		_wanted("RADARA YAKALANDIN!")
	for i in agents.size():
		for j in range(i + 1, agents.size()):
			if not agents[i].car.out and not agents[j].car.out:
				CarSim.collide(agents[i].car, agents[j].car)

func _cop_near(p: Vector3, r: float) -> bool:
	for a in agents:
		if a.cop and not a.car.out and a.car.pos.distance_to(p) < r:
			return true
	return false

func _wanted(why: String) -> void:
	heat = 1
	heat_xp = 0.0
	bust = 0.0
	escape = 0.0
	chase_score = 0
	_dist_t = 0.0
	for a in agents:
		if a.cop:
			a.chasing = true
			_siren(a, true)
	ride.call("on_chase", "start", why)

func _ram(a: Agent, rel: float) -> void:
	var d := clampf(rel * 0.013, 0.03, 0.22)
	if _time >= float(_hit_cd.get(a, -1.0)) and rel >= 4.0:
		_hit_cd[a] = _time + 0.7
		var pts := int(roundf(clampf(rel, 4.0, 40.0) * 5.0 * heat / 10.0) * 10.0)
		chase_score += pts
		ride.call("on_chase", "points", str(pts))
	if player.shield_t <= 0.0:
		player.hp = maxf(0.05, player.hp - (1.0 - player.armor) * d * 0.32 * [1.0, 0.56, 0.38, 0.2, 0.14][heat - 1])
	a.car.hp = maxf(0.0, a.car.hp - d * (1.6 if player.nitro_level >= 2 else 0.6))
	if a.car.hp <= 0.0:
		_blow_up(a)

func _blow_up(a: Agent) -> void:
	takedowns += 1
	heat_xp += 0.35
	var bonus := 1000 * heat
	chase_score += bonus
	player.nitro = minf(CarSim.NITRO_MAX, player.nitro + 25.0)
	ride.call("on_chase", "boom", str(bonus), a.car.pos)
	a.car.out = true
	a.car.vel = Vector3.ZERO
	a.chasing = false
	_siren(a, false)
	a.vis.visible = false
	a.vis.global_position = Vector3(0, -5000, 0)
	a.out_until = _time + BACKUP_DELAY

func _siren(a: Agent, on: bool) -> void:
	if a.vis.has_method("set_siren"):
		a.vis.set_siren(on)
	if a.audio:
		a.audio.set_siren(on)

func _chase(dt: float) -> void:
	if heat == 0:
		return
	heat_xp += dt / 45.0
	var h := clampi(1 + int(heat_xp), 1, 5)
	if h != heat:
		heat = h
		ride.call("on_chase", "heat", str(heat))
	# backup: more patrol cars as the heat rises
	var cops := 0
	for a in agents:
		if a.cop and (not a.car.out or a.out_until >= 0.0):
			cops += 1
	if cops < COPS_AT_HEAT[heat - 1] and _time >= _backup_t:
		_backup_t = _time + 3.0
		var a := _make(true)
		agents.append(a)
		_spawn(a, 200.0, 330.0)
		a.chasing = true
		_siren(a, true)
		ride.call("on_chase", "backup", "")
	# caught when boxed in, free when far from every patrol car
	var nearest := 1.0e9
	for a in agents:
		if a.cop and not a.car.out and a.chasing:
			nearest = minf(nearest, a.car.pos.distance_to(player.pos))
	var slow := player.vel.length() < 9.0
	if nearest < 10.0 and slow:
		bust = minf(1.0, bust + dt / 2.6)
	else:
		bust = maxf(0.0, bust - dt / 3.0)
	if nearest > 150.0:
		escape = minf(1.0, escape + dt / 12.0)
	else:
		escape = maxf(0.0, escape - dt / 4.0)
	if bust >= 1.0:
		_end("caught")
	elif escape >= 1.0:
		_end("escaped")

func _end(how: String) -> void:
	var bonus := 0
	if how == "escaped":
		bonus = 500 * heat
		banked += chase_score + bonus
	ride.call("on_chase", how, str(chase_score + bonus))
	heat = 0
	heat_xp = 0.0
	bust = 0.0
	escape = 0.0
	chase_score = 0
	_dist = PackedFloat32Array()
	var extra := 0
	for a in agents:
		if a.cop:
			a.chasing = false
			_siren(a, false)
			extra += 1
	# backup cars go home: keep the usual patrols only
	var kept := 0
	for i in range(agents.size() - 1, -1, -1):
		var a := agents[i]
		if a.cop:
			kept += 1
			if kept > PATROLS:
				a.vis.queue_free()
				agents.remove_at(i)
	player.hp = 1.0

## Distance from every junction to the player, along the roads (binary-heap Dijkstra).
func _route_field() -> void:
	var n := map.nodes.size()
	_dist.resize(n)
	_dist.fill(1.0e9)
	var heap: Array = []
	var e := player.edge
	if e < 0:
		return
	var pa := map.nodes[map.ea[e]]
	var pb := map.nodes[map.eb[e]]
	_dist[map.ea[e]] = player.pos.distance_to(pa)
	_dist[map.eb[e]] = player.pos.distance_to(pb)
	_push(heap, [_dist[map.ea[e]], map.ea[e]])
	_push(heap, [_dist[map.eb[e]], map.eb[e]])
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var u: int = top[1]
		if top[0] > _dist[u]:
			continue
		for f: int in map.adj[u]:
			var v := map.eb[f] if map.ea[f] == u else map.ea[f]
			var nd: float = _dist[u] + map.edge_len(f)
			if nd < _dist[v]:
				_dist[v] = nd
				_push(heap, [nd, v])

static func _push(h: Array, item: Array) -> void:
	h.append(item)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) / 2
		if h[p][0] <= h[i][0]:
			break
		var t: Array = h[p]
		h[p] = h[i]
		h[i] = t
		i = p

static func _pop(h: Array) -> Array:
	var top: Array = h[0]
	var last: Array = h.pop_back()
	if not h.is_empty():
		h[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			var r := l + 1
			var m := i
			if l < h.size() and h[l][0] < h[m][0]:
				m = l
			if r < h.size() and h[r][0] < h[m][0]:
				m = r
			if m == i:
				break
			var t: Array = h[m]
			h[m] = h[i]
			h[i] = t
			i = m
	return top

# ---------------------------------------------------------------- every frame

func present(dt: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	for a in agents:
		if a.car.out:
			continue
		var xf: Transform3D = a.prev_xf.interpolate_with(a.curr_xf, f)
		var far := xf.origin.distance_to(player.pos) > 300.0
		a.vis.visible = not far
		if far:
			continue
		a.vis.global_transform = xf
		if a.cop:
			(a.vis as CarVisual).sync(a.car, a.inp, dt)
			if a.audio:
				a.audio.sync(a.car, dt)
		else:
			var tv := a.vis as TrafficVisual
			var moved := a.car.odo - a.odo
			a.odo = a.car.odo
			tv.roll(moved)
			tv.set_brake(a.inp.brake > 0.05)

## For the minimap: [position, colour] of the cars around.
func dots() -> Array:
	var out := []
	var blink := int(_time * 4.0) % 2 == 0
	for a in agents:
		if a.car.out:
			continue
		if a.cop:
			out.append([a.car.pos, (Color(1, 0.15, 0.1) if blink else Color(0.2, 0.4, 1.0)) if a.chasing else Color(0.3, 0.5, 1.0), true])
		else:
			out.append([a.car.pos, Color(0.75, 0.78, 0.85), false])
	return out
