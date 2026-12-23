extends Node
## Renders every UI screen over a simple 3D backdrop into shots/ui2_*.png.
## xvfb-run -a -s "-screen 0 2000x960x24" godot --path . --rendering-method gl_compatibility --resolution 1600x720 res://tests/ui_shots.tscn -- [sizes|safe] [group...]
## groups: menu settings mp hud end  (none = all)

const FakeNet := preload("res://tests/ui_fake_net.gd")

var suffix := ""
var groups: PackedStringArray = []
var _cam: Camera3D

class FakeRace extends Node:
	var player: CarSim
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
	var mode := "klasik"
	var elim_left := -1.0
	var is_net := false
	var net_status := ""
	var ping := -1
	var tags: Array = []

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a == "safe":
			UiTheme.debug_safe = Vector4(90, 0, 90, 24)
			suffix += "_safe"
		elif a.begins_with("@"):
			suffix += "_" + a.substr(1)
		else:
			groups.append(a)
	_backdrop()
	var saved: Dictionary = Game.settings.duplicate()
	var saved_race: Dictionary = Game.race_opts.duplicate()
	var first := Game.first_run
	Game.settings.merge(Game.DEFAULTS, true)
	Game.first_run = false
	await _wait(0.2)
	if _want("menu"):
		await _menu()
	if _want("settings"):
		await _settings()
	if _want("mp"):
		await _mp()
	if _want("hud"):
		await _hud()
	if _want("end"):
		await _end()
	Game.settings.merge(saved, true)
	Game.race_opts.merge(saved_race, true)
	Game.first_run = first
	Game.save()
	get_tree().quit()

func _want(g: String) -> bool:
	return groups.is_empty() or groups.has(g)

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
	_cam = Camera3D.new()
	_cam.position = Vector3(0, 2.6, 7.5)
	_cam.rotation_degrees = Vector3(-10, 0, 0)
	_cam.fov = 60
	add_child(_cam)
	_box(Vector3(0, -0.6, -40), Vector3(14, 1, 120), Color(0.25, 0.27, 0.32))
	for i in 12:
		_box(Vector3(0, -0.08, 2 - i * 8.0), Vector3(0.2, 0.02, 3), Color.WHITE)
		for side in [-1.0, 1.0]:
			_box(Vector3(side * 10.0, 1.0 + (i % 3), -i * 9.0), Vector3(3, 3 + (i % 3) * 2, 5), Color.from_hsv(fmod(i * 0.13 + side * 0.2 + 1.0, 1.0), 0.5, 0.7))
	_box(Vector3(0, 0.45, 0), Vector3(2.0, 0.55, 4.2), Color(0.02, 0.2, 0.75))
	_box(Vector3(0, 0.95, 0.3), Vector3(1.6, 0.45, 1.8), Color(0.02, 0.08, 0.2))
	_box(Vector3(-3.2, 0.45, -14), Vector3(2.0, 0.55, 4.2), Color(0.8, 0.08, 0.06))
	_box(Vector3(3.2, 0.45, -30), Vector3(2.0, 0.55, 4.2), Color(0.9, 0.6, 0.05))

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
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/ui2_%s%s.png" % [name, suffix])

func _menu() -> void:
	Game.best = {Game.record_key("bogaz", Game.race_opts): 164.37}
	var menu := MainMenu.new()
	add_child(menu)
	await _wait(0.5)
	await _shot("menu")
	menu._open_setup()
	await _wait(0.4)
	await _shot("setup")
	menu._close_setup()
	if suffix == "":
		menu._show_choice()
		await _wait(0.3)
		await _shot("choice")
	menu.queue_free()

func _settings() -> void:
	SettingsPanel.tab = 0
	var s := SettingsPanel.new()
	add_child(s)
	await _wait(0.4)
	await _shot("set_kontrol")
	if suffix == "":
		for t in [1, 2, 3, 4]:
			s.show_tab(t)
			await _wait(0.15)
			await _shot("set_" + ["yardim", "goruntu", "ses", "oyuncu"][t - 1])
		s.show_tab(2)
		await get_tree().process_frame
		s.list.set_scroll(9999.0)
		await _wait(0.15)
		await _shot("set_goruntu_alt")
		UiWidgets.KeyboardLift.debug_height = 420.0
		s.show_tab(4)
		await get_tree().process_frame
		s.name_box.grab_focus()
		await _wait(0.3)
		await _shot("set_klavye")
		s.name_box.release_focus()
		UiWidgets.KeyboardLift.debug_height = -1.0
	s.queue_free()
	await _wait(0.1)

func _mp() -> void:
	Game.settings.player = "Oyuncu"
	var net := FakeNet.new()
	var m := MultiplayerScreen.new()
	m.bind(net)
	add_child(m)
	await _wait(0.3)
	if suffix == "":
		await _shot("mp_choose")
		net.internet = false
		m._sync()
		m.show_page("choose")
		await _wait(0.2)
		await _shot("mp_choose_wifi")
		net.internet = true
		m.lan = false
		net.create(false)
		await _wait(0.2)
		await _shot("mp_connecting")
		net._go("idle")
		m.show_page("code")
		for ch in "K7M":
			m.type_char(ch)
		await _wait(0.2)
		await _shot("mp_code")
		m.error = "Oda bulunamadı. Kodu kontrol et."
		m._boxes.queue_redraw()
		await _wait(0.2)
		await _shot("mp_code_error")
		m.lan = true
		m.show_page("code")
		for ch in "K7M2QXD":
			m.type_char(ch)
		await _wait(0.2)
		await _shot("mp_code_lan")
		m.lan = false
	net.opened(false, 0, 0)
	net.add(1, "Kaan", 1, true, 62)
	net.add(2, "Elif Nur Yıldız", 3, false, 190)
	await _wait(0.2)
	m.share()
	net.chat.emit(1, 1)
	await _wait(0.25)
	await _shot("mp_lobby_host")
	if suffix == "":
		net.add(3, "Mert", 7, true, 40)
		net.room.players[3].connected = false
		net.room.you = 1
		net.room_changed.emit()
		m.toast.modulate.a = 0.0
		await _wait(0.2)
		await _shot("mp_lobby_guest")
		m.open_options()
		await _wait(0.2)
		await _shot("mp_options_guest")
		m.back()
		net.room.you = 0
		net.room_changed.emit()
		m.open_options()
		await _wait(0.2)
		await _shot("mp_options_host")
		m.back()
		net.opened(true, 0, 0)
		await _wait(0.2)
		await _shot("mp_lobby_lan")
	m.queue_free()
	await _wait(0.1)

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
		r.standings.append({"name": names[i][0], "color": names[i][1], "is_player": i == 1, "gap": [0.0, 4.0, 5.3, 7.8][i], "progress": at, "out": false})
	r.player = r.cars[1]
	r.player.vel = r.player.forward() * 68.0
	r.player.gear = 4
	r.player.rpm = 0.72
	r.player.nitro = 63.0
	r.tags = [{"pos": Vector3(-3.2, 1.6, -14), "name": "Kaan", "color": names[0][1], "dist": 22.0},
		{"pos": Vector3(3.2, 1.6, -30), "name": "Derya", "color": names[2][1], "dist": 38.0}]
	add_child(r)
	return r

func _nitro(sim: CarSim, level: int, t: float, full := false, locked := false) -> void:
	sim.nitro_level = level
	sim.nitro_t = t
	sim.nitro_full = full
	sim.nitro_locked = locked
	sim.nitro_on = level > 0

func _touch(hud: RaceHud, finger: int, role: String) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = finger
	ev.pressed = true
	ev.position = hud.controls.zone(role).get_center()
	hud.controls.handle_event(ev)

func _hud() -> void:
	var plans := [["buttons", false, 1.0], ["easy", false, 1.0], ["easy", true, 1.3], ["wheel", false, 1.3], ["buttons", true, 1.3], ["tilt", false, 1.0]]
	if suffix != "":
		plans = [["buttons", false, 1.0], ["easy", false, 1.0]]
	for plan in plans:
		var scheme: String = plan[0]
		var lefty: bool = plan[1]
		Game.settings.control = scheme
		Game.settings.lefty = lefty
		Game.settings.btn_scale = plan[2]
		Game.settings.auto_gas = scheme == "tilt"
		var tag := "hud_%s%s%s" % [scheme, "_solak" if lefty else "", "_buyuk" if plan[2] > 1.0 else ""]
		var race := _race()
		var hud := RaceHud.new()
		add_child(hud)
		hud.bind(race)
		await _wait(0.4)
		await _shot(tag)
		# timing window open, on the run
		_nitro(race.player, 1, 0.80)
		race.player.nitro = 58.0
		hud.controls._hint_t = 0.0
		await _wait(0.3)
		await _shot(tag + "_tam")
		if scheme == "easy" and not lefty:
			_nitro(race.player, 1, 0.18, true)
			race.player.nitro = 96.0
			await _wait(0.2)
			await _shot(tag + "_firtina")
			_nitro(race.player, 3, 0.3, true, true)
			await _wait(0.45)
			await _shot(tag + "_firtina_ok")
		if scheme == "buttons" and not lefty:
			_nitro(race.player, 2, 0.85, false, true)
			_touch(hud, 0, "right")
			_touch(hud, 1, "gas")
			await _wait(0.45)
			await _shot(tag + "_tam_ok")
			_nitro(race.player, 0, 0.0)
			race.mode = "eleme"
			race.elim_left = 4.0
			race.is_net = true
			race.ping = 74
			race.net_status = "Bağlantı koptu, yeniden bağlanılıyor…"
			race.standings[3].out = true
			Game.settings.unit = "mph"
			hud.toast("SON TUR")
			await _wait(0.5)
			await _shot("hud_eleme_net")
			Game.settings.unit = "kmh"
			race.mode = "zaman"
			race.net_status = ""
			race.is_net = false
			race.standings = [race.standings[1]]
			race.total = 1
			await _wait(0.4)
			await _shot("hud_zaman")
		hud.queue_free()
		race.queue_free()
		await _wait(0.1)

func _end() -> void:
	var pm := PauseMenu.new()
	pm.setup(true)
	add_child(pm)
	await _wait(0.4)
	await _shot("menu_online")
	pm.queue_free()
	var res := ResultsScreen.new()
	add_child(res)
	res.show_results([
		{"pos": 1, "name": "Kaan", "color": Color(0.85, 0.08, 0.06), "is_player": false, "time": 163.02, "best_lap": 80.4},
		{"pos": 2, "name": "Oyuncu", "color": Color(0.02, 0.2, 0.75), "is_player": true, "time": 164.9, "best_lap": 81.2},
		{"pos": 3, "name": "Derya", "color": Color(0.95, 0.62, 0.05), "is_player": false, "time": -1.0, "best_lap": 82.95, "out": true},
		{"pos": 4, "name": "Mert", "color": Color(0.8, 0.84, 0.88), "is_player": false, "time": -1.0, "best_lap": -1.0, "left": true},
	], {"track": "Boğaz Gecesi", "new_record": false, "is_net": true, "mode": "eleme"})
	await _wait(1.0)
	await _shot("results_net")
