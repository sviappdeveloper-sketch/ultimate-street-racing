class_name UiWidgets
extends RefCounted
## Custom-drawn controls used instead of stock Godot widgets.

## Segmented drag slider, value kept within [lo, hi]. A vertical swipe that starts on it
## belongs to the list behind it and leaves the value alone.
class BarSlider extends Control:
	signal changed(v: float)
	const SLOP := 14.0
	var lo := 0.0
	var hi := 1.0
	var step := 0.05
	var value := 0.5
	var enabled := true
	var _finger := false
	var _from := Vector2.ZERO
	var _axis := 0      # 0 undecided, 1 sideways (ours), 2 scrolling (not ours)

	func _init(v: float, a := 0.0, b := 1.0, st := 0.05) -> void:
		lo = a
		hi = b
		step = st
		value = clampf(v, a, b)
		custom_minimum_size = Vector2(380, 64)

	func _gui_input(e: InputEvent) -> void:
		if not enabled:
			return
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_finger = true
				_from = e.position
				_axis = 0
			elif _finger:
				_finger = false
				if _axis != 2:
					_at(e.position.x)
					Sfx.play("click")
			accept_event()
		elif e is InputEventMouseMotion and _finger:
			var d: Vector2 = e.position - _from
			if _axis == 0 and d.length() > SLOP:
				_axis = 1 if absf(d.x) >= absf(d.y) else 2
			if _axis == 1:
				_at(e.position.x)
			accept_event()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_SCROLL_BEGIN:
			_finger = false
			_axis = 2

	func _at(x: float) -> void:
		var r := clampf((x - 8.0) / maxf(size.x - 110.0, 1.0), 0.0, 1.0)
		var v := clampf(snappedf(lerpf(lo, hi, r), step), lo, hi)
		if not is_equal_approx(v, value):
			value = v
			queue_redraw()
			changed.emit(v)

	func _draw() -> void:
		var n := 16
		var w := (size.x - 100.0) / n
		var fill := roundi((value - lo) / (hi - lo) * n)
		for i in n:
			var h := lerpf(20.0, 40.0, float(i) / (n - 1))
			UiTheme.slab(self, Rect2(i * w, size.y * 0.5 + 20.0 - h, w - 1.0, h),
				UiTheme.ACCENT if i < fill else Color(1, 1, 1, 0.14))
		UiTheme.text(self, Vector2(size.x, size.y * 0.5 + 15.0), "%%%d" % roundi(value * 100.0), 34,
			UiTheme.TEXT, UiTheme.font(true, true, true), 2)

## Row of mutually exclusive slanted buttons.
class Segmented extends HBoxContainer:
	signal picked(i: int)
	var buttons: Array[Button] = []
	var current := 0

	func _init(options: Array, selected: int, width := 500.0, height := 64.0) -> void:
		add_theme_constant_override("separation", 6)
		current = selected
		for i in options.size():
			var b := UiTheme.button(options[i], _pick.bind(i), "Segment", Vector2((width - 6.0 * (options.size() - 1)) / options.size(), height))
			b.toggle_mode = true
			b.button_pressed = i == selected
			add_child(b)
			buttons.append(b)

	func _pick(i: int) -> void:
		select(i)
		picked.emit(i)

	## Show a choice without emitting.
	func select(i: int) -> void:
		current = i
		for k in buttons.size():
			buttons[k].set_pressed_no_signal(k == i)

	func set_enabled(on: bool) -> void:
		for b in buttons:
			b.disabled = not on

## Finger-scrolled column. Drags are read before the widgets see them, so a swipe that
## starts on a button or slider scrolls instead of pressing it.
class DragList extends Control:
	const SLOP := 14.0
	var content := VBoxContainer.new()
	var scroll := 0.0
	var _id := -1
	var _from := Vector2.ZERO
	var _last := 0.0
	var _axis := 0
	var _vel := 0.0

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_PASS
		content.add_theme_constant_override("separation", 8)
		add_child(content)
		resized.connect(_apply)
		content.minimum_size_changed.connect(_apply)

	func max_scroll() -> float:
		return maxf(0.0, content.get_combined_minimum_size().y - size.y)

	func set_scroll(v: float) -> void:
		scroll = clampf(v, 0.0, max_scroll())
		_apply()

	func _apply() -> void:
		scroll = clampf(scroll, 0.0, max_scroll())
		content.position = Vector2(0, -roundf(scroll))
		content.size = Vector2(size.x - 24.0, content.get_combined_minimum_size().y)
		queue_redraw()

	func _input(e: InputEvent) -> void:
		if not is_visible_in_tree():
			return
		if e is InputEventScreenTouch:
			if e.pressed and _id < 0 and get_global_rect().has_point(e.position):
				_id = e.index
				_from = e.position
				_last = e.position.y
				_axis = 0
				_vel = 0.0
			elif not e.pressed and e.index == _id:
				_id = -1
				if _axis == 2:
					content.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		elif e is InputEventScreenDrag and e.index == _id:
			var d: Vector2 = e.position - _from
			if _axis == 0 and d.length() > SLOP:
				_axis = 2 if absf(d.y) > absf(d.x) and max_scroll() > 0.0 else 1
				if _axis == 2:
					content.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
					_unsquash(content)
			if _axis == 2:
				var step: float = _last - e.position.y
				set_scroll(scroll + step)
				_vel = step * 60.0
			_last = e.position.y

	func _unsquash(n: Node) -> void:
		if n is BaseButton:
			(n as Control).scale = Vector2.ONE
		for c in n.get_children():
			_unsquash(c)

	func _process(dt: float) -> void:
		if _id < 0 and absf(_vel) > 8.0:
			set_scroll(scroll + _vel * dt)
			_vel *= exp(-5.0 * dt)

	func _draw() -> void:
		var m := max_scroll()
		if m <= 0.0:
			return
		var h := maxf(size.y * size.y / (size.y + m), 60.0)
		draw_rect(Rect2(size.x - 8, 0, 6, size.y), Color(1, 1, 1, 0.08))
		draw_rect(Rect2(size.x - 8, (size.y - h) * scroll / m, 6, h), UiTheme.ACCENT)

## Short message that pops up over a menu.
class Toast extends Control:
	var message := ""
	var _tween: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(700, 76)
		modulate.a = 0.0

	func pop(text: String) -> void:
		message = text
		queue_redraw()
		if _tween:
			_tween.kill()
		modulate.a = 1.0
		_tween = create_tween()
		_tween.tween_interval(1.6)
		_tween.tween_property(self, "modulate:a", 0.0, 0.3)

	func _draw() -> void:
		var f := UiTheme.font(true, true)
		var w := UiTheme.text_width(message, 40, f) + 80.0
		UiTheme.slab(self, Rect2((size.x - w) * 0.5, 0, w, 68), UiTheme.ACCENT)
		UiTheme.text(self, Vector2(size.x * 0.5, 48), message, 40, UiTheme.INK, f, 1, false)

## Moves a screen up while the Android keyboard would cover the text field.
class KeyboardLift extends Node:
	## Tests set this (canvas units) to stand in for the real keyboard.
	static var debug_height := -1.0
	var field: LineEdit
	var apply: Callable
	var lift := 0.0

	func _init(f: LineEdit, move: Callable) -> void:
		field = f
		apply = move
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _height() -> float:
		if debug_height >= 0.0:
			return debug_height
		if not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
			return 0.0
		var win := float(DisplayServer.window_get_size().y)
		return DisplayServer.virtual_keyboard_get_height() * get_viewport().get_visible_rect().size.y / maxf(win, 1.0)

	func _process(_dt: float) -> void:
		var want := 0.0
		if is_instance_valid(field) and field.has_focus():
			var h := _height()
			if h > 0.0:
				# where the field would be without the lift
				var bottom := field.get_global_transform_with_canvas().origin.y + field.size.y - lift
				want = minf(0.0, get_viewport().get_visible_rect().size.y - h - 20.0 - bottom)
		if not is_equal_approx(want, lift):
			lift = want
			apply.call(lift)

class StatBar extends Control:
	var title := ""
	var value := 0.0     # 0..1
	var readout := ""

	func _init(t: String) -> void:
		title = t
		custom_minimum_size = Vector2(430, 40)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_value(v: float, text_value: String) -> void:
		value = clampf(v, 0.0, 1.0)
		readout = text_value
		queue_redraw()

	func _draw() -> void:
		UiTheme.text(self, Vector2(0, 29), title, 24, UiTheme.MUTED, UiTheme.font())
		var x0 := 160.0
		var n := 20
		var w := (size.x - x0 - 68.0) / n
		for i in n:
			UiTheme.slab(self, Rect2(x0 + i * w, 12, w - 1.0, 18),
				UiTheme.ACCENT if i < roundi(value * n) else Color(1, 1, 1, 0.16), 0.35)
		UiTheme.text(self, Vector2(size.x, 30), readout, 28, UiTheme.TEXT, UiTheme.font(true, true, true), 2)

class Swatch extends Button:
	var color := Color.WHITE

	func _init(c: Color) -> void:
		color = c
		toggle_mode = true
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(62, 72)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		UiTheme.press_fx(self)
		toggled.connect(func(_on: bool) -> void: queue_redraw())

	func _draw() -> void:
		var r := Rect2(2, 12, size.x - 4, size.y - 20)
		if button_pressed:
			r = Rect2(0, 2, size.x, size.y - 6)
		UiTheme.slab(self, r, color)
		# gloss
		UiTheme.slab(self, Rect2(r.position + Vector2(r.size.y * 0.1, 3), Vector2(r.size.x - r.size.y * 0.14, r.size.y * 0.32)), Color(1, 1, 1, 0.16))
		UiTheme.slab(self, r, Color.TRANSPARENT, UiTheme.SKEW, UiTheme.ACCENT if button_pressed else Color(1, 1, 1, 0.4), 4.0 if button_pressed else 1.5)

## The game's wordmark, set in type.
class Wordmark extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(640, 176)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := UiTheme.font(true, true)
		var w := UiTheme.text_width("STREET RACING", 104, f)
		var x := 4.0
		for c in "ULTIMATE":
			x += UiTheme.text(self, Vector2(x + 22, 48), c, 48, UiTheme.ACCENT, f) + 12.0
		# speed stripes running out of the first word
		for i in 3:
			UiTheme.slab(self, Rect2(x + 34, 17 + i * 12, w - x - 30 - i * 46, 6), Color(UiTheme.ACCENT, 1.0 - i * 0.28), 1.0)
		UiTheme.text(self, Vector2(0, 136), "STREET RACING", 104, UiTheme.TEXT, f)
		UiTheme.slab(self, Rect2(0, 152, w * 0.64, 12), UiTheme.ACCENT, 0.8)
		UiTheme.slab(self, Rect2(w * 0.64 + 6, 152, w * 0.36 - 6, 12), Color(1, 1, 1, 0.22), 0.8)

## Big card with a line icon, used for the first-run control choice.
class ControlCard extends Button:
	var kind := ""
	var title := ""
	var info := ""

	func _init(k: String, t: String, d: String) -> void:
		kind = k
		title = t
		info = d
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(330, 340)
		UiTheme.press_fx(self)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(st, UiTheme.box(
				Color(0.085, 0.105, 0.18) if st == "normal" else Color(0.13, 0.15, 0.25), 0.08,
				UiTheme.LINE if st == "normal" else UiTheme.ACCENT, 0, 6))

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 115)
		var a := UiTheme.ACCENT
		match kind:
			"easy":
				for x in [-70.0, 0.0, 70.0]:
					for y in 4:
						draw_rect(Rect2(c.x + x - 35, c.y - 70 + y * 40, 4, 22), Color(1, 1, 1, 0.35))
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -46), c + Vector2(30, 34), c + Vector2(0, 16), c + Vector2(-30, 34)]), a)
				for side in [-1.0, 1.0]:
					draw_polyline(PackedVector2Array([c + Vector2(side * 66, -22), c + Vector2(side * 96, 0), c + Vector2(side * 66, 22)]), UiTheme.TEXT, 8.0, true)
			"tilt":
				draw_set_transform(c, -0.3)
				draw_rect(Rect2(-82, -46, 164, 92), a, false, 7.0)
				draw_rect(Rect2(-64, -32, 122, 64), Color(1, 1, 1, 0.12))
				draw_circle(Vector2(70, 0), 6, a)
				draw_set_transform(Vector2.ZERO)
				draw_arc(c, 108, -0.75, 0.15, 16, UiTheme.TEXT, 5.0, true)
				draw_arc(c, 108, PI - 0.75, PI + 0.15, 16, UiTheme.TEXT, 5.0, true)
			"wheel":
				draw_arc(c, 76, 0, TAU, 48, a, 14.0, true)
				for ang in [0.0, PI * 0.5, PI]:
					draw_line(c, c + Vector2.from_angle(ang) * 72, a, 10.0, true)
				draw_circle(c, 22, a)
				draw_circle(c, 9, UiTheme.INK)
			_:
				for side in [-1.0, 1.0]:
					var m: Vector2 = c + Vector2(side * 68, 0)
					draw_arc(m, 54, 0, TAU, 40, Color(1, 1, 1, 0.3), 3.0, true)
					draw_colored_polygon(PackedVector2Array([m + Vector2(side * 30, 0), m + Vector2(-side * 16, -28), m + Vector2(-side * 16, 28)]), a)
		UiTheme.text(self, Vector2(size.x * 0.5, 260), title, 44, UiTheme.TEXT, UiTheme.font(true, true), 1)
		UiTheme.text(self, Vector2(size.x * 0.5, 302), info, 22, UiTheme.MUTED, UiTheme.font(), 1)
