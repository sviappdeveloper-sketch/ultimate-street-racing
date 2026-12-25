class_name TouchControls
extends Control
## Multitouch driving controls (tilt / wheel / arrow buttons) plus keyboard fallback.

const TILT_DEAD := deg_to_rad(2.0)
const TILT_FULL := deg_to_rad(26.0)
const WHEEL_R := 132.0
const PAD := 28.0
const SLIDE_ROLES := ["left", "right", "gas", "brake", "nitro"]
const SWIPE := 70.0
const RING_T := 1.3          # seconds shown around the nitro button
const TAP_TOP := 0.25        # touches above this share of the screen belong to the HUD

var active := false
## Easy scheme: the lane the player picked, -1 left, 0 middle, 1 right. Reset by set_active.
var lane := 0
var taps := 0
var tap_dir := 0
## Special skill: "" hides the button.
var skill := ""
var skill_cd := 0.0
var skill_max := 1.0
## True for the one read() that carried a skill press.
var skill_sent := false
var _skill_taps := 0
var _key_e := false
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
var _nitro_level := 0
var _nitro_t := 0.0
var _nitro_full := false
var _nitro_locked := false
var _taps := 0          # nitro presses the car has not seen yet
var _nitro_out := false # what read() reported last
var _swipes := {}       # finger index -> {from, done}
var _hint_t := 0.0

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
	lane = 0
	_hint_t = 6.0
	_taps = 0
	_skill_taps = 0
	if not on:
		release_all()
	queue_redraw()

func release_all() -> void:
	_fingers.clear()
	_swipes.clear()
	_taps = 0
	_skill_taps = 0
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

## Timing ring state, taken from the car every frame.
func set_nitro_state(level: int, t: float, full: bool, locked: bool) -> void:
	if level == _nitro_level and locked == _nitro_locked and (level == 0 or is_equal_approx(t, _nitro_t)):
		return
	_nitro_level = level
	_nitro_t = t
	_nitro_full = full
	_nitro_locked = locked
	queue_redraw()

## Skill button state, taken from the car every frame.
func set_skill(id: String, cd: float, cd_max: float) -> void:
	var q := snappedf(maxf(cd, 0.0), 0.1)
	if id == skill and is_equal_approx(q, skill_cd):
		return
	skill = id
	skill_cd = q
	skill_max = maxf(cd_max, 0.1)
	queue_redraw()

## "perfect", "storm" or "" - which second-tap window is open right now.
static func nitro_window(level: int, t: float, full: bool, locked: bool) -> String:
	if level <= 0 or locked:
		return ""
	if full and t <= CarSim.NITRO_STORM:
		return "storm"
	if t >= CarSim.NITRO_PERFECT.x and t <= CarSim.NITRO_PERFECT.y:
		return "perfect"
	return ""

func shift_lane(dir: int) -> void:
	taps += 1          # counted even at the edge lane: in the open city a tap can mean "turn here"
	tap_dir = dir
	var to := clampi(lane + dir, -1, 1)
	if to != lane:
		lane = to
		Sfx.play("click", 0.5)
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
	var k := clampf(float(Game.settings.btn_scale), 0.8, 1.3)
	var easy: bool = Game.settings.control == "easy"
	var auto := bool(Game.settings.auto_gas)
	_zones.clear()
	if easy:
		var d := 224.0 * k
		_zones["nitro"] = Rect2(right - 30 - d, bottom - 6 - d, d, d)
		_zones["brake"] = Rect2(left, bottom - 184 * k, 264 * k, 184 * k)
		var sd := 150.0 * k
		_zones["skill"] = Rect2(right - 30 - d - 46 - sd, bottom - 6 - sd, sd, sd)
	else:
		var brake: Rect2
		if auto:
			brake = Rect2(right - 190 * k, bottom - 200 * k, 190 * k, 200 * k)
		else:
			_zones["gas"] = Rect2(right - 160 * k, bottom - 232 * k, 160 * k, 232 * k)
			brake = Rect2(right - 160 * k - 14 - 176 * k, bottom - 158 * k, 176 * k, 158 * k)
		_zones["brake"] = brake
		var d := 168.0 * k
		# big buttons push nitro towards the middle, clear of the map and the standings
		var inward := maxf(k - 1.0, 0.0) * (600.0 if auto else 330.0) + (36.0 if auto else 8.0)
		var nc := Vector2(brake.get_center().x - inward, brake.position.y - 34 - d * 0.5)
		_zones["nitro"] = Rect2(nc - Vector2(d, d) * 0.5, Vector2(d, d))
		var sd := 136.0 * k
		# left of nitro, clear of its timing ring
		_zones["skill"] = Rect2(nc.x - d * 0.5 - 42.0 - sd, nc.y - sd * 0.5, sd, sd)
		match Game.settings.control:
			"wheel":
				_zones["wheel"] = Rect2(left + 8, bottom - WHEEL_R * 2.0 * k, WHEEL_R * 2.0 * k, WHEEL_R * 2.0 * k)
			"tilt":
				_zones["calib"] = Rect2(left, bottom - 104 * k, 200 * k, 104 * k)
			_:
				_zones["left"] = Rect2(left, bottom - 176 * k, 172 * k, 176 * k)
				_zones["right"] = Rect2(left + 172 * k + 22, bottom - 176 * k, 172 * k, 176 * k)
	if bool(Game.settings.lefty):
		var axis := left + right
		for role in _zones:
			var r: Rect2 = _zones[role]
			r.position.x = axis - r.end.x
			_zones[role] = r
		# left stays left of right
		if _zones.has("left"):
			var t: Rect2 = _zones.left
			_zones["left"] = _zones.right
			_zones["right"] = t
	modulate.a = clampf(float(Game.settings.hud_alpha), 0.4, 1.0)
	queue_redraw()

func _wheel_radius() -> float:
	return WHEEL_R * clampf(float(Game.settings.btn_scale), 0.8, 1.3)

func _hit(p: Vector2) -> String:
	var found := ""
	var bd := INF
	for role in _zones:
		if role == "skill" and skill == "":
			continue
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
			elif role == "skill":
				_skill_taps = 1
			elif role == "nitro":
				_taps = mini(_taps + 1, 2)
			elif role == "" and Game.settings.control == "easy" and e.position.y > size.y * TAP_TOP:
				_swipes[i] = {"from": e.position, "done": false}
		else:
			if _swipes.has(i):
				var sw: Dictionary = _swipes[i]
				if not sw.done and not e.canceled:
					shift_lane(-1 if sw.from.x < size.x * 0.5 else 1)
				_swipes.erase(i)
			_fingers.erase(i)
		queue_redraw()
	elif e is InputEventScreenDrag:
		var i: int = e.index
		if not _fingers.has(i):
			return
		if _swipes.has(i):
			var sw: Dictionary = _swipes[i]
			var d: Vector2 = e.position - sw.from
			if not sw.done and absf(d.x) >= SWIPE and absf(d.x) > absf(d.y):
				sw.done = true
				shift_lane(1 if d.x > 0.0 else -1)
			return
		var role: String = _fingers[i]
		if role == "wheel":
			var reach := _wheel_radius() * 0.8 / clampf(float(Game.settings.steer_sens), 0.5, 1.5)
			_wheel = clampf(_wheel_base + (e.position.x - _wheel_x) / reach, -1.0, 1.0)
			queue_redraw()
		elif role == "" or role in SLIDE_ROLES:
			# a thumb may roll from one button to its neighbour
			var now := _hit(e.position)
			if now != role and (now == "" or now in SLIDE_ROLES):
				_fingers[i] = now
				if now == "nitro":
					_taps = mini(_taps + 1, 2)
				queue_redraw()

func _down(role: String) -> bool:
	return _fingers.values().has(role)

func _process(dt: float) -> void:
	if not active:
		return
	if _hint_t > 0.0 and is_visible_in_tree():
		_hint_t -= dt
		queue_redraw()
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
	var scheme: String = Game.settings.control
	var easy := scheme == "easy"
	if active:
		var sens := clampf(float(Game.settings.steer_sens), 0.5, 1.5)
		match scheme:
			"wheel":
				steer = _wheel
			"tilt":
				steer = _tilt
			"easy":
				pass  # the race steers towards `lane`
			_:
				steer = (float(_down("right")) - float(_down("left"))) * minf(sens, 1.0)
		gas = _down("gas")
		brake = _down("brake")
		if not easy:
			var k := float(_key(KEY_RIGHT, KEY_D)) - float(_key(KEY_LEFT, KEY_A))
			if k != 0.0:
				steer = k
		gas = gas or _key(KEY_UP, KEY_W)
		brake = brake or _key(KEY_DOWN, KEY_S) or Input.is_physical_key_pressed(KEY_SPACE)
		# the car reacts to presses: every tap must show up as its own off -> on edge
		var held := _down("nitro") or Input.is_physical_key_pressed(KEY_SHIFT)
		if _taps > 0:
			nitro = not _nitro_out
			if nitro:
				_taps -= 1
		else:
			nitro = held and (_nitro_out or Input.is_physical_key_pressed(KEY_SHIFT))
	_nitro_out = nitro
	var e_down := Input.is_physical_key_pressed(KEY_E)
	if active and e_down and not _key_e:
		_skill_taps = 1
	_key_e = e_down
	skill_sent = active and _skill_taps > 0 and skill != ""
	_skill_taps = 0
	inp.set("skill", skill_sent)
	inp.steer = clampf(steer, -1.0, 1.0)
	inp.brake = 1.0 if brake else 0.0
	var auto := easy or bool(Game.settings.auto_gas)
	inp.throttle = 1.0 if gas or (active and auto and not brake) else 0.0
	inp.nitro = nitro

func _unhandled_key_input(e: InputEvent) -> void:
	if not active or Game.settings.control != "easy" or not e.is_pressed() or e.is_echo():
		return
	match (e as InputEventKey).physical_keycode:
		KEY_LEFT, KEY_A:
			shift_lane(-1)
		KEY_RIGHT, KEY_D:
			shift_lane(1)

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
	var easy: bool = Game.settings.control == "easy"
	if _zones.has("gas"):
		_pedal(_zones.gas, "GAZ", _down("gas") or (active and _key(KEY_UP, KEY_W)), true)
	if easy:
		_drift_button(_zones.brake, _down("brake"))
		_lane_marks()
	else:
		_pedal(_zones.brake, "FREN", _down("brake"), false)
	_nitro(_zones.nitro, _down("nitro"))
	if skill != "" and _zones.has("skill"):
		_skill_button(_zones.skill, _down("skill"))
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
	var k := r.size.y / (232.0 if tall else 158.0)
	if not tall and Game.settings.auto_gas:
		k = r.size.y / 200.0
	# tread
	var n := 4 if tall else 2
	for i in n:
		var y := q.position.y + (26 + i * 24) * k
		UiTheme.slab(self, Rect2(c.x - 40 * k, y, 84 * k, 10 * k), Color(ink, 0.3), 0.6)
	UiTheme.text(self, Vector2(c.x, q.end.y - (26 if tall else 46) * k), title, int(46 * k), ink, UiTheme.font(true, true), 1, not down)
	if title == "FREN":
		UiTheme.text(self, Vector2(c.x - 4, q.end.y - 18 * k), "DRIFT", int(24 * k), Color(ink, 0.8), UiTheme.font(false, true), 1, not down)

func _drift_button(r: Rect2, down: bool) -> void:
	var q := r.grow(-5.0) if down else r
	UiTheme.slab(self, q, Color(UiTheme.ACCENT, 0.9) if down else Color(UiTheme.PANEL, 0.64), 0.14,
		UiTheme.ACCENT if down else Color(1, 1, 1, 0.45), 3.0)
	var ink := UiTheme.INK if down else UiTheme.TEXT
	var c := q.get_center()
	var k := r.size.y / 184.0
	# two curved tyre marks
	for o in [0.0, 30.0]:
		draw_arc(c + Vector2(-52 + o, 4) * k, 62 * k, -PI * 0.55, -PI * 0.02, 20, Color(ink, 0.45), 11.0 * k, true)
	UiTheme.text(self, Vector2(c.x - 4, q.end.y - 28 * k), "DRIFT", int(62 * k), ink, UiTheme.font(true, true), 1, not down)

## Easy scheme: which of the three lanes is chosen, and a first-seconds hint.
func _lane_marks() -> void:
	var mid := size.x * 0.5
	var y := size.y - UiTheme.safe_margins(self).w - 90.0
	for i in 3:
		var here := lane == i - 1
		UiTheme.slab(self, Rect2(mid - 111 + i * 76, y - (4 if here else 0), 70, 24 if here else 16),
			UiTheme.ACCENT if here else Color(1, 1, 1, 0.3), 0.5, Color(0, 0, 0, 0.5), 1.5)
	if _hint_t <= 0.0:
		return
	var a := clampf(_hint_t, 0.0, 1.0)
	for side in [-1.0, 1.0]:
		var c := Vector2(mid + side * size.x * 0.27, size.y * 0.52)
		UiTheme.slab(self, Rect2(c.x - 130, c.y - 60, 260, 120), Color(UiTheme.PANEL, 0.6 * a))
		draw_polyline(PackedVector2Array([c + Vector2(side * 4 - 20 * side, -44), c + Vector2(side * 24, -22), c + Vector2(side * 4 - 20 * side, 0)]), Color(UiTheme.ACCENT, a), 10.0, true)
		UiTheme.text(self, c + Vector2(0, 40), "DOKUN / KAYDIR", 28, Color(UiTheme.TEXT, a), UiTheme.font(true, true), 1)

## Tap button with the second-tap timing ring around it.
func _nitro(r: Rect2, down: bool) -> void:
	var c := r.get_center()
	var k := r.size.x / 168.0
	var rad := r.size.x * 0.5 - (4.0 if down else 0.0)
	var window := nitro_window(_nitro_level, _nitro_t, _nitro_full, _nitro_locked)
	var hot: Color = [UiTheme.ACCENT, UiTheme.ACCENT, UiTheme.CYAN, UiTheme.VIOLET][_nitro_level]
	var fill := Color(UiTheme.PANEL, 0.66)
	if window != "":
		fill = UiTheme.CYAN if window == "perfect" else UiTheme.VIOLET
	elif down:
		fill = Color(UiTheme.ACCENT, 0.9)
	elif _nitro_level > 0:
		fill = Color(hot.darkened(0.55), 0.85)
	draw_circle(c, rad, fill)
	var bright := window != "" or down
	draw_arc(c, rad - 8 * k, 0, TAU, 64, Color(0, 0, 0, 0.25) if bright else Color(1, 1, 1, 0.18), 9.0 * k, true)
	if _nitro_charge > 0.0:
		draw_arc(c, rad - 8 * k, -PI * 0.5, -PI * 0.5 + TAU * _nitro_charge, 64,
			UiTheme.INK if bright else hot, 9.0 * k, true)
	var ink := UiTheme.INK if bright else UiTheme.TEXT
	if not bright and _nitro_level == 0 and _nitro_charge < 0.1:
		ink = UiTheme.MUTED
	for i in 2:
		var o := c + Vector2(-14 + i * 24, -24) * k
		draw_colored_polygon(PackedVector2Array([o + Vector2(-8, -19) * k, o + Vector2(12, 0) * k, o + Vector2(-8, 19) * k, o + Vector2(-1, 0) * k]), ink)
	var word := "DOKUN!" if window != "" else "NİTRO"
	UiTheme.text(self, c + Vector2(0, 42 * k), word, int(40 * k), ink, UiTheme.font(true, true), 1, not bright)
	if _nitro_level > 0 and not _nitro_locked and _nitro_t < RING_T:
		_timing_ring(c, r.size.x * 0.5 + 18.0)

func _timing_ring(c: Vector2, rad: float) -> void:
	var ang := func(t: float) -> float: return -PI * 0.5 + TAU * t / RING_T
	draw_arc(c, rad, 0, TAU, 64, Color(UiTheme.INK, 0.9), 24.0, true)
	if _nitro_full:
		draw_arc(c, rad, ang.call(0.0), ang.call(CarSim.NITRO_STORM), 32, UiTheme.VIOLET, 18.0, true)
	draw_arc(c, rad, ang.call(CarSim.NITRO_PERFECT.x), ang.call(CarSim.NITRO_PERFECT.y), 32, UiTheme.CYAN, 18.0, true)
	draw_arc(c, rad, ang.call(0.0), ang.call(_nitro_t), 64, Color(1, 1, 1, 0.55), 5.0, true)
	var dir := Vector2.from_angle(ang.call(_nitro_t))
	draw_line(c + dir * (rad - 18), c + dir * (rad + 18), UiTheme.INK, 13.0, true)
	draw_line(c + dir * (rad - 16), c + dir * (rad + 16), Color.WHITE, 7.0, true)

const SKILL_WORDS := {"sok": "ŞOK", "kalkan": "KALKAN", "turbo": "TURBO", "civi": "ÇİVİ"}

## Round button with the cooldown sweeping back around it.
func _skill_button(r: Rect2, down: bool) -> void:
	var c := r.get_center()
	var rad := r.size.x * 0.5 - (4.0 if down else 0.0)
	var k := r.size.x / 136.0
	var ready := skill_cd <= 0.0
	draw_circle(c, rad, Color(UiTheme.ACCENT, 0.92) if ready and down else Color(UiTheme.PANEL, 0.7))
	var ink := UiTheme.INK if ready and down else (UiTheme.TEXT if ready else Color(1, 1, 1, 0.35))
	draw_arc(c, rad - 5 * k, 0, TAU, 56, Color(1, 1, 1, 0.18), 7.0 * k, true)
	var part := 1.0 if ready else clampf(1.0 - skill_cd / skill_max, 0.0, 1.0)
	if part > 0.0:
		draw_arc(c, rad - 5 * k, -PI * 0.5, -PI * 0.5 + TAU * part, 56, UiTheme.ACCENT, 7.0 * k, true)
	skill_icon(self, c + Vector2(0, -16 * k), 30.0 * k, skill, ink)
	if ready:
		UiTheme.text(self, c + Vector2(0, 42 * k), SKILL_WORDS.get(skill, "YETENEK"), int(28 * k), ink, UiTheme.font(true, true), 1, not down)
	else:
		UiTheme.text(self, c + Vector2(0, 44 * k), str(ceili(skill_cd)), int(36 * k), UiTheme.TEXT, UiTheme.font(true, true, true), 1)

static func skill_icon(ci: CanvasItem, c: Vector2, r: float, id: String, col: Color) -> void:
	match id:
		"sok":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.25, -r), c + Vector2(-r * 0.55, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
				c + Vector2(-r * 0.25, r), c + Vector2(r * 0.55, -r * 0.2), c + Vector2(r * 0.05, -r * 0.2)]), col)
		"kalkan":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r * 0.8, -r * 0.62), c + Vector2(r * 0.68, r * 0.3),
				c + Vector2(0, r), c + Vector2(-r * 0.68, r * 0.3), c + Vector2(-r * 0.8, -r * 0.62)]), col)
		"civi":
			ci.draw_rect(Rect2(c.x - r, c.y + r * 0.35, r * 2.0, r * 0.3), col)
			for i in 4:
				var x := c.x - r + i * r * 0.5
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x + r * 0.04, c.y + r * 0.36), Vector2(x + r * 0.25, c.y - r * 0.65), Vector2(x + r * 0.46, c.y + r * 0.36)]), col)
		_:
			for i in 3:
				var o := c + Vector2(0, -r * 0.55 + i * r * 0.55)
				ci.draw_polyline(PackedVector2Array([o + Vector2(-r * 0.7, r * 0.34), o + Vector2(0, -r * 0.24), o + Vector2(r * 0.7, r * 0.34)]), col, r * 0.24)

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
	var k := _wheel_radius() / WHEEL_R
	draw_set_transform(c, 0.0, Vector2(k, k))
	c = Vector2.ZERO
	draw_circle(c, WHEEL_R, Color(UiTheme.PANEL, 0.34))
	draw_set_transform((_zones.wheel as Rect2).get_center(), _wheel * deg_to_rad(110.0), Vector2(k, k))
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
