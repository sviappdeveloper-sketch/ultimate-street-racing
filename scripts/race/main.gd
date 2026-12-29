extends Node
## Application flow: loading -> menu with showroom -> race -> results.

const TEST_BUILD := true   # shows the frame rate so testers can report it

var track: TrackData
var world: Node3D          # TrackWorld, or CityWorld for a race on the city's streets
var race: Race
var city: CityRide
var _city_map: CityMap       # the open city's road graph, built once
var menu: MainMenu
var showroom: Node3D
var show_car: CarVisual
var show_cam: ChaseCamera
var overlay: CanvasLayer
var fade: ColorRect
var _load_label: Label
var _logo: TextureRect
var _intro_bits: Array[Node] = []
var _garage := false
var _studio: Studio
var _angle := 0.6
var _spot: Transform3D
var net: NetClient
var _net_pause: Node
var mp: Node            # MultiplayerScreen
var _last_opts := {}
var _busy := false
var _building := false
var _country_map: CityMap    # the long roads outside the city, for the chase nights
var _fps: Label
var _fps_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	if OS.has_feature("mobile") and not OS.has_feature("magaza") and not Game.stats.has("deneme17"):
		# trial build: the new car and the new motorway are ready at the first start
		Game.stats["deneme17"] = 1
		if not Game.owned.has("falkon"):
			Game.give_car("falkon")
		Game.owned.falkon.paint = 6
		Game.select_car("falkon")
		Game.set_race_opt("track", "oto_sehir")
		Game.save()
	overlay = CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	fade = ColorRect.new()
	fade.color = Color(0.02, 0.025, 0.05)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.theme = UiTheme.theme()
	overlay.add_child(fade)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/intro_art.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.set_anchors_preset(Control.PRESET_FULL_RECT)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.add_child(logo)
	_logo = logo
	var l := Label.new()
	l.text = "Yükleniyor…"
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	fade.add_child(l)
	if TEST_BUILD and not OS.has_feature("magaza"):
		_fps = Label.new()
		_fps.theme = UiTheme.theme()
		_fps.add_theme_font_size_override("font_size", 16)
		_fps.modulate = Color(1, 1, 1, 0.55)
		_fps.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 1)
		_fps.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_fps.position.x += 260.0
		overlay.add_child(_fps)
	await get_tree().process_frame
	await get_tree().process_frame
	l.visible = false
	_load_label = l
	_open_track("bogaz")         # built on another thread while the opening picture moves
	await _intro()
	l.visible = true
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	l.offset_bottom = -40
	while _building:
		await get_tree().process_frame
	l.visible = false
	_logo.visible = false
	for c in _intro_bits:
		c.queue_free()
	_intro_bits.clear()
	net = NetClient.new()
	add_child(net)
	net.race_starting.connect(_start_net_race)
	net.state_changed.connect(_on_net_state)
	net.failed.connect(_on_net_failed)
	open_menu()

## Opening: the start picture (the same as the boot splash) comes alive. Speed streaks run across,
## the name slides in and lights up, the city slowly comes closer. About 1.7 seconds.
func _intro() -> void:
	var vs := get_viewport().get_visible_rect().size
	var k := minf(vs.x / 1560.0, vs.y / 720.0)
	var o := (vs - Vector2(1560, 720) * k) * 0.5
	_logo.pivot_offset = vs * 0.5
	create_tween().tween_property(_logo, "scale", Vector2(1.05, 1.05), 2.4).set_trans(Tween.TRANS_SINE)
	for i in 6:
		var bar := ColorRect.new()
		bar.color = Color(UiTheme.ACCENT, 0.85) if i % 2 == 0 else Color(1, 1, 1, 0.55)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.size = Vector2((260 + i * 40) * k, (6 if i % 2 == 0 else 3) * k)
		bar.position = o + Vector2(-300 - i * 30, 236 + i * 34) * k
		fade.add_child(bar)
		_intro_bits.append(bar)
		var t := create_tween()
		t.tween_interval(i * 0.05)
		t.tween_property(bar, "position:x", o.x + 1100 * k, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(bar, "modulate:a", 0.0, 0.1)
	var mark := UiWidgets.Wordmark.new()
	mark.theme = UiTheme.theme()
	mark.scale = Vector2(k, k) * 1.05
	mark.position = o + Vector2(-500, 270) * k
	mark.modulate.a = 0.0
	fade.add_child(mark)
	_intro_bits.append(mark)
	var t2 := create_tween()
	t2.tween_interval(0.25)
	t2.tween_property(mark, "position:x", o.x + 72 * k, 0.55).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t2.parallel().tween_property(mark, "modulate:a", 1.0, 0.3)
	t2.tween_property(mark, "modulate", Color(1.8, 1.8, 1.8, 1.0), 0.08)
	t2.tween_property(mark, "modulate", Color.WHITE, 0.35)
	await get_tree().create_timer(1.7).timeout

const TIPS := [
	"Nitroya ikinci kez tam zamanında basarsan TAM NİTRO olur.",
	"Depo doluyken nitroya hızlıca iki kez bas: FIRTINA.",
	"Virajda frene kısa dokun, araba drifte girsin. Drift nitro doldurur.",
	"Düz giderken frene iki kez dokun: araba kendi etrafında döner.",
	"Mor rampalar arabayı havada çevirir, temiz inersen nitro kazanırsın.",
	"Trafikteki araçların dibinden geçersen nitro kazanırsın.",
	"Güçlü nitroyla rakibe çarparsan onu devirirsin.",
	"Çivi şeridine basan araç üç saniye yavaşlar. Kalkan onu durdurur.",
]

## Builds another track only when it is really needed. The old one is freed first to save memory.
func _load_track(id: String) -> void:
	if track != null and track.id == id and is_instance_valid(world):
		return
	_drop_world()
	_take(_make_track(id))

## The same without freezing the picture: everything heavy happens on a worker thread.
func _open_track(id: String) -> void:
	if track != null and track.id == id and is_instance_valid(world):
		return
	_building = true
	_drop_world()
	var box := []
	var job := WorkerThreadPool.add_task(func() -> void: box.append(_make_track(id)), true, "track")
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	_take(box[0])
	await get_tree().process_frame
	_building = false

func _drop_world() -> void:
	if is_instance_valid(world):
		remove_child(world)
		world.free()

func _take(made: Array) -> void:
	track = made[0]
	world = made[1]
	add_child(world)

## [TrackData, world node outside the tree]. Runs on any thread.
func _make_track(id: String) -> Array:
	var def := TrackDefs.get_def(id)
	var t := TrackData.create(def)
	if def.get("city", false):
		if _city_map == null:
			var m := CityMap.new()
			m.build()
			_city_map = m
		var cw := CityWorld.new()
		cw.process_mode = Node.PROCESS_MODE_PAUSABLE
		cw.build(_city_map, str(def.get("tod", "aksam")))
		cw.setup_route(t, def)
		return [t, cw]
	var tw: TrackWorld = RealWorld.new() if def.get("real", false) else TrackWorld.new()
	tw.process_mode = Node.PROCESS_MODE_PAUSABLE
	tw.build(t)
	return [t, tw]

## Keeps the loading screen up until the picture runs evenly: the first frames prepare materials and effects.
func _settle(cars: Array) -> void:
	for c in cars:
		c.warm_up(true)
	var good := 0
	var t0 := Time.get_ticks_msec()
	var last := t0
	while good < 6 and Time.get_ticks_msec() - t0 < 2500:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		good = good + 1 if now - last < 40 else 0
		last = now
		if now - t0 > 250:
			for c in cars:
				if is_instance_valid(c):
					c.warm_up(false)
			cars = []
	for c in cars:
		if is_instance_valid(c):
			c.warm_up(false)

## Loading screen with the name of the track and a tip, then the build itself.
func _travel(id: String) -> void:
	if track.id == id and is_instance_valid(world):
		return
	_load_label.text = "%s\n\n%s" % [TrackDefs.get_def(id).title, TIPS[randi() % TIPS.size()]]
	_load_label.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	await _open_track(id)

func _fade_out() -> void:
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 1.0, 0.25)
	await t.finished

func _fade_in() -> void:
	create_tween().tween_property(fade, "modulate:a", 0.0, 0.45)

func open_menu() -> void:
	_clear()
	# park the car on the coast road, turned slightly towards the camera
	if not is_instance_valid(world):
		_load_track(track.id)   # coming back from the open city
	showroom = Node3D.new()
	add_child(showroom)
	var home: Dictionary = TrackDefs.get_def(track.id)
	world.set_conditions("acik", home.get("tod", "aksam"))
	_spot = track.frame(_show_place(), 0.0)
	show_car = CarVisual.new()
	showroom.add_child(show_car)
	_garage = false
	show_car.call("setup_car", Game.my_look(), true)
	show_car.set_showroom(true)
	show_car.set_headlights(true)
	show_car.global_transform = _spot
	show_cam = ChaseCamera.new()
	showroom.add_child(show_cam)
	_studio = Studio.new()
	showroom.add_child(_studio)
	show_cam.current = true
	menu = MainMenu.new()
	add_child(menu)
	menu.start_race.connect(start_race)
	menu.look_changed.connect(func(_a = null) -> void:
		if is_instance_valid(show_car):
			show_car.call("set_look", menu.preview_look()))
	menu.garage.connect(_set_garage)
	menu.quit_pressed.connect(_ask_quit)
	if menu.has_signal("multiplayer_pressed"):
		menu.connect("multiplayer_pressed", open_multiplayer)
	Sfx.music("menu")
	_fade_in()

## The garage is a studio of its own: the car moves onto the turntable, the camera gets the studio
## light, and the picture is drawn at full resolution with smooth edges.
func _set_garage(on: bool) -> void:
	_garage = on
	if not is_instance_valid(show_car):
		return
	show_car.global_transform = Transform3D(Basis.IDENTITY, Studio.AT) if on else _spot
	show_car.call("set_studio", on)
	show_cam.environment = _studio.env if on else null
	var vp := get_viewport()
	if on:
		vp.scaling_3d_scale = 1.0
		vp.msaa_3d = Viewport.MSAA_4X
	else:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		Quality.apply(Quality.level)

## A straight, open stretch for the showroom, never inside a tunnel.
func _show_place() -> float:
	var best := 0.0
	var bk := 9.0
	for i in range(0, track.count, 12):
		var s := i * track.step_len()
		if track.zone_at(s) in ["tunnel", "bridge"] or s < 60.0 or s > track.length - 60.0:
			continue
		var k := 0.0
		for j in range(-12, 13, 4):
			k = maxf(k, absf(track.curv[posmod(i + j, track.count)]))
		if k < bk:
			bk = k
			best = s
	return track.length * 0.80 if track.id == "bogaz" else best

func _process(dt: float) -> void:
	_fps_t -= dt
	if _fps and _fps_t <= 0.0:
		_fps_t = 0.5
		_fps.text = "%d FPS  ·  çözünürlük %%%d" % [Engine.get_frames_per_second(), int(get_tree().root.scaling_3d_scale * 100.0)]
	if is_instance_valid(show_cam):
		var touched := _garage and Time.get_ticks_msec() - GarageScreen.spin_ms < 4000
		if not touched:
			_angle += dt * 0.10
		var base := atan2(-_spot.basis.z.x, -_spot.basis.z.z)
		if _garage:
			# studio: the car in the middle; with a side panel open it moves to the left half
			var panel := GarageScreen.tab != 0
			var a2 := 0.75 + sin(_angle) * 0.45 + GarageScreen.spin.x
			show_cam.orbit(Studio.AT, a2, 7.8 if panel else 6.9, 1.25 + GarageScreen.spin.y, 40.0)
			show_cam.h_offset = 2.3 if panel else 0.0
			show_cam.v_offset = -0.25 if panel else -0.35
		else:
			var a := base + 0.75 + sin(_angle) * 0.45
			show_cam.orbit(_spot.origin, a, 7.0, 1.2, 42.0)
			show_cam.h_offset = -0.75
			show_cam.v_offset = -0.55

func start_race(o: Dictionary = {}) -> void:
	if _busy:
		return
	if o.is_empty():
		o = _last_opts if not _last_opts.is_empty() else Game.race_opts.duplicate()
	if str(o.get("mode", "")) in ["serbest", "kacak"]:
		# free ride and the fugitive's chases run in the open city
		start_city(o)
		return
	_busy = true
	_last_opts = o.duplicate(true)
	get_tree().paused = false
	await _fade_out()
	_clear()
	await _travel(o.get("track", "bogaz"))
	world.set_conditions(o.get("weather", "acik"), o.get("tod", "aksam"))
	race = Race.new()
	race.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(race)
	race.setup(track, world, Game.paint_color(), Game.settings.player, o)
	race.pause_requested.connect(pause)
	race.finished.connect(_on_finished)
	race.set_process(false)
	race.set_physics_process(false)
	await _settle(race.visuals.slice(0, 2))
	_load_label.visible = false
	if not is_instance_valid(race):
		return
	race.set_process(true)
	race.set_physics_process(true)
	Quality.adaptive = OS.has_feature("mobile")
	Sfx.music(_race_music(o))
	_busy = false
	_fade_in()

## Free ride: the whole open city instead of a race track.
func start_city(o: Dictionary) -> void:
	if _busy:
		return
	_busy = true
	_last_opts = o.duplicate(true)
	get_tree().paused = false
	await _fade_out()
	_clear()
	_load_label.text = "%s\n\n%s" % ["ŞEHİR DIŞI" if str(o.get("mode", "")) == "kacak" else "İSTANBUL", TIPS[randi() % TIPS.size()]]
	_load_label.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_drop_world()
	# roads and scenery are made on another thread, so the loading screen stays alive
	var country := str(o.get("mode", "")) == "kacak"
	var box := []
	var job := WorkerThreadPool.add_task(func() -> void:
		var m := _country_map if country else _city_map
		if m == null:
			m = CityMap.new()
			if country:
				m.build_country()
			else:
				m.build()
		var w := CityWorld.new()
		w.build(m, str(o.get("tod", "gece")), str(o.get("weather", "acik")))
		box.append(m)
		box.append(w), true, "city")
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job)
	if country:
		_country_map = box[0]
	else:
		_city_map = box[0]
	city = CityRide.new()
	city.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(city)
	city.setup(o, box[0], box[1])
	city._process(0.016)
	city.set_physics_process(false)
	city.set_process(false)
	await _settle([city.visual])
	if not is_instance_valid(city):
		return
	city.set_physics_process(true)
	city.set_process(true)
	city.pause_requested.connect(pause)
	city.finished.connect(_on_finished)
	_load_label.visible = false
	Quality.adaptive = OS.has_feature("mobile")
	Sfx.music("chase" if str(o.get("mode", "")) == "kacak" else "free")
	_busy = false
	_fade_in()

func _race_music(o: Dictionary) -> String:
	match str(o.get("mode", "")):
		"kacak", "polis":
			return "chase"
		"serbest":
			return "free"
	return ["race", "race2"][randi() % 2]

func open_multiplayer() -> void:
	if is_instance_valid(mp):
		return
	if is_instance_valid(menu):
		menu.visible = false
	mp = MultiplayerScreen.new()
	add_child(mp)
	mp.bind(net)
	mp.closed.connect(func() -> void:
		mp.queue_free()
		mp = null
		if is_instance_valid(menu):
			menu.visible = true)

func _start_net_race(msg: Dictionary) -> void:
	if race != null and race.is_net and msg.get("resumed", false):
		return       # still in the same race, the snapshots carry on
	if NetConfig.clean_opts(msg.get("opts", {})).mode == "sehir":
		_start_net_city(msg)
		return
	while _busy:
		await get_tree().process_frame
	_busy = true
	await _fade_out()
	_clear()
	var o := NetConfig.clean_opts(msg.opts)
	await _travel(o.track)
	_load_label.visible = false
	world.set_conditions(o.weather, o.tod)
	net.in_race = true
	race = Race.new()
	add_child(race)
	race.setup_net(track, world, net, msg)
	race.pause_requested.connect(pause)
	race.finished.connect(_on_finished)
	Quality.adaptive = OS.has_feature("mobile")
	Sfx.music("race")
	_busy = false
	_fade_in()

## Driving together in the open city: each phone runs its own city, the others' cars come
## from the room ten times a second.
func _start_net_city(msg: Dictionary) -> void:
	if is_instance_valid(city) and city.is_net:
		return
	while _busy:
		await get_tree().process_frame
	_busy = true
	await _fade_out()
	_clear()
	_load_label.text = "İSTANBUL\n\n%s" % TIPS[randi() % TIPS.size()]
	_load_label.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(world):
		remove_child(world)
		world.free()
	if _city_map == null:
		_city_map = CityMap.new()
		_city_map.build()
	var o := NetConfig.clean_opts(msg.opts)
	net.in_race = true
	city = CityRide.new()
	add_child(city)
	city.setup({"mode": "serbest", "tod": o.tod, "weather": o.weather, "traffic": true}, _city_map)
	city.join_net(net, msg.get("grid", []))
	city.pause_requested.connect(pause)
	_load_label.visible = false
	Quality.adaptive = OS.has_feature("mobile")
	Sfx.music("free")
	_busy = false
	_fade_in()

func _net_city_menu() -> void:
	if is_instance_valid(_net_pause):
		return
	var p := PauseMenu.new()
	_net_pause = p
	if p.has_method("setup"):
		p.call("setup", true)
	city.add_child(p)
	p.resume.connect(p.queue_free)
	p.quit.connect(func() -> void:
		p.queue_free()
		net.send({"t": "back"})
		net.in_race = false
		_back_to_lobby())

func _on_net_state(_s: String) -> void:
	pass

func _on_net_failed(m: String) -> void:
	# the lobby shows its own errors; during a race we fall back to the menu
	if ((race != null and race.is_net) or (is_instance_valid(city) and city.is_net)) and net.state == "idle":
		await _back_to_lobby()
		if is_instance_valid(mp) and mp.has_method("show_error"):
			mp.show_error(m)

func _back_to_lobby() -> void:
	if _busy:
		return
	_busy = true
	await _fade_out()
	open_menu()
	open_multiplayer()
	_busy = false

func pause() -> void:
	if Ads.showing:
		return
	if is_instance_valid(city):
		if city.is_net:
			_net_city_menu()
		else:
			_pause_city()
		return
	if race == null or get_tree().paused or (race.state == "finished" and not race.is_net):
		return
	if race.is_net:
		_net_menu()
		return
	get_tree().paused = true
	var p := PauseMenu.new()
	add_child(p)
	p.resume.connect(func() -> void:
		get_tree().paused = false
		p.queue_free())
	p.restart.connect(func() -> void:
		get_tree().paused = false
		p.queue_free()
		start_race())
	p.quit.connect(func() -> void:
		get_tree().paused = false
		p.queue_free()
		if race != null and race.mode == "serbest":
			race.end_free_ride()
		_to_menu())

func _pause_city() -> void:
	if get_tree().paused or city.state == "finished":
		return
	get_tree().paused = true
	var p := PauseMenu.new()
	add_child(p)
	p.resume.connect(func() -> void:
		get_tree().paused = false
		p.queue_free())
	p.restart.connect(func() -> void:
		get_tree().paused = false
		p.queue_free()
		if is_instance_valid(city):
			city.end_free_ride()
		start_race(_last_opts))
	p.quit.connect(func() -> void:
		get_tree().paused = false
		p.queue_free()
		if is_instance_valid(city):
			city.end_free_ride()
		_to_menu())

## Online the race goes on while the menu is open.
func _net_menu() -> void:
	if is_instance_valid(_net_pause):
		return
	var p := PauseMenu.new()
	_net_pause = p
	if p.has_method("setup"):
		p.call("setup", true)
	race.add_child(p)
	p.resume.connect(p.queue_free)
	p.quit.connect(func() -> void:
		p.queue_free()
		net.leave()
		_to_menu())

func _to_menu() -> void:
	if _busy:
		return
	_busy = true
	await _fade_out()
	open_menu()
	_busy = false

func _on_finished(rows: Array, info: Dictionary) -> void:
	var r := ResultsScreen.new()
	if race != null:
		race.add_child(r)
	else:
		city.add_child(r)
	r.show_results(rows, info)
	if info.get("is_net", false):
		net.in_race = false
		r.again.connect(_back_to_lobby)
		# the ad stops the game: in a room that would stall the friends, so only after leaving it
		r.menu.connect(func() -> void:
			net.leave()
			Ads.between(_to_menu))
		return
	r.again.connect(func() -> void: Ads.between(func() -> void: start_race()))
	r.next_event.connect(func(o: Dictionary) -> void: Ads.between(func() -> void: start_race(o)))
	r.menu.connect(func() -> void: Ads.between(_to_menu))

func _clear() -> void:
	if net != null:
		net.in_race = false
	for n in [race, menu, showroom, mp, city]:
		if is_instance_valid(n):
			n.queue_free()
	city = null
	race = null
	menu = null
	showroom = null
	mp = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if OS.has_feature("mobile") and ((race != null and not race.is_net) or is_instance_valid(city)):
			pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and race == null and is_instance_valid(menu) and mp == null:
		if not ConfirmBox.busy() and not menu.handle_back():
			_ask_quit.call_deferred()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and race != null and is_instance_valid(race) and not race.is_net \
			and race.hud != null and not race.hud.visible and race.state != "finished" and not get_tree().paused and not _busy:
		pause.call_deferred()       # the flight over the grid: the HUD, which normally pauses, is still hidden

func _ask_quit() -> void:
	ConfirmBox.ask(self, "OYUNDAN ÇIKILSIN MI?", "İlerlemen kayıtlı, kaldığın yerden devam edersin.", AppExit.leave)
