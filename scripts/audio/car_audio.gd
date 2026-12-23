class_name CarAudio
extends Node3D
## Engine and car noises for one car. Call setup() once, then sync() every frame
## (or every physics tick). The player's car is non-positional; rivals are 3D.
## For the player this node plays every car event sound by itself (shift, hit, land, nitro and its
## levels, bottle, trick, wreck, knock, eliminated); rivals are heard for hits, landings, nitro and wrecks.
## Engine loops and turbo noises are on the "Engine" bus, everything else on "Sfx".

const DIR := "res://assets/audio/"
const LOOP_RPM: Array[float] = [1000.0, 2500.0, 4500.0, 6500.0, 8500.0]
const IDLE_RPM := 1000.0
const MAX_RPM := 8500.0
const SILENT := 0.002
const DOPPLER_C := 340.0
const NITRO_VOL: Array[float] = [0.0, 0.7, 0.8, 0.95]
const NITRO_PITCH: Array[float] = [1.0, 1.0, 1.13, 1.3]

var is_player := false
var engine_rpm := IDLE_RPM      # smoothed, for debugging or a tachometer
var load_amount := 0.0          # 0 coasting .. 1 full load

var _on: Array[Node] = []       # AudioStreamPlayer or AudioStreamPlayer3D
var _off: Array[Node] = []
var _layer_rpm: Array[float] = []
var _wind: Node
var _skid: Node
var _nitro: Node
var _scrape: Node
var _turbo: Node
var _shot: Node                 # rivals: positional one-shots
var _all: Array[Node] = []
var _shot_streams := {}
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
var _shift_dip := 0.0
var _scrape_time := 0.0
var _v_wind := 0.0
var _v_skid := 0.0
var _v_nitro := 0.0
var _v_scrape := 0.0
var _last_dist := -1.0
var _doppler := 1.0
var _cool := {}                 # event name -> seconds until it may sound again
var _was_out := false
var _fade := 1.0                # goes to 0 once the car is eliminated

func setup(player: bool) -> void:
	_clear()
	is_player = player
	if player:
		for i in LOOP_RPM.size():
			_on.append(_loop("eng_on_%d" % i, "Engine"))
			_off.append(_loop("eng_off_%d" % i, "Engine"))
			_layer_rpm.append(LOOP_RPM[i])
		_wind = _loop("wind")
		_skid = _loop("skid")
		_nitro = _loop("nitro")
		_scrape = _loop("scrape")
		_turbo = _loop("turbo", "Engine")
	else:
		for i in [2, 3]:
			_on.append(_loop("eng_on_%d" % i, "Engine"))
			_layer_rpm.append(LOOP_RPM[i])
		_skid = _loop("skid")
		_nitro = _loop("nitro")
		var p := AudioStreamPlayer3D.new()
		_place_3d(p)
		p.max_polyphony = 3
		add_child(p)
		_shot = p
		for n in ["hit_small", "hit_big", "land", "nitro_start", "nitro_storm", "wreck"]:
			_shot_streams[n] = load(DIR + n + ".wav")
	_ready_done = true
	if is_inside_tree():
		_start()

func _place_3d(p: AudioStreamPlayer3D) -> void:
	p.bus = "Sfx"
	p.unit_size = 9.0
	p.max_distance = 140.0
	p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	p.max_db = 0.0

func _loop(file: String, bus := "Sfx") -> Node:
	var s: AudioStreamWAV = load(DIR + file + ".wav")   # shared by all cars
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(round(s.get_length() * s.mix_rate))
	var p: Node
	if is_player:
		var flat := AudioStreamPlayer.new()
		flat.bus = bus
		flat.stream = s
		flat.volume_db = -80.0
		p = flat
	else:
		var spatial := AudioStreamPlayer3D.new()
		_place_3d(spatial)
		spatial.bus = bus
		spatial.stream = s
		spatial.volume_db = -80.0
		p = spatial
	add_child(p)
	_all.append(p)
	return p

func _start() -> void:
	# random start points keep several cars from phasing against each other
	for p in _all:
		p.play(randf() * p.stream.get_length())
		p.stream_paused = true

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

func _clear() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_on.clear()
	_off.clear()
	_all.clear()
	_layer_rpm.clear()
	_shot = null
	_cool.clear()
	_was_out = false
	_fade = 1.0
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

func _one_shot(name: String, volume := 1.0, pitch := 1.0) -> void:
	if is_player:
		Sfx.play(name, volume, pitch)
	elif _shot_streams.has(name):
		_shot.stream = _shot_streams[name]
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
	var speed := sim.vel.length()
	_events(sim, speed, dt)
	_engine_state(sim, speed, dt)
	_engine_mix(sim, dt)
	_loops(sim, speed, dt)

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
		if is_player and speed > 4.0:
			if sim.gear > _last_gear:
				_shift_dip = 0.11
				_one_shot("shift", 0.5, randf_range(0.95, 1.05))
				if load_amount > 0.7 and _loaded_time > 0.5 and _pop_cool <= 0.0:
					_one_shot("blowoff", 0.35, randf_range(0.95, 1.1))
					_pop_cool = 0.7
			else:
				_one_shot("shift", 0.25, 0.85)
		_last_gear = sim.gear

func _engine_state(sim: CarSim, speed: float, dt: float) -> void:
	# sim.rpm idles near 0.12..0.15 and tops out at 1.0
	var target := IDLE_RPM + (MAX_RPM - IDLE_RPM) * clampf((sim.rpm - 0.14) / 0.86, 0.0, 1.0)
	engine_rpm = lerpf(engine_rpm, target, 1.0 - exp(-dt * 18.0))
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
	load_amount = move_toward(load_amount, want, dt * 7.0)
	if load_amount > 0.8:
		_loaded_time += dt
	elif load_amount < 0.45:
		# lifting off after a pull: turbo dump and overrun pops
		if before >= 0.45 and _loaded_time > 0.8 and _pop_cool <= 0.0 and is_player and engine_rpm > 4200.0:
			_one_shot("blowoff", 0.55, randf_range(0.92, 1.08))
			if engine_rpm > 5200.0:
				_one_shot("crackle", 0.65, randf_range(0.9, 1.1))
			_pop_cool = 1.2
		_loaded_time = 0.0

func _engine_mix(sim: CarSim, dt: float) -> void:
	_shift_dip = maxf(0.0, _shift_dip - dt)
	var dip := 0.45 if _shift_dip > 0.0 else 1.0
	var pitch_mul := 1.0
	var gain := 0.75
	if not is_player:
		pitch_mul = _update_doppler(sim, dt)
		gain = 0.8
	var n := _layer_rpm.size()
	var on_w := 0.3 + 0.7 * load_amount
	for i in n:
		# equal power crossfade between neighbouring rpm points, on a log scale
		var w := 0.0
		var r := _layer_rpm[i]
		if engine_rpm <= r:
			if i == 0:
				w = 1.0
			elif engine_rpm > _layer_rpm[i - 1]:
				w = sin(log(engine_rpm / _layer_rpm[i - 1]) / log(r / _layer_rpm[i - 1]) * PI * 0.5)
		else:
			if i == n - 1:
				w = 1.0
			elif engine_rpm < _layer_rpm[i + 1]:
				w = cos(log(engine_rpm / r) / log(_layer_rpm[i + 1] / r) * PI * 0.5)
		var pitch := engine_rpm / r * pitch_mul
		if is_player:
			_set_loop(_on[i], w * gain * dip * sin(load_amount * PI * 0.5), pitch)
			_set_loop(_off[i], w * gain * dip * cos(load_amount * PI * 0.5), pitch)
		else:
			_set_loop(_on[i], w * gain * on_w, pitch)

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

func _loops(sim: CarSim, speed: float, dt: float) -> void:
	var v := clampf(speed / maxf(sim.vmax, 1.0), 0.0, 1.3)
	var braking := _accel < -18.0 and speed > 15.0 and _scrape_time <= 0.0
	var skid := 0.0
	if not sim.airborne and (sim.drifting or braking):
		skid = clampf(speed / 30.0, 0.3, 1.0) * (0.65 if sim.drifting else 0.45)
	_v_skid = move_toward(_v_skid, skid, dt * 6.0)
	_set_loop(_skid, _v_skid, 0.9 + 0.2 * v)
	var level: int = clampi(sim.nitro_level, 0, 3)
	_v_nitro = move_toward(_v_nitro, NITRO_VOL[level], dt * 5.0)
	_set_loop(_nitro, _v_nitro, NITRO_PITCH[level] * (0.95 + 0.15 * v))
	if not is_player:
		return
	Sfx.set_duck(sim.nitro_on)
	_v_wind = move_toward(_v_wind, v * v * 0.75 + (0.15 if sim.airborne else 0.0), dt * 2.0)
	_set_loop(_wind, _v_wind, 0.75 + 0.5 * v)
	if sim.track != null and speed > 8.0 and not sim.airborne:
		# resting against the barrier without a fresh impact
		var lim := sim.track.half_width(sim.s) - CarSim.HALF_W
		if absf(sim.lateral) >= lim - 0.04:
			_scrape_time = maxf(_scrape_time, 0.06)
	_v_scrape = move_toward(_v_scrape, clampf(speed / 40.0, 0.2, 0.8) if _scrape_time > 0.0 else 0.0, dt * 8.0)
	_set_loop(_scrape, _v_scrape, 0.85 + 0.3 * v)
	var boost := load_amount * smoothstep(3000.0, 8000.0, engine_rpm)
	_set_loop(_turbo, boost * 0.16, 0.6 + engine_rpm / MAX_RPM * 0.9)
