class_name Race
extends Node3D
## Runs one race: fixed-tick simulation, rules, and interpolated presentation.

signal finished(rows: Array, info: Dictionary)
signal pause_requested

const TICK := 1.0 / 60.0
const INTRO := 5.4

var track: TrackData
var world: TrackWorld
var cam: ChaseCamera
var hud: RaceHud

var cars: Array[CarSim] = []
var player: CarSim
var drivers: Array = []      # null for the human
var infos: Array = []        # {name, color, is_player}
var visuals: Array[CarVisual] = []
var audios: Array[CarAudio] = []
var inputs: Array[CarInput] = []
var _prev: Array = []
var _curr: Array = []

var state := "intro"
var race_position := 4
var total := 4
var lap := 1
var laps := 2
var time := 0.0
var lap_time := 0.0
var standings: Array = []
var autopilot := false       # tests

var _clock := 0.0
var _count := 4
var _lap_start: Array = []
var _best_lap: Array = []
var _laps_done: Array = []
var _finish: Array = []      # finish time per car, -1 = still racing
var _end_t := 0.0
var _emitted := false
var _drift_toast := false
var _order_t := 0.0
var _skip := false

func setup(t: TrackData, w: TrackWorld, player_color: Color, player_name: String) -> void:
	track = t
	world = w
	laps = t.laps
	total = Game.RIVALS.size() + 1
	cam = ChaseCamera.new()
	add_child(cam)
	cam.current = true
	for i in total:
		var me := i == total - 1
		var sim := CarSim.new()
		sim.setup(Game.CARS[0], t)
		sim.place(t.length - 9.0 - i * 8.0, -3.2 if i % 2 == 0 else 3.2)
		cars.append(sim)
		infos.append({"name": player_name if me else Game.RIVALS[i].name, "color": player_color if me else Game.RIVALS[i].color, "is_player": me})
		if me:
			player = sim
			drivers.append(null)
		else:
			var ai := AiDriver.new()
			ai.setup(sim, Game.RIVALS[i].skill, randi())
			drivers.append(ai)
		inputs.append(CarInput.new())
		var v := CarVisual.new()
		add_child(v)
		v.setup(infos[i].color, me)
		visuals.append(v)
		var a := CarAudio.new()
		v.add_child(a)
		a.setup(me)
		audios.append(a)
		_prev.append(_pose(sim))
		_curr.append(_pose(sim))
		_lap_start.append(0.0)
		_best_lap.append(-1.0)
		_laps_done.append(0)
		_finish.append(-1.0)
	hud = RaceHud.new()
	add_child(hud)
	hud.bind(self)
	hud.visible = false
	hud.pause_pressed.connect(func() -> void: pause_requested.emit())
	world.set_start_lights(0)
	_update_order()

func _pose(c: CarSim) -> Transform3D:
	# align to the road surface, then turn by the car's heading
	var n := track.up[c.idx].lerp(track.up[(c.idx + 1) % track.count], 0.5).normalized()
	if c.airborne:
		n = Vector3.UP
	var f := c.forward()
	f = (f - n * f.dot(n)).normalized()
	var r := f.cross(n).normalized()
	return Transform3D(Basis(r, n, -f), c.pos)

func _unhandled_input(e: InputEvent) -> void:
	if state == "intro" and _clock > 0.6 and e is InputEventScreenTouch and e.pressed:
		_skip = true

func _physics_process(dt: float) -> void:
	_clock += dt
	match state:
		"intro":
			if _clock >= INTRO or _skip or autopilot:
				state = "countdown"
				_clock = 0.0
				hud.visible = true
				hud.controls.set_active(true)
				cam.snap()
		"countdown":
			var n := 3 - int(_clock / 0.95)
			if n < _count and n >= 1:
				_count = n
				hud.countdown(n)
				world.set_start_lights(4 - n)
				Sfx.play("count")
			if _clock >= 2.85:
				state = "racing"
				_clock = 0.0
				hud.countdown(0)
				world.set_start_lights(4)
				Sfx.play("go")
				Game.vibrate(60)
				for c in cars:
					c.frozen = false
	_simulate(dt)
	if state == "racing":
		time += dt
		_rules()
	elif state == "finished":
		_end_t += dt
		time += dt
		_rules()
		if _end_t > 4.0 and not _emitted:
			_settle(dt)

func _simulate(dt: float) -> void:
	for i in cars.size():
		var c := cars[i]
		var inp := inputs[i]
		if drivers[i] != null:
			var ai: AiDriver = drivers[i]
			if state != "finished":
				var gap := c.progress - player.progress
				ai.pace = clampf(1.0 - gap * 0.00045, 0.95, 1.05)
			inp = ai.tick(cars, dt)
			inputs[i] = inp
		else:
			hud.controls.read(inp)
		c.draft = false
		if c.vel.length() > 35.0:
			for o in cars:
				var g := o.progress - c.progress
				if o != c and g > 4.0 and g < 26.0 and absf(o.lateral - c.lateral) < 1.7:
					c.draft = true
	for i in cars.size():
		_prev[i] = _curr[i]
		cars[i].step(inputs[i], dt)
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			CarSim.collide(cars[i], cars[j])
	for i in cars.size():
		_curr[i] = _pose(cars[i])
		audios[i].sync(cars[i], dt)
		if cars[i].ev_hit > 1.5:
			visuals[i].sync(cars[i], inputs[i], 0.0)  # one-tick event, must not be missed between frames
	if player.ev_hit > 1.5:
		cam.add_shake(clampf(player.ev_hit * 0.055, 0.15, 0.8))
		Game.vibrate(int(clampf(player.ev_hit * 8.0, 20.0, 120.0)))
	if player.ev_land > 3.0:
		cam.add_shake(0.35)
	if player.ev_nitro_start:
		cam.add_shake(0.35)
		Game.vibrate(35)

func _rules() -> void:
	for i in cars.size():
		if _finish[i] >= 0.0:
			continue
		var c := cars[i]
		var done := int(floorf(c.progress / track.length))
		if done > _laps_done[i]:
			_laps_done[i] = done
			# time of crossing inside this tick
			var over := c.progress - done * track.length
			var at := time - clampf(over / maxf(c.vel.length(), 1.0), 0.0, TICK)
			var lt: float = at - _lap_start[i]
			_lap_start[i] = at
			if _best_lap[i] < 0.0 or lt < _best_lap[i]:
				_best_lap[i] = lt
			if done >= laps:
				_finish[i] = at
				if c == player:
					_player_finished()
			elif c == player:
				Sfx.play("lap")
				hud.toast("SON TUR" if done == laps - 1 else "TUR %d" % (done + 1))
	var pi := cars.size() - 1
	lap = clampi(int(floorf(player.progress / track.length)) + 1, 1, laps)
	if state == "racing":
		lap_time = time - _lap_start[pi]
	_order_t -= TICK
	if _order_t <= 0.0:
		_order_t = 0.1
		_update_order()
	if player.drifting and player.drift_time > 0.7 and not _drift_toast:
		_drift_toast = true
		hud.toast("DRIFT")
	elif not player.drifting:
		_drift_toast = false

func _rank() -> Array:
	var ids := range(cars.size())
	ids.sort_custom(func(a: int, b: int) -> bool:
		var fa: float = _finish[a]
		var fb: float = _finish[b]
		if fa >= 0.0 and fb >= 0.0:
			return fa < fb
		if fa >= 0.0 or fb >= 0.0:
			return fa >= 0.0
		return cars[a].progress > cars[b].progress)
	return ids

func _update_order() -> void:
	var ids := _rank()
	var out := []
	var lead := cars[ids[0]].progress
	for k in ids.size():
		var i: int = ids[k]
		if cars[i] == player and state != "finished":
			race_position = k + 1
		out.append({"name": infos[i].name, "color": infos[i].color, "is_player": infos[i].is_player,
			"gap": (lead - cars[i].progress) / maxf(cars[i].vel.length(), 20.0), "progress": cars[i].progress})
	standings = out

func _player_finished() -> void:
	_update_order()
	state = "finished"
	hud.controls.set_active(false)
	hud.visible = false
	var ai := AiDriver.new()
	ai.setup(player, 0.8, 7)
	drivers[cars.size() - 1] = ai
	Sfx.play("win" if race_position == 1 else "lose")

## Rivals still on the road finish for real: their simulation just runs faster than real time.
func _settle(dt: float) -> void:
	for _k in 120:
		var open := false
		for i in cars.size():
			if _finish[i] < 0.0:
				open = true
		if not open or time > 1200.0:
			break
		time += dt
		for i in cars.size():
			if _finish[i] < 0.0:
				var none: Array[CarSim] = []
				cars[i].step(drivers[i].tick(none, dt), dt)
		_rules()
	if _finish.min() < 0.0 and time <= 1200.0:
		return
	_emitted = true
	var pi := cars.size() - 1
	var t: float = _finish[pi]
	var rec: bool = not Game.best.has(track.id) or t < Game.best[track.id]
	if rec:
		Game.best[track.id] = t
	if not Game.best_lap.has(track.id) or _best_lap[pi] < Game.best_lap[track.id]:
		Game.best_lap[track.id] = _best_lap[pi]
	var rows := []
	var ids := _rank()
	for k in ids.size():
		var i: int = ids[k]
		rows.append({"pos": k + 1, "name": infos[i].name, "color": infos[i].color, "is_player": infos[i].is_player,
			"time": _finish[i], "best_lap": _best_lap[i]})
		if i == pi:
			race_position = k + 1
	Game.stats.races += 1
	if race_position == 1:
		Game.stats.wins += 1
	Game.save()
	finished.emit(rows, {"track": track.title, "new_record": rec})

func _process(dt: float) -> void:
	var a := Engine.get_physics_interpolation_fraction()
	for i in cars.size():
		var xf: Transform3D = _prev[i].interpolate_with(_curr[i], a)
		visuals[i].global_transform = xf
		visuals[i].sync(cars[i], inputs[i], dt)
	var pxf := visuals[cars.size() - 1].global_transform
	match state:
		"intro":
			_intro_cam(pxf)
		"finished":
			cam.orbit(pxf.origin, player.yaw + PI * 0.75 + _end_t * 0.32, 5.6, 1.3, 50.0)
		_:
			cam.follow(pxf, player, dt)

func _intro_cam(pxf: Transform3D) -> void:
	var t := _clock
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	if t < 2.0:
		# fly over the grid
		var f := track.frame(track.length + 26.0 - t * 9.0, -2.0 + t)
		cam.fov = 58.0
		cam.global_position = f.origin + Vector3.UP * (4.6 - t * 1.3)
		cam.look_at(track.frame(track.length - 20.0, 0.0).origin + Vector3.UP, Vector3.UP)
	elif t < 3.7:
		# low pass along the player's flank
		var u := (t - 2.0) / 1.7
		cam.fov = 40.0
		cam.global_position = pxf * Vector3(-3.4, 0.55, lerpf(-4.2, -1.2, u))
		cam.look_at(pxf * Vector3(0, 0.55, lerpf(-0.9, 0.2, u)), Vector3.UP)
	else:
		# settle behind the car
		var u := smoothstep(0.0, 1.0, (t - 3.7) / (INTRO - 3.7))
		cam.fov = lerpf(48.0, 62.0, u)
		cam.global_position = pxf * Vector3(lerpf(2.8, 0.0, u), lerpf(0.7, 1.95, u), lerpf(3.8, 5.5, u))
		cam.look_at(pxf * Vector3(0, 0.95, lerpf(0.0, -7.0, u)), Vector3.UP)
