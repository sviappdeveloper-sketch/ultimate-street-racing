extends Node
## Renders every UI screen over a coloured 3D backdrop: -- <suffix>

var suffix := ""

class FakeRace extends Node:
	var player: CarSim
	var position := 2
	var total := 4
	var lap := 1
	var laps := 2
	var time := 83.42
	var lap_time := 31.07
	var standings: Array = []
	var track: TrackData
	var cars: Array[CarSim] = []
	var state := "racing"
	var infos: Array = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		suffix = "_" + args[0]
	if "safe" in suffix:
		UiTheme.debug_safe = Vector4(90, 0, 90, 24)   # notch and gesture bar
	_backdrop()
	await _run()
	get_tree().quit()

func _backdrop() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var mat := ProceduralSkyMaterial.new()
	mat.sky_top_color = Color(0.05, 0.08, 0.28)
	mat.sky_horizon_color = Color(0.95, 0.45, 0.35)
	mat.ground_horizon_color = Color(0.5, 0.3, 0.4)
	mat.ground_bottom_color = Color(0.1, 0.08, 0.14)
	sky.sky_material = mat
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 30, 0)
	add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 2.6, 7.5)
	cam.rotation_degrees = Vector3(-10, 0, 0)
	cam.fov = 60
	add_child(cam)
	_box(Vector3(0, -0.6, -40), Vector3(14, 1, 120), Color(0.25, 0.27, 0.32))
	for i in 12:
		_box(Vector3(0, -0.08, 2 - i * 8.0), Vector3(0.2, 0.02, 3), Color.WHITE)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 10.0, 1.0 + (i % 3), -i * 9.0), Vector3(3, 3 + (i % 3) * 2, 5), Color.from_hsv(fmod(i * 0.13 + side * 0.2 + 1.0, 1.0), 0.5, 0.7))
	_box(Vector3(0, 0.45, 0), Vector3(2.0, 0.55, 4.2), Color(0.02, 0.2, 0.75))
	_box(Vector3(0, 0.95, 0.3), Vector3(1.6, 0.45, 1.8), Color(0.02, 0.08, 0.2))

func _box(p: Vector3, s: Vector3, c: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = s
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = c
	m.material_override = mat
	m.position = p
	add_child(m)

func _wait(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/ui_%s%s.png" % [name, suffix])

func _race() -> FakeRace:
	var r := FakeRace.new()
	r.track = TrackData.create(TrackDefs.BOGAZ)
	var names := [["Kaan", Color(0.85, 0.08, 0.06), 4.0], ["Oyuncu", Color(0.02, 0.2, 0.75), 0.0], ["Derya", Color(0.95, 0.62, 0.05), -1.3], ["Mert", Color(0.8, 0.84, 0.88), -3.8]]
	for i in 4:
		var c := CarSim.new()
		c.setup(Game.CARS[0], r.track)
		var at: float = [520.0, 430.0, 360.0, 180.0][i]
		c.place(at, 0.0)
		r.cars.append(c)
		r.infos.append({"color": names[i][1]})
		r.standings.append({"name": names[i][0], "color": names[i][1], "is_player": i == 1, "gap": [0.0, 4.0, 5.3, 7.8][i], "progress": at})
	r.player = r.cars[1]
	r.player.vel = r.player.forward() * 68.0
	r.player.gear = 4
	r.player.rpm = 0.72
	r.player.nitro = 63.0
	add_child(r)
	return r

func _run() -> void:
	Game.first_run = false
	Game.best = {"bogaz": 164.37}
	var menu := MainMenu.new()
	add_child(menu)
	await _wait(0.5)
	await _shot("menu")
	menu._show_choice()
	await _wait(0.3)
	await _shot("choice")
	menu._choice.queue_free()
	menu._open_settings()
	await _wait(0.4)
	await _shot("settings")
	menu.queue_free()

	var race := _race()
	for scheme in ["wheel", "buttons", "tilt"]:
		Game.settings.control = scheme
		Game.settings.auto_gas = scheme == "tilt"
		var hud := RaceHud.new()
		add_child(hud)
		hud.bind(race)
		race.player.nitro_on = scheme == "buttons"
		race.player.drifting = scheme == "buttons"
		race.player.drift_time = 1.4
		race.player.draft = scheme == "buttons"
		race.player.wrong_way = scheme == "tilt"
		race.lap = 1
		race.position = 2
		await _wait(0.3)
		if scheme == "wheel":
			await _shot("hud_wheel")
			hud.countdown(2)
			await _wait(0.4)
			await _shot("hud_countdown")
			hud.countdown(0)
			await _wait(0.5)
			await _shot("hud_go")
		elif scheme == "buttons":
			race.lap = 2
			for p in [["right", 0], ["nitro", 1]]:
				var ev := InputEventScreenTouch.new()
				ev.index = p[1]
				ev.pressed = true
				ev.position = hud.controls.zone(p[0]).get_center()
				hud.controls.handle_event(ev)
			race.lap = 2
			hud.toast("SON TUR")
			await _wait(0.6)
			await _shot("hud_nitro")
		else:
			hud.controls.sensor_override = Vector3(0, -9.8, 0)
			await _wait(0.2)
			hud.controls.sensor_override = Vector3(2.5, -9.4, 0)
			await _wait(0.5)
			await _shot("hud_tilt")
			var pm := PauseMenu.new()
			add_child(pm)
			await _wait(0.4)
			await _shot("pause")
			pm.queue_free()
		hud.queue_free()
		await _wait(0.1)

	var res := ResultsScreen.new()
	add_child(res)
	res.show_results([
		{"pos": 1, "name": "Oyuncu", "color": Color(0.02, 0.2, 0.75), "is_player": true, "time": 163.02, "best_lap": 80.4},
		{"pos": 2, "name": "Kaan", "color": Color(0.85, 0.08, 0.06), "is_player": false, "time": 164.9, "best_lap": 81.2},
		{"pos": 3, "name": "Derya", "color": Color(0.95, 0.62, 0.05), "is_player": false, "time": 168.11, "best_lap": 82.95},
		{"pos": 4, "name": "Mert", "color": Color(0.8, 0.84, 0.88), "is_player": false, "time": -1.0, "best_lap": 84.0},
	], {"track": "Boğaz Gecesi", "new_record": true})
	await _wait(1.0)
	await _shot("results")
