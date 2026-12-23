class_name TouchControls
extends Control
## Multitouch driving controls (tilt / wheel / arrow buttons) plus keyboard fallback.

const TILT_DEAD := deg_to_rad(2.0)
const TILT_FULL := deg_to_rad(26.0)
const WHEEL_R := 132.0
const PAD := 28.0
const SLIDE_ROLES := ["left", "right", "gas", "brake", "nitro"]

var active := false
## Tests set this to replace the device sensor (screen coordinates, gravity points down).
var sensor_override := Vector3.ZERO

var _fingers := {}      # finger index -> role
var _wheel_x := 0.0     # touch x when the wheel was grabbed
var _wheel_base := 0.0  # steer when it was grabbed
var _wheel := 0.0
var _tilt := 0.0
var _neutral := 0.0
var _need_cal := true
var _zones := {}        # role -> Rect2
var _nitro_charge := 1.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(layout)
	Game.settings_changed.connect(_on_settings)
	layout()

func set_active(on: bool) -> void:
	if on:
		_need_cal = true  # neutral pose is taken when driving starts
	active = on
	if not on:
		release_all()
	queue_redraw()

func release_all() -> void:
	_fingers.clear()
	_wheel = 0.0
	_tilt = 0.0
	queue_redraw()

func calibrate() -> void:
	_need_cal = true

## Charge 0..1 shown around the nitro button.
func set_nitro_charge(v: float) -> void:
	var q := snappedf(clampf(v, 0.0, 1.0), 0.02)
	if not is_equal_approx(q, _nitro_charge):
		_nitro_charge = q
		queue_redraw()

func zone(role: String) -> Rect2:
	return _zones.get(role, Rect2())

func _on_settings() -> void:
	release_all()
	_need_cal = true
	layout()

func layout() -> void:
	var m := UiTheme.safe_margins(self)
	var left := m.x + PAD
	var right := size.x - m.z - PAD
	var bottom := size.y - m.w - PAD
	_zones.clear()
	var brake: Rect2
	if Game.settings.auto_gas:
		brake = Rect2(right - 190, bottom - 200, 190, 200)
	else:
		_zones["gas"] = Rect2(right - 160, bottom - 232, 160, 232)
		brake = Rect2(right - 160 - 14 - 176, bottom - 158, 176, 158)
	_zones["brake"] = brake
	var nc := Vector2(brake.get_center().x - (40.0 if Game.settings.auto_gas else 6.0), brake.position.y - 94)
	_zones["nitro"] = Rect2(nc - Vector2(74, 74), Vector2(148, 148))
	match Game.settings.control:
		"wheel":
			_zones["wheel"] = Rect2(left + 8, bottom - WHEEL_R * 2.0, WHEEL_R * 2.0, WHEEL_R * 2.0)
		"tilt":
			_zones["calib"] = Rect2(left, bottom - 96, 190, 96)
		_:
			_zones["left"] = Rect2(left, bottom - 176, 172, 176)
			_zones["right"] = Rect2(left + 172 + 22, bottom - 176, 172, 176)
	queue_redraw()

func _hit(p: Vector2) -> String:
	var found := ""
	var bd := INF
	for role in _zones:
		var r: Rect2 = _zones[role]
		if not r.grow(18.0 if role != "wheel" else 34.0).has_point(p):
			continue
		var d := p.distance_to(r.get_center()) / (r.size.x + r.size.y)
		if d < bd:
			bd = d
			found = role
	return found

func _input(e: InputEvent) -> void:
	if e is InputEventScreenTouch or e is InputEventScreenDrag:
		handle_event(make_input_local(e))

func handle_event(e: InputEvent) -> void:
	if not active or not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var i: int = e.index
		if e.pressed and not e.canceled:
			var role := _hit(e.position)
			_fingers[i] = role
			if role == "wheel":
				_wheel_x = e.position.x
				_wheel_base = _wheel
			elif role == "calib":
				calibrate()
				Sfx.play("click")
		else:
			_fingers.erase(i)
		queue_redraw()
	elif e is InputEventScreenDrag:
		var i: int = e.index
		if not _fingers.has(i):
			return
		var role: String = _fingers[i]
		if role == "wheel":
			_wheel = clampf(_wheel_base + (e.position.x - _wheel_x) / (WHEEL_R * 0.8), -1.0, 1.0)
			queue_redraw()
		elif role == "" or role in SLIDE_ROLES:
			# a thumb may roll from one button to its neighbour
			var now := _hit(e.position)
			if now != role and (now == "" or now in SLIDE_ROLES):
				_fingers[i] = now
				queue_redraw()

func _down(role: String) -> bool:
	return _fingers.values().has(role)

func _process(dt: float) -> void:
	if not active:
		return
	if _wheel != 0.0 and not _down("wheel"):
		_wheel = move_toward(_wheel, 0.0, dt * (2.0 + absf(_wheel) * 8.0))
		queue_redraw()
	if Game.settings.control == "tilt":
		var g := sensor_override
		if g == Vector3.ZERO:
			g = Input.get_gravity()
			if g.length_squared() < 1.0:
				g = Input.get_accelerometer()
		var target := 0.0
		if g.length_squared() > 1.0:
			# Godot reports sensors in screen axes for both landscape rotations;
			# roll is the share of gravity along the screen's x axis.
			var roll := asin(clampf(g.x / g.length(), -1.0, 1.0))
			if _need_cal:
				_neutral = clampf(roll, -0.35, 0.35)
				_need_cal = false
				_tilt = 0.0
			var a := roll - _neutral
			var full_lock := TILT_FULL / clampf(float(Game.settings.tilt_sens), 0.4, 2.5)
			target = signf(a) * clampf((absf(a) - TILT_DEAD) / maxf(full_lock - TILT_DEAD, 0.01), 0.0, 1.0)
		var old := _tilt
		_tilt = lerpf(_tilt, target, 1.0 - exp(-dt * 16.0))
		if absf(old - _tilt) > 0.004:
			queue_redraw()

func read(inp: CarInput) -> void:
	var steer := 0.0
	var gas := false
	var brake := false
	var nitro := false
	if active:
		match Game.settings.control:
			"wheel":
				steer = _wheel
			"tilt":
				steer = _tilt
			_:
				steer = float(_down("right")) - float(_down("left"))
		gas = _down("gas")
		brake = _down("brake")
		nitro = _down("nitro")
		var k := float(_key(KEY_RIGHT, KEY_D)) - float(_key(KEY_LEFT, KEY_A))
		if k != 0.0:
			steer = k
		gas = gas or _key(KEY_UP, KEY_W)
		brake = brake or _key(KEY_DOWN, KEY_S) or Input.is_physical_key_pressed(KEY_SPACE)
		nitro = nitro or Input.is_physical_key_pressed(KEY_SHIFT)
	inp.steer = clampf(steer, -1.0, 1.0)
	inp.brake = 1.0 if brake else 0.0
	inp.throttle = 1.0 if gas or (active and bool(Game.settings.auto_gas) and not brake) else 0.0
	inp.nitro = nitro

func _key(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_PAUSED:
			release_all()
		NOTIFICATION_VISIBILITY_CHANGED:
			release_all()
			_need_cal = true
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			_need_cal = true

# ---------------------------------------------------------------- drawing

func _draw() -> void:
	if _zones.has("gas"):
		_pedal(_zones.gas, "GAZ", _down("gas") or (active and _key(KEY_UP, KEY_W)), true)
	_pedal(_zones.brake, "FREN", _down("brake"), false)
	_nitro(_zones.nitro, _down("nitro"))
	if _zones.has("wheel"):
		_draw_wheel((_zones.wheel as Rect2).get_center())
	for role in ["left", "right"]:
		if _zones.has(role):
			_arrow(_zones[role], -1.0 if role == "left" else 1.0, _down(role))
	if _zones.has("calib"):
		_tilt_meter(_zones.calib)

func _pedal(r: Rect2, title: String, down: bool, tall: bool) -> void:
	var q := r.grow(-5.0) if down else r
	UiTheme.slab(self, q, Color(UiTheme.ACCENT, 0.9) if down else Color(UiTheme.PANEL, 0.62), 0.12,
		UiTheme.ACCENT if down else Color(1, 1, 1, 0.45), 3.0)
	var ink := UiTheme.INK if down else UiTheme.TEXT
	var c := q.get_center()
	# tread
	var n := 4 if tall else 2
	for i in n:
		var y := q.position.y + 26 + i * 24
		UiTheme.slab(self, Rect2(c.x - 40, y, 84, 10), Color(ink, 0.3), 0.6)
	UiTheme.text(self, Vector2(c.x, q.end.y - (26 if tall or title == "GAZ" else 46)), title, 46, ink, UiTheme.font(true, true), 1, not down)
	if title == "FREN":
		UiTheme.text(self, Vector2(c.x - 4, q.end.y - 18), "DRIFT", 24, Color(ink, 0.8), UiTheme.font(false, true), 1, not down)

func _nitro(r: Rect2, down: bool) -> void:
	var c := r.get_center()
	var rad := r.size.x * 0.5 - (4.0 if down else 0.0)
	draw_circle(c, rad, Color(UiTheme.ACCENT, 0.9) if down else Color(UiTheme.PANEL, 0.66))
	draw_arc(c, rad - 7, 0, TAU, 64, Color(1, 1, 1, 0.18), 8.0, true)
	if _nitro_charge > 0.0:
		draw_arc(c, rad - 7, -PI * 0.5, -PI * 0.5 + TAU * _nitro_charge, 64,
			UiTheme.INK if down else UiTheme.ACCENT, 8.0, true)
	var ink := UiTheme.INK if down else UiTheme.TEXT
	for i in 2:
		var o := c + Vector2(-14 + i * 24, -24)
		draw_colored_polygon(PackedVector2Array([o + Vector2(-8, -19), o + Vector2(12, 0), o + Vector2(-8, 19), o + Vector2(-1, 0)]), ink)
	UiTheme.text(self, c + Vector2(0, 40), "NİTRO", 36, ink, UiTheme.font(true, true), 1, not down)

func _arrow(r: Rect2, side: float, down: bool) -> void:
	var q := r.grow(-5.0) if down else r
	UiTheme.slab(self, q, Color(UiTheme.ACCENT, 0.9) if down else Color(UiTheme.PANEL, 0.6), 0.12,
		UiTheme.ACCENT if down else Color(1, 1, 1, 0.45), 3.0)
	var c := q.get_center()
	var ink := UiTheme.INK if down else UiTheme.TEXT
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(side * 40, 0), c + Vector2(-side * 6, -48), c + Vector2(-side * 34, -48),
		c + Vector2(side * 10, 0), c + Vector2(-side * 34, 48), c + Vector2(-side * 6, 48)]), ink)

func _draw_wheel(c: Vector2) -> void:
	var held := _down("wheel")
	var rim := UiTheme.ACCENT if held else Color(1, 1, 1, 0.75)
	draw_circle(c, WHEEL_R, Color(UiTheme.PANEL, 0.34))
	draw_set_transform(c, _wheel * deg_to_rad(110.0))
	draw_arc(Vector2.ZERO, WHEEL_R - 16, 0, TAU, 72, Color(UiTheme.INK, 0.85), 30.0, true)
	draw_arc(Vector2.ZERO, WHEEL_R - 1, 0, TAU, 72, rim, 3.0, true)
	draw_arc(Vector2.ZERO, WHEEL_R - 31, 0, TAU, 72, Color(rim, 0.6), 3.0, true)
	# top marker and spokes
	draw_arc(Vector2.ZERO, WHEEL_R - 16, -PI * 0.5 - 0.13, -PI * 0.5 + 0.13, 10, UiTheme.ACCENT, 28.0, true)
	for a in [0.0, PI * 0.5, PI]:
		draw_line(Vector2.from_angle(a) * 26, Vector2.from_angle(a) * (WHEEL_R - 30), Color(UiTheme.INK, 0.9), 26.0, true)
		draw_line(Vector2.from_angle(a) * 26, Vector2.from_angle(a) * (WHEEL_R - 30), Color(rim, 0.75), 5.0, true)
	draw_circle(Vector2.ZERO, 34, UiTheme.INK)
	draw_arc(Vector2.ZERO, 34, 0, TAU, 40, rim, 3.0, true)
	draw_set_transform(Vector2.ZERO)

func _tilt_meter(r: Rect2) -> void:
	UiTheme.slab(self, r, Color(UiTheme.PANEL, 0.62), 0.12, Color(1, 1, 1, 0.3))
	UiTheme.text(self, Vector2(r.get_center().x, r.position.y + 42), "ORTALA", 30, UiTheme.TEXT, UiTheme.font(true, true), 1)
	var bar := Rect2(r.position.x + 28, r.end.y - 30, r.size.x - 56, 8)
	draw_rect(bar, Color(1, 1, 1, 0.18))
	var mid := bar.get_center().x
	draw_rect(Rect2(mid - 1, bar.position.y - 5, 2, 18), Color(1, 1, 1, 0.5))
	var x := mid + _tilt * bar.size.x * 0.5
	UiTheme.slab(self, Rect2(x - 9, bar.position.y - 7, 18, 22), UiTheme.ACCENT, 0.3)
