class_name UiWidgets
extends RefCounted
## Custom-drawn controls used instead of stock Godot widgets.

## Segmented drag slider, value kept within [lo, hi].
class BarSlider extends Control:
	signal changed(v: float)
	var lo := 0.0
	var hi := 1.0
	var step := 0.05
	var value := 0.5
	var _finger := false

	func _init(v: float, a := 0.0, b := 1.0, st := 0.05) -> void:
		lo = a
		hi = b
		step = st
		value = clampf(v, a, b)
		custom_minimum_size = Vector2(380, 64)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_finger = e.pressed
			if e.pressed:
				_at(e.position.x)
			else:
				Sfx.play("click")
			accept_event()
		elif e is InputEventMouseMotion and _finger:
			_at(e.position.x)
			accept_event()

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

	func _init(options: Array, current: int, width := 500.0) -> void:
		add_theme_constant_override("separation", 6)
		for i in options.size():
			var b := UiTheme.button(options[i], _pick.bind(i), "Segment", Vector2((width - 6.0 * (options.size() - 1)) / options.size(), 64))
			b.toggle_mode = true
			b.button_pressed = i == current
			add_child(b)
			buttons.append(b)

	func _pick(i: int) -> void:
		for k in buttons.size():
			buttons[k].set_pressed_no_signal(k == i)
		picked.emit(i)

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
		custom_minimum_size = Vector2(350, 340)
		UiTheme.press_fx(self)
		for st in ["normal", "hover", "pressed", "hover_pressed"]:
			add_theme_stylebox_override(st, UiTheme.box(
				Color(0.085, 0.105, 0.18) if st == "normal" else Color(0.13, 0.15, 0.25), 0.08,
				UiTheme.LINE if st == "normal" else UiTheme.ACCENT, 0, 6))

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 115)
		var a := UiTheme.ACCENT
		match kind:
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
		UiTheme.text(self, Vector2(size.x * 0.5, 302), info, 23, UiTheme.MUTED, UiTheme.font(), 1)
