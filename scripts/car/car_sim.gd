class_name CarSim
extends RefCounted
## Deterministic arcade car simulation at a fixed tick. No nodes and no physics engine,
## so exactly the same code will run on the authoritative multiplayer server.

const HALF_W := 1.0
const HALF_L := 2.3
const G := 22.0
const NITRO_MAX := 100.0

# Nitro is started with a tap. A second tap inside a window upgrades it.
const NITRO_PERFECT := Vector2(0.62, 1.00)  # seconds after the first tap -> level 2 "TAM NİTRO"
const NITRO_STORM := 0.38                   # second tap earlier than this with a tank that was full -> level 3 "FIRTINA"
const NITRO_BOOST := [1.0, 1.20, 1.27, 1.36]
const NITRO_PULL := [1.0, 1.8, 2.1, 3.0]
const NITRO_BURN := [0.0, 24.0, 18.0, 48.0]
const SPIN_TIME := 0.8      # flat spin (double brake tap)
const WRECK_TIME := 1.5
const GHOST_TIME := 1.6

# tuning, from car stats
var vmax := 86.0        # m/s (~310 km/h)
var accel := 19.0
var grip := 7.5
var handling := 1.0
var nitro_eff := 1.0
var grip_mul := 1.0         # below 1 on a wet road
var knock := true           # powerful contacts wreck the other car

var track: TrackData

# state
var pos := Vector3.ZERO     # wheel contact point centre
var yaw := 0.0
var vel := Vector3.ZERO     # horizontal velocity
var vy := 0.0
var steer := 0.0            # smoothed steering
var nitro := 40.0
var nitro_on := false
var nitro_level := 0        # 0 off, 1 normal, 2 perfect, 3 storm
var nitro_t := 0.0          # seconds since the first tap
var nitro_full := false     # the tank was full at the first tap
var nitro_locked := false   # the second tap has been used
var spin_t := 0.0           # > 0 while doing a flat spin
var wreck_t := 0.0          # > 0 while wrecked, controls are dead
var ghost_t := 0.0          # > 0 no car contacts
var roll_dir := 0           # barrel roll in progress
var roll_len := 0.0         # expected air time of the roll
var out := false            # eliminated or caught
# skills, damage, police
var ability := ""           # "" = none in this race
var ab_cd := 0.0            # seconds until it can be used again
var ab_max := 20.0
var emp_t := 0.0            # nitro and power cut
var shield_t := 0.0
var tire_t := 0.0           # punctured by a spike strip
var hp := 1.0
var is_cop := false
var brake_mul := 1.0          # brake upgrade
var armor := 0.0             # body upgrade: share of chase damage it shrugs off
# style points
var drift_score := 0.0      # banked
var chain := 0.0            # current drift, lost when hitting a wall
var combo := 1.0
var drifting := false
var drift_dir := 0.0
var drift_time := 0.0
var airborne := false
var air_time := 0.0
var gear := 1
var rpm := 0.0              # 0..1
var idx := -1               # track index hint
var s := 0.0                # distance along the lap
var lateral := 0.0
var progress := 0.0         # total distance including laps, can go negative before the line
var wrong_way := false
var draft := false          # set by the race manager
var frozen := true

# one-tick events, cleared at the start of every step
var ev_hit := 0.0           # impact speed on a wall or car
var ev_hit_side := 0.0
var ev_land := 0.0
var ev_shift := false
var ev_nitro_start := false
var ev_nitro_up := 0        # 2 perfect, 3 storm, -1 missed
var ev_bottle := false
var ev_trick := 0           # 1 barrel roll landed, 2 flat spin done
var ev_wreck := false       # this car got wrecked
var ev_knock := false       # this car wrecked somebody

var ev_ability := ""
var ev_near := false        # squeezed past traffic
var ev_traffic := false     # hit traffic or a road block
var ev_spiked := false
var ev_bank := 0.0          # drift points banked

var _skill_prev := false
var _stuck := 0.0
var _nitro_prev := false
var _brake_prev := false
var _brake_t := 9.0

func setup(stats: Dictionary, trk: TrackData) -> void:
	track = trk
	vmax = stats.top_kmh / 3.6
	accel = stats.accel
	grip = stats.grip
	handling = stats.handling
	nitro_eff = stats.nitro
	brake_mul = float(stats.get("brake", 1.0))
	armor = clampf(float(stats.get("armor", 0.0)), 0.0, 0.6)

func place(at_s: float, lat: float) -> void:
	var f := track.frame(at_s, lat)
	pos = f.origin
	yaw = atan2(f.basis.z.x, f.basis.z.z)
	vel = Vector3.ZERO
	vy = 0.0
	idx = track.nearest(pos, -1)
	s = track.wrap_s(at_s)
	lateral = lat
	progress = at_s if at_s <= track.length * 0.5 else at_s - track.length

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

func speed() -> float:
	return vel.dot(forward())

func kmh() -> float:
	return vel.length() * 3.6

func clear_events() -> void:
	ev_hit = 0.0
	ev_hit_side = 0.0
	ev_land = 0.0
	ev_shift = false
	ev_nitro_start = false
	ev_nitro_up = 0
	ev_bottle = false
	ev_trick = 0
	ev_wreck = false
	ev_knock = false
	ev_ability = ""
	ev_near = false
	ev_traffic = false
	ev_spiked = false
	ev_bank = 0.0

func step(inp: CarInput, dt: float) -> void:
	clear_events()
	var throttle := clampf(inp.throttle, 0.0, 1.0)
	var brake := clampf(inp.brake, 0.0, 1.0)
	var target_steer := clampf(inp.steer, -1.0, 1.0)
	if wreck_t > 0.0:
		wreck_t -= dt
		throttle = 0.0
		brake = 0.0
		target_steer = 0.0
		vel *= exp(-1.6 * dt)
		if wreck_t <= 0.0:
			wreck_t = 0.0
			respawn()
			vel = forward() * 26.0
			ghost_t = GHOST_TIME
	elif inp.reset and not frozen and ghost_t <= 0.0:
		respawn()
		ghost_t = GHOST_TIME
	ghost_t = maxf(0.0, ghost_t - dt)
	emp_t = maxf(0.0, emp_t - dt)
	shield_t = maxf(0.0, shield_t - dt)
	tire_t = maxf(0.0, tire_t - dt)
	ab_cd = maxf(0.0, ab_cd - dt)
	var use := inp.skill and not _skill_prev
	_skill_prev = inp.skill
	if use and ability != "" and ab_cd <= 0.0 and wreck_t <= 0.0 and emp_t <= 0.0 and not frozen:
		ev_ability = ability
		ab_cd = ab_max
		match ability:
			"kalkan":
				shield_t = 5.0
			"turbo":
				nitro = NITRO_MAX
				nitro_level = 3
				nitro_t = 0.0
				nitro_locked = true
				ev_nitro_start = true
				ev_nitro_up = 3
	if emp_t > 0.0:
		throttle *= 0.45
		nitro_level = 0
	steer = move_toward(steer, target_steer, dt * (5.0 if absf(target_steer) > absf(steer) else 8.0))
	var fwd := forward()
	var side := Vector3(-fwd.z, 0.0, fwd.x)  # right
	var vf := vel.dot(fwd)
	var vs := vel.dot(side)
	if frozen:
		rpm = move_toward(rpm, 0.12 + throttle * (0.75 + 0.08 * sin(Time.get_ticks_msec() * 0.03)), dt * 3.0)
		return

	# nitro: rising edges only
	var tap := inp.nitro and not _nitro_prev and wreck_t <= 0.0 and emp_t <= 0.0
	_nitro_prev = inp.nitro
	if nitro_level > 0:
		nitro_t += dt
		if tap and not nitro_locked:
			nitro_locked = true
			if nitro_full and nitro_t <= NITRO_STORM:
				nitro_level = 3
				ev_nitro_up = 3
			elif nitro_t >= NITRO_PERFECT.x and nitro_t <= NITRO_PERFECT.y:
				nitro_level = 2
				ev_nitro_up = 2
			else:
				ev_nitro_up = -1
		if nitro <= 0.0 or (brake > 0.3 and nitro_t > 0.15) or wreck_t > 0.0:
			nitro_level = 0
	elif tap and nitro >= 10.0 and vf > 3.0:
		nitro_level = 1
		nitro_t = 0.0
		nitro_locked = false
		nitro_full = nitro >= NITRO_MAX - 0.5
		ev_nitro_start = true
	nitro_on = nitro_level > 0
	if nitro_on:
		nitro = maxf(0.0, nitro - NITRO_BURN[nitro_level] * dt / nitro_eff)
		throttle = 1.0
	else:
		var gain := 2.2
		if drifting:
			gain += 15.0 * clampf(absf(vs) / 8.0, 0.3, 1.2)
		if draft:
			gain += 9.0
		if airborne:
			gain += 14.0
		nitro = minf(NITRO_MAX, nitro + gain * dt)

	# flat spin: two quick brake taps while going fairly straight
	_brake_t = minf(_brake_t + dt, 9.0)
	var bdown := brake > 0.3
	if bdown and not _brake_prev:
		if _brake_t < 0.32 and spin_t <= 0.0 and wreck_t <= 0.0 and vf > 20.0 and absf(steer) < 0.45:
			spin_t = SPIN_TIME
			drifting = false
		_brake_t = 0.0
	_brake_prev = bdown
	if spin_t > 0.0:
		brake = 0.0
		spin_t -= dt
		if spin_t <= 0.0:
			spin_t = 0.0
			ev_trick = 2
			nitro = minf(NITRO_MAX, nitro + 12.0)

	# engine and drag
	var top: float = vmax * NITRO_BOOST[nitro_level] * (1.04 if draft else 1.0) * (0.72 if tire_t > 0.0 else 1.0)
	var pull: float = accel * NITRO_PULL[nitro_level]
	if not airborne:
		if vf < top:
			vf += throttle * pull * (1.0 - pow(clampf(vf / top, 0.0, 1.0), 1.7)) * dt
		else:
			vf = move_toward(vf, top, 14.0 * dt)
		if throttle < 0.05:
			vf = move_toward(vf, 0.0, (3.0 + absf(vf) * 0.06) * dt)
		if brake > 0.0:
			if vf > 1.0:
				vf -= brake * (13.0 if drifting else 34.0 * brake_mul) * dt
			elif throttle < 0.1 and vf > -14.0:
				vf -= brake * 10.0 * dt

	# drift: brake tap while steering at speed
	var av := absf(vf)
	if not drifting and not airborne and spin_t <= 0.0 and brake > 0.3 and absf(steer) > 0.35 and vf > 24.0:
		drifting = true
		drift_dir = signf(steer)
		drift_time = 0.0
	if drifting:
		drift_time += dt
		var straight := absf(steer) < 0.12 or signf(steer) != drift_dir
		if vf < 16.0 or airborne or (straight and drift_time > 0.25):
			drifting = false

	# steering
	if not airborne:
		var low := clampf(av / 9.0, 0.0, 1.0)
		var rate := lerpf(1.7, 0.52, clampf(av / 85.0, 0.0, 1.0)) * handling
		if drifting:
			rate *= 1.55
		yaw -= steer * rate * low * signf(vf) * dt
		var g := grip * grip_mul * (0.5 if tire_t > 0.0 else 1.0) * (0.30 if drifting else 1.0)
		vs *= exp(-g * dt)
	# style points: long, fast, wide drifts; touching a wall loses the running drift
	if drifting and not airborne:
		combo = clampf(1.0 + drift_time * 0.55, 1.0, 5.0)
		chain += absf(vs) * av * 0.75 * combo * dt
	elif chain > 0.0:
		ev_bank = chain
		drift_score += chain
		chain = 0.0
		combo = 1.0
	# keep the world-space velocity when the nose turns
	var world := fwd * vf + side * vs
	fwd = forward()
	side = Vector3(-fwd.z, 0.0, fwd.x)
	if airborne:
		vel = world
	else:
		var nvf := world.dot(fwd)
		var nvs := world.dot(side)
		var lost := absf(vf) - absf(nvf)
		if lost > 0.0:
			nvf += signf(nvf) * lost * (0.93 if drifting else 0.80)
		vel = fwd * nvf + side * nvs

	_move(dt, throttle)

## Moves the car along the race track: road height, walls, nitro bottles, jumps. FreeCar overrides it.
func _move(dt: float, throttle: float) -> void:
	pos += vel * dt
	var pr := track.project(pos, idx)
	var old_s := s
	s = pr[0]
	lateral = pr[1]
	idx = pr[3]
	var ds := s - old_s
	if ds < -track.length * 0.5:
		ds += track.length
	elif ds > track.length * 0.5:
		ds -= track.length
	progress += ds
	_collide_walls(dt)
	if ds > 0.0 and ds < 10.0 and wreck_t <= 0.0:
		for b in track.bottles:
			var ahead: float = track.wrap_s(s - b.s)
			if ahead < ds and absf(lateral - b.lat) < 1.9:
				nitro = minf(NITRO_MAX, nitro + 25.0)
				ev_bottle = true
	var ground := track.frame(s, lateral).origin.y + track.ramp_height(s, lateral)
	if airborne:
		air_time += dt
		vy -= G * dt
		pos.y += vy * dt
		if pos.y <= ground:
			pos.y = ground
			airborne = false
			ev_land = absf(vy)
			vy = 0.0
			if roll_dir != 0:
				roll_dir = 0
				ev_trick = 1
				nitro = minf(NITRO_MAX, nitro + 25.0)
	else:
		var gvy := (ground - pos.y) / dt
		if vy - G * dt > gvy + 1.2 and vel.length() > 30.0:
			airborne = true
			air_time = 0.0
			var ri := track.ramp_at(track.wrap_s(s - maxf(ds, 0.0) - 0.05), lateral)
			if ri >= 0 and vy > 5.0 and wreck_t <= 0.0:
				roll_dir = track.ramps[ri].roll
				roll_len = 2.0 * vy / G
			vy -= G * dt
			pos.y += vy * dt
		else:
			vy = clampf(gvy, -30.0, 16.0)
			pos.y = ground

	var tdir := track.tan[idx]
	wrong_way = vel.length() > 6.0 and vel.normalized().dot(Vector3(tdir.x, 0, tdir.z).normalized()) < -0.35
	_gearbox(throttle, dt)
	_stuck = _stuck + dt if (vel.length() < 2.0 and throttle > 0.5) else 0.0
	if _stuck > 2.0:
		respawn()

func _collide_walls(_dt: float) -> void:
	var tdir := track.tan[idx]
	var flat := Vector3(tdir.x, 0.0, tdir.z).normalized()
	var r := Vector3(-flat.z, 0.0, flat.x)
	var fwd := forward()
	# half extent of the rotated car across the road
	var ext := absf(fwd.dot(r)) * HALF_L + absf(fwd.dot(flat)) * HALF_W
	var lim := track.half_width(s) - ext
	if absf(lateral) <= lim:
		return
	var sg := signf(lateral)
	pos -= r * (lateral - sg * lim)
	lateral = sg * lim
	var out := vel.dot(r) * sg
	if out > 0.0:
		vel -= r * sg * out * 1.25
		vel *= 1.0 - clampf(out * 0.012, 0.0, 0.35)
		if out > 1.5:
			ev_hit = out
			ev_hit_side = sg
	vel *= 0.997
	# scrape the nose back towards the road direction
	var ty := atan2(-flat.x, -flat.z)
	yaw += wrapf(ty - yaw, -PI, PI) * 0.06
	if ev_hit > 3.0:
		drifting = false
		chain = 0.0
		combo = 1.0

func _gearbox(throttle: float, dt: float) -> void:
	var v := clampf(vel.length() / vmax, 0.0, 1.3)
	const TOPS := [0.0, 0.16, 0.30, 0.46, 0.63, 0.81, 1.3]
	var g := gear
	if g < 6 and v > TOPS[g]:
		g += 1
	elif g > 1 and v < TOPS[g - 1] - 0.05:
		g -= 1
	if g != gear:
		gear = g
		ev_shift = true
	var lo: float = TOPS[gear - 1] * 0.62
	var hi: float = minf(TOPS[gear], 1.05)
	var target := clampf((v - lo) / (hi - lo), 0.0, 1.0) * 0.8 + 0.15 + throttle * 0.05
	rpm = move_toward(rpm, target, dt * 5.0)

func respawn() -> void:
	var keep := progress
	var ps := s
	place(ps, 0.0)
	progress = keep
	vel = forward() * 14.0
	drifting = false
	airborne = false
	roll_dir = 0
	spin_t = 0.0
	nitro_level = 0
	nitro_on = false
	_stuck = 0.0

func wreck(push: Vector3) -> void:
	if wreck_t > 0.0 or ghost_t > 0.0 or shield_t > 0.0:
		return
	chain = 0.0
	wreck_t = WRECK_TIME
	ev_wreck = true
	nitro_level = 0
	nitro_on = false
	drifting = false
	spin_t = 0.0
	vel = vel * 0.75 + push

## Extra body rotation for tricks: x = roll around the nose, y = yaw.
func trick_angles() -> Vector2:
	var r := 0.0
	var y := 0.0
	if airborne and roll_dir != 0:
		r = TAU * roll_dir * smoothstep(0.0, 1.0, clampf(air_time / maxf(roll_len * 0.92, 0.2), 0.0, 1.0))
	if spin_t > 0.0:
		y = TAU * smoothstep(0.0, 1.0, 1.0 - spin_t / SPIN_TIME)
	if wreck_t > 0.0:
		var u := 1.0 - wreck_t / WRECK_TIME
		y = TAU * 1.5 * (1.0 - (1.0 - u) * (1.0 - u))
	return Vector2(r, y)

## Resolve a contact between two cars. Called once per pair per tick.
static var contact := 0.0    # closing speed of the last collide() call, 0 = no contact

static func collide(a: CarSim, b: CarSim) -> void:
	contact = 0.0
	if a.ghost_t > 0.0 or b.ghost_t > 0.0 or a.out or b.out:
		return
	var d := b.pos - a.pos
	if absf(d.y) > 2.0 or d.length_squared() > 36.0:
		return
	var f := (a.forward() + b.forward())
	f.y = 0.0
	if f.length_squared() < 0.05:
		f = a.forward()
	f = f.normalized()
	var r := Vector3(-f.z, 0.0, f.x)
	var dx := d.dot(r)
	var dz := d.dot(f)
	var ox := 2.0 * HALF_W - absf(dx)
	var oz := 2.0 * HALF_L - absf(dz)
	if ox <= 0.0 or oz <= 0.0:
		return
	var n := r * signf(dx) if ox < oz * 0.6 else f * signf(dz)
	if n == Vector3.ZERO:
		n = r
	var depth := minf(ox, oz)
	a.pos -= n * depth * 0.5
	b.pos += n * depth * 0.5
	var rel := (b.vel - a.vel).dot(n)
	if rel < 0.0:
		contact = -rel
		var pa := a.nitro_level >= 2 or a.spin_t > 0.0
		var pb := b.nitro_level >= 2 or b.spin_t > 0.0
		if a.knock and pa != pb and -rel > 2.0:
			var win := a if pa else b
			var lose := b if pa else a
			if lose.wreck_t <= 0.0 and lose.shield_t <= 0.0:
				lose.wreck((n if pa else -n) * 6.0)
				lose.ev_hit = -rel
				win.ev_hit = -rel
				win.ev_knock = true
				win.nitro = minf(NITRO_MAX, win.nitro + 15.0)
				return
		var j := -rel * 0.62
		a.vel -= n * j
		b.vel += n * j
		if -rel > 1.2:
			a.ev_hit = maxf(a.ev_hit, -rel)
			b.ev_hit = maxf(b.ev_hit, -rel)
			a.ev_hit_side = signf(n.dot(r))
			b.ev_hit_side = -signf(n.dot(r))

const F_NITRO_FULL := 1
const F_NITRO_LOCKED := 2
const F_DRIFT := 4
const F_AIR := 8
const F_NITRO_PREV := 16
const F_BRAKE_PREV := 32
const F_OUT := 64
const F_FROZEN := 128

## Complete authoritative state. read_state(write_state()) continues exactly the same simulation.
func write_state(b: StreamPeerBuffer) -> void:
	for f in [pos.x, pos.y, pos.z, yaw, vel.x, vel.z, progress]:
		b.put_float(f)
	for f in [vy, steer, nitro, nitro_t, spin_t, wreck_t, ghost_t, drift_time, air_time, roll_len, _stuck, _brake_t, ab_cd, emp_t, shield_t, tire_t]:
		b.put_half(f)
	b.put_u8((F_NITRO_FULL if nitro_full else 0) | (F_NITRO_LOCKED if nitro_locked else 0) | (F_DRIFT if drifting else 0)
		| (F_AIR if airborne else 0) | (F_NITRO_PREV if _nitro_prev else 0) | (F_BRAKE_PREV if _brake_prev else 0)
		| (F_OUT if out else 0) | (F_FROZEN if frozen else 0))
	b.put_u8(nitro_level | (gear << 2))
	b.put_8(roll_dir * 4 + (2 if _skill_prev else 0) + (1 if drift_dir > 0.0 else 0))

func read_state(b: StreamPeerBuffer) -> void:
	pos = Vector3(b.get_float(), b.get_float(), b.get_float())
	yaw = b.get_float()
	vel = Vector3(b.get_float(), 0.0, b.get_float())
	progress = b.get_float()
	vy = b.get_half()
	steer = b.get_half()
	nitro = b.get_half()
	nitro_t = b.get_half()
	spin_t = b.get_half()
	wreck_t = b.get_half()
	ghost_t = b.get_half()
	drift_time = b.get_half()
	air_time = b.get_half()
	roll_len = b.get_half()
	_stuck = b.get_half()
	_brake_t = minf(b.get_half(), 9.0)
	ab_cd = b.get_half()
	emp_t = b.get_half()
	shield_t = b.get_half()
	tire_t = b.get_half()
	var f := b.get_u8()
	nitro_full = f & F_NITRO_FULL
	nitro_locked = f & F_NITRO_LOCKED
	drifting = f & F_DRIFT
	airborne = f & F_AIR
	_nitro_prev = f & F_NITRO_PREV
	_brake_prev = f & F_BRAKE_PREV
	out = f & F_OUT
	frozen = f & F_FROZEN
	var g := b.get_u8()
	nitro_level = g & 3
	nitro_on = nitro_level > 0
	gear = clampi(g >> 2, 1, 6)
	var r := b.get_8()
	drift_dir = 1.0 if r & 1 else -1.0
	_skill_prev = r & 2
	roll_dir = (r - (r & 3)) / 4
	# derived values
	s = track.wrap_s(progress)
	idx = track.nearest(pos, int(s / track.step_len()) % track.count)
	var pr := track.project(pos, idx)
	s = pr[0]
	lateral = pr[1]
	idx = pr[3]
