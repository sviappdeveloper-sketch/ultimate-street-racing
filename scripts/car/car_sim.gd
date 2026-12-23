class_name CarSim
extends RefCounted
## Deterministic arcade car simulation at a fixed tick. No nodes and no physics engine,
## so exactly the same code will run on the authoritative multiplayer server.

const HALF_W := 1.0
const HALF_L := 2.3
const G := 22.0
const NITRO_MAX := 100.0

# tuning, from car stats
var vmax := 86.0        # m/s (~310 km/h)
var accel := 19.0
var grip := 7.5
var handling := 1.0
var nitro_boost := 1.24
var nitro_eff := 1.0

var track: TrackData

# state
var pos := Vector3.ZERO     # wheel contact point centre
var yaw := 0.0
var vel := Vector3.ZERO     # horizontal velocity
var vy := 0.0
var steer := 0.0            # smoothed steering
var nitro := 40.0
var nitro_on := false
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

var _stuck := 0.0

func setup(stats: Dictionary, trk: TrackData) -> void:
	track = trk
	vmax = stats.top_kmh / 3.6
	accel = stats.accel
	grip = stats.grip
	handling = stats.handling
	nitro_eff = stats.nitro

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

func step(inp: CarInput, dt: float) -> void:
	ev_hit = 0.0
	ev_hit_side = 0.0
	ev_land = 0.0
	ev_shift = false
	ev_nitro_start = false
	var throttle := clampf(inp.throttle, 0.0, 1.0)
	var brake := clampf(inp.brake, 0.0, 1.0)
	var target_steer := clampf(inp.steer, -1.0, 1.0)
	if inp.reset:
		respawn()
	steer = move_toward(steer, target_steer, dt * (5.0 if absf(target_steer) > absf(steer) else 8.0))
	var fwd := forward()
	var side := Vector3(-fwd.z, 0.0, fwd.x)  # right
	var vf := vel.dot(fwd)
	var vs := vel.dot(side)
	if frozen:
		rpm = move_toward(rpm, 0.12 + throttle * (0.75 + 0.08 * sin(Time.get_ticks_msec() * 0.03)), dt * 3.0)
		return

	# nitro
	var want := inp.nitro and nitro > 0.5 and vf > 4.0
	if want and not nitro_on:
		if nitro >= 8.0:
			nitro_on = true
			ev_nitro_start = true
	elif not want:
		nitro_on = false
	if nitro_on:
		nitro = maxf(0.0, nitro - 24.0 * dt / nitro_eff)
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

	# engine and drag
	var top := vmax * (nitro_boost if nitro_on else 1.0) * (1.04 if draft else 1.0)
	var pull := accel * (1.9 if nitro_on else 1.0)
	if not airborne:
		if vf < top:
			vf += throttle * pull * (1.0 - pow(clampf(vf / top, 0.0, 1.0), 1.7)) * dt
		else:
			vf = move_toward(vf, top, 14.0 * dt)
		if throttle < 0.05:
			vf = move_toward(vf, 0.0, (3.0 + absf(vf) * 0.06) * dt)
		if brake > 0.0:
			if vf > 1.0:
				vf -= brake * (13.0 if drifting else 34.0) * dt
			elif throttle < 0.1 and vf > -14.0:
				vf -= brake * 10.0 * dt

	# drift: brake tap while steering at speed
	var av := absf(vf)
	if not drifting and not airborne and brake > 0.3 and absf(steer) > 0.35 and vf > 24.0:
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
		var g := grip * (0.30 if drifting else 1.0)
		vs *= exp(-g * dt)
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

	# move and follow the road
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
	var ground := track.frame(s, lateral).origin.y
	if airborne:
		air_time += dt
		vy -= G * dt
		pos.y += vy * dt
		if pos.y <= ground:
			pos.y = ground
			airborne = false
			ev_land = absf(vy)
			vy = 0.0
	else:
		var gvy := (ground - pos.y) / dt
		if vy - G * dt > gvy + 1.2 and vel.length() > 30.0:
			airborne = true
			air_time = 0.0
			vy -= G * dt
			pos.y += vy * dt
		else:
			vy = gvy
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
	_stuck = 0.0

## Resolve a contact between two cars. Called once per pair per tick.
static func collide(a: CarSim, b: CarSim) -> void:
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
		var j := -rel * 0.62
		a.vel -= n * j
		b.vel += n * j
		if -rel > 1.2:
			a.ev_hit = maxf(a.ev_hit, -rel)
			b.ev_hit = maxf(b.ev_hit, -rel)
			a.ev_hit_side = signf(n.dot(r))
			b.ev_hit_side = -signf(n.dot(r))

## Compact state for snapshots (network, ghosts, replays).
func snapshot() -> Array:
	return [pos, yaw, vel, vy, nitro, nitro_on, drifting, progress, gear, rpm, steer]
