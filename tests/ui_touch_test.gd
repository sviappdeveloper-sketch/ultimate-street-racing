extends Node
## Synthetic multitouch against TouchControls.read for all four schemes, the settings list,
## and the multiplayer screen against a fake net.
## godot --headless --path . res://tests/ui_touch_test.tscn

const FakeNet := preload("res://tests/ui_fake_net.gd")

var fails := 0
var checks := 0
var c: TouchControls
var inp := CarInput.new()

func _ready() -> void:
	var saved: Dictionary = Game.settings.duplicate()
	var saved_race: Dictionary = Game.race_opts.duplicate()
	Game.settings.merge(Game.DEFAULTS, true)
	Game.settings.player = saved.player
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
	c = TouchControls.new()
	add_child(c)
	await get_tree().process_frame
	c.set_active(true)
	await _easy()
	await _layouts()
	await _skill()
	await _nitro_edges()
	await _settings_list()
	await _lobby()
	await _screens()
	Game.settings.merge(saved, true)
	Game.race_opts.merge(saved_race, true)
	Game.save()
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

func _tap(finger: int, p: Vector2) -> void:
	_touch(finger, p, true)
	_touch(finger, p, false)

func _easy() -> void:
	_scheme("easy")
	var w := c.size.x
	var h := c.size.y
	var lp := Vector2(w * 0.3, h * 0.5)
	var rp := Vector2(w * 0.7, h * 0.5)
	_ok("easy: only drift and nitro buttons", c.zone("gas").size == Vector2.ZERO and c.zone("left").size == Vector2.ZERO
		and c.zone("brake").size.x >= 200 and c.zone("nitro").size.x >= 200)
	_ok("easy: starts in the middle", c.lane == 0)
	_check("easy: accelerates by itself, no steering", 0, 1, 0, false)
	_tap(0, rp)
	_ok("tap right half", c.lane == 1)
	_tap(0, rp)
	_ok("lane is clamped", c.lane == 1)
	_tap(0, lp)
	_tap(0, lp)
	_ok("tap left half twice", c.lane == -1)
	_touch(0, lp, true)
	_drag(0, lp + Vector2(40, 0))
	_ok("short drag is not yet a swipe", c.lane == -1)
	_drag(0, lp + Vector2(120, 8))
	_ok("swipe right on the left half goes right", c.lane == 0)
	_drag(0, lp + Vector2(300, 8))
	_touch(0, lp + Vector2(300, 8), false)
	_ok("one swipe, one lane", c.lane == 0)
	_touch(0, rp, true)
	_drag(0, rp + Vector2(-100, 0))
	_touch(0, rp + Vector2(-100, 0), false)
	_ok("swipe left on the right half goes left", c.lane == -1)
	_tap(0, Vector2(w * 0.8, 50))
	_ok("top HUD strip does not change lanes", c.lane == -1)
	_touch(0, _mid("brake"), true)
	_check("DRIFT holds the brake", 0, 0, 1, false)
	_tap(1, rp)
	_ok("lane change while drifting (second finger)", c.lane == 0)
	_tap(2, _mid("nitro"))
	_check("drift + nitro tap", 0, 0, 1, true)
	_ok("button presses do not change lanes", c.lane == 0)
	_touch(0, _mid("brake"), false)
	c.shift_lane(1)
	c.set_active(true)
	_ok("set_active resets the lane", c.lane == 0)

func _layouts() -> void:
	for scheme in ["easy", "buttons", "wheel", "tilt"]:
		for auto in [false, true]:
			_scheme(scheme, auto)
			Game.settings.lefty = false
			Game.settings.btn_scale = 1.0
			Game.settings_changed.emit()
			c.set_skill("turbo", 0.0, 20.0)
			var base := {}
			for role in ["left", "right", "gas", "brake", "nitro", "wheel", "calib", "skill"]:
				if c.zone(role).size != Vector2.ZERO:
					base[role] = c.zone(role)
			Game.settings.lefty = true
			Game.settings_changed.emit()
			for role in base:
				var other: String = {"left": "right", "right": "left"}.get(role, role)
				var r: Rect2 = base[role]
				var m := c.zone(other)
				_ok("%s lefty mirrors %s" % [scheme, role], absf((c.size.x - r.end.x) - m.position.x) < 0.5 and m.size == r.size)
			if scheme == "buttons":
				_ok("lefty keeps left arrow left of right", c.zone("left").end.x < c.zone("right").position.x)
				_ok("lefty moves pedals left", c.zone("brake").get_center().x < c.size.x * 0.5)
				_touch(0, _mid("left"), true)
				_check("lefty left arrow still steers left", -1, 1 if auto else 0, 0, false)
				_touch(0, _mid("left"), false)
			for lefty in [false, true]:
				for k in [0.8, 1.0, 1.3]:
					Game.settings.lefty = lefty
					Game.settings.btn_scale = k
					Game.settings_changed.emit()
					var zs := []
					for role in base:
						zs.append(c.zone(role))
						_ok("%s %s x%.1f on screen" % [scheme, role, k], c.get_rect().encloses(c.zone(role)))
						var want: float = (base[role] as Rect2).size.x * k
						_ok("%s %s x%.1f scales" % [scheme, role, k], absf(c.zone(role).size.x - want) < 0.5)
					for i in zs.size():
						for j in range(i + 1, zs.size()):
							_ok("%s x%.1f buttons apart" % [scheme, k], not (zs[i] as Rect2).intersects(zs[j]))
					var sk := c.zone("skill")
					var nitro := c.zone("nitro")
					_ok("%s x%.1f skill clear of the nitro ring" % [scheme, k], not sk.intersects(nitro.grow(20.0)))
					_ok("%s x%.1f skill on the inner side of nitro" % [scheme, k],
						sk.position.x > nitro.end.x if lefty else sk.end.x < nitro.position.x)
					_ok("%s x%.1f skill thumb sized (%.0f)" % [scheme, k, sk.size.x], sk.size.x >= 100.0)
	Game.settings.lefty = false
	Game.settings.btn_scale = 1.0
	Game.settings.hud_alpha = 0.6
	Game.settings_changed.emit()
	_ok("hud_alpha fades the controls", is_equal_approx(c.modulate.a, 0.6))
	Game.settings.hud_alpha = 1.0
	_scheme("buttons")
	Game.settings.steer_sens = 0.6
	_touch(0, _mid("right"), true)
	_check("steer_sens softens the arrows", 0.6, 0, 0, false)
	_touch(0, _mid("right"), false)
	Game.settings.steer_sens = 1.0

func _skills(n: int) -> String:
	var out := ""
	for i in n:
		c.read(inp)
		out += "1" if inp.skill else "0"
	return out

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _skill() -> void:
	for scheme in ["buttons", "easy", "wheel", "tilt"]:
		_scheme(scheme)
		c.set_skill("turbo", 0.0, 20.0)
		_skills(2)
		var p := _mid("skill")
		var lane := c.lane
		_touch(0, p, true)
		_ok("%s skill is one press while held" % scheme, _skills(4) == "1000")
		_touch(0, p, false)
		_ok("%s release sends nothing" % scheme, _skills(2) == "00")
		_tap(0, p)
		_ok("%s a tap shorter than a tick is still seen" % scheme, _skills(3) == "100")
		_ok("%s skill does not change lanes" % scheme, c.lane == lane)
		c.set_skill("", 0.0, 20.0)
		_tap(0, p)
		_ok("%s no skill, no button" % scheme, _skills(2) == "00")
		c.set_skill("turbo", 0.0, 20.0)
	_scheme("buttons")
	_key(KEY_E, true)
	_ok("keyboard E is one press", _skills(3) == "100")
	_key(KEY_E, false)
	_ok("E released", _skills(2) == "00")
	c.set_active(false)
	_tap(0, _mid("skill"))
	c.set_active(true)
	_ok("a press while inactive is dropped", _skills(2) == "00")

func _bits(n: int) -> String:
	var out := ""
	for i in n:
		c.read(inp)
		out += "1" if inp.nitro else "0"
	return out

func _nitro_edges() -> void:
	_scheme("buttons")
	_bits(2)
	var p := _mid("nitro")
	_tap(0, p)
	_ok("a tap shorter than a tick is still seen", _bits(3) == "100")
	_tap(0, p)
	_tap(1, p)
	_ok("two taps between ticks give two edges", _bits(4) == "1010")
	_touch(0, p, true)
	_ok("holding stays down", _bits(3) == "111")
	_touch(1, p, true)
	_ok("second finger makes a new edge", _bits(3) == "011")
	_touch(0, p, false)
	_touch(1, p, false)
	_ok("released", _bits(2) == "00")
	# through the real simulation: tap, then tap again inside the window
	var trk := TrackData.create(TrackDefs.BOGAZ)
	for plan in [["perfect", 60.0, 48, 2], ["storm", 100.0, 12, 3], ["missed", 60.0, 10, 1]]:
		var sim := CarSim.new()
		sim.setup(Game.CARS[0], trk)
		sim.place(20.0, 0.0)
		sim.frozen = false
		sim.vel = sim.forward() * 30.0
		sim.nitro = plan[1]
		for t in 80:
			if t == 1 or t == 1 + plan[2]:
				_tap(0, p)
			c.read(inp)
			sim.step(inp, 1.0 / 60.0)
			if t == 1 + plan[2]:
				_ok("%s nitro from two taps (level %d)" % [plan[0], sim.nitro_level], sim.nitro_level == plan[3] and sim.nitro_locked)
	_ok("window helper", TouchControls.nitro_window(1, 0.8, false, false) == "perfect"
		and TouchControls.nitro_window(1, 0.2, true, false) == "storm"
		and TouchControls.nitro_window(1, 0.2, false, false) == "" and TouchControls.nitro_window(1, 0.8, false, true) == "")
	c.queue_free()

# ---------------------------------------------------------------- settings

## Real input pipeline (touch plus the emulated mouse the widgets listen to).
func _finger(p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = get_viewport().get_final_transform() * p
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _move(p: Vector2, from: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = get_viewport().get_final_transform() * p
	e.relative = get_viewport().get_final_transform().basis_xform(p - from)
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _swipe(a: Vector2, b: Vector2) -> void:
	_finger(a, true)
	await get_tree().process_frame
	var last := a
	for i in range(1, 9):
		var q := a.lerp(b, i / 8.0)
		_move(q, last)
		last = q
	_finger(b, false)
	await get_tree().process_frame

func _settings_list() -> void:
	get_window().size = Vector2i(1600, 720)
	_scheme("buttons")
	Game.settings.btn_scale = 1.0
	SettingsPanel.tab = 0
	var s := SettingsPanel.new()
	add_child(s)
	await _secs(0.3)
	_ok("settings list scrolls", s.list.max_scroll() > 60.0)
	var slider: Control = s.rows.steer_sens.widget
	var g := slider.get_global_rect()
	var at := g.position + Vector2(g.size.x * 0.25, g.size.y * 0.5)
	await _swipe(at, at + Vector2(12, -220))
	_ok("swipe up over a slider scrolls (%.0f)" % s.list.scroll, s.list.scroll > 60.0)
	_ok("and leaves the value alone (%.2f)" % Game.settings.steer_sens, is_equal_approx(Game.settings.steer_sens, 1.0))
	s.list.set_scroll(0.0)
	s.list._vel = 0.0
	await get_tree().process_frame
	await _swipe(at, at + Vector2(380, 6))
	_ok("sideways drag moves the slider (%.2f)" % Game.settings.steer_sens, Game.settings.steer_sens > 1.1)
	_ok("without scrolling", s.list.scroll == 0.0)
	var seg: UiWidgets.Segmented = s.rows.lefty.widget
	var bp: Vector2 = seg.buttons[1].get_global_rect().get_center()
	await _swipe(bp, bp + Vector2(0, -200))
	_ok("swipe that starts on a button does not press it", not Game.settings.lefty and s.list.scroll > 0.0)
	s.list.set_scroll(0.0)
	s.list._vel = 0.0
	await _secs(0.3)
	bp = seg.buttons[1].get_global_rect().get_center()
	_finger(bp, true)
	await get_tree().process_frame
	_finger(bp, false)
	await get_tree().process_frame
	_ok("a tap still presses", Game.settings.lefty == true)
	Game.settings.lefty = false
	_ok("tilt sensitivity dimmed for buttons", not s.rows.tilt_sens.widget.enabled and s.rows.steer_sens.widget.enabled)
	var keys := {}
	for t in SettingsPanel.TABS.size():
		s.show_tab(t)
		keys.merge(s.rows)
	s.show_tab(4)
	keys["player"] = s.name_box != null
	var missing := []
	for k in Game.DEFAULTS:
		if not keys.has(k):
			missing.append(k)
	_ok("every setting has a row (missing %s)" % str(missing), missing.is_empty())
	UiWidgets.KeyboardLift.debug_height = 430.0
	s.name_box.grab_focus()
	await _secs(0.2)
	var bottom := s.name_box.get_global_rect().end.y
	_ok("name field stays above the keyboard (%.0f)" % bottom, bottom <= 720.0 - 430.0)
	s.name_box.release_focus()
	await _secs(0.2)
	_ok("panel returns after the keyboard", s.position.y == 0.0)
	UiWidgets.KeyboardLift.debug_height = -1.0
	Game.settings.control = "easy"
	s.show_tab(1)
	_ok("easy dims the driving aids", s.rows.auto_gas.row.modulate.a < 1.0 and s.rows.steer_assist.widget.buttons[0].disabled)
	Game.reset_settings()
	_ok("reset restores defaults, keeps the name", Game.settings.control == Game.DEFAULTS.control and is_equal_approx(Game.settings.steer_sens, 1.0))
	s.queue_free()

# ---------------------------------------------------------------- multiplayer

func _lobby() -> void:
	var net := FakeNet.new()
	var m := MultiplayerScreen.new()
	m.bind(net)
	add_child(m)
	await get_tree().process_frame
	var closed := [0]
	m.closed.connect(func() -> void: closed[0] += 1)
	_ok("starts on the choose page", m.page == "choose" and m.name_box != null)
	net.internet = false
	m.lan = false
	m.show_page("choose")
	m._sync()
	_ok("no internet: Wi-Fi only", m.lan)
	net.internet = true
	m.lan = false
	m.show_page("choose")

	# create
	net.create(false)
	_ok("connecting shows the busy sheet", m._busy != null)
	m.back()
	_ok("İPTAL leaves", net.state == "idle" and net.calls[-1][0] == "leave")
	net.create(false)
	net.opened(false, 0, 0)
	await get_tree().process_frame
	_ok("lobby after create", m.page == "lobby" and m._busy == null)
	_ok("host sees start, not ready", m._start_btn.visible and not m._ready_btn.visible)
	_ok("alone: cannot start (%s)" % m.start_blocker(), m._start_btn.disabled)
	net.add(1, "Kaan", 1, false, 60)
	net.add(2, "Derya", 3, true, 130)
	net.add(3, "Mert", 7, true, 240)
	await get_tree().process_frame
	_ok("4 players, one not ready", m._start_btn.disabled and net.room.players.size() == 4)
	net.room.players[1].ready = true
	net.room_changed.emit()
	_ok("everyone ready: start enabled", not m._start_btn.disabled)
	net.room.players[2].connected = false
	net.room_changed.emit()
	_ok("a lost player blocks the start", m._start_btn.disabled and m.start_blocker().contains("Derya"))
	net.room.players[2].connected = true
	net.room_changed.emit()

	# options
	m.open_options()
	var seg: UiWidgets.Segmented = m._form.rows.weather.seg
	_ok("host can edit options", not seg.buttons[0].disabled)
	_ok("lobby offers bot fill and the shared city, no solo mode", m._form.rows.has("fill") and m._form.rows.mode.seg.buttons.size() == 3)
	seg.buttons[1].pressed.emit()
	_ok("weather change is broadcast", net.calls[-1][0] == "opts" and net.calls[-1][1].weather == "yagmur" and net.calls[-1][1].laps == 2)
	m._form.rows.mode.seg.buttons[1].pressed.emit()
	_ok("elimination hides laps", not m._form.rows.laps.row.visible and net.room.opts.mode == "eleme")
	m.back()
	_ok("back closes the options first", m.page == "lobby" and not m._options.visible)

	# share, chat
	m.share()
	_ok("invitation text", m.last_copied.contains("K7M2Q") and m.toast.message == "Davet kopyalandı")
	m.copy_code()
	_ok("copy code", m.last_copied == "K7M2Q")
	m.say(2)
	_ok("quick message sent and shown", net.calls[-1] == ["chat", 2] and m._chat.has(0))
	net.chat.emit(3, 0)
	net.chat.emit(3, 99)
	_ok("incoming message", m._chat[3][0] == "Selam!")

	# host change: we become a guest
	net.room.you = 1
	net.room_changed.emit()
	_ok("guest sees ready, not start", m._ready_btn.visible and not m._start_btn.visible)
	m.open_options()
	_ok("guest options are read-only", m._form.rows.weather.seg.buttons[0].disabled)
	_ok("guest sees the host's choice", m._form.rows.weather.seg.current == 1)
	m.back()
	net.room.players[1].ready = false
	net.room_changed.emit()
	m._ready_btn.pressed.emit()
	_ok("HAZIRIM", net.calls[-1] == ["ready", true] and m._ready_btn.text.contains("✓"))
	net.room.players.remove_at(0)
	net.room.host = 1
	net.room_changed.emit()
	_ok("host left: we are host now", m._start_btn.visible and not m._ready_btn.visible)

	net._go("reconnecting")
	_ok("reconnecting keeps the lobby", m.page == "lobby" and m.visible)
	net._go("lobby")
	net._go("racing")
	_ok("hidden while racing", not m.visible)
	net._go("lobby")
	_ok("back in the lobby after the race", m.visible and m.page == "lobby")
	m.back()
	ConfirmBox.current.yes_button.pressed.emit()
	await get_tree().create_timer(0.2).timeout
	_ok("AYRIL leaves to choose", m.page == "choose" and net.state == "idle")

	# join with errors
	m.show_page("code")
	_ok("join disabled when empty", m._join_btn.disabled)
	for ch in "ABCDEF":
		m.type_char(ch)
	_ok("internet code is 5 long", m.code == "ABCDE" and not m._join_btn.disabled)
	m.erase_char()
	_ok("delete", m.code == "ABCD" and m._join_btn.disabled)
	m.type_char("Z")
	m._join_btn.pressed.emit()
	_ok("join sent", net.calls[-1] == ["join", "ABCDZ"])
	net.fail("Oda bulunamadı.")
	_ok("join error is shown, code kept", m.page == "code" and m.error == "Oda bulunamadı." and m.code == "ABCDZ" and m._busy == null)
	net.join("ABCDZ")
	net.fail("Oda dolu.")
	_ok("second error replaces the first", m.error == "Oda dolu.")
	m.erase_char()
	_ok("typing clears the error", m.error == "")
	m.paste("Ultimate Street Racing'de yarışalım!\nOda kodu: K7M2Q\nOyunda ÇOK OYUNCULU > ODAYA KATIL.")
	_ok("paste takes the code out of an invitation", m.code == "K7M2Q")
	m.paste("merhaba nasılsın")
	_ok("paste rejects other text", m.code == "K7M2Q" and m.error != "")
	m.back()
	m.lan = true
	m.show_page("code")
	for ch in "ABCDEFGH":
		m.type_char(ch)
	_ok("Wi-Fi code is 7 long", m.code.length() == 7)
	m.back()
	m.back()
	_ok("back on the first page closes", closed[0] == 1)
	net.resumable = true
	m.show_page("choose")
	m.queue_free()
	await get_tree().process_frame

func _screens() -> void:
	var p := PauseMenu.new()
	p.setup(true)
	add_child(p)
	await get_tree().process_frame
	var names := p._column.get_children().map(func(b: Node) -> String: return (b as Button).text)
	_ok("online menu has no restart (%s)" % str(names), names == ["DEVAM ET", "AYARLAR", "YARIŞTAN AYRIL"])
	p.setup(false)
	_ok("offline pause has restart", p._column.get_child_count() == 4)
	p.queue_free()
