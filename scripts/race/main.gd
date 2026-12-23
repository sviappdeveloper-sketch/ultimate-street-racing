extends Node
## Application flow: loading -> menu with showroom -> race -> results.

const TEST_BUILD := true   # shows the frame rate so testers can report it

var track: TrackData
var world: TrackWorld
var race: Race
var menu: MainMenu
var showroom: Node3D
var show_car: CarVisual
var show_cam: ChaseCamera
var overlay: CanvasLayer
var fade: ColorRect
var _angle := 0.6
var _spot: Transform3D
var _busy := false
var _fps: Label
var _fps_t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	overlay = CanvasLayer.new()
	overlay.layer = 100
	add_child(overlay)
	fade = ColorRect.new()
	fade.color = Color(0.02, 0.025, 0.05)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.theme = UiTheme.theme()
	overlay.add_child(fade)
	var l := Label.new()
	l.text = "Yükleniyor…"
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 30)
	fade.add_child(l)
	if TEST_BUILD:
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
	track = TrackData.create(TrackDefs.get_def("bogaz"))
	world = TrackWorld.new()
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	world.build(track)
	l.queue_free()
	open_menu()

func _fade_out() -> void:
	var t := create_tween()
	t.tween_property(fade, "modulate:a", 1.0, 0.25)
	await t.finished

func _fade_in() -> void:
	create_tween().tween_property(fade, "modulate:a", 0.0, 0.45)

func open_menu() -> void:
	_clear()
	# park the car on the coast road, turned slightly towards the camera
	showroom = Node3D.new()
	add_child(showroom)
	_spot = track.frame(track.length * 0.80, 0.0)
	show_car = CarVisual.new()
	showroom.add_child(show_car)
	show_car.setup(Game.paint_color(), true)
	show_car.set_showroom(true)
	show_car.set_headlights(true)
	show_car.global_transform = _spot
	show_cam = ChaseCamera.new()
	showroom.add_child(show_cam)
	show_cam.current = true
	menu = MainMenu.new()
	add_child(menu)
	menu.play_pressed.connect(start_race)
	menu.paint_changed.connect(func(_a = null) -> void: show_car.set_paint(Game.paint_color()))
	Sfx.music("menu")
	_fade_in()

func _process(dt: float) -> void:
	_fps_t -= dt
	if _fps and _fps_t <= 0.0:
		_fps_t = 0.5
		_fps.text = "%d FPS  ·  çözünürlük %%%d" % [Engine.get_frames_per_second(), int(get_tree().root.scaling_3d_scale * 100.0)]
	if is_instance_valid(show_cam):
		_angle += dt * 0.10
		var base := atan2(-_spot.basis.z.x, -_spot.basis.z.z)
		var a := base + 0.75 + sin(_angle) * 0.45
		show_cam.orbit(_spot.origin, a, 7.0, 1.2, 42.0)
		show_cam.h_offset = -0.75
		show_cam.v_offset = -0.55

func start_race() -> void:
	if _busy:
		return
	_busy = true
	await _fade_out()
	_clear()
	race = Race.new()
	race.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(race)
	race.setup(track, world, Game.paint_color(), Game.settings.player)
	race.pause_requested.connect(pause)
	race.finished.connect(_on_finished)
	Quality.adaptive = OS.has_feature("mobile")
	Sfx.music("race")
	_busy = false
	_fade_in()

func pause() -> void:
	if race == null or get_tree().paused or race.state == "finished":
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
	race.add_child(r)
	r.show_results(rows, info)
	r.again.connect(start_race)
	r.menu.connect(_to_menu)

func _clear() -> void:
	for n in [race, menu, showroom]:
		if is_instance_valid(n):
			n.queue_free()
	race = null
	menu = null
	showroom = null

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if OS.has_feature("mobile"):
			pause()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST and race == null and is_instance_valid(menu):
		if not menu.handle_back():
			get_tree().quit()
