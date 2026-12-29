class_name CityTraffic
extends Node3D
## Life in the open city: traffic in its lane on every street, patrol cars, and a police chase
## when the player rams a patrol car or races past one. Heat 1..5 rises with time and takedowns:
## more and faster cars, heavy units from 4, roadblocks from 2 with spike strips from 3, a
## helicopter from 4. Out of sight the chase cools down: the police search the last place they
## saw the player, hiding (tunnel, under a bridge, a quiet side street) cools it down faster.
## The bounty grows while the chase lasts and is banked on escape, lost when caught.

const TRAFFIC := 22
const PATROLS := 3
const COPS_AT_HEAT := [2, 3, 4, 5, 6]
const NEAR := 290.0             # agents live within this radius of the player
const BACKUP_DELAY := 6.0
const SIGHT := [120.0, 130.0, 140.0, 150.0, 160.0]   # how far the police see, per heat
const COOL_TIME := [10.0, 13.0, 16.0, 19.0, 22.0]    # seconds out of sight to get away
const LOSE_AFTER := 2.5                              # out of sight this long: they lost you
const BLOCK_EVERY := [0.0, 26.0, 22.0, 19.0, 16.0]   # roadblock interval per heat (none at 1)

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
	var parked := false         # part of a roadblock
	var heavy := false          # heavy unit, from heat 4
	var searching := false      # reached the last sighting, now combing the streets
	var block_id := -1
	var racer := false          # another driver of a race night: CityMission steers it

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
var _dmg_cd := {}
const HARD_HIT := 9.0      # m/s of closing speed that counts as a hard hit
var _dist := PackedFloat32Array() # Dijkstra distance to the player, per junction
var _dist_t := 0.0
var _time := 0.0
var _backup_t := 0.0
var max_heat := 5
var phase := ""                 # "", "pursuit" or "cooldown"
var last_seen := Vector3.ZERO
var lost_t := 0.0
var pursuit_t := 0.0            # length of the running chase
var hidden := false
var heli_sees := false
var blocks_passed := 0
var spikes_hit := 0
var goal_ok: Callable           # chase nights: escape is held back until the goal is met
var triggers := true            # off once a chase night is over: no new chase
var _bounty_acc := 0.0
var _block_t := 0.0
var _blocks: Array = []         # {at: Vector3, dir: Vector3, right: Vector3, hw, strips: Array, born, side}
var _props: Node3D              # spike strip meshes
var heli: CityHeli
var _covers: Array = []         # [a2, b2, edge] of every raised deck, to hide under
var _last_summary := {}

func setup(m: CityMap, p: CityCar, r: Node) -> void:
	map = m
	player = p
	ride = r
	rng.randomize()
	for i in (TRAFFIC if not map.country else 12):
		agents.append(_make(false))
	for i in PATROLS:
		agents.append(_make(true))
	for a in agents:
		_spawn(a, 40.0, NEAR * 0.85)
	var w: Variant = r.get("world")
	if w != null:
		var ex := preload("res://scripts/track/race_props.gd").new()
		add_child(ex)
		ex.setup(w)
		_props = ex
	heli = CityHeli.new()
	add_child(heli)
	for e in map.ea.size():
		if map.edead[e] == 0 and map.ekind[e] in ["bridge", "lowbridge"]:
			_covers.append([Vector2(map.nodes[map.ea[e]].x, map.nodes[map.ea[e]].z), Vector2(map.nodes[map.eb[e]].x, map.nodes[map.eb[e]].z), e])

## Chase nights start with the police already on the player's tail.
func start_chase(level: int, top := 5) -> void:
	max_heat = clampi(top, 1, 5)
	_wanted("ARANIYORSUN!")
	heat = clampi(level, 1, max_heat)
	heat_xp = heat - 1.0

func _make(cop: bool, heavy := false) -> Agent:
	var a := Agent.new()
	a.cop = cop
	a.heavy = heavy
	a.car = CityCar.new()
	var st := Game.car_stats("devriye") if cop else Game.car_stats("poyraz")
	if cop and heat > 1:
		# faster units as the heat rises
		var k := 1.0 + 0.035 * (heat - 1)
		st.top_kmh *= k
		st.accel *= k
	if heavy:
		st.accel *= 1.08
		st.grip *= 1.1
	a.car.setup_city(st, map)
	a.car.frozen = false
	a.car.knock = false
	a.car.is_cop = cop
	if cop:
		var v := CarVisual.new()
		add_child(v)
		v.call("setup_car", {"body": "devriye", "police_body": "yagiz" if heavy else "devriye", "paint": Color(0.02, 0.05, 0.25), "rim": 0, "stripe": 0, "wing": 0, "helmet": Color(0.9, 0.92, 0.95), "police": true}, false)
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

## Roads with a hash cell within reach of the player.
func _roads_near(reach: float) -> Array:
	var seen := {}
	var c := int(ceil(reach / CityMap.CELL))
	var cx := floori(player.pos.x / CityMap.CELL)
	var cz := floori(player.pos.z / CityMap.CELL)
	for dz in range(-c, c + 1):
		for dx in range(-c, c + 1):
			for e: int in map._hash.get(Vector2i(cx + dx, cz + dz), PackedInt32Array()):
				seen[e] = true
	return seen.keys()

## A patrol car waiting beside the road at a watched place.
func post(at: Vector3, yaw: float, heavy := false) -> Agent:
	var a := _make(true, heavy)
	a.parked = true
	a.car.place_at(at, yaw)
	a.car.vel = Vector3.ZERO
	a.prev_xf = _pose(a.car)
	a.curr_xf = a.prev_xf
	a.vis.visible = true
	if a.vis.has_method("set_siren"):
		a.vis.set_siren(true)
	agents.append(a)
	return a

## Another driver for a race night.
func racer(body: String, level: int) -> Agent:
	var a := Agent.new()
	a.racer = true
	a.car = CityCar.new()
	var st := Game.car_stats(body)
	st.accel = maxf(float(st.accel), 15.0 + level)
	st.grip = maxf(float(st.grip), 8.4)
	a.car.setup_city(st, map)
	a.car.frozen = false
	a.car.knock = false
	var v := CarVisual.new()
	add_child(v)
	v.call("setup_car", {"body": body, "paint": Color(0.012, 0.013, 0.016), "helmet": Color(0.05, 0.05, 0.06), "police": false}, false)
	v.set_headlights(true)
	a.vis = v
	agents.append(a)
	return a

## Somebody has reported the car: the police know where it is again.
func tip_off() -> void:
	if heat > 0 and phase == "cooldown":
		last_seen = player.pos
		_dist_t = 0.0
		for a in agents:
			a.searching = false

## Put an agent on a road somewhere between `lo` and `hi` metres from the player.
func _spawn(a: Agent, lo: float, hi: float) -> void:
	var around := _roads_near(hi)
	if around.is_empty():
		return
	for tries in 60:
		var e: int = around[rng.randi() % around.size()]
		if map.ekind[e] in ["bridge", "tunnel"] or map.edge_len(e) < (40.0 if not map.country else 30.0):
			continue
		var t := rng.randf_range(0.2, 0.8)
		var pa := map.nodes[map.ea[e]]
		var pb := map.nodes[map.eb[e]]
		var p := pa.lerp(pb, t)
		var d := Vector2(p.x - player.pos.x, p.z - player.pos.z).length()
		if d < lo or d > hi:
			continue
		# outside the city the police come up from behind: a wall of cars from the front is no chase
		if map.country and a.cop and heat > 0 and tries < 45 and (p - player.pos).dot(player.forward()) > -0.3 * d:
			continue
		var fwd_a := rng.randf() < 0.5
		if map.country and a.cop and heat > 0:
			fwd_a = (map.nodes[map.eb[e]] - map.nodes[map.ea[e]]).dot(player.pos - p) > 0.0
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
			if phase == "cooldown":
				var q := map.locate(last_seen.x, last_seen.y, last_seen.z, 30.0)
				_route_field(last_seen, int(q[0]))
			else:
				_route_field(player.pos, player.edge)
	for i in range(agents.size() - 1, -1, -1):
		var a := agents[i]
		if a.car.out:
			if a.parked:
				a.vis.queue_free()
				agents.remove_at(i)
				continue
			if a.out_until >= 0.0 and _time >= a.out_until:
				a.out_until = -1.0
				_spawn(a, 180.0, 320.0)
				if heat > 0 and a.cop:
					a.chasing = true
					a.searching = false
			continue
		if a.racer:
			pass
		elif a.parked:
			a.inp.throttle = 0.0
			a.inp.steer = 0.0
			a.inp.brake = 1.0
			a.inp.nitro = false
		else:
			_drive(a, dt)
		a.car.step(a.inp, dt)
		a.prev_xf = a.curr_xf
		a.curr_xf = _pose(a.car)
		if a.parked or a.racer:
			continue
		# far away and not chasing: reappear somewhere near the player
		var d := Vector2(a.car.pos.x - player.pos.x, a.car.pos.z - player.pos.z).length()
		if d > NEAR * 1.1 and not a.chasing:
			_spawn(a, 120.0, NEAR * 0.9)
		elif d > NEAR * 1.6:
			_spawn(a, 200.0, 320.0)
	_contacts()
	_chase(dt)
	_roadblocks(dt)
	_spike_check()

func _next_node(a: Agent) -> int:
	var opts := []
	for e: int in map.adj[a.node]:
		var o := map.eb[e] if map.ea[e] == a.node else map.ea[e]
		if o == a.prev and map.adj[a.node].size() > 1:
			continue
		opts.append(o)
	if opts.is_empty():
		return a.prev
	if a.chasing and not a.searching and not _dist.is_empty():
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
	if a.chasing and phase == "cooldown":
		# combing the area of the last sighting
		want_speed = 22.0 + 2.0 * heat
		if not a.searching and c.pos.distance_to(last_seen) < 45.0:
			a.searching = true
	elif a.chasing:
		want_speed = maxf(player.vel.length() * 1.08 + 4.0, 30.0) * (1.0 + 0.03 * heat)
		if near_player.length() < 70.0 and absf(player.pos.y - c.pos.y) < 4.0:
			aim = player.pos + player.vel * 0.35
			want_speed = player.vel.length() + 12.0
			if map.country and c.forward().dot(player.forward()) < -0.3 and player.vel.length() > 14.0:
				# meeting head on: pass alongside, then turn round behind
				var pf := player.forward()
				var pr := Vector3(-pf.z, 0, pf.x)
				aim = player.pos + pr * (4.2 if (c.pos - player.pos).dot(pr) >= 0.0 else -4.2)
				want_speed = 20.0
	# slow for the turn at the junction ahead
	var to_node := Vector2(target.x - c.pos.x, target.z - c.pos.z).length()
	if not a.chasing or near_player.length() > 70.0 or phase == "cooldown":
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
		elif not a.racer and rel > 8.0 and heat == 0 and _cop_near(player.pos, 70.0):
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
	if not triggers:
		return
	heat = 1
	heat_xp = 0.0
	bust = 0.0
	escape = 0.0
	chase_score = 0
	_dist_t = 0.0
	phase = "pursuit"
	last_seen = player.pos
	lost_t = 0.0
	pursuit_t = 0.0
	takedowns = 0
	blocks_passed = 0
	spikes_hit = 0
	_bounty_acc = 0.0
	_block_t = _time + 12.0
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
		player.hp = maxf(0.05, player.hp - (1.0 - player.armor) * d * 0.32 * [1.0, 0.56, 0.38, 0.2, 0.14][heat - 1] * (1.6 if a.heavy else 1.0) * ((0.5 if heat <= 2 else 0.75) if map.country else 1.0))
	# a police car takes 3-4 hard hits (a heavy unit 5-6), wearing down with each one;
	# one bump is one hit, however many frames the cars stay in contact
	if _time < float(_dmg_cd.get(a, -1.0)) or rel < 4.0:
		return
	_dmg_cd[a] = _time + 0.45
	var hit := 0.06 if rel < HARD_HIT else lerpf(0.26, 0.36, clampf((rel - HARD_HIT) / 16.0, 0.0, 1.0))
	if player.nitro_level >= 1:
		hit *= 2.0
	if a.heavy:
		hit *= 0.62
	if a.parked:
		hit *= 1.3
	a.car.hp = maxf(0.0, a.car.hp - hit)
	if a.car.hp <= 0.001:
		_blow_up(a)
	elif rel >= HARD_HIT:
		ride.call("on_chase", "cop_hit", str(int(roundf(a.car.hp * 100.0))), a.car.pos)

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
	a.out_until = -1.0 if a.parked else _time + BACKUP_DELAY

func _siren(a: Agent, on: bool) -> void:
	if a.vis.has_method("set_siren"):
		a.vis.set_siren(on)
	if a.audio:
		a.audio.set_siren(on)

func _chase(dt: float) -> void:
	if heat == 0:
		return
	pursuit_t += dt
	# who can see the player
	hidden = _under_cover()
	var nearest := 1.0e9
	var seen := false
	for a in agents:
		if a.cop and not a.car.out and (a.chasing or a.parked):
			var d := a.car.pos.distance_to(player.pos)
			if a.chasing:
				nearest = minf(nearest, d)
			if d < SIGHT[heat - 1] * (0.55 if hidden else 1.0) and absf(a.car.pos.y - player.pos.y) < 9.0:
				seen = true
	heli_sees = heli != null and heli.active and not hidden
	if heli:
		heli.sees = heli_sees
	seen = seen or heli_sees
	if seen:
		last_seen = player.pos
		lost_t = 0.0
		if phase == "cooldown":
			phase = "pursuit"
			for a in agents:
				a.searching = false
			ride.call("on_chase", "spotted", "")
	else:
		lost_t += dt
		if phase == "pursuit" and lost_t > LOSE_AFTER:
			phase = "cooldown"
			_dist_t = 0.0
			ride.call("on_chase", "cooldown", "")
	if phase == "pursuit":
		heat_xp += dt / 45.0
		_bounty_acc += dt * 10.0 * heat
		if _bounty_acc >= 10.0:
			var add := int(_bounty_acc / 10.0) * 10
			chase_score += add
			_bounty_acc -= add
	var h := clampi(1 + int(heat_xp), 1, max_heat)
	if h > heat:
		heat = h
		ride.call("on_chase", "heat", str(heat))
		if heat >= 4 and heli and not heli.active:
			heli.arrive(player.pos)
			ride.call("on_chase", "heli", "")
	# backup: more patrol cars as the heat rises, heavy units from heat 4
	var cops := 0
	var heavies := 0
	for a in agents:
		if a.cop and not a.parked and (not a.car.out or a.out_until >= 0.0):
			cops += 1
			heavies += int(a.heavy)
	if phase == "pursuit" and cops < COPS_AT_HEAT[heat - 1] and _time >= _backup_t:
		_backup_t = _time + 3.0
		var heavy := heat >= 4 and heavies < heat - 2
		var a := _make(true, heavy)
		agents.append(a)
		_spawn(a, 200.0, 330.0)
		a.chasing = true
		_siren(a, true)
		ride.call("on_chase", "backup", "heavy" if heavy else "")
	# caught when boxed in
	var slow := player.vel.length() < 9.0
	if nearest < 10.0 and slow:
		bust = minf(1.0, bust + dt / (4.0 if map.country else 2.6))
	else:
		bust = maxf(0.0, bust - dt / 3.0)
	# out of sight the chase cools down, faster when hidden or far from the search area
	if phase == "cooldown":
		var k := 1.0
		if hidden:
			k = 2.0
		elif player.pos.distance_to(last_seen) > search_radius():
			k = 1.5
		escape = minf(1.0, escape + dt * k / COOL_TIME[heat - 1])
	else:
		escape = maxf(0.0, escape - dt / 3.0)
	if goal_ok.is_valid() and not goal_ok.call():
		escape = minf(escape, 0.9)
	if bust >= 1.0:
		_end("caught")
	elif escape >= 1.0:
		_end("escaped")

## How far the police comb around the last sighting.
func search_radius() -> float:
	return 150.0 + 30.0 * heat

## In a tunnel, under a bridge deck, or parked still in a narrow side street.
func _under_cover() -> bool:
	var e := player.edge
	if e >= 0:
		if map.ekind[e] == "tunnel":
			return true
		if map.ekind[e] in ["street", "alley"] and player.vel.length() < 4.0:
			return true
	var p := Vector2(player.pos.x, player.pos.z)
	for c: Array in _covers:
		var a2: Vector2 = c[0]
		var b2: Vector2 = c[1]
		var ab := b2 - a2
		var t := clampf((p - a2).dot(ab) / maxf(ab.length_squared(), 1.0), 0.0, 1.0)
		if p.distance_to(a2 + ab * t) < map.ehw[c[2]] + 2.0 and map.height_at(c[2], t) - player.pos.y > 4.5:
			return true
	return false

func _end(how: String) -> void:
	var bonus := 0
	if how == "escaped" or how == "done":
		bonus = 500 * heat
		banked += chase_score + bonus
	_last_summary = {"how": how, "bounty": chase_score + bonus, "heat": heat, "time": pursuit_t, "takedowns": takedowns,
		"blocks": blocks_passed, "spikes": spikes_hit}
	ride.call("on_chase", how, str(chase_score + bonus))
	heat = 0
	heat_xp = 0.0
	bust = 0.0
	escape = 0.0
	chase_score = 0
	phase = ""
	_dist = PackedFloat32Array()
	if heli:
		heli.leave()
	_clear_blocks()
	for a in agents:
		if a.cop:
			a.chasing = false
			a.searching = false
			_siren(a, false)
	# backup cars go home: keep the usual patrols only
	var kept := 0
	for i in range(agents.size() - 1, -1, -1):
		var a := agents[i]
		if a.cop:
			kept += 1
			if kept > PATROLS or a.heavy:
				a.vis.queue_free()
				agents.remove_at(i)
	player.hp = 1.0

func summary() -> Dictionary:
	return _last_summary

# ---------------------------------------------------------------- roadblocks and spike strips

func _roadblocks(dt: float) -> void:
	if heat < 2 or phase != "pursuit":
		return
	# passing a block: a bonus once the player is through it
	for b: Dictionary in _blocks:
		var rel := player.pos - (b.at as Vector3)
		var along := rel.dot(b.dir)
		if not b.passed and along > 3.0 and absf(rel.dot(b.right)) < float(b.hw) + 3.0 and absf(rel.y) < 5.0:
			b.passed = true
			blocks_passed += 1
			var pts := 500 * heat
			chase_score += pts
			ride.call("on_chase", "block_passed", str(pts))
	# old or left-behind blocks go away
	for i in range(_blocks.size() - 1, -1, -1):
		var b: Dictionary = _blocks[i]
		var along := (player.pos - (b.at as Vector3)).dot(b.dir)
		if _time - float(b.born) > 45.0 or along > 160.0 or player.pos.distance_to(b.at) > 420.0:
			_remove_block(i)
	if _time >= _block_t and _blocks.size() < 2:
		# no good road ahead right now: try again in a moment
		_block_t = _time + (BLOCK_EVERY[heat - 1] if _place_block() else 1.0)

## Find the road the player is heading down and block it 150-300 m ahead.
func _place_block() -> bool:
	var e := player.edge
	if e < 0 or player.vel.length() < 8.0:
		return false
	var v := Vector3(player.vel.x, 0, player.vel.z).normalized()
	var a_n := map.ea[e]
	var b_n := map.eb[e]
	var to_b := (map.nodes[b_n] - map.nodes[a_n])
	to_b.y = 0.0
	var prev := a_n if to_b.normalized().dot(v) > 0.0 else b_n
	var node := b_n if prev == a_n else a_n
	var dist := Vector2(map.nodes[node].x - player.pos.x, map.nodes[node].z - player.pos.z).length()
	var dir := v
	for k in 8:
		# keep going the straightest way
		var best := -1
		var best_dot := -2.0
		for f: int in map.adj[node]:
			var o := map.eb[f] if map.ea[f] == node else map.ea[f]
			if o == prev:
				continue
			var d := map.nodes[o] - map.nodes[node]
			d.y = 0.0
			var dd := d.normalized().dot(dir)
			if dd > best_dot:
				best_dot = dd
				best = o
		if best < 0 or best_dot < 0.3:
			return false
		var f_e := _edge_between(node, best)
		var seg := map.nodes[best] - map.nodes[node]
		seg.y = 0.0
		var L := seg.length()
		dir = seg / maxf(L, 0.01)
		if dist + L > 150.0 and map.ekind[f_e] in ["street", "avenue", "coast", "highway", "country"] and L > 54.0:
			var at_d := clampf(150.0 - dist, 24.0, maxf(L - 22.0, 25.0))
			_build_block(f_e, node, at_d, dir)
			return true
		dist += L
		prev = node
		node = best
		if dist > 300.0:
			return false
	return false

func _build_block(e: int, from_node: int, at_d: float, dir: Vector3) -> void:
	var hw: float = map.ehw[e]
	var right := Vector3(-dir.z, 0, dir.x)
	var L := map.edge_len(e)
	var t := at_d / L if map.ea[e] == from_node else 1.0 - at_d / L
	var at := map.nodes[from_node] + dir * at_d
	at.y = map.height_at(e, t)
	var gap := 6.2 if map.country else (4.2 if hw < 6.5 else 5.0)
	var side: int = [-1, 0, 1][rng.randi() % 3]
	# the cars fill the road but for one gap, on one side or in the middle
	var gap_x: float = side * (hw - gap * 0.5 - 0.3)
	var slots := []
	for part: Vector2 in [Vector2(-hw - 0.5, gap_x - gap * 0.5), Vector2(gap_x + gap * 0.5, hw + 0.5)]:
		var wdt := part.y - part.x
		if wdt < 2.0:
			continue
		var m := ceili(wdt / 4.4)
		for k in m:
			slots.append(part.x + wdt * (k + 0.5) / m)
	var b := {"at": at, "dir": dir, "right": right, "hw": hw, "born": _time, "passed": false, "gap": gap_x, "strips": []}
	var id := _blocks.size()
	for sx: float in slots:
		var a := _make(true, heat >= 4 and rng.randf() < 0.4)
		a.parked = true
		a.block_id = id
		var p := at + right * sx
		var yaw := atan2(-right.x, -right.z) + rng.randf_range(-0.35, 0.35)
		a.car.place_at(p, yaw)
		a.car.vel = Vector3.ZERO
		a.prev_xf = _pose(a.car)
		a.curr_xf = a.prev_xf
		a.vis.visible = true
		if a.vis.has_method("set_siren"):
			a.vis.set_siren(true)
		agents.append(a)
	if heat >= 3:
		# spike strips across the gap, a little before the cars
		for k in 2:
			var c: Vector3 = at - dir * 9.0 + right * (gap_x + (k - 0.5) * 3.1)
			b.strips.append({"at": c, "hit": false})
	_blocks.append(b)
	_refresh_strips()
	ride.call("on_chase", "block", "spikes" if heat >= 3 else "")

func _remove_block(i: int) -> void:
	var b: Dictionary = _blocks[i]
	for a in agents:
		if a.parked and a.block_id == i:
			a.car.out = true
	for a in agents:
		if a.parked and a.block_id > i:
			a.block_id -= 1
	_blocks.remove_at(i)
	_refresh_strips()

func _clear_blocks() -> void:
	for i in range(_blocks.size() - 1, -1, -1):
		_remove_block(i)

func _refresh_strips() -> void:
	if _props == null:
		return
	var xfs := []
	for b: Dictionary in _blocks:
		var dir: Vector3 = b.dir
		var basis := Basis.looking_at(-dir, Vector3.UP)
		for st: Dictionary in b.strips:
			xfs.append(Transform3D(basis, st.at as Vector3))
	_props.call("place_xf", "strip", xfs)

func _spike_check() -> void:
	if _blocks.is_empty():
		return
	for b: Dictionary in _blocks:
		var dir: Vector3 = b.dir
		var right: Vector3 = b.right
		for st: Dictionary in b.strips:
			var rel := player.pos - (st.at as Vector3)
			if absf(rel.dot(dir)) < 1.2 and absf(rel.dot(right)) < 1.8 and absf(rel.y) < 2.0:
				if player.tire_t <= 0.0:
					player.tire_t = 6.0
					spikes_hit += 1
					ride.call("on_chase", "spiked", "")

## Distance from every junction to the player, along the roads (binary-heap Dijkstra).
func _route_field(target: Vector3, e: int) -> void:
	var n := map.nodes.size()
	_dist.resize(n)
	_dist.fill(1.0e9)
	var heap: Array = []
	if e < 0:
		return
	var pa := map.nodes[map.ea[e]]
	var pb := map.nodes[map.eb[e]]
	_dist[map.ea[e]] = target.distance_to(pa)
	_dist[map.eb[e]] = target.distance_to(pb)
	_push(heap, [_dist[map.ea[e]], map.ea[e]])
	_push(heap, [_dist[map.eb[e]], map.eb[e]])
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var u: int = top[1]
		if top[0] > _dist[u] + 0.01:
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
	if heli:
		heli.follow(player.pos, player.vel, dt)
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
		if a.cop or a.racer:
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
		if a.racer:
			out.append([a.car.pos, Color(1.0, 0.75, 0.1), true])
		elif a.cop:
			out.append([a.car.pos, (Color(1, 0.15, 0.1) if blink else Color(0.2, 0.4, 1.0)) if a.chasing or a.parked else Color(0.3, 0.5, 1.0), true])
		else:
			out.append([a.car.pos, Color(0.75, 0.78, 0.85), false])
	return out

## The area the police comb while the chase cools down: [centre, radius], or [] when none.
func search_circle() -> Array:
	if phase != "cooldown":
		return []
	return [last_seen, search_radius()]

func heli_pos() -> Variant:
	if heli and heli.visible and heli.active:
		return heli.global_position
	return null
