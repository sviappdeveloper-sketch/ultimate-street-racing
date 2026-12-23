class_name MainMenu
extends CanvasLayer
## Garage screen. The centre-right stays clear for the 3D car behind it.

signal play_pressed
signal paint_changed
signal multiplayer_pressed

const TRACK := "bogaz"

var _root: Control
var _settings: SettingsPanel
var _setup: RaceSetup
var _trk: Control
var _choice: Control
var _bars: Array[UiWidgets.StatBar] = []
var _car_name: Label
var _swatches: Array[UiWidgets.Swatch] = []

func _ready() -> void:
	var shade := Control.new()
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	UiTheme.full(shade)
	_shade(shade, Rect2(0, 0, 0.5, 1), Vector2(0, 0), Vector2(1, 0), 0.82)
	_shade(shade, Rect2(0, 0.55, 1, 0.45), Vector2(0, 1), Vector2(0, 0), 0.7)

	_root = UiTheme.safe_root(self)
	var mark := UiWidgets.Wordmark.new()
	_root.add_child(mark)
	UiTheme.place(mark, Vector2(0, 0), Vector2(40, 24), Vector2(640, 176))

	var gear := UiTheme.button("AYARLAR", _open_settings, "", Vector2(220, 72))
	_root.add_child(gear)
	UiTheme.place(gear, Vector2(1, 0), Vector2(-270, 30), Vector2(216, 72))

	# car card
	var card := VBoxContainer.new()
	card.add_theme_constant_override("separation", 4)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(card)
	UiTheme.place(card, Vector2(0, 0), Vector2(48, 224), Vector2(500, 260))
	_car_name = UiTheme.label("", 56, UiTheme.TEXT, true, true)
	card.add_child(_car_name)
	for t in ["SON HIZ", "HIZLANMA", "YOL TUTUŞU", "NİTRO"]:
		var bar := UiWidgets.StatBar.new(t)
		bar.custom_minimum_size = Vector2(500, 40)
		card.add_child(bar)
		_bars.append(bar)

	# paint
	var cap := UiTheme.label("RENK", 24, UiTheme.MUTED, false, true)
	_root.add_child(cap)
	UiTheme.place(cap, Vector2(0, 1), Vector2(48, -214), Vector2(200, 32))
	# two rows leave room for the buttons on narrow screens
	var row := GridContainer.new()
	row.columns = 5
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 0)
	_root.add_child(row)
	UiTheme.place(row, Vector2(0, 1), Vector2(44, -176), Vector2(360, 152))
	var group := ButtonGroup.new()
	for i in Game.PAINTS.size():
		var sw := UiWidgets.Swatch.new(Game.PAINTS[i])
		sw.button_group = group
		sw.button_pressed = i == Game.paint
		sw.pressed.connect(_pick_paint.bind(i))
		row.add_child(sw)
		_swatches.append(sw)

	# track card and race button
	var trk := Control.new()
	_trk = trk
	trk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(trk)
	UiTheme.place(trk, Vector2(1, 1), Vector2(-500, -320), Vector2(460, 140))
	trk.draw.connect(_paint_track.bind(trk))
	var multi := UiTheme.button("ÇOK OYUNCULU", func() -> void: multiplayer_pressed.emit(), "Ghost", Vector2(340, 130))
	multi.add_theme_font_size_override("font_size", 42)
	_root.add_child(multi)
	UiTheme.place(multi, Vector2(1, 1), Vector2(-844, -162), Vector2(340, 130))
	var go := UiTheme.button("YARIŞ", _open_setup, "Primary", Vector2(436, 130))
	go.add_theme_font_size_override("font_size", 82)
	_root.add_child(go)
	UiTheme.place(go, Vector2(1, 1), Vector2(-488, -162), Vector2(436, 130))

	_refresh_car()
	_root.modulate.a = 0.0
	_root.create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	if Game.first_run:
		_show_choice()

func _shade(parent: Control, anchors: Rect2, from: Vector2, to: Vector2, alpha: float) -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0.01, 0.015, 0.035, alpha))
	g.set_color(1, Color(0.01, 0.015, 0.035, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill_from = from
	tex.fill_to = to
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	t.anchor_left = anchors.position.x
	t.anchor_top = anchors.position.y
	t.anchor_right = anchors.end.x
	t.anchor_bottom = anchors.end.y

func _paint_track(c: Control) -> void:
	var def := TrackDefs.get_def(TRACK)
	UiTheme.slab(c, Rect2(0, 0, 460, 140), UiTheme.PANEL)
	UiTheme.slab(c, Rect2(0, 0, 40, 140), UiTheme.ACCENT)
	UiTheme.text(c, Vector2(52, 32), "PİST", 22, UiTheme.ACCENT, UiTheme.font(false, true))
	UiTheme.text(c, Vector2(48, 77), str(def.title), 48, UiTheme.TEXT, UiTheme.font(true, true))
	var mode: String = Game.race_opts.mode
	UiTheme.text(c, Vector2(42, 120), "ELEME" if mode == "eleme" else "%d TUR" % Game.race_opts.laps, 28, UiTheme.MUTED, UiTheme.font(false, true))
	var best := RaceSetup.best_time(Game.race_opts)
	UiTheme.text(c, Vector2(420, 120), "EN İYİ  " + (UiTheme.time_text(best) if best > 0.0 else "--:--.--"), 28,
		UiTheme.TEXT, UiTheme.font(false, true, true), 2)
	# outline of the circuit
	var pts := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in def.points:
		var v := Vector2(p[0], p[2])
		pts.append(v)
		lo = lo.min(v)
		hi = hi.max(v)
	var k := minf(100.0 / (hi.x - lo.x), 76.0 / (hi.y - lo.y))
	for i in pts.size():
		pts[i] = Vector2(378, 50) + (pts[i] - (lo + hi) * 0.5) * k
	pts.append(pts[0])
	c.draw_polyline(pts, UiTheme.TEXT, 3.5, true)
	c.draw_circle(pts[0], 6.0, UiTheme.ACCENT)

func _refresh_car() -> void:
	var car: Dictionary = Game.CARS[0]
	_car_name.text = str(car.name).to_upper()
	_bars[0].set_value(car.top_kmh / 380.0, "%d" % int(car.top_kmh))
	var scores := [car.accel / 24.0, car.grip / 10.0, car.nitro / 1.4]
	for i in 3:
		_bars[i + 1].set_value(scores[i], "%d" % roundi(clampf(scores[i], 0.0, 1.0) * 100.0))

func _pick_paint(i: int) -> void:
	Sfx.play("click")
	if Game.paint == i:
		return
	Game.paint = i
	Game.save()
	paint_changed.emit()

func _open_settings() -> void:
	if _settings:
		return
	_settings = SettingsPanel.new()
	_root.visible = false
	add_child(_settings)
	_settings.closed.connect(_close_settings)

func _close_settings() -> void:
	if _settings:
		_settings.queue_free()
		_settings = null
	_root.visible = true

func _open_setup() -> void:
	if _setup:
		return
	_setup = RaceSetup.new()
	_root.visible = false
	add_child(_setup)
	_setup.closed.connect(_close_setup)
	_setup.start.connect(func() -> void: play_pressed.emit())

func _close_setup() -> void:
	if _setup:
		_setup.queue_free()
		_setup = null
	_root.visible = true
	_trk.queue_redraw()

func _show_choice() -> void:
	_choice = ColorRect.new()
	_choice.color = Color(0.012, 0.018, 0.042, 0.985)
	_choice.theme = UiTheme.theme()
	add_child(_choice)
	UiTheme.full(_choice)
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 26)
	_choice.add_child(box)
	UiTheme.full(box)
	var head := UiTheme.label("NASIL SÜRECEKSİN?", 76, UiTheme.TEXT, true, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(head)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	box.add_child(row)
	for d in [["easy", "KOLAY SÜRÜŞ", "Araba gider, sen şerit seç"], ["tilt", "EĞEREK", "Telefonu direksiyon gibi çevir"], ["wheel", "DİREKSİYON", "Ekrandaki direksiyonu sürükle"], ["buttons", "BUTONLAR", "Sol ve sağ oklara dokun"]]:
		var card := UiWidgets.ControlCard.new(d[0], d[1], d[2])
		card.pressed.connect(_choose.bind(d[0]))
		row.add_child(card)
	var note := UiTheme.label("Bunu istediğin zaman Ayarlar'dan değiştirebilirsin.", 26, UiTheme.MUTED, false, true)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(note)

func _choose(kind: String) -> void:
	Sfx.play("click")
	Game.first_run = false
	Game.set_setting("control", kind)
	_choice.queue_free()
	_choice = null

## True when the back button was used up closing an overlay (the app must not quit then).
func handle_back() -> bool:
	if _settings:
		_close_settings()
		return true
	if _setup:
		_close_setup()
		return true
	# the multiplayer screen handles its own back press
	var mp := get_tree().get_first_node_in_group("ui_multiplayer") if is_inside_tree() else null
	return mp != null and mp.visible

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back.call_deferred()
