extends Node
## godot --headless --audio-driver Dummy --path . res://tests/audio_test.tscn
## Drives a player and three rivals through a rev sweep, nitro, braking, drifting, pause and
## teardown, and records the real Master output to /tmp/audio_capture.wav.

var player := CarAudio.new()
var rivals: Array[CarAudio] = []
var sims: Array[CarSim] = []
var inp: Array[CarInput] = []
var cam := Camera3D.new()
var rec := AudioEffectRecord.new()
var t := 0.0
var fails: Array[String] = []
var seen := {}
var was_paused := false

func check(ok: bool, what: String) -> void:
	if not ok and not fails.has(what):
		fails.append(what)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var track: TrackData = load("res://scripts/core/track_data.gd").create(load("res://scripts/core/track_defs.gd").BOGAZ)
	add_child(cam)
	for i in 4:
		var s := CarSim.new()
		s.setup(Game.CARS[0], track)
		s.place(20.0 - i * 6.0, -3.0 + i * 2.0)
		sims.append(s)
		inp.append(CarInput.new())
		var a := player if i == 0 else CarAudio.new()
		a.process_mode = Node.PROCESS_MODE_PAUSABLE
		a.setup(i == 0)
		add_child(a)
		if i > 0:
			rivals.append(a)
	AudioServer.add_bus_effect(0, rec)
	rec.set_recording_active(true)
	for n in Sfx.NAMES:
		check(Sfx._streams.has(n), "missing sound " + n)
	check(AudioServer.get_bus_index("Music") > 0 and AudioServer.get_bus_index("Sfx") > 0, "buses")
	check(AudioServer.get_bus_index("Engine") > 0, "Engine bus")
	Game.settings["engine"] = 0.0
	Game.settings_changed.emit()
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Engine")), "engine 0 does not mute")
	check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sfx")), "engine setting mutes Sfx")
	Game.settings["engine"] = 0.9
	Game.settings_changed.emit()
	check(player._on[0].bus == "Engine" and player._wind.bus == "Sfx", "loop buses")
	check(rivals[0]._on[0].bus == "Engine", "rival engine bus")
	_static_checks()
	Sfx.ambience("rain")
	Sfx.music("menu")

## Every set loads, every name exists, and no rev ever needs a playback rate outside 0.8..1.26.
func _static_checks() -> void:
	for key in CarAudio.ENGINES:
		var spec: Dictionary = CarAudio.ENGINES[key]
		var points: Array[float] = []
		points.assign(spec.rpm)
		var rpm: float = spec.idle
		while rpm <= spec.red * 1.01:
			var w := CarAudio.layer_weights(rpm, points)
			var power := 0.0
			var layers := 0
			for i in points.size():
				power += w[i] * w[i]
				if w[i] > 0.01:
					layers += 1
					var rate := rpm / points[i]
					check(rate >= 0.799 and rate <= 1.261, "%s rate %.2f at %.0f rpm" % [key, rate, rpm])
			check(absf(power - 1.0) < 0.001 and layers <= 2, "%s weights at %.0f rpm" % [key, rpm])
			rpm += 25.0
		var a := CarAudio.new()
		add_child(a)
		a.setup(true, key)
		check(a.engine == key and a._on.size() == points.size() and a._off.size() == points.size(), "set " + key)
		a.setup(false, key, true)
		check(a._siren != null and a._off.is_empty(), "police rival " + key)
		a.free()
	for car in Game.CARS:
		check(CarAudio.ENGINES.has(car.engine), "no sound set " + car.engine)
	for m in ["menu", "race", "race2", "race3", "race4", "chase", "story", "free"]:
		check(ResourceLoader.exists("res://assets/audio/music_%s.ogg" % m), "music " + m)
	for amb in ["rain", "wind", "storm", "city", "sea"]:
		check(ResourceLoader.exists("res://assets/audio/%s.ogg" % amb), "ambience " + amb)
	Sfx.space("tunnel")
	check(AudioServer.is_bus_effect_enabled(Sfx._reverb_bus, Sfx._reverb_slot), "tunnel reverb off")
	Sfx.space("open")

func _physics_process(dt: float) -> void:
	t += dt
	if t > 1.5 and t - dt <= 1.5:
		Sfx.music("race")
		Sfx.play("count")
	if t > 2.5 and t - dt <= 2.5:
		Sfx.play("go")
		for s in sims:
			s.frozen = false
	# steer along the road; scripted pedals for the player
	for i in 4:
		var s := sims[i]
		var c := inp[i]
		var tg: Vector3 = s.track.frame(s.s + 14.0 + s.vel.length() * 0.25, 0.0).origin
		var d := tg - s.pos
		c.steer = clampf(wrapf(s.yaw - atan2(-d.x, -d.z), -PI, PI) * 2.5, -1.0, 1.0)
		c.throttle = 1.0 if t < 13.0 or i > 0 or t > 16.5 else 0.0
		c.brake = 1.0 if i == 0 and t > 15.0 and t < 16.0 else 0.0
		c.nitro = i == 0 and t > 9.0 and t < 11.0
		if i == 0 and t < 2.5:
			c.throttle = 1.0 if t > 1.0 and t < 2.0 else 0.0
		if i == 0 and t > 18.0 and t < 19.5:
			c.steer = 1.0                     # into the wall
		if not get_tree().paused:
			s.step(c, dt)
	cam.global_position = sims[0].pos - sims[0].forward() * 7.0 + Vector3(0, 2.5, 0)
	# stage 2 events injected on top of the drive
	var ev := int(round(t * 60))
	if ev == 560:
		sims[0].ev_nitro_up = 2
	if ev == 600:
		sims[0].ev_nitro_up = 3
	if ev == 640:
		sims[0].ev_nitro_up = -1
		sims[0].ev_bottle = true
		sims[0].ev_trick = 1
		sims[0].ev_knock = true
		sims[1].ev_wreck = true
	if ev == 720:
		sims[0].ev_wreck = true
	if not get_tree().paused:
		player.sync(sims[0], dt)
		player.sync(sims[0], dt)      # a repeated sync must not double the sounds
		for i in 3:
			rivals[i].sync(sims[i + 1], dt)
	for p in player.get_children():
		if not p.stream_paused and p.playing:
			seen[p.stream.get_length()] = true
	if sims[0].nitro_on:
		seen["nitro"] = true
	if sims[0].ev_shift:
		seen["shift"] = true
	if sims[0].ev_hit > 1.5:
		seen["hit"] = true
	if int(t * 60) % 60 == 0:
		print("t=%4.1f kmh=%3.0f gear=%d rpm=%4.0f load=%.2f duck=%.2f" % [t, sims[0].kmh(), sims[0].gear,
			player.engine_rpm, player.load_amount, Sfx._duck])
	for p in Sfx._pool + Sfx._ui_pool:
		if p.playing and p.stream != null:
			var n: String = p.stream.resource_path.get_file().get_basename()
			for suffix in ["_1", "_2", "_3", "_4"]:
				n = n.trim_suffix(suffix)
			seen[n] = true
	if ev == 721:
		var count := 0
		for p in Sfx._pool:
			if p.playing and Sfx._streams["wreck"].has(p.stream):
				count += 1
		check(count == 1, "wreck played %d times" % count)
	if ev == 900:
		check(Sfx._amb.playing, "rain not playing")
		sims[3].out = true
		sims[0].out = true
	if ev == 1020:
		check(player._all.all(func(p): return p.stream_paused), "eliminated car still audible")
		sims[0].out = false
		sims[3].out = false
	if t > 10.0 and t < 10.1:
		check(Sfx._duck < 0.75, "music not ducked under nitro")
		check(not player._nitro.stream_paused, "nitro loop silent")
	if t > 20.0 and not was_paused:
		was_paused = true
		get_tree().paused = true
		Sfx.play("click")
		Game.settings["sfx"] = 0.0
		Game.settings_changed.emit()
		check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Sfx")), "sfx 0 does not mute")
		Game.settings["sfx"] = 0.9
		Game.settings_changed.emit()
	if t > 21.0 and get_tree().paused:
		check(not Sfx._pool[0].can_process(), "game sounds do not pause")
		get_tree().paused = false
		Sfx.music("")
		Sfx.ambience("")
	if t > 22.6:
		_finish()

func _finish() -> void:
	set_physics_process(false)
	rec.set_recording_active(false)
	var wav := rec.get_recording()
	if wav != null:
		wav.save_to_wav("/tmp/audio_capture.wav")
	check(wav != null and wav.data.size() > 100000, "nothing was mixed")
	for k in ["nitro", "shift", "hit", "nitro_perfect", "nitro_storm", "nitro_miss", "bottle", "trick", "knock", "wreck", "eliminated"]:
		check(seen.has(k), "scenario never produced " + k)
	check(not Sfx._amb.playing, "rain still playing after ambience(\"\")")
	for m in Sfx._music:
		check(not m.playing, "music still playing after music(\"\")")
	# leaving the tree must stop everything, re-entering must restart it
	remove_child(player)
	check(player._all.all(func(p): return not p.has_stream_playback()), "still playing outside the tree")
	add_child(player)
	await get_tree().process_frame
	await get_tree().process_frame
	check(player._all.all(func(p): return p.has_stream_playback()), "did not restart after re-entering")
	player.setup(true)
	check(player.get_child_count() == player._all.size(), "setup twice leaks players")
	for a in rivals:
		a.queue_free()
	player.queue_free()
	for p in Sfx._pool + Sfx._ui_pool:
		p.stop()
	# give the audio server time to drop its playbacks before quitting
	await get_tree().create_timer(0.5).timeout
	print("AUDIO TEST ", "PASS" if fails.is_empty() else "FAIL " + str(fails))
	get_tree().quit(0 if fails.is_empty() else 1)
