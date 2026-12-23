extends Node
## godot --headless --audio-driver Dummy --path . res://tests/audio_preview.tscn   (runs in real time)
## Plays a scripted tour of the game audio through the real mix and records Master, Music and Engine
## to /tmp/audio_preview/: menu music, a race start, nitro, a crash, a police chase, two more engines.

const OUT := "/tmp/audio_preview/"
const RACE := 10.0
const CHASE := 37.0
const SOLO_A := 52.0
const SOLO_B := 60.0
const END := 68.0

var recs := {}
var cars: Array[CarAudio] = []
var sims: Array[CarSim] = []
var drivers: Array[AiDriver] = []
var cam := Camera3D.new()
var track: TrackData
var t := 0.0
var stage := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	add_child(cam)
	track = load("res://scripts/core/track_data.gd").create(load("res://scripts/core/track_defs.gd").BOGAZ)
	for bus in ["Master", "Music", "Engine"]:
		var r := AudioEffectRecord.new()
		var i := AudioServer.get_bus_index(bus)
		AudioServer.add_bus_effect(i, r, 0 if bus != "Master" else -1)
		r.set_recording_active(true)
		recs[bus] = r
	Sfx._rotation = -1
	Sfx.music("menu")

func _clear() -> void:
	for a in cars:
		a.free()
	cars.clear()
	sims.clear()
	drivers.clear()

func _grid(list: Array, engines: Array, police: Array, speed: float) -> void:
	_clear()
	for i in list.size():
		var s := CarSim.new()
		s.setup(Game.CARS[list[i]], track)
		s.place(60.0 - i * 9.0, -2.5 + 2.5 * (i % 3))
		s.frozen = speed <= 0.0
		s.vel = s.forward() * speed
		sims.append(s)
		var d := AiDriver.new()
		d.setup(s, 1.0 - 0.015 * i, 3 + i)
		drivers.append(d)
		var a := CarAudio.new()
		add_child(a)
		a.setup(i == 0, engines[i], police[i])
		cars.append(a)

func _physics_process(dt: float) -> void:
	var before := t
	t += dt
	if stage == 0 and t >= RACE:
		stage = 1
		Sfx.music("race")
		_grid([5, 3, 4], ["v10", "i6t", "v8f"], [false, false, false], 0.0)
	for k in 3:
		if before < RACE + 1.0 + k and t >= RACE + 1.0 + k:
			Sfx.play("count")
	if stage == 1 and t >= RACE + 4.0:
		stage = 2
		Sfx.play("go")
		for s in sims:
			s.frozen = false
	if stage == 2 and t >= CHASE:
		stage = 3
		Sfx.music("chase")
		_grid([5, 6, 4], ["v10", "v8m", "v8f"], [false, true, true], 38.0)
		sims[1].place(48.0, 1.5)
		sims[2].place(40.0, -2.0)
		for s in sims:
			s.vel = s.forward() * 38.0
	if stage == 3 and t >= SOLO_A:
		stage = 4
		Sfx.music("")
		_grid([1], ["v8m"], [false], 0.0)
	if stage == 4 and t >= SOLO_B:
		stage = 5
		_grid([7], ["f1v6"], [false], 0.0)
	if (stage == 4 or stage == 5):
		var from := SOLO_A if stage == 4 else SOLO_B
		sims[0].frozen = t < from + 1.8
	var all: Array[CarSim] = sims
	for i in sims.size():
		var c := drivers[i].tick(all, dt)
		if stage == 2 and i == 0 and t > RACE + 12.0 and t < RACE + 15.0:
			c.nitro = true
			sims[0].nitro = 1.0
		if (stage == 4 or stage == 5):
			var from := SOLO_A if stage == 4 else SOLO_B
			c.nitro = false
			c.throttle = 1.0 if t > from + 1.8 and t < from + 6.3 else 0.0
			if t < from + 1.8:
				c.throttle = 1.0 if (t > from + 0.7 and t < from + 1.2) else 0.0
		sims[i].step(c, dt)
	if stage == 2:
		if before < RACE + 21.0 and t >= RACE + 21.0:
			sims[0].ev_hit = 7.0
		if before < RACE + 23.5 and t >= RACE + 23.5:
			sims[0].ev_hit = 16.0
			sims[0].ev_wreck = true
	for i in cars.size():
		cars[i].sync(sims[i], dt)
	if not sims.is_empty():
		cam.global_position = sims[0].pos - sims[0].forward() * 7.0 + Vector3(0, 2.5, 0)
	if t >= END:
		set_physics_process(false)
		for bus in recs:
			recs[bus].set_recording_active(false)
			recs[bus].get_recording().save_to_wav(OUT + bus.to_lower() + ".wav")
		_clear()
		Sfx.music("")
		await get_tree().create_timer(1.5).timeout
		get_tree().quit()
