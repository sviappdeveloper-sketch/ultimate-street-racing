class_name CarAudio
extends Node3D
## Engine and car noises for one car. Call setup() once, then sync() every frame
## (or every physics tick). The player's car is non-positional; rivals are 3D.
## The engines are loops cut from real recordings (tools/make_audio.py), cross-faded by revs
## (equal power on a log scale, playback rate kept within 0.75..1.35) and by load.
## For the player this node plays every car event sound by itself and tells Sfx when the car is in a
## tunnel or a city; rivals are heard for hits, landings, nitro, wrecks and sirens.
## Engine loops and exhaust noises are on the "Engine" bus, everything else on "Sfx".

const DIR := "res://assets/audio/"
## rpm = loop revs (same list as SETS in tools/make_audio.py), idle / red = what sim.rpm maps to,
## pops = how eagerly the exhaust bangs on lift-off.
const ENGINES := {
	"v10": {"rpm": [1602.0, 2400.0, 3735.0, 5500.0, 7600.0], "idle": 1400.0, "red": 8500.0, "pops": 0.7},
	"v8f": {"rpm": [1087.0, 1657.0, 2600.0, 4342.0, 6000.0, 7800.0], "idle": 1050.0, "red": 8500.0, "pops": 0.6},
	"v8m": {"rpm": [805.0, 1100.0, 1500.0, 2265.0, 3300.0, 4900.0], "idle": 820.0, "red": 6400.0, "pops": 0.9},
	"i6t": {"rpm": [760.0, 1150.0, 1750.0, 2500.0, 3530.0, 4900.0, 6600.0], "idle": 800.0, "red": 7400.0, "pops": 0.6},
	"i4": {"rpm": [1030.0, 1650.0, 2550.0, 3900.0, 6200.0], "idle": 950.0, "red": 7500.0, "pops": 0.35},
	"f4": {"rpm": [722.0, 1100.0, 1700.0, 2600.0, 3800.0, 5475.0], "idle": 750.0, "red": 7200.0, "pops": 0.8},
	"f1v6": {"rpm": [2700.0, 3768.0, 5715.0, 7037.0, 9400.0], "idle": 3000.0, "red": 11500.0, "pops": 0.8},
	"f1v8": {"rpm": [3700.0, 5200.0, 7141.0, 8048.0, 10500.0], "idle": 3800.0, "red": 12500.0, "pops": 0.8},
}
const PITCH_MIN := 0.75
const PITCH_MAX := 1.35
const SILENT := 0.002
const DOPPLER_C := 340.0
const HEARING := 145.0          # metres; rivals farther away are silent
const NITRO_VOL: Array[float] = [0.0, 0.6, 0.7, 0.85]
const NITRO_PITCH: Array[float] = [1.0, 1.0, 1.13, 1.3]
const SHIFT_CUT := 0.11          # seconds of torque cut on an upshift
const BLIP := 0.18               # throttle blip on a downshift

static var _loops := {}         # file -> looping copy of the stream, shared by all cars

var is_player := false
var police := false
var engine := "v10"
var engine_rpm := 1400.0        # smoothed, for debugging or a tachometer
var load_amount := 0.0          # 0 coasting .. 1 full load

var _spec: Dictionary
var _on: Array[Node] = []       # AudioStreamPlayer or AudioStreamPlayer3D
var _off: Array[Node] = []
var _layer_rpm: Array[float] = []
var _intake: Node
var _turbo: Node
var _wind: Node
var _road: Node
var _wet: Node
var _kerb: Node
var _skid: Node
var _skid_low: Node
var _scrub: Node
var _nitro: Node
var _scrape: Node
var _siren: Node
var _shot: Node                 # rivals: positional one-shots
var _all: Array[Node] = []
var _shot_streams := {}
var _vol := {}                  # smoothed volume of each effect loop
var _ready_done := false

var _last_speed := 0.0
var _speed_clock := 0.0
var _accel := 0.0
var _last_gear := 1
var _was_nitro := false
var _was_airborne := false
var _fall := 0.0
var _hit_cool := 0.0
var _pop_cool := 0.0
var _loaded_time := 0.0
var _shift_t := 0.0
var _blip_t := 0.0
var _clock := 0.0
var _pops: Array[Array] = []    # [seconds left, volume, pitch]
var _wander := Vector2.ZERO     # slow random drift: x pitch, y volume, both -1..1
var _wander_to := Vector2.ZERO
var _wander_t := 0.0
var _scrape_time := 0.0
var _last_dist := -1.0
var _doppler := 1.0
var _cool := {}                 # event name -> seconds until it may sound again
var _was_out := false
var _fade := 1.0                # goes to 0 once the car is eliminated
var _siren_on := false
var _last_emp := 0.0
var _last_shield := 0.0
var _last_tire := 0.0
var _space := ""

## engine: a key of ENGINES (see Game.CARS[].engine). police: the car carries a siren (on until set_siren(false)).
func setup(player: bool, engine_set: String = "v10", is_police := false) -> void:
	_clear()
	is_player = player
	police = is_police
	engine = engine_set if ENGINES.has(engine_set) else "v10"
	_spec = ENGINES[engine]
	engine_rpm = _spec.idle
	var all_rpm: Array = _spec.rpm
	for i in all_rpm.size():
		_layer_rpm.append(all_rpm[i])
		_on.append(_loop("eng_%s_%d_on" % [engine, i], "Engine"))
		if player:
			_off.append(_loop("eng_%s_%d_off" % [engine, i], "Engine"))
	_skid = _loop("skid")
	_nitro = _loop("nitro")
	if police:
		_siren = _loop("siren_a")
		_siren_on = true
	if player:
		_intake = _loop("intake", "Engine")
		if engine == "i6t":
			_turbo = _loop("turbo", "Engine")
		_wind = _loop("wind")
		_road = _loop("road")
		_wet = _loop("wet")
		_kerb = _loop("kerb")
		_skid_low = _loop("skid_low")
		_scrub = _loop("scrub")
		_scrape = _loop("scrape_%d" % (randi() % 2 + 1))
	else:
		var p := AudioStreamPlayer3D.new()
		_place_3d(p)
		p.max_polyphony = 3
		add_child(p)
		_shot = p
		for n in ["hit_small", "hit_big", "land", "nitro_start", "nitro_storm", "wreck"]:
			_shot_streams[n] = Sfx.variants(n)
	_ready_done = true
	if is_inside_tree():
		_start()

## Police cars: switch the siren.
func set_siren(on: bool) -> void:
	_siren_on = on and police

## Number of loops that are sounding right now.
func voices() -> int:
	var n := 0
	for p in _all:
		if p.playing and not p.stream_paused:
			n += 1
	return n

func _place_3d(p: AudioStreamPlayer3D) -> void:
	p.bus = "Sfx"
	p.unit_size = 9.0
	p.max_distance = 140.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.max_db = 0.0

static func _stream(file: String) -> AudioStream:
	if not _loops.has(file):
		var s: AudioStreamOggVorbis = load(DIR + file + ".ogg").duplicate()
		s.loop = true
		_loops[file] = s
	return _loops[file]

func _loop(file: String, bus := "Sfx") -> Node:
	var p: Node
	if is_player:
		var flat := AudioStreamPlayer.new()
		flat.bus = bus
		flat.stream = _stream(file)
		flat.volume_db = -80.0
		p = flat
	else:
		var spatial := AudioStreamPlayer3D.new()
		_place_3d(spatial)
		spatial.bus = bus
		spatial.stream = _stream(file)
		spatial.volume_db = -80.0
		p = spatial
	add_child(p)
	_all.append(p)
	return p

func _start() -> void:
	# The on and off loop of one rev point share their phase, so they start at the same place;
	# random places keep several cars from phasing against each other.
	var at := {}
	for i in _on.size():
		var t: float = randf() * _on[i].stream.get_length()
		at[_on[i]] = t
		if i < _off.size():
			at[_off[i]] = t
	AudioServer.lock()
	for p in _all:
		p.play(at.get(p, randf() * p.stream.get_length()))
		p.stream_paused = true
	AudioServer.unlock()

func _enter_tree() -> void:
	if _ready_done:
		_start.call_deferred()

func _exit_tree() -> void:
	for p in _all:
		p.stop()
	if _shot != null:
		_shot.stop()
	if is_player:
		Sfx.set_duck(false)
		Sfx.space("open")
		_space = ""

func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_on.clear()
	_off.clear()
	_all.clear()
	_layer_rpm.clear()
	_pops.clear()
	_vol.clear()
	_intake = null
	_turbo = null
	_siren = null
	_shot = null
	_cool.clear()
	_was_out = false
	_fade = 1.0
	_siren_on = false
	_ready_done = false

func _set_loop(p: Node, vol: float, pitch: float) -> void:
	if vol < SILENT:
		if not p.stream_paused:
			p.volume_db = -80.0
			p.stream_paused = true
		return
	p.volume_db = linear_to_db(vol)
	p.pitch_scale = clampf(pitch, 0.2, 4.0)
	if p.stream_paused:
		p.stream_paused = false

## Effect loop with a volume that glides (rate = volume units per second).
func _glide(p: Node, target: float, pitch: float, dt: float, rate := 6.0) -> void:
	var v: float = move_toward(_vol.get(p, 0.0), target, dt * rate)
	_vol[p] = v
	_set_loop(p, v, pitch)

func _one_shot(name: String, volume := 1.0, pitch := 1.0) -> void:
	if is_player:
		Sfx.play(name, volume, pitch)
	elif _shot_streams.has(name):
		var list: Array = _shot_streams[name]
		_shot.stream = list[randi() % list.size()]
		_shot.volume_db = linear_to_db(maxf(volume, 0.01))
		_shot.pitch_scale = pitch
		_shot.play()

func sync(sim: CarSim, dt: float) -> void:
	if not _ready_done or not is_inside_tree() or dt <= 0.0:
		return
	global_position = sim.pos
	if sim.out:
		_eliminated(dt)
		return
	_was_out = false
	_fade = 1.0
	_clock += dt
	var speed := sim.vel.length()
	if not is_player and _out_of_earshot(sim):
		return
	_events(sim, speed, dt)
	_engine_state(sim, speed, dt)
	_engine_mix(sim, dt)
	_loops_mix(sim, speed, dt)

## A rival too far away to be heard costs no voices.
func _out_of_earshot(sim: CarSim) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(sim.pos) < HEARING * HEARING:
		return false
	for p in _all:
		_vol[p] = 0.0
		_set_loop(p, 0.0, 1.0)
	_last_gear = sim.gear
	_last_dist = -1.0
	_was_nitro = sim.nitro_on
	_was_airborne = sim.airborne
	_last_speed = sim.vel.length()
	return true

## One sound per event even if the same tick is synced twice.
func _event(name: String, volume := 1.0, pitch := 1.0, again := 0.2) -> void:
	if _cool.get(name, 0.0) > 0.0:
		return
	_cool[name] = again
	_one_shot(name, volume, pitch)

func _eliminated(dt: float) -> void:
	if not _was_out:
		_was_out = true
		if is_player:
			Sfx.play("eliminated", 0.9)
			Sfx.set_duck(false)
	_fade = move_toward(_fade, 0.0, dt * 1.6)
	for p in _all:
		if _fade <= 0.0:
			_set_loop(p, 0.0, 1.0)
		elif not p.stream_paused:
			p.volume_db = minf(p.volume_db, linear_to_db(maxf(_fade * 0.5, 0.001)))

## A value of the simulation that older versions of CarSim may not have.
func _opt(sim: CarSim, key: String) -> float:
	var v: Variant = sim.get(key)
	return 0.0 if v == null else float(v)

func _events(sim: CarSim, speed: float, dt: float) -> void:
	for k in _cool:
		_cool[k] -= dt
	if sim.ev_wreck:
		_event("wreck", 1.0, randf_range(0.94, 1.06), 0.8)
		_hit_cool = 0.3      # the crash sound covers the impact that caused it
	if sim.ev_nitro_up == 3:
		_event("nitro_storm", 1.0)
	if is_player:
		if sim.ev_nitro_up == 2:
			_event("nitro_perfect", 0.9)
		elif sim.ev_nitro_up == -1:
			_event("nitro_miss", 0.7)
		if sim.ev_bottle:
			_event("bottle", 0.8, randf_range(0.97, 1.04), 0.08)
		if sim.ev_trick != 0:
			_event("trick", 0.85, 1.0 if sim.ev_trick == 1 else 1.12)
		if sim.ev_knock:
			_event("knock", 0.95)
		var emp := _opt(sim, "emp_t")
		var shield := _opt(sim, "shield_t")
		var tire := _opt(sim, "tire_t")
		var ability: Variant = sim.get("ev_ability")
		if emp > _last_emp + 0.5 or (ability is String and ability == "sok"):
			_event("emp", 0.8, 1.0, 0.6)
		if shield > _last_shield + 0.5:
			_event("shield", 0.8)
		if tire > _last_tire + 0.5 or (ability is String and ability == "civi"):
			_event("spike", 0.8, 1.0, 0.6)
		_last_emp = emp
		_last_shield = shield
		_last_tire = tire
	_hit_cool -= dt
	_pop_cool -= dt
	_scrape_time -= dt
	if sim.ev_hit > 1.5 and _hit_cool <= 0.0:
		_hit_cool = 0.18
		var v := clampf(sim.ev_hit / 16.0, 0.0, 1.0)
		_one_shot("hit_big" if sim.ev_hit > 9.0 else "hit_small", 0.45 + 0.55 * v, randf_range(0.92, 1.08))
	if sim.ev_hit > 0.0:
		_scrape_time = 0.12
	if sim.nitro_on and not _was_nitro:
		_one_shot("nitro_start", 0.9)
	_was_nitro = sim.nitro_on
	if _was_airborne and not sim.airborne and _fall > 2.0:
		_one_shot("land", clampf(_fall / 12.0, 0.35, 1.0))
	_was_airborne = sim.airborne
	_fall = -sim.vy if sim.airborne else 0.0
	if sim.gear != _last_gear:
		if speed > 4.0:
			if sim.gear > _last_gear:
				_shift_t = SHIFT_CUT
				if is_player:
					_one_shot("shift", 0.42, randf_range(0.93, 1.07))
					if load_amount > 0.7 and _loaded_time > 0.5:
						if engine == "i6t" and _pop_cool <= 0.0:
							_one_shot("blowoff", 0.4, randf_range(0.95, 1.12))
							_pop_cool = 0.7
						elif randf() < _spec.pops * 0.45:
							_pops.append([SHIFT_CUT * 0.6, 0.4, randf_range(0.95, 1.25)])
			else:
				_blip_t = BLIP
				if is_player:
					_one_shot("shift", 0.22, 0.85)
		_last_gear = sim.gear
	for i in range(_pops.size() - 1, -1, -1):
		_pops[i][0] -= dt
		if _pops[i][0] <= 0.0:
			_one_shot("backfire", _pops[i][1], _pops[i][2])
			_pops.remove_at(i)

func _rev_part() -> float:
	return clampf((engine_rpm - _spec.idle) / (_spec.red - _spec.idle), 0.0, 1.0)

func _engine_state(sim: CarSim, speed: float, dt: float) -> void:
	# sim.rpm idles near 0.12..0.15 and tops out at 1.0
	var target: float = _spec.idle + (_spec.red - _spec.idle) * clampf((sim.rpm - 0.14) / 0.86, 0.0, 1.0)
	_shift_t = maxf(0.0, _shift_t - dt)
	_blip_t = maxf(0.0, _blip_t - dt)
	if _blip_t > 0.0:
		target = minf(target * 1.1, _spec.red)
	engine_rpm = lerpf(engine_rpm, target, 1.0 - exp(-dt * (28.0 if _shift_t > 0.0 or _blip_t > 0.0 else 16.0)))
	# The sim does not expose the throttle: infer load from acceleration over at least one tick.
	_speed_clock += dt
	if _speed_clock >= 1.0 / 30.0:
		_accel = (speed - _last_speed) / _speed_clock
		_last_speed = speed
		_speed_clock = 0.0
	var want := smoothstep(-4.5, -1.0, _accel)
	if sim.frozen:
		want = clampf((sim.rpm - 0.16) * 4.0, 0.0, 1.0)
	elif sim.nitro_on:
		want = 1.0
	elif speed > sim.vmax * 0.98 and _accel > -16.0:
		want = 1.0                  # flat out, or bleeding off nitro speed
	elif speed < 1.5 and sim.rpm < 0.22:
		want = 0.0
	var before := load_amount
	load_amount = move_toward(load_amount, want, dt * 8.0)
	if load_amount > 0.8:
		_loaded_time += dt
	elif load_amount < 0.45:
		# lifting off after a pull: turbo dump and overrun bangs
		if before >= 0.45 and _loaded_time > 0.8 and _pop_cool <= 0.0 and is_player and _rev_part() > 0.4:
			if engine == "i6t":
				_one_shot("blowoff", 0.6, randf_range(0.9, 1.08))
			if randf() < _spec.pops:
				_pops.append([randf_range(0.04, 0.12), 0.65, randf_range(0.9, 1.2)])
				if randf() < _spec.pops * 0.6:
					_pops.append([randf_range(0.2, 0.34), 0.4, randf_range(1.0, 1.35)])
				if _rev_part() > 0.6:
					_one_shot("crackle", 0.5 * _spec.pops, randf_range(0.9, 1.12))
			_pop_cool = 1.2
		_loaded_time = 0.0

## Volume share of each rev point. Neighbours cross-fade (equal power, log scale) only where both
## can still play inside PITCH_MIN..PITCH_MAX.
static func layer_weights(rpm: float, points: Array[float]) -> PackedFloat32Array:
	var n := points.size()
	var w := PackedFloat32Array()
	w.resize(n)
	for i in n - 1:
		var a := maxf(points[i + 1] * PITCH_MIN, points[i])
		var b := minf(points[i] * PITCH_MAX, points[i + 1])
		if rpm < b:
			if rpm <= a:
				w[i] = 1.0
			else:
				var t := log(rpm / a) / log(b / a) * PI * 0.5
				w[i] = cos(t)
				w[i + 1] = sin(t)
			return w
	w[n - 1] = 1.0
	return w

func _engine_mix(sim: CarSim, dt: float) -> void:
	_wander_t -= dt
	if _wander_t <= 0.0:
		_wander_t = randf_range(0.12, 0.4)
		_wander_to = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	_wander = _wander.lerp(_wander_to, 1.0 - exp(-dt * 6.0))
	var rpm := engine_rpm
	var gain := 0.78
	var load_now := load_amount
	if _shift_t > 0.0:           # torque cut
		load_now = 0.0
		if _shift_t > SHIFT_CUT * 0.35:
			gain *= 0.4
	elif _blip_t > 0.0:
		load_now = maxf(load_now, 0.85)
	# rev limiter stutter
	if sim.rpm > 0.975 and load_now > 0.6 and fmod(_clock * 13.0, 1.0) < 0.45:
		gain *= 0.45
		rpm *= 0.975
		load_now = 0.2
	var pitch_mul := 1.0 + 0.004 * _wander.x
	gain *= 1.0 + 0.07 * _wander.y
	if not is_player:
		pitch_mul *= _update_doppler(sim, dt)
		gain *= 0.95 * (0.35 + 0.65 * load_amount)
	var weights := layer_weights(rpm, _layer_rpm)
	var g_on := sin(load_now * PI * 0.5) if is_player else 1.0
	var g_off := cos(load_now * PI * 0.5)
	AudioServer.lock()           # the on / off pair must pause and resume on the same mix step
	for i in _layer_rpm.size():
		var w := weights[i] * gain
		var pitch := clampf(rpm / _layer_rpm[i], PITCH_MIN, PITCH_MAX) * pitch_mul
		if not is_player:
			_set_loop(_on[i], w, pitch)
		elif w < SILENT:
			_set_loop(_on[i], 0.0, pitch)
			_set_loop(_off[i], 0.0, pitch)
		else:
			# both run whenever the rev point is heard, so they never drift apart
			_set_loop(_on[i], maxf(w * g_on, SILENT), pitch)
			_set_loop(_off[i], maxf(w * g_off * 0.9, SILENT), pitch)
	AudioServer.unlock()
	if not is_player:
		return
	var rev := _rev_part()
	_set_loop(_intake, load_now * load_now * (0.02 + 0.09 * rev) * gain, clampf(rpm / 4000.0, 0.45, 2.2))
	if _turbo != null:
		_glide(_turbo, load_now * smoothstep(0.25, 0.8, rev) * 0.17, 0.55 + rev * 0.75, dt, 0.35)

func _update_doppler(sim: CarSim, dt: float) -> float:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return 1.0
	var d := cam.global_position.distance_to(sim.pos)
	if _last_dist >= 0.0:
		var closing := (_last_dist - d) / dt
		# camera cuts and respawns are not motion
		if absf(closing) < 150.0:
			var f := DOPPLER_C / (DOPPLER_C - clampf(closing, -70.0, 70.0))
			_doppler = lerpf(_doppler, f, 1.0 - exp(-dt * 8.0))
	_last_dist = d
	return _doppler

## Sideways slip of the tyres, 0 gripping .. 1 and above fully sliding.
func _slip(sim: CarSim, speed: float) -> float:
	if sim.airborne:
		return 0.0
	var side := Vector3(cos(sim.yaw), 0.0, -sin(sim.yaw))
	var slip := clampf(absf(sim.vel.dot(side)) / 11.0, 0.0, 1.2)
	if sim.drifting:
		slip = maxf(slip, 0.55)
	if sim.spin_t > 0.0:
		slip = 1.0
	if _accel < -18.0 and speed > 15.0 and _scrape_time <= 0.0:
		slip = maxf(slip, 0.42)      # hard braking
	return slip * clampf(speed / 14.0, 0.0, 1.0)

func _loops_mix(sim: CarSim, speed: float, dt: float) -> void:
	var v := clampf(speed / maxf(sim.vmax, 1.0), 0.0, 1.3)
	var slip := _slip(sim, speed)
	var wet := sim.grip_mul < 0.99
	var dry := 0.35 if wet else 1.0
	var level: int = clampi(sim.nitro_level, 0, 3)
	_glide(_nitro, NITRO_VOL[level], NITRO_PITCH[level] * (0.95 + 0.15 * v), dt, 5.0)
	if _siren != null:
		_glide(_siren, (0.3 if is_player else 0.8) if _siren_on else 0.0, _doppler, dt, 3.0)
	if not is_player:
		_glide(_skid, smoothstep(0.2, 0.8, slip) * 0.6 * dry, 0.95 + 0.1 * slip, dt)
		return
	Sfx.set_duck(sim.nitro_on)
	# rubber: a scrub at small slip, then the squeal, then a second lower voice when fully sideways
	var wob := 0.03 * _wander.x
	_glide(_scrub, smoothstep(0.06, 0.35, slip) * (0.45 - 0.2 * smoothstep(0.5, 1.0, slip)), 0.85 + 0.25 * v + wob, dt)
	_glide(_skid, smoothstep(0.22, 0.85, slip) * (0.5 + 0.08 * _wander.y) * dry, 0.9 + 0.14 * slip + wob, dt)
	_glide(_skid_low, smoothstep(0.55, 1.05, slip) * 0.34 * dry, 0.96 + 0.08 * v - wob, dt)
	var ground := 0.0 if sim.airborne else 1.0
	var roll := pow(clampf(v, 0.0, 1.0), 0.7) * ground
	_glide(_road, roll * (0.3 if wet else 0.42), 0.75 + 0.5 * v, dt, 4.0)
	_glide(_wet, (roll * 0.42 + slip * 0.25) if wet else 0.0, 0.8 + 0.35 * v, dt, 3.0)
	_glide(_wind, v * v * 0.62 + (0.14 if sim.airborne else 0.0), 0.75 + 0.45 * v + 0.04 * _wander.y, dt, 2.0)
	var kerb := 0.0
	if sim.track != null:
		var lim := sim.track.half_width(sim.s) - CarSim.HALF_W
		var off := absf(sim.lateral)
		if speed > 8.0 and not sim.airborne:
			if off >= lim - 0.04:
				_scrape_time = maxf(_scrape_time, 0.06)     # resting against the barrier
			elif off > lim - 1.1:
				kerb = 0.55
		var zone := sim.track.zone_at(sim.s)
		var space := "tunnel" if zone == "tunnel" else ("city" if zone in ["city", "downtown", "neon"] else "open")
		if space != _space:
			_space = space
			Sfx.space(space)
	_glide(_kerb, kerb, clampf(speed / 40.0, 0.4, 2.0), dt, 9.0)
	_glide(_scrape, clampf(speed / 40.0, 0.2, 0.8) if _scrape_time > 0.0 else 0.0, 0.85 + 0.3 * v, dt, 8.0)
