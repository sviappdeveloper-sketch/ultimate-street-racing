class_name MainMenu
extends CanvasLayer
## The hub. The 3D showroom car stays visible behind it; every other menu page opens from here.

signal quit_pressed
signal start_race(opts: Dictionary)   ## opts like Game.race_opts, plus `event` or `chase`
signal multiplayer_pressed
signal look_changed                   ## read preview_look()
signal garage(on: bool)
signal paint_changed
## Old start signal; emitted only when nothing listens to start_race.
signal play_pressed

## Where to reopen after a race started from that page ("story", "chase:kacak", ...).
static var return_to := ""

var screen: UiScreen            # the open page, or null
var settings: SettingsPanel

var _root: Control
var _shade_layer: Control
var _choice: Control
var _car_card: Control
var _wallet: Control
var _look := {}
var _tiles := {}
var _back_frame := -1
var _back_used := false

func _ready() -> void:
	_shade_layer = Control.new()
	_shade_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade_layer)
	UiTheme.full(_shade_layer)
	_shade(_shade_layer, Rect2(0, 0, 0.45, 1), Vector2(0, 0), Vector2(1, 0), 0.75)
	_shade(_shade_layer, Rect2(0, 0.55, 1, 0.45), Vector2(0, 1), Vector2(0, 0), 0.85)

	_root = UiTheme.safe_root(self)
	var badge := TextureRect.new()
	badge.texture = load("res://assets/ui/usr_logo.png")
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(badge)
	UiTheme.place(badge, Vector2(0, 0), Vector2(30, 16), Vector2(170, 170))
	var mark := UiWidgets.Wordmark.new()
	_root.add_child(mark)
	UiTheme.place(mark, Vector2(0, 0), Vector2(216, 40), Vector2(640, 176))
	mark.scale = Vector2(0.62, 0.62)

	var gear := UiTheme.button("AYARLAR", open_settings, "", Vector2(200, 78))
	_root.add_child(gear)
	# a visible way out as well as the phone's back button (iPhone apps have no exit)
	var shift := 0.0
	if not OS.has_feature("ios"):
		var out := UiTheme.button("ÇIKIŞ", func() -> void: quit_pressed.emit(), "", Vector2(150, 78))
		_root.add_child(out)
		UiTheme.place(out, Vector2(1, 0), Vector2(-182, 24), Vector2(150, 78))
		shift = -162.0
	UiTheme.place(gear, Vector2(1, 0), Vector2(-232 + shift, 24), Vector2(200, 78))
	_wallet = Control.new()
	_wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_wallet)
	UiTheme.place(_wallet, Vector2(1, 0), Vector2(-552 + shift, 24), Vector2(300, 78))
	_wallet.draw.connect(UiScreen.paint_wallet.bind(_wallet))

	_car_card = Control.new()
	_car_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_car_card)
	UiTheme.place(_car_card, Vector2(0, 1), Vector2(36, -404), Vector2(330, 80))
	_car_card.draw.connect(_paint_car)
	var gar := UiTheme.button("GARAJ", open_garage, "", Vector2(250, 84))
	gar.add_theme_font_size_override("font_size", 40)
	_root.add_child(gar)
	UiTheme.place(gar, Vector2(0, 1), Vector2(36, -314), Vector2(250, 84))

	# the mode row along the bottom; the story is the one amber button
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_root.add_child(row)
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.anchor_right = 1.0
	row.offset_left = 26
	row.offset_right = -26
	row.offset_top = -212
	row.offset_bottom = -26
	for t in [["chase", "KOVALAMACA", "Kaçak ya da polis", open_chase.bind("")],
			["quick", "HIZLI YARIŞ", "%d pist, 5 mod" % TrackDefs.all().size(), open_quick.bind(false)],
			["free", "SERBEST SÜRÜŞ", "Bitiş yok, gez", open_quick.bind(true)],
			["multi", "ÇOK OYUNCULU", "Arkadaşlarınla", func() -> void: multiplayer_pressed.emit()],
			["story", "EFSANE MODU", "", open_story]]:
		var tile := ModeTile.new(t[0], t[1], t[2])
		tile.pressed.connect(func() -> void:
			Sfx.play("click")
			t[3].call())
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_stretch_ratio = 1.5 if t[0] == "story" else 1.0
		row.add_child(tile)
		_tiles[t[0]] = tile

	refresh()
	_root.modulate.a = 0.0
	_root.create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	if Game.first_run:
		_show_choice()
	elif return_to != "":
		_reopen.call_deferred(return_to)
		return_to = ""

func _reopen(where: String) -> void:
	if where == "story":
		open_story()
	elif where.begins_with("chase"):
		open_chase(where.get_slice(":", 1))
	elif where == "quick" or where == "free":
		open_quick(where == "free")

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

func _paint_car() -> void:
	var st := Game.my_stats()
	var c := _car_card
	var f := UiTheme.font(true, true)
	UiTheme.text(c, Vector2(0, 46), UiTheme.upper(str(st.name)), 50, UiTheme.TEXT, f)
	UiTheme.slab(c, Rect2(0, 56, 46, 28), UiTheme.ACCENT)
	UiTheme.text(c, Vector2(23, 79), str(st.class), 26, UiTheme.INK, f, 1, false)
	UiTheme.text(c, Vector2(58, 79), "GÜÇ %d" % Game.power(st), 26, UiTheme.MUTED, UiTheme.font(false, true))

## Numbers shown on the hub are read again after a page closes.
func refresh() -> void:
	_wallet.queue_redraw()
	_car_card.queue_redraw()
	var stars := 0
	var total := 0
	var chapter := 1
	var chapters := UiCareer.chapters()
	for i in chapters.size():
		if chapters[i].get("open", false):
			chapter = i + 1
		for e in chapters[i].get("events", []):
			stars += int(UiCareer.event(str(e.id)).get("stars", 0))
			total += 3
	_tiles.story.info = "Bölüm %d  ·  %d/%d yıldız" % [chapter, stars, total] if total > 0 else "Hikâyeli yarış serisi"
	_tiles.story.queue_redraw()

## The look the showroom should show: CarVisual.setup_car format.
func preview_look() -> Dictionary:
	return _look if not _look.is_empty() else GarageScreen.look_of(Game.car_id)

func _set_look(look: Dictionary) -> void:
	_look = look
	look_changed.emit()
	paint_changed.emit()

# ---------------------------------------------------------------- pages

func _open(page: UiScreen) -> void:
	screen = page
	_root.visible = false
	add_child(page)
	page.closed.connect(close_screen)

func close_screen() -> void:
	if screen == null:
		return
	var was_garage := screen is GarageScreen
	remove_child(screen)
	screen.queue_free()
	screen = null
	_root.visible = true
	_shade_layer.visible = true
	if was_garage:
		_set_look({})
		garage.emit(false)
	refresh()

func open_story() -> void:
	if screen:
		return
	var s := StoryScreen.new()
	_open(s)
	s.start.connect(_start.bind("story"))

func open_chase(side := "") -> void:
	if screen:
		return
	var s := ChaseScreen.make(side)
	_open(s)
	s.start.connect(func(o: Dictionary) -> void: _start(o, "chase:" + s.side))

func open_quick(free := false) -> void:
	if screen:
		return
	var s := RaceSetup.make(free)
	_open(s)
	s.start.connect(func() -> void: _start(s.opts.duplicate(), "free" if free else "quick"))

func open_garage() -> void:
	if screen:
		return
	var s := GarageScreen.new()
	s.look.connect(_set_look)
	_shade_layer.visible = false
	_open(s)
	garage.emit(true)

func _start(opts: Dictionary, from: String) -> void:
	return_to = from
	if start_race.get_connections().is_empty():
		# a story or chase id must not stick to the next quick race
		for k in ["event", "chase", "title", "target", "heat", "seconds", "targets"]:
			Game.race_opts.erase(k)
		for k in opts:
			Game.race_opts[k] = opts[k]
		play_pressed.emit()
	else:
		start_race.emit(opts)

func open_settings() -> void:
	if settings:
		return
	settings = SettingsPanel.new()
	_root.visible = false
	add_child(settings)
	settings.closed.connect(close_settings)

func close_settings() -> void:
	if settings:
		settings.queue_free()
		settings = null
	_root.visible = true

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
	if ConfirmBox.busy():
		return true
	# the app and this node both pass the press on; it counts once
	if Engine.get_process_frames() == _back_frame:
		return _back_used
	_back_frame = Engine.get_process_frames()
	_back_used = _go_back()
	return _back_used

func _go_back() -> bool:
	if settings:
		close_settings()
		return true
	if screen:
		if not screen.handle_back():
			close_screen()
		return true
	# the multiplayer screen handles its own back press
	var mp := get_tree().get_first_node_in_group("ui_multiplayer") if is_inside_tree() else null
	return mp != null and mp.visible

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible:
		handle_back.call_deferred()

## A mode button of the hub: line icon, name and one short line.
class ModeTile extends Button:
	var kind := ""
	var title := ""
	var info := ""

	func _init(k: String, t: String, d: String) -> void:
		kind = k
		title = t
		info = d
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(240, 186)
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		UiTheme.press_fx(self)

	func _draw() -> void:
		var main := kind == "story"
		var fill := UiTheme.ACCENT if main else UiTheme.PANEL
		if is_pressed():
			fill = UiTheme.ACCENT_HI if main else Color(0.13, 0.16, 0.27, 0.95)
		var r := Rect2(Vector2.ZERO, size)
		UiTheme.slab(self, r, fill, 0.09, Color.TRANSPARENT if main else UiTheme.LINE)
		draw_line(Vector2(3, size.y - 3), Vector2(size.x - size.y * 0.09, size.y - 3), Color(0.62, 0.36, 0.0) if main else Color(1, 1, 1, 0.22), 6.0 if main else 3.0)
		var ink := UiTheme.INK if main else UiTheme.TEXT
		var mid := size.x * 0.5
		_icon(Vector2(mid + 6, 54), UiTheme.INK if main else UiTheme.ACCENT)
		var f := UiTheme.font(true, true)
		var s := 56 if main else 38
		while s > 24 and UiTheme.text_width(title, s, f) > size.x - 30.0:
			s -= 2
		UiTheme.text(self, Vector2(mid, 134), title, s, ink, f, 1, not main)
		var sf := UiTheme.font(false, true)
		var t := 24
		while t > 16 and UiTheme.text_width(info, t, sf) > size.x - 34.0:
			t -= 1
		UiTheme.text(self, Vector2(mid - 6, 166), info, t, Color(UiTheme.INK, 0.8) if main else UiTheme.MUTED, sf, 1, false)

	func _icon(c: Vector2, col: Color) -> void:
		match kind:
			"story":
				# a road running into a cup
				draw_colored_polygon(PackedVector2Array([c + Vector2(-30, -34), c + Vector2(30, -34), c + Vector2(20, -4), c + Vector2(0, 6), c + Vector2(-20, -4)]), col)
				draw_arc(c + Vector2(-29, -22), 12, PI * 0.5, PI * 1.5, 12, col, 6.0, true)
				draw_arc(c + Vector2(29, -22), 12, -PI * 0.5, PI * 0.5, 12, col, 6.0, true)
				draw_rect(Rect2(c.x - 5, c.y + 4, 10, 18), col)
				draw_rect(Rect2(c.x - 22, c.y + 20, 44, 9), col)
			"chase":
				# two cars' tail: speed chevrons behind a beacon
				draw_arc(c + Vector2(0, 8), 24, PI, TAU, 20, col, 8.0, true)
				draw_rect(Rect2(c.x - 34, c.y + 10, 68, 11), col)
				for a in [-2.5, -PI * 0.5, -0.65]:
					draw_line(c + Vector2(0, 8) + Vector2.from_angle(a) * 32, c + Vector2(0, 8) + Vector2.from_angle(a) * 46, col, 6.0, true)
			"quick":
				# chequered flag
				draw_line(c + Vector2(-34, -30), c + Vector2(-34, 28), col, 7.0)
				for x in 4:
					for y in 3:
						draw_rect(Rect2(c.x - 30 + x * 16, c.y - 30 + y * 14, 16, 14), col if (x + y) % 2 == 0 else Color(col, 0.25))
			"free":
				# an open road to the horizon
				draw_colored_polygon(PackedVector2Array([c + Vector2(-44, 28), c + Vector2(-8, -18), c + Vector2(8, -18), c + Vector2(44, 28)]), Color(col, 0.3))
				for i in 3:
					draw_rect(Rect2(c.x - 3, c.y - 12 + i * 15, 6, 8 + i), col)
				draw_line(c + Vector2(-44, 28), c + Vector2(-8, -18), col, 5.0, true)
				draw_line(c + Vector2(44, 28), c + Vector2(8, -18), col, 5.0, true)
				draw_arc(c + Vector2(0, -18), 14, PI, TAU, 16, col, 5.0, true)
			"multi":
				UiTheme.helmet(self, c + Vector2(-22, 2), 24.0, col, UiTheme.INK)
				UiTheme.helmet(self, c + Vector2(20, -6), 28.0, Color(col, 1.0), UiTheme.INK)
