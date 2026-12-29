class_name RaceCore
extends RefCounted
## The rules and simulation of one race, without nodes. The phone and the server run exactly this code.

const TICK := 1.0 / 60.0
const STRIP_LIFE := 14.0
const STRIP_HALF := 2.6
const NEAR_COP := 70.0
const ELIM_FIRST := 38.0
const ELIM_EVERY := 18.0

var track: TrackData
var cars: Array[CarSim] = []
var inputs: Array[CarInput] = []
var laps := 2
var mode := "klasik"          # klasik | eleme | zaman | drift | hiz | serbest | kacak | polis
var skills := false
# traffic: position is a pure function of time; hit cars are gone for a while
var traffic: Array = []       # [{s0, v, lat, type}]
var traffic_hit := {}         # index -> time of the crash
var strips: Array = []        # [[s, lat, owner, laid at]]
var blocks: Array = []        # police road blocks [[s, lat]]
var cams: Array = []          # speed cameras [{s, speed}] for the player
# chase
var hero := 0                 # the human's car in single player
var heat := 1
var time_left := -1.0
var bust := 0.0
var escape := 0.0
var verdict := ""             # "" running, "kactin", "yakalandin", "tamam", "sure"
var ev_flash := -1            # this tick: camera index
var ev_caught := -1           # this tick: car index
var ev_blocks := false        # the road blocks changed
# pursuit (kacak): heat climbs while the chase goes on, more patrol cars join, wrecked ones blow up
const COPS_AT_HEAT := [2, 3, 4, 5, 6]
const BACKUP_DELAY := 6.0     # seconds before a blown-up patrol car is replaced
var start_heat := 1
var heat_xp := 0.0
var takedowns := 0
var origin := 0.0             # big maps start anywhere: where the drive begins
var ev_booms: Array = []      # this tick: positions of patrol cars that blew up
var chase_score := 0          # kaçak: points for ramming patrol cars and blowing them up
var ev_points: Array = []     # this tick: points the runner just earned
var _hit_cd := {}             # patrol car -> time its next ram can score
var ev_heat := false          # this tick: the heat level went up
var ev_backup := false        # this tick: a fresh patrol car joined
var _back_at := {}            # car index -> earliest time it can come back
var _next_backup := 0.0
var _block_t := 14.0
var _last_ds := {}
var tick := 0
var time := 0.0
var running := false
var finish := PackedFloat32Array()     # race time, -1 = still racing
var best_lap := PackedFloat32Array()
var lap_start := PackedFloat32Array()
var laps_done := PackedInt32Array()
var out_time := PackedFloat32Array()   # elimination time, -1 = still in
var crossings: Array = []              # this tick: [car index, laps completed]
const SAFE_START := 9.0      # no knockdowns while the grid is still packed
var knock := true
var knocked_out := -1                  # this tick: index of an eliminated car

func setup(t: TrackData, count: int, opts: Dictionary, stats: Array) -> void:
	track = t
	laps = clampi(opts.get("laps", t.laps), 1, 5)
	mode = opts.get("mode", "klasik")
	knock = opts.get("knock", true)
	skills = opts.get("skills", false)
	heat = clampi(opts.get("heat", 1), 1, 5)
	start_heat = heat
	origin = float(opts.get("start_s", 0.0))
	time_left = float(opts.get("seconds", -1.0)) if mode in ["kacak", "polis"] else -1.0
	for i in count:
		var c := CarSim.new()
		c.setup(stats[i], t)
		c.grip_mul = {"yagmur": 0.72, "kar": 0.62, "sis": 0.95, "firtina": 0.85}.get(opts.get("weather", "acik"), 1.0)
		if t.open_world:
			c.place(t.wrap_s(origin - i * 8.0), -3.2 if i % 2 == 0 else 3.2)
			c.progress = -i * 8.0
		else:
			c.place(t.length - 9.0 - i * 8.0, -3.2 if i % 2 == 0 else 3.2)
		cars.append(c)
		inputs.append(CarInput.new())
		finish.append(-1.0)
		best_lap.append(-1.0)
		lap_start.append(0.0)
		laps_done.append(0)
		out_time.append(-1.0)
	if opts.get("traffic", false):
		_make_traffic()
	if mode == "hiz":
		_make_cams()

## Skill per car, "" = none.
func set_ability(i: int, id: String) -> void:
	if skills and Game.ABILITIES.has(id):
		cars[i].ability = id
		cars[i].ab_max = Game.ABILITIES[id].cd
		cars[i].ab_cd = 5.0

func go() -> void:
	running = true
	for c in cars:
		c.frozen = false

func step() -> void:
	crossings.clear()
	knocked_out = -1
	ev_flash = -1
	ev_caught = -1
	ev_blocks = false
	ev_booms.clear()
	ev_points.clear()
	ev_heat = false
	ev_backup = false
	for c in cars:
		c.draft = false
		c.knock = knock and time > SAFE_START
		if c.vel.length() > 35.0:
			for o in cars:
				var g := o.progress - c.progress
				if o != c and not o.out and g > 4.0 and g < 26.0 and absf(o.lateral - c.lateral) < 1.7:
					c.draft = true
	for i in cars.size():
		if not cars[i].out:
			cars[i].step(inputs[i], TICK)
		else:
			cars[i].clear_events()
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			CarSim.collide(cars[i], cars[j])
			if CarSim.contact > 0.0 and chase():
				ram(cars[i], cars[j], CarSim.contact)
	_world(TICK)
	tick += 1
	if running:
		time += TICK
		_rules()
		if chase():
			_chase(TICK)

func _rules() -> void:
	for i in cars.size():
		if finish[i] >= 0.0 or cars[i].out:
			continue
		var c := cars[i]
		var done := int(floorf(c.progress / track.length))
		if done > laps_done[i]:
			laps_done[i] = done
			var over := c.progress - done * track.length
			var at := time - clampf(over / maxf(c.vel.length(), 1.0), 0.0, TICK)
			var lt := at - lap_start[i]
			lap_start[i] = at
			if best_lap[i] < 0.0 or lt < best_lap[i]:
				best_lap[i] = lt
			crossings.append([i, done])
			if not mode in ["eleme", "serbest", "kacak", "polis"] and done >= laps:
				finish[i] = at
	if mode == "eleme" and cars.size() > 1:
		var alive := active()
		if alive.size() > 1 and time >= next_elimination():
			var last: int = alive[0]
			for i in alive:
				if cars[i].progress < cars[last].progress:
					last = i
			cars[last].out = true
			out_time[last] = time
			knocked_out = last
			alive.erase(last)
			if alive.size() == 1:
				finish[alive[0]] = time

# ---------------------------------------------------------------- traffic, strips, skills

func _make_traffic() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash(track.id)
	var n := int(track.length / 170.0)
	for i in n:
		var against := i % 3 == 2
		var s0 := 190.0 + (track.length - 330.0) * (i + r.randf_range(0.1, 0.9)) / n
		var type := [0, 1, 1, 2, 0, 3, 1, 4, 0, 5][r.randi() % 10] as int
		if track.one_way:
			var kind := [3, 1, 0, 3, 2, 1, 4, 1, 3, 0, 5, 1][r.randi() % 12] as int
			traffic.append({"s0": s0, "v": r.randf_range(18.0, 27.0), "lat": TrackReal.LANE_LAT[3 if kind >= 4 else r.randi() % 4], "type": kind})
			continue
		traffic.append({"s0": s0, "v": -r.randf_range(15.0, 20.0) if against else r.randf_range(19.0, 26.0),
			"lat": -0.56 if against else (0.56 if i % 2 == 0 else 0.12), "type": type})

## [s, lateral, direction] of a traffic car at the current time.
func traffic_at(i: int) -> Array:
	var q: Dictionary = traffic[i]
	var s: float = track.wrap_s(q.s0 + q.v * time)
	var lat: float = q.lat * track.half_width(s)
	for r in track.ramps:
		var d := absf(wrapf(s - r.s - 7.0, -track.length * 0.5, track.length * 0.5))
		if d < 60.0 and absf(lat - r.lat) < 4.0:
			lat = lerpf(-signf(r.lat) * track.half_width(s) * 0.45, lat, smoothstep(26.0, 60.0, d))
	return [s, lat, signf(q.v)]

func traffic_gone(i: int) -> bool:
	return traffic_hit.has(i) and time - traffic_hit[i] < 14.0

## For AI drivers: [[distance, lateral, speed]] of things to go round, nearest first.
func obstacles_ahead(c: CarSim, reach: float) -> Array:
	var out := []
	for i in traffic.size():
		var q: Dictionary = traffic[i]
		var d := wrapf(q.s0 + q.v * time - c.s, -track.length * 0.5, track.length * 0.5)
		if d > 0.0 and d < reach and not traffic_gone(i):
			out.append([d, traffic_at(i)[1], q.v])
	for b in blocks:
		var d := wrapf(b[0] - c.s, -track.length * 0.5, track.length * 0.5)
		if d > 0.0 and d < reach and not c.is_cop:
			out.append([d, b[1], 0.0])
	if out.size() > 1:
		out.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	return out

func _world(dt: float) -> void:
	for i in cars.size():
		var c := cars[i]
		if c.out or c.frozen:
			continue
		if c.ev_ability == "sok":
			_shock(i)
		elif c.ev_ability == "civi":
			strips.append([track.wrap_s(c.s - 7.0), c.lateral, i, time])
		if c.wreck_t > 0.0 or c.ghost_t > 0.0:
			continue
		var fresh := {}
		for k in traffic.size():
			var q: Dictionary = traffic[k]
			var d := wrapf(q.s0 + q.v * time - c.s, -track.length * 0.5, track.length * 0.5)
			if absf(d) > 16.0 or traffic_gone(k):
				continue
			var lat: float = traffic_at(k)[1]
			var key := i * 100 + k
			var hl: float = [2.0, 2.3, 2.45, 2.3, 3.4, 4.3][q.type]
			var hw := 1.25 if q.type >= 4 else 0.95
			var gap := absf(lat - c.lateral)
			if absf(d) < hl + 2.2 and gap < hw + 0.95 and not c.airborne:
				_hit_traffic(c, k, q, gap)
				continue
			var was: float = _last_ds.get(key, 99.0)
			if was > 0.0 and was < 16.0 and d <= 0.0 and gap < hw + 2.3 and c.vel.length() - q.v * signf(c.speed()) > 20.0:
				c.ev_near = true
				c.nitro = minf(CarSim.NITRO_MAX, c.nitro + 6.0)
			_last_ds[key] = d
		if not c.is_cop:
			for b in blocks:
				var d := wrapf(b[0] - c.s, -track.length * 0.5, track.length * 0.5)
				if absf(d) < 3.0 and absf(b[1] - c.lateral) < 2.6 and not c.airborne:
					_crash(c, c.vel.length(), 0.22)
					blocks.erase(b)
					ev_blocks = true
					break
		for st in strips:
			if st[2] != i and time - st[3] > 0.4:
				var d := wrapf(st[0] - c.s, -track.length * 0.5, track.length * 0.5)
				if absf(d) < 1.6 and absf(st[1] - c.lateral) < STRIP_HALF + 0.9 and not c.airborne:
					if c.shield_t <= 0.0:
						c.tire_t = 3.2
						c.ev_spiked = true
						c.nitro_level = 0
						if chase():
							c.hp = maxf(0.0, c.hp - 0.12 * (1.0 - c.armor))
					strips.erase(st)
					break
	while not strips.is_empty() and time - strips[0][3] > STRIP_LIFE:
		strips.pop_front()
	if running and mode == "hiz":
		_cameras()

func chase() -> bool:
	return mode == "kacak" or mode == "polis"

func _hit_traffic(c: CarSim, k: int, q: Dictionary, gap: float) -> void:
	traffic_hit[k] = time
	var rel := absf(c.vel.length() - q.v)
	if gap > 1.45:
		rel *= 0.45               # only a side swipe
	_crash(c, rel, 0.07)

func _crash(c: CarSim, rel: float, dmg: float) -> void:
	c.ev_traffic = true
	c.ev_hit = maxf(c.ev_hit, rel * 0.6)
	c.chain = 0.0
	if chase():
		c.hp = maxf(0.0, c.hp - dmg * clampf(rel / 40.0, 0.3, 1.4) * (1.0 - c.armor))
	if c.shield_t > 0.0 or c.nitro_level >= 2:
		c.vel *= 0.93
	elif rel > 46.0:
		c.wreck(Vector3.ZERO)
	else:
		c.vel *= clampf(1.0 - rel * 0.011, 0.45, 0.95)

func _shock(from: int) -> void:
	var me := cars[from]
	var best := -1
	var bd := 85.0
	for i in cars.size():
		var o := cars[i]
		if i == from or o.out or (chase() and o.is_cop == me.is_cop):
			continue
		var g := wrapf(o.s - me.s, -track.length * 0.5, track.length * 0.5)
		if me.is_cop == false and chase():
			g = absf(g)           # the fugitive's shock works in all directions
		if g > 0.0 and g < bd:
			bd = g
			best = i
	if best >= 0 and cars[best].shield_t <= 0.0:
		cars[best].emp_t = 2.5

# ---------------------------------------------------------------- speed cameras

func _make_cams() -> void:
	# the five fastest places of the lap, well apart
	var pts := []
	var n := track.count
	for i in range(0, n, 10):
		var k := 0.0
		for j in range(-55, 6, 5):
			k = maxf(k, absf(track.curv[posmod(i + j, n)]))
		pts.append([k, i * track.step_len()])
	pts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for p in pts:
		var ok: bool = p[1] > 160.0 and p[1] < track.length - 40.0
		for c in cams:
			if absf(c.s - p[1]) < track.length * 0.11:
				ok = false
		if ok:
			cams.append({"s": p[1], "speed": -1.0})
		if cams.size() == 5:
			break
	cams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.s < b.s)

func _cameras() -> void:
	var c := cars[hero]
	for i in cams.size():
		if cams[i].speed < 0.0 and c.progress >= cams[i].s and c.progress < cams[i].s + 40.0:
			cams[i].speed = c.kmh()
			ev_flash = i

func cam_score() -> float:
	var t := 0.0
	for c in cams:
		t += maxf(c.speed, 0.0)
	return t

# ---------------------------------------------------------------- police chase (single player)

func setup_chase(player_index: int) -> void:
	hero = player_index
	var i := 0
	for k in cars.size():
		var c := cars[k]
		c.is_cop = (k != hero) if mode == "kacak" else (k == hero)
		var at := 0.0
		if mode == "kacak":
			# the fugitive leads, the patrol cars are close behind
			at = 60.0 if k == hero else 22.0 - mini(i, 3) * 9.0
		else:
			at = 20.0 if k == hero else 85.0 + i * 16.0
		c.place(track.wrap_s(origin + at), 0.0 if k == hero else (-2.8 if i % 2 == 0 else 2.8))
		c.progress = at
		if mode == "kacak" and k != hero and i >= COPS_AT_HEAT[heat - 1]:
			_park(k)
		if k != hero:
			i += 1
	knock = false     # chases use damage instead

func _chase(dt: float) -> void:
	if verdict != "":
		return
	time_left -= dt
	var h := cars[hero]
	if mode == "kacak":
		var near := INF
		var active := 0
		for i in cars.size():
			var c := cars[i]
			if i == hero or c.out:
				continue
			if c.hp <= 0.0:
				_blow_up(i, h)
				continue
			active += 1
			var g := h.progress - c.progress
			near = minf(near, absf(g))
			# fresh patrol car: one that fell far behind joins again, out of sight
			if g > 260.0 or g < -170.0:
				_rejoin(c, h)
		_pursuit(dt, h, near, active)
		if near > NEAR_COP:
			escape = minf(1.0, escape + dt / 11.0)
			h.hp = minf(1.0, h.hp + dt * 0.012)     # a quiet moment
		else:
			escape = maxf(0.0, escape - dt / 14.0)
		if h.vel.length() < 7.0 and near < 14.0 and h.wreck_t <= 0.0:
			bust = minf(1.0, bust + dt / 2.6)
		else:
			bust = maxf(0.0, bust - dt / 3.5)
		if heat >= 3:
			_block_t -= dt
			if _block_t <= 0.0:
				_block_t = 26.0 - heat * 2.5
				_road_block(h)
		if bust >= 1.0 or h.hp <= 0.0:
			verdict = "yakalandin"
		elif escape >= 1.0 or time_left <= 0.0:
			verdict = "kactin"
	else:
		var open := 0
		for i in cars.size():
			var c := cars[i]
			if i == hero or c.out:
				continue
			if c.hp <= 0.0:
				c.out = true
				out_time[i] = time
				ev_caught = i
			else:
				open += 1
		if h.hp <= 0.0:
			h.hp = 0.5
			h.wreck(Vector3.ZERO)
		if open == 0:
			verdict = "tamam"
		elif time_left <= 0.0:
			verdict = "sure"
	if verdict != "":
		finish[hero] = time

## Heat rises the longer they keep up with you and with every patrol car you destroy;
## each heat level calls more patrol cars, up to six.
func _pursuit(dt: float, h: CarSim, near: float, active: int) -> void:
	if near < NEAR_COP * 2.0:
		heat_xp += dt / 38.0
	var nh := clampi(start_heat + int(heat_xp), 1, 5)
	if nh > heat:
		heat = nh
		ev_heat = true
		_next_backup = minf(_next_backup, time)
	if active >= COPS_AT_HEAT[heat - 1] or time < _next_backup:
		return
	for i in cars.size():
		if i != hero and cars[i].out and time >= float(_back_at.get(i, 0.0)):
			cars[i].out = false
			_rejoin(cars[i], h)
			_next_backup = time + 2.5
			ev_backup = true
			return

## A destroyed patrol car explodes and leaves the chase; another one is sent later.
func _blow_up(i: int, h: CarSim) -> void:
	var c := cars[i]
	ev_booms.append(c.pos)
	takedowns += 1
	var bonus := 1000 * heat
	chase_score += bonus
	ev_points.append(bonus)
	heat_xp += 0.3
	h.nitro = minf(CarSim.NITRO_MAX, h.nitro + 25.0)
	_park(i)
	_back_at[i] = time + BACKUP_DELAY

func _park(i: int) -> void:
	var c := cars[i]
	c.out = true
	c.hp = 0.0
	c.vel = Vector3.ZERO
	c.wreck_t = 0.0
	_back_at[i] = time

func _rejoin(c: CarSim, h: CarSim) -> void:
	var p := h.progress - 135.0
	c.place(track.wrap_s(p), -2.5 if c.lateral > 0.0 else 2.5)
	c.progress = p
	c.vel = c.forward() * maxf(h.vel.length() * 1.04, 30.0)
	c.hp = 1.0
	c.ghost_t = 0.6
	c.wreck_t = 0.0

func _road_block(h: CarSim) -> void:
	var at := track.wrap_s(h.s + 330.0)
	if track.zone_at(at) == "tunnel":
		return
	for r in track.ramps:
		if absf(wrapf(at - r.s, -track.length * 0.5, track.length * 0.5)) < 90.0:
			return
	blocks.clear()
	var hw := track.half_width(at)
	var hole := (randi() % 3) - 1          # one gap is always open
	for k in [-1, 0, 1]:
		if k != hole:
			blocks.append([at, k * hw * 0.62])
	ev_blocks = true

## Ramming damage in chases. rel = closing speed.
func ram(a: CarSim, b: CarSim, rel: float) -> void:
	if a.is_cop == b.is_cop or rel < 2.0:
		return
	var cop := a if a.is_cop else b
	var run := b if a.is_cop else a
	var d := clampf(rel * 0.013, 0.03, 0.22)
	if run.shield_t <= 0.0:
		run.hp = maxf(0.0, run.hp - (1.0 - run.armor) * d * (1.5 if cop.nitro_level > 0 else 1.0) * (0.32 * [1.0, 0.56, 0.38, 0.2, 0.14][heat - 1] if mode == "kacak" else 0.9 + 0.14 * (cars.size() - 2)))
	if mode == "kacak" and run == cars[hero] and rel >= 4.0 and time >= float(_hit_cd.get(cop, -1.0)):
		# every hard ram on a patrol car scores, more the faster and the hotter the chase
		_hit_cd[cop] = time + 0.7
		var pts := int(roundf(clampf(rel, 4.0, 40.0) * 5.0 * heat / 10.0) * 10.0)
		chase_score += pts
		ev_points.append(pts)
	if cop.shield_t <= 0.0:
		cop.hp = maxf(0.0, cop.hp - d * (1.6 if run.nitro_level >= 2 else 0.6) * (1.0 if mode == "kacak" else 0.35))
		if mode == "kacak" and cop.hp <= 0.0:
			run.ev_knock = true

func active() -> Array:
	var a := []
	for i in cars.size():
		if not cars[i].out:
			a.append(i)
	return a

func next_elimination() -> float:
	return ELIM_FIRST + ELIM_EVERY * (cars.size() - active().size())

func car_done(i: int) -> bool:
	if chase():
		return verdict != ""
	return finish[i] >= 0.0 or cars[i].out

func all_done() -> bool:
	for i in cars.size():
		if not car_done(i):
			return false
	return true

func rank() -> Array:
	var ids := range(cars.size())
	ids.sort_custom(func(a: int, b: int) -> bool:
		if cars[a].out != cars[b].out:
			return not cars[a].out
		if cars[a].out:
			return out_time[a] > out_time[b]
		if (finish[a] >= 0.0) != (finish[b] >= 0.0):
			return finish[a] >= 0.0
		if finish[a] >= 0.0:
			return finish[a] < finish[b]
		return cars[a].progress > cars[b].progress)
	return ids

func write_state(b: StreamPeerBuffer) -> void:
	b.put_u32(tick)
	b.put_float(time)
	b.put_u8(1 if running else 0)
	b.put_u8(strips.size())
	for st in strips:
		b.put_float(st[0])
		b.put_half(st[1])
		b.put_u8(st[2])
		b.put_float(st[3])
	var hits := []
	for k in traffic_hit:
		if time - traffic_hit[k] < 14.0:
			hits.append(k)
	b.put_u8(hits.size())
	for k in hits:
		b.put_u8(k)
		b.put_float(traffic_hit[k])
	for i in cars.size():
		b.put_u32(inputs[i].pack())
		cars[i].write_state(b)
		b.put_float(finish[i])
		b.put_float(best_lap[i])
		b.put_float(lap_start[i])
		b.put_float(out_time[i])
		b.put_u8(laps_done[i])

func read_state(b: StreamPeerBuffer) -> void:
	tick = b.get_u32()
	time = b.get_float()
	running = b.get_u8() == 1
	strips.clear()
	for i in b.get_u8():
		strips.append([b.get_float(), b.get_half(), b.get_u8(), b.get_float()])
	traffic_hit.clear()
	for i in b.get_u8():
		var k := b.get_u8()
		traffic_hit[k] = b.get_float()
	for i in cars.size():
		inputs[i].unpack(b.get_u32())
		cars[i].read_state(b)
		finish[i] = b.get_float()
		best_lap[i] = b.get_float()
		lap_start[i] = b.get_float()
		out_time[i] = b.get_float()
		laps_done[i] = b.get_u8()
