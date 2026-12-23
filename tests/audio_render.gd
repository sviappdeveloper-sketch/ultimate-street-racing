extends Node
## godot --headless --audio-driver Dummy --path . res://tests/audio_render.tscn
## Records what the game really mixes: a rev sweep (load up, then overrun) for every engine set and
## a driven lap, through CarAudio. Writes /tmp/audio_render/*.wav and *.csv for tests/audio_analyze.py.

const OUT := "/tmp/audio_render/"
const UP := 9.0
const DOWN := 4.0
const LAP := 45.0
const HOLD := 1.6

var rec := AudioEffectRecord.new()
var audio: CarAudio
var rivals: Array[CarAudio] = []
var sim: CarSim
var sims: Array[CarSim] = []
var drivers: Array[AiDriver] = []
var sets: Array = CarAudio.ENGINES.keys()
var index := -1
var t := 0.0
var log_rows: PackedStringArray = []
var usec := 0
var calls := 0
var peak_voices := 0
var holds: Array[float] = []
var voice_sum := 0

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	add_child(Camera3D.new())
	AudioServer.add_bus_effect(0, rec)
	Sfx.music("")
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), true)     # sweeps: the engine alone
	_next()

func _next() -> void:
	if audio != null:
		_save(sets[index])
		audio.free()
	index += 1
	t = 0.0
	if index >= sets.size():
		_start_lap()
		return
	audio = CarAudio.new()
	add_child(audio)
	audio.setup(true, sets[index])
	sim = CarSim.new()
	sim.frozen = false
	sim.gear = 3
	sim.rpm = 0.14
	rec.set_recording_active(true)
	# steady revs: every loop point and the middle of every cross-fade
	holds.clear()
	var spec: Dictionary = CarAudio.ENGINES[sets[index]]
	for i in spec.rpm.size():
		holds.append(clampf(spec.rpm[i], spec.idle, spec.red))
		if i + 1 < spec.rpm.size():
			var a: float = maxf(spec.rpm[i + 1] * 0.75, spec.rpm[i])
			var b: float = minf(spec.rpm[i] * 1.35, spec.rpm[i + 1])
			holds.append(clampf(sqrt(a * b), spec.idle, spec.red))

func _start_lap() -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Sfx"), false)
	var track: TrackData = load("res://scripts/core/track_data.gd").create(load("res://scripts/core/track_defs.gd").BOGAZ)
	var tunnel_at := 0.0
	for z in track.zones:
		if z.name == "tunnel":
			tunnel_at = z.from
	for i in 4:
		var s := CarSim.new()
		s.setup(Game.CARS[5], track)
		s.place(tunnel_at - 700.0 - i * 9.0, -3.0 + i * 2.0)
		s.frozen = false
		s.vel = s.forward() * 30.0
		sims.append(s)
		var d := AiDriver.new()
		d.setup(s, 0.97 - 0.02 * i, 3 + i)
		drivers.append(d)
		var a := CarAudio.new()
		add_child(a)
		a.setup(i == 0, ["v10", "v8f", "i6t", "v8m"][i], i == 3)
		if i == 0:
			audio = a
		else:
			rivals.append(a)
	sim = sims[0]
	rec.set_recording_active(true)

func _physics_process(dt: float) -> void:
	t += dt
	if index < sets.size():
		var up := t < UP
		var hold := -1
		if t < UP + DOWN:
			sim.rpm = lerpf(0.14, 0.96, t / UP) if up else lerpf(0.96, 0.2, (t - UP) / DOWN)
			var v := lerpf(10.0, 70.0, t / UP) if up else 70.0 - (t - UP) * 9.0
			sim.vel = Vector3(0, 0, -v)
		else:
			hold = int((t - UP - DOWN) / HOLD)
			if hold >= holds.size():
				_next()
				return
			var spec: Dictionary = CarAudio.ENGINES[sets[index]]
			sim.rpm = minf(0.97, 0.14 + 0.86 * (holds[hold] - spec.idle) / (spec.red - spec.idle))
			sim.vel = Vector3(0, 0, -sim.vmax)     # flat out: full load
		audio.sync(sim, dt)
		log_rows.append("%.3f,%.0f,%.2f,%d" % [t, audio.engine_rpm, audio.load_amount, hold])
		peak_voices = maxi(peak_voices, audio.voices())
		return
	var cars: Array[CarSim] = sims
	for i in 4:
		var c := drivers[i].tick(cars, dt)
		sims[i].step(c, dt)
	get_viewport().get_camera_3d().global_position = sim.pos - sim.forward() * 7.0 + Vector3(0, 2.5, 0)
	var t0 := Time.get_ticks_usec()
	audio.sync(sim, dt)
	for i in 3:
		rivals[i].sync(sims[i + 1], dt)
	usec += Time.get_ticks_usec() - t0
	calls += 1
	var v_now := audio.voices()
	for a in rivals:
		v_now += a.voices()
	voice_sum += v_now
	peak_voices = maxi(peak_voices, v_now)
	log_rows.append("%.3f,%.0f,%.2f,%.0f,%.2f,%s,%d" % [t, audio.engine_rpm, audio.load_amount, sim.kmh(),
		audio._slip(sim, sim.vel.length()), audio._space, v_now])
	if t >= LAP:
		_save("lap")
		print("lap: CarAudio.sync for 4 cars %.0f us per tick, voices mean %.1f peak %d" % [float(usec) / calls,
			float(voice_sum) / calls, peak_voices])
		set_physics_process(false)
		audio.queue_free()
		for a in rivals:
			a.queue_free()
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()

func _save(name: String) -> void:
	rec.set_recording_active(false)
	var wav := rec.get_recording()
	wav.save_to_wav(OUT + name + ".wav")
	FileAccess.open(OUT + name + ".csv", FileAccess.WRITE).store_string("\n".join(log_rows))
	log_rows.clear()
	print("recorded ", name, " peak voices so far ", peak_voices)
