class_name UiTheme
extends RefCounted
## Shared look: dark slanted glass panels, one hot-amber accent, condensed oblique numerals.

const ACCENT := Color(1.0, 0.69, 0.0)
const ACCENT_HI := Color(1.0, 0.82, 0.36)
const INK := Color(0.035, 0.043, 0.07)
const PANEL := Color(0.035, 0.047, 0.085, 0.80)
const PANEL_SOFT := Color(0.035, 0.047, 0.085, 0.66)
const LINE := Color(1.0, 1.0, 1.0, 0.14)
const TEXT := Color(0.97, 0.98, 1.0)
const MUTED := Color(0.66, 0.71, 0.82)
const DANGER := Color(0.93, 0.16, 0.13)
const SKEW := 0.2   # horizontal shift per pixel of height
# nitro levels and status colours
const CYAN := Color(0.25, 0.88, 1.0)
const VIOLET := Color(0.71, 0.48, 1.0)
const GOOD := Color(0.36, 0.86, 0.45)
# police colours: chase screens only
const COP_RED := Color(0.91, 0.17, 0.2)
const COP_BLUE := Color(0.18, 0.44, 0.98)

static var _cache := {}
static var _theme: Theme
## Tests may force safe-area margins (left, top, right, bottom).
static var debug_safe := Vector4(-1, -1, -1, -1)

static func font(heavy := false, oblique := false, tabular := false) -> Font:
	var key := "%s%s%s" % [heavy, oblique, tabular]
	if _cache.has(key):
		return _cache[key]
	var f := FontVariation.new()
	f.base_font = load("res://assets/fonts/usr_condensed_%d.ttf" % (800 if heavy else 600))
	if oblique:
		f.variation_transform = Transform2D(Vector2(1.0, 0.2), Vector2(0.0, 1.0), Vector2.ZERO)
	if tabular:
		f.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("tnum"): 1}
	_cache[key] = f
	return f

static func text_width(s: String, size: int, f: Font) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

## Draw text with p on the baseline; align 0 left, 1 centre, 2 right.
static func text(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, f: Font, align := 0, shadow := true) -> float:
	var w := text_width(s, size, f)
	var at := p - Vector2(w * 0.5 * align, 0)
	if shadow:
		ci.draw_string(f, at + Vector2(0, maxf(1.0, size * 0.05)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.55 * col.a))
	ci.draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	return w

## Parallelogram leaning forward, inscribed in r.
static func slant(r: Rect2, skew := SKEW) -> PackedVector2Array:
	var d := minf(r.size.y * skew, r.size.x * 0.5)
	return PackedVector2Array([
		r.position + Vector2(d, 0), Vector2(r.end.x, r.position.y),
		Vector2(r.end.x - d, r.end.y), Vector2(r.position.x, r.end.y)])

## Every slab, tick and bar goes to the GPU as one triangle list with soft edges. Between batch_begin and
## batch_end all of them share a single draw call, which matters a lot on phones.
static var _bv := PackedVector2Array()
static var _bc := PackedColorArray()
static var _bi := PackedInt32Array()
static var _batching := false

static func batch_begin() -> void:
	_batching = true

static func batch_end(ci: CanvasItem) -> void:
	_batching = false
	if _bi.size() > 0:
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _bi, _bv, _bc)
	_bv = PackedVector2Array()
	_bc = PackedColorArray()
	_bi = PackedInt32Array()

## Moves the sides of a clockwise convex polygon outwards by d.
static func _grown(p: PackedVector2Array, d: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := p.size()
	for i in n:
		var e0 := (p[i] - p[(i + n - 1) % n]).normalized()
		var e1 := (p[(i + 1) % n] - p[i]).normalized()
		var n0 := Vector2(e0.y, -e0.x)
		var n1 := Vector2(e1.y, -e1.x)
		out.append(p[i] + (n0 + n1) * (d / maxf(1.0 + n0.dot(n1), 0.35)))
	return out

static func _ring(a: PackedVector2Array, ca: Color, b: PackedVector2Array, cb: Color) -> void:
	var o := _bv.size()
	var n := a.size()
	for i in n:
		_bv.append(a[i])
		_bc.append(ca)
		_bv.append(b[i])
		_bc.append(cb)
		var j := (i + 1) % n
		_bi.append_array(PackedInt32Array([o + i * 2, o + i * 2 + 1, o + j * 2, o + j * 2, o + i * 2 + 1, o + j * 2 + 1]))

## Clockwise convex polygon with a soft edge and an optional border.
static func convex(ci: CanvasItem, p: PackedVector2Array, col: Color, edge := Color.TRANSPARENT, edge_w := 2.0) -> void:
	var single := not _batching
	var soft := 0.6
	var inner := _grown(p, -soft)
	var o := _bv.size()
	for v in inner:
		_bv.append(v)
		_bc.append(col)
	for i in range(1, inner.size() - 1):
		_bi.append_array(PackedInt32Array([o, o + i, o + i + 1]))
	if edge.a > 0.0:
		var h := edge_w * 0.5
		var clear := Color(edge, 0.0)
		var i0 := _grown(p, -h - soft)
		var i1 := _grown(p, -h + soft)
		var o0 := _grown(p, h - soft)
		_ring(i0, clear, i1, edge)
		_ring(i1, edge, o0, edge)
		_ring(o0, edge, _grown(p, h + soft), clear)
	else:
		_ring(inner, col, _grown(p, soft), Color(col, 0.0))
	if single:
		batch_end(ci)

static func tick(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	var s := (b - a).normalized().orthogonal() * (w * 0.5)
	var p := PackedVector2Array([a + s, b + s, b - s, a - s])
	if (p[1] - p[0]).cross(p[2] - p[1]) < 0.0:
		p.reverse()
	convex(ci, p, col)

static func slab(ci: CanvasItem, r: Rect2, col: Color, skew := SKEW, edge := Color.TRANSPARENT, edge_w := 2.0) -> void:
	if r.size.x > 0.5 and r.size.y > 0.5:
		convex(ci, slant(r, skew), col, edge, edge_w)

static func box(bg: Color, skew := SKEW, border := Color.TRANSPARENT, left := 0, bottom := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.skew = Vector2(skew, 0)
	s.border_color = border
	s.border_width_left = left
	s.border_width_bottom = bottom
	s.content_margin_left = 26
	s.content_margin_right = 26
	s.content_margin_top = 8
	s.content_margin_bottom = 10
	s.anti_aliasing = true
	return s

static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 28
	t.set_color("font_color", "Label", TEXT)
	_button(t, "Button", box(PANEL, SKEW, LINE, 0, 3), box(Color(0.09, 0.11, 0.18, 0.92), SKEW, ACCENT, 0, 3),
		box(ACCENT, SKEW), TEXT, INK, 30)
	t.set_type_variation("Primary", "Button")
	_button(t, "Primary", box(ACCENT, SKEW, Color(0.62, 0.36, 0.0), 0, 7), box(ACCENT_HI, SKEW, Color(0.62, 0.36, 0.0), 0, 7),
		box(Color(1.0, 0.9, 0.62), SKEW), INK, INK, 42)
	t.set_type_variation("Ghost", "Button")
	_button(t, "Ghost", box(Color(1, 1, 1, 0.09), SKEW, Color(1, 1, 1, 0.3), 0, 3), box(Color(1, 1, 1, 0.15), SKEW, ACCENT, 0, 3),
		box(ACCENT, SKEW), TEXT, INK, 36)
	t.set_type_variation("Segment", "Button")
	_button(t, "Segment", box(Color(1, 1, 1, 0.07), SKEW, LINE, 0, 2), box(Color(1, 1, 1, 0.13), SKEW, LINE, 0, 2),
		box(ACCENT, SKEW), MUTED, INK, 28)
	# many choices share a row: segments keep their text margins small
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var seg := t.get_stylebox(st, "Segment").duplicate() as StyleBox
		seg.content_margin_left = 10
		seg.content_margin_right = 10
		t.set_stylebox(st, "Segment", seg)
	for st in ["normal", "focus", "read_only"]:
		var le := box(Color(1, 1, 1, 0.08), 0.0, ACCENT if st == "focus" else LINE, 0, 3)
		if st == "focus":
			le.draw_center = false
		t.set_stylebox(st, "LineEdit", le)
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_color("caret_color", "LineEdit", ACCENT)
	t.set_color("selection_color", "LineEdit", Color(ACCENT, 0.35))
	t.set_font_size("font_size", "LineEdit", 30)
	_theme = t
	return t

static func _button(t: Theme, type: String, normal: StyleBox, hover: StyleBox, pressed: StyleBox, col: Color, col_down: Color, size: int) -> void:
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, hover)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	t.set_stylebox("disabled", type, normal)
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	t.set_color("font_color", type, col)
	t.set_color("font_hover_color", type, col)
	t.set_color("font_focus_color", type, col)
	for n in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(n, type, col_down)
	t.set_font("font", type, font(true, true))
	t.set_font_size("font_size", type, size)

static func label(s: String, size := 28, col := TEXT, heavy := false, oblique := false) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font(heavy, oblique))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(s: String, cb: Callable, variation := "", min_size := Vector2(220, 76)) -> Button:
	var b := Button.new()
	b.text = s
	b.theme_type_variation = variation
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	press_fx(b)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		if cb.is_valid():
			cb.call())
	return b

## Short squash on press.
static func press_fx(b: BaseButton) -> void:
	b.button_down.connect(func() -> void:
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2(0.95, 0.95), 0.06))
	b.button_up.connect(func() -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))

## Anchor c to a relative point of its parent with a pixel rectangle around it.
static func place(c: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y

static func full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

## Safe-area margins (left, top, right, bottom) in canvas units.
static func safe_margins(node: Node) -> Vector4:
	if debug_safe.x >= 0.0:
		return debug_safe
	if not OS.has_feature("mobile") or not node.is_inside_tree():
		return Vector4.ZERO
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if win.x <= 0.0 or win.y <= 0.0 or safe.size.x <= 0.0:
		return Vector4.ZERO
	var k := node.get_viewport().get_visible_rect().size / win
	return Vector4(
		clampf(safe.position.x, 0.0, win.x * 0.12) * k.x, clampf(safe.position.y, 0.0, win.y * 0.12) * k.y,
		clampf(win.x - safe.end.x, 0.0, win.x * 0.12) * k.x, clampf(win.y - safe.end.y, 0.0, win.y * 0.12) * k.y)

## A themed full-screen root that stays inside the safe area.
static func safe_root(layer: Node) -> Control:
	var c := SafeRoot.new()
	c.theme = theme()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(c)
	return c

class SafeRoot extends Control:
	func _ready() -> void:
		get_viewport().size_changed.connect(apply)
		apply()

	func apply() -> void:
		var m := UiTheme.safe_margins(self)
		set_anchors_preset(Control.PRESET_FULL_RECT)
		offset_left = m.x
		offset_top = m.y
		offset_right = -m.z
		offset_bottom = -m.w

static func time_text(t: float) -> String:
	if t < 0.0:
		return "--:--.--"
	var cs := int(round(t * 100.0))
	return "%d:%02d.%02d" % [cs / 6000, (cs / 100) % 60, cs % 100]

## Sounds that the audio module may not ship yet are skipped silently.
static func sfx(name: String) -> void:
	if Sfx.NAMES.has(name):
		Sfx.play(name)

## Uppercase with the Turkish dotted and dotless i.
static func upper(s: String) -> String:
	return s.replace("i", "İ").replace("ı", "I").to_upper()

## 12500 -> "12.500"
static func num(n: float) -> String:
	var v := str(absi(int(round(n))))
	var out := ""
	while v.length() > 3:
		out = "." + v.right(3) + out
		v = v.left(-3)
	return ("-" if n < -0.5 else "") + v + out

static func star(ci: CanvasItem, c: Vector2, r: float, col: Color, edge := Color(0, 0, 0, 0.6)) -> void:
	var p := PackedVector2Array()
	for i in 10:
		p.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.46))
	ci.draw_colored_polygon(p, col)
	p.append(p[0])
	ci.draw_polyline(p, edge, maxf(1.0, r * 0.09), true)

## A row of `of` stars centred on c, `n` of them lit.
static func stars(ci: CanvasItem, c: Vector2, n: int, of: int, r: float, col := ACCENT) -> void:
	for i in of:
		star(ci, c + Vector2((i - (of - 1) * 0.5) * r * 2.15, 0), r, col if i < n else Color(0.2, 0.22, 0.32))

## The game's money sign: an amber coin. Never a real currency symbol.
static func coin(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_circle(c, r, ACCENT)
	ci.draw_arc(c, r * 0.68, 0, TAU, 24, Color(0.55, 0.33, 0.0), r * 0.14, true)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.12, -r * 0.46), c + Vector2(-r * 0.24, r * 0.08),
		c + Vector2(0, r * 0.08), c + Vector2(-r * 0.12, r * 0.46), c + Vector2(r * 0.26, -r * 0.1), c + Vector2(r * 0.02, -r * 0.1)]), INK)

static func lock(ci: CanvasItem, c: Vector2, r: float, col := MUTED) -> void:
	ci.draw_arc(c + Vector2(0, -r * 0.25), r * 0.45, PI, TAU, 16, col, r * 0.2, true)
	ci.draw_line(c + Vector2(-r * 0.45, -r * 0.27), c + Vector2(-r * 0.45, 0), col, r * 0.2)
	ci.draw_line(c + Vector2(r * 0.45, -r * 0.27), c + Vector2(r * 0.45, 0), col, r * 0.2)
	ci.draw_rect(Rect2(c.x - r * 0.72, c.y - r * 0.05, r * 1.44, r), col)

## Small helmeted head in profile, facing right. Used for drivers in lists and maps.
static func helmet(ci: CanvasItem, c: Vector2, r: float, col: Color, accent := ACCENT) -> void:
	var p := PackedVector2Array()
	for i in 25:
		p.append(c + Vector2.from_angle(lerpf(PI * 0.75, PI * 2.12, i / 24.0)) * r)
	p.append(c + Vector2(r * 0.98, r * 0.62))
	p.append(c + Vector2(r * 0.35, r * 0.86))
	ci.draw_colored_polygon(p, col)
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.1, -r * 0.24), c + Vector2(r * 0.93, -r * 0.3),
		c + Vector2(r * 1.0, r * 0.2), c + Vector2(r * 0.12, r * 0.24)]), INK)
	ci.draw_line(c + Vector2(r * 0.14, -r * 0.14), c + Vector2(r * 0.8, -r * 0.18), Color(1, 1, 1, 0.55), maxf(1.0, r * 0.08), true)
	ci.draw_arc(c, r * 0.72, PI * 1.08, PI * 1.62, 16, accent, maxf(2.0, r * 0.16), true)

## Draws wrapped text and returns the height used.
static func paragraph(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, f: Font, width: float, lines := 3) -> float:
	ci.draw_multiline_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, lines, col)
	return minf(f.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, width, size).y, f.get_height(size) * lines)
