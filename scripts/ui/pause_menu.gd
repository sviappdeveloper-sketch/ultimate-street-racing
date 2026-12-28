class_name PauseMenu
extends CanvasLayer
## Shown over a frozen race. The race manager pauses the tree and frees or hides this.

signal resume
signal restart
signal quit

var _root: Control
var _settings: SettingsPanel
var _column: Control
var _shown_at := 0
var _is_net := false
var _title := "DURAKLATILDI"

func _init() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS

## Online the race goes on behind the menu and cannot be restarted.
func setup(is_net: bool) -> void:
	_is_net = is_net
	_title = "MENÜ" if is_net else "DURAKLATILDI"
	if _column:
		_fill()

func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.68)
	add_child(dim)
	UiTheme.full(dim)
	var drawer := Control.new()
	add_child(drawer)
	UiTheme.full(drawer)
	_root = UiTheme.safe_root(self)
	drawer.draw.connect(func() -> void:
		var h := drawer.size.y
		var x := 650.0 + UiTheme.safe_margins(drawer).x
		drawer.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(x + 90, 0), Vector2(x - 40, h), Vector2(0, h)]), Color(0.035, 0.047, 0.085, 0.97))
		drawer.draw_line(Vector2(x + 90, 0), Vector2(x - 40, h), UiTheme.ACCENT, 8.0, true))

	_column = Control.new()
	_root.add_child(_column)
	UiTheme.place(_column, Vector2(0, 0.5), Vector2(90, -300), Vector2(520, 600))
	_column.draw.connect(func() -> void:
		UiTheme.text(_column, Vector2(0, 96), _title, 92, UiTheme.TEXT, UiTheme.font(true, true))
		UiTheme.slab(_column, Rect2(2, 116, 300, 10), UiTheme.ACCENT, 0.8)
		if _is_net:
			UiTheme.text(_column, Vector2(-4, 151), "Yarış devam ediyor", 26, UiTheme.MUTED, UiTheme.font(false, true)))
	_fill()
	_appear()
	visibility_changed.connect(func() -> void:
		if visible:
			_appear())

func _fill() -> void:
	for c in _column.get_children():
		c.free()
	var items := [
		["DEVAM ET", func() -> void: resume.emit(), "Primary"],
		["YENİDEN BAŞLAT", func() -> void: restart.emit(), "Ghost"],
		["AYARLAR", _open_settings, "Ghost"],
		["ANA MENÜ", _ask_quit, "Ghost"],
	]
	if _is_net:
		items.remove_at(1)
		items[2][0] = "YARIŞTAN AYRIL"
	var y := 160.0
	for i in items.size():
		var h := 112.0 if i == 0 else 86.0
		var b := UiTheme.button(items[i][0], items[i][1], items[i][2], Vector2(440, h))
		if i > 0:
			b.add_theme_font_size_override("font_size", 36)
		else:
			b.add_theme_font_size_override("font_size", 54)
		_column.add_child(b)
		UiTheme.place(b, Vector2.ZERO, Vector2(0, y), Vector2(440, h))
		y += h + 18.0
	_column.queue_redraw()

func _appear() -> void:
	_shown_at = Time.get_ticks_msec()
	_column.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_column, "modulate:a", 1.0, 0.14)
	t.tween_property(_column, "offset_left", 90.0, 0.18).from(30.0).set_ease(Tween.EASE_OUT)

func _open_settings() -> void:
	if _settings:
		return
	_settings = SettingsPanel.new()
	add_child(_settings)
	_root.visible = false
	_settings.closed.connect(_close_settings)

func _close_settings() -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
	_root.visible = true

func _ask_quit() -> void:
	ConfirmBox.ask(self, "YARIŞTAN ÇIKILSIN MI?", "Yarış devam ediyor, sen ayrılırsın." if _is_net else "Bu yarıştaki ilerlemen silinir.", func() -> void: quit.emit())

func _back() -> void:
	if ConfirmBox.busy():
		return
	# the press that opened this menu must not close it again
	if not visible or Time.get_ticks_msec() - _shown_at < 250:
		return
	Sfx.play("click")
	if _settings:
		_close_settings()
	else:
		resume.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree():
		_back.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		_back()
