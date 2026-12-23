extends Node
## Synthetic multitouch against TouchControls.read for all three schemes.
## godot --headless --path . res://tests/ui_touch_test.tscn

var fails := 0
var checks := 0
var c: TouchControls
var inp := CarInput.new()

func _ready() -> void:
	var saved: Dictionary = Game.settings.duplicate()
	Game.settings.auto_gas = false
	Game.settings.tilt_sens = 1.0
	Game.settings.vibrate = false
	c = TouchControls.new()
	add_child(c)
	await get_tree().process_frame
	c.set_active(true)
	await _buttons()
	await _wheel()
	await _tilt()
	await _pipeline_and_pause()
	Game.settings.merge(saved, true)
	print("ui_touch_test: %d checks, %d failed" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)

func _scheme(s: String, auto := false) -> void:
	Game.settings.control = s
	Game.settings.auto_gas = auto
	Game.settings_changed.emit()

func _touch(finger: int, p: Vector2, down: bool, canceled := false) -> void:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = p
	e.pressed = down
	e.canceled = canceled
	c.handle_event(e)

func _drag(finger: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = p
	c.handle_event(e)

func _mid(role: String) -> Vector2:
	return c.zone(role).get_center()

func _check(name: String, steer: float, throttle: float, brake: float, nitro: bool, tol := 0.01) -> void:
	c.read(inp)
	checks += 1
	if absf(inp.steer - steer) > tol or inp.throttle != throttle or inp.brake != brake or inp.nitro != nitro:
		fails += 1
		print("FAIL %s: got steer=%.2f thr=%.0f brk=%.0f nitro=%s" % [name, inp.steer, inp.throttle, inp.brake, inp.nitro])

func _ok(name: String, cond: bool) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL " + name)

func _secs(t: float) -> void:
	await get_tree().create_timer(t).timeout

func _buttons() -> void:
	_scheme("buttons")
	for role in ["left", "right", "gas", "brake", "nitro"]:
		var r := c.zone(role)
		_ok("zone %s on screen and thumb sized" % role, r.size.x >= 130 and r.size.y >= 130 and c.get_rect().encloses(r))
	var roles := ["left", "right", "gas", "brake", "nitro"]
	for a in roles:
		for b in roles:
			if a < b:
				_ok("zones %s/%s apart" % [a, b], not c.zone(a).intersects(c.zone(b)))
	_check("idle", 0, 0, 0, false)
	_touch(0, _mid("left"), true)
	_check("left", -1, 0, 0, false)
	_touch(1, _mid("gas"), true)
	_check("left+gas two fingers", -1, 1, 0, false)
	_touch(2, _mid("nitro"), true)
	_check("three fingers", -1, 1, 0, true)
	_touch(0, _mid("left"), false)
	_check("lift steering finger only", 0, 1, 0, true)
	_touch(2, _mid("nitro"), false)
	_drag(1, _mid("brake"))
	_check("thumb slides gas to brake", 0, 0, 1, false)
	_drag(1, Vector2(800, 100))
	_check("thumb slides off", 0, 0, 0, false)
	_touch(1, Vector2(800, 100), false)
	_touch(0, _mid("right"), true)
	_touch(1, _mid("left"), true)
	_check("both arrows cancel", 0, 0, 0, false)
	_touch(1, Vector2.ZERO, false)
	_check("right remains", 1, 0, 0, false)
	_touch(0, _mid("right"), false, true)
	_check("canceled touch releases", 0, 0, 0, false)
	_touch(0, _mid("gas"), true)
	c.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check("focus loss releases", 0, 0, 0, false)
	_scheme("buttons", true)
	_check("auto gas", 0, 1, 0, false)
	_touch(0, _mid("brake"), true)
	_check("auto gas braking", 0, 0, 1, false)
	_touch(0, _mid("brake"), false)
	c.set_active(false)
	_check("inactive gives nothing", 0, 0, 0, false)
	_touch(0, _mid("left"), true)
	c.set_active(true)
	_scheme("buttons")
	_check("touch while inactive ignored", 0, 0, 0, false)

func _wheel() -> void:
	_scheme("wheel")
	var w := _mid("wheel")
	_touch(3, w, true)
	_check("wheel grabbed, centred", 0, 0, 0, false)
	_drag(3, w + Vector2(52.8, 0))
	_check("wheel half right", 0.5, 0, 0, false, 0.02)
	_touch(4, _mid("gas"), true)
	_drag(3, w + Vector2(-400, 30))
	_check("full left with gas, two fingers", -1, 1, 0, false)
	_touch(5, _mid("nitro"), true)
	_check("wheel+gas+nitro", -1, 1, 0, true)
	_touch(3, w, false)
	await _secs(0.6)
	_check("wheel springs back, gas held", 0, 1, 0, true)
	_touch(4, w, false)
	_touch(5, w, false)
	_check("all released", 0, 0, 0, false)

func _sensor(deg: float, pitch_deg := 30.0) -> Vector3:
	# screen axes, gravity down; positive roll = clockwise (turn right)
	var r := deg_to_rad(deg)
	var p := deg_to_rad(pitch_deg)
	return Vector3(sin(r), -cos(r) * cos(p), -cos(r) * sin(p)) * 9.81

func _tilt() -> void:
	c.sensor_override = _sensor(5.0)
	_scheme("tilt")
	await _secs(0.3)
	_check("tilt neutral is the calibrated pose", 0, 0, 0, false)
	c.sensor_override = _sensor(6.0)
	await _secs(0.3)
	_check("dead zone", 0, 0, 0, false)
	c.sensor_override = _sensor(45.0)
	_touch(0, _mid("gas"), true)
	_touch(1, _mid("nitro"), true)
	await _secs(0.4)
	_check("tilt right + two fingers", 1, 1, 0, true)
	c.sensor_override = _sensor(-35.0)
	_touch(1, _mid("nitro"), false)
	_drag(0, _mid("brake"))
	await _secs(0.5)
	_check("tilt left braking", -1, 0, 1, false)
	_touch(0, Vector2.ZERO, false)
	c.sensor_override = _sensor(19.0, 55.0)
	await _secs(0.4)
	c.read(inp)
	_ok("partial tilt is proportional (%.2f)" % inp.steer, inp.steer > 0.4 and inp.steer < 0.65)
	_touch(0, _mid("calib"), true)
	_touch(0, _mid("calib"), false)
	await _secs(0.3)
	_check("ORTALA recalibrates", 0, 0, 0, false)

func _pipeline_and_pause() -> void:
	c.queue_free()
	_scheme("buttons")
	var hud := RaceHud.new()
	add_child(hud)
	hud.controls.set_active(true)
	c = hud.controls
	await get_tree().process_frame
	var got := [0]
	hud.pause_pressed.connect(func() -> void: got[0] += 1)
	for f in [[0, _mid("gas")], [1, _mid("left")]]:
		var e := InputEventScreenTouch.new()
		e.index = f[0]
		e.position = f[1]
		e.pressed = true
		get_viewport().push_input(e, true)
	_check("real viewport input, two fingers", -1, 1, 0, false)
	var p := InputEventScreenTouch.new()
	p.index = 2
	p.position = hud._pause.get_global_rect().get_center()
	p.pressed = true
	get_viewport().push_input(p, true)
	_ok("pause with a third finger", got[0] == 1)
	_check("still driving", -1, 1, 0, false)
	get_tree().paused = true
	get_tree().paused = false
	_check("tree pause releases", 0, 0, 0, false)
	# the race hides the HUD during the intro fly-by: nothing may register then
	hud.visible = false
	var hidden_touch := InputEventScreenTouch.new()
	hidden_touch.index = 0
	hidden_touch.position = _mid("left")
	hidden_touch.pressed = true
	get_viewport().push_input(hidden_touch, true)
	p.pressed = true
	get_viewport().push_input(p, true)
	_check("hidden HUD ignores steering", 0, 0, 0, false)
	_ok("hidden HUD ignores pause", got[0] == 1)
	hud.visible = true
	hud.queue_free()
