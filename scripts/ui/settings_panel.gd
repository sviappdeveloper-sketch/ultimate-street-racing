class_name SettingsPanel
extends Control
## Modal settings sheet, shared by the menu and the pause screen: tabs over a finger-scrolled list.

signal closed

const TABS := ["Kontrol", "Yardım", "Görüntü", "Ses", "Oyuncu"]
const CONTROLS := ["easy", "tilt", "wheel", "buttons"]
const ROW_W := 1296.0
const WIDGET_W := 700.0

## Survives rebuilds, so the sheet reopens where the player left it.
static var tab := 0

var list: UiWidgets.DragList
var rows := {}       # setting key -> {row, widget}
var name_box: LineEdit
var _tabs: UiWidgets.Segmented

func _ready() -> void:
	theme = UiTheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiTheme.full(self)
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.9)
	add_child(dim)
	UiTheme.full(dim)
	var safe := UiTheme.safe_root(self)

	var sheet := Control.new()
	safe.add_child(sheet)
	UiTheme.place(sheet, Vector2(0.5, 0.5), Vector2(-700, -348), Vector2(1400, 696))
	sheet.draw.connect(func() -> void:
		UiTheme.slab(sheet, Rect2(0, 0, 1400, 696), Color(0.045, 0.058, 0.1, 0.97), 0.04, UiTheme.LINE)
		UiTheme.slab(sheet, Rect2(48, 26, 14, 58), UiTheme.ACCENT)
		UiTheme.text(sheet, Vector2(80, 78), "AYARLAR", 54, UiTheme.TEXT, UiTheme.font(true, true))
		sheet.draw_line(Vector2(44, 108), Vector2(1360, 108), UiTheme.LINE, 2.0))

	_tabs = UiWidgets.Segmented.new(TABS, tab, 860.0, 72.0)
	_tabs.picked.connect(show_tab)
	sheet.add_child(_tabs)
	UiTheme.place(_tabs, Vector2.ZERO, Vector2(316, 20), Vector2(860, 72))

	var done := UiTheme.button("TAMAM", func() -> void: closed.emit(), "Primary", Vector2(170, 72))
	done.add_theme_font_size_override("font_size", 38)
	sheet.add_child(done)
	UiTheme.place(done, Vector2.ZERO, Vector2(1196, 20), Vector2(170, 72))

	list = UiWidgets.DragList.new()
	sheet.add_child(list)
	UiTheme.place(list, Vector2.ZERO, Vector2(48, 120), Vector2(1320, 434))

	var reset := UiTheme.button("VARSAYILANA DÖN", func() -> void:
		Game.reset_settings()
		show_tab(tab), "Ghost", Vector2(360, 72))
	reset.add_theme_font_size_override("font_size", 30)
	sheet.add_child(reset)
	UiTheme.place(reset, Vector2.ZERO, Vector2(44, 606), Vector2(360, 72))

	var priv := UiTheme.button("GİZLİLİK", func() -> void:
		OS.shell_open("https://sviapp.com/ultimate-street-racing/gizlilik.html"), "Ghost", Vector2(260, 72))
	priv.add_theme_font_size_override("font_size", 30)
	sheet.add_child(priv)
	UiTheme.place(priv, Vector2.ZERO, Vector2(424, 606), Vector2(260, 72))

	# the developer's test mode (unlimited money): a plain switch, only in trial builds
	if not OS.has_feature("magaza"):
		var word := func() -> String: return "YÖNETİCİ: %s" % ("AÇIK" if Game.is_admin() else "KAPALI")
		var adm := UiTheme.button(word.call(), Callable(), "Primary" if Game.is_admin() else "Ghost", Vector2(330, 72))
		adm.pressed.connect(func() -> void:
			Game.set_admin(not Game.is_admin())
			Sfx.play("unlock")
			adm.text = word.call()
			adm.theme_type_variation = "Primary" if Game.is_admin() else "Ghost")
		adm.add_theme_font_size_override("font_size", 30)
		sheet.add_child(adm)
		UiTheme.place(adm, Vector2.ZERO, Vector2(704, 606), Vector2(330, 72))
	var ver := UiTheme.label("Sürüm %s" % Game.VERSION if OS.has_feature("magaza") else "Deneme sürümü 17", 26, UiTheme.MUTED, false, true)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sheet.add_child(ver)
	UiTheme.place(ver, Vector2.ZERO, Vector2(1050, 610), Vector2(310, 64))

	# the licence of the detailed car asks for this line inside the game
	var by := UiTheme.label("Falkora GT modeli: \"Car Concept\" © 2024 Darmstadt Graphics Group GmbH, Eric Chadwick, CC BY 4.0 (değiştirildi)", 17, UiTheme.MUTED, false, true)
	by.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sheet.add_child(by)
	UiTheme.place(by, Vector2.ZERO, Vector2(424, 676), Vector2(936, 24))

	show_tab(tab)
	sheet.pivot_offset = Vector2(700, 348)
	sheet.scale = Vector2(0.95, 0.95)
	create_tween().tween_property(sheet, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func show_tab(i: int) -> void:
	tab = i
	_tabs.select(i)
	name_box = null
	rows.clear()
	for c in list.content.get_children():
		list.content.remove_child(c)
		c.queue_free()
	list.scroll = 0.0
	match i:
		0:
			_choice("control", "Kontrol şekli", ["Kolay Sürüş", "Eğerek", "Direksiyon", "Butonlar"], CONTROLS)
			_slider("steer_sens", "Direksiyon hassasiyeti", 0.5, 1.5, 0.1)
			_slider("tilt_sens", "Eğim hassasiyeti", 0.5, 2.0, 0.1)
			_choice("lefty", "Solak düzeni", ["Kapalı", "Açık"], [false, true], "Pedallar sola geçer")
			_slider("btn_scale", "Tuş boyutu", 0.8, 1.3, 0.05)
			_choice("vibrate", "Titreşim", ["Kapalı", "Açık"], [false, true])
		1:
			_choice("auto_gas", "Otomatik gaz", ["Kapalı", "Açık"], [false, true])
			_choice("steer_assist", "Direksiyon yardımı", ["Kapalı", "Az", "Çok"], [0, 1, 2], "Viraja dönmene yardım eder")
			_choice("brake_assist", "Fren yardımı", ["Kapalı", "Açık"], [false, true], "Virajdan önce yavaşlatır")
			_tips()
		2:
			_choice("quality", "Grafik kalitesi", ["Düşük", "Orta", "Yüksek"], [0, 1, 2])
			_choice("auto_res", "Otomatik çözünürlük", ["Kapalı", "Açık"], [false, true], "Akıcılık için")
			_choice("fps", "Kare hızı", ["30 FPS", "60 FPS"], [30, 60])
			_choice("camera", "Kamera", ["Yakın", "Uzak", "Kaput"], [0, 1, 2])
			_choice("shake", "Kamera sarsıntısı", ["Kapalı", "Açık"], [false, true])
			_choice("names", "Rakip isimleri", ["Kapalı", "Açık"], [false, true])
			_choice("unit", "Hız birimi", ["km/h", "mph"], ["kmh", "mph"])
			_slider("hud_alpha", "Ekran görünürlüğü", 0.4, 1.0, 0.05)
		3:
			_slider("music", "Müzik", 0.0, 1.0, 0.05)
			_slider("sfx", "Efektler", 0.0, 1.0, 0.05)
			_slider("engine", "Motor sesi", 0.0, 1.0, 0.05)
		4:
			_player()
	_dim()

# ---------------------------------------------------------------- rows

func _row(title: String, widget: Control, hint := "") -> Control:
	var row := Control.new()
	row.custom_minimum_size = Vector2(ROW_W, 86)
	row.set_meta("hint", hint)
	row.draw.connect(func() -> void:
		row.draw_rect(Rect2(0, 0, ROW_W, 86), Color(1, 1, 1, 0.035))
		var h: String = row.get_meta("hint")
		UiTheme.text(row, Vector2(20, 54 if h == "" else 42), title, 34, UiTheme.TEXT, UiTheme.font(false, true))
		if h != "":
			UiTheme.text(row, Vector2(17, 72), h, 22, UiTheme.MUTED, UiTheme.font()))
	list.content.add_child(row)
	row.add_child(widget)
	UiTheme.place(widget, Vector2.ZERO, Vector2(ROW_W - WIDGET_W - 12, 10), Vector2(WIDGET_W, 66))
	return row

func _choice(key: String, title: String, names: Array, values: Array, hint := "") -> void:
	var seg := UiWidgets.Segmented.new(names, values.find(Game.settings[key]), WIDGET_W, 66.0)
	seg.picked.connect(func(i: int) -> void:
		Game.set_setting(key, values[i])
		if key == "vibrate":
			Game.vibrate(40)
		_dim())
	rows[key] = {"row": _row(title, seg, hint), "widget": seg}

func _slider(key: String, title: String, lo: float, hi: float, step: float) -> void:
	var s := UiWidgets.BarSlider.new(float(Game.settings[key]), lo, hi, step)
	s.changed.connect(func(v: float) -> void: Game.set_setting(key, v))
	rows[key] = {"row": _row(title, s), "widget": s}

## Grey out what the chosen control does not use.
func _dim() -> void:
	var c: String = Game.settings.control
	var off := {
		"steer_sens": c == "easy" or c == "tilt",
		"tilt_sens": c != "tilt",
		"auto_gas": c == "easy",
		"steer_assist": c == "easy",
		"brake_assist": c == "easy",
	}
	for key in rows:
		var no: bool = off.get(key, false)
		var row: Control = rows[key].row
		var w: Control = rows[key].widget
		row.modulate.a = 0.4 if no else 1.0
		if w is UiWidgets.Segmented:
			w.set_enabled(not no)
		else:
			w.enabled = not no
		if not row.has_meta("base_hint"):
			row.set_meta("base_hint", row.get_meta("hint"))
		var why := "Kolay Sürüş'te otomatik" if c == "easy" else "Bu kontrolde kullanılmaz"
		row.set_meta("hint", why if no else row.get_meta("base_hint"))
		row.queue_redraw()

func _tips() -> void:
	var tips := [
		["NİTRO", "Dokun; halkadaki mavi bölgede bir daha dokun: TAM NİTRO."],
		["FIRTINA", "Depo doluyken arka arkaya iki kez hızlıca dokun."],
		["DRIFT", "Hızlıyken dönerken frene bas. Nitro dolar."],
		["DÖNÜŞ", "Düz giderken frene iki kez hızlı dokun."],
		["YETENEK", "Halkası dolunca yetenek tuşuna dokun (klavyede E)."],
	]
	var box := Control.new()
	box.custom_minimum_size = Vector2(ROW_W, 60 + tips.size() * 56)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void:
		UiTheme.text(box, Vector2(20, 44), "NASIL YAPILIR?", 32, UiTheme.ACCENT, UiTheme.font(true, true))
		for i in tips.size():
			var y := 96.0 + i * 56.0
			UiTheme.text(box, Vector2(20, y), tips[i][0], 30, UiTheme.TEXT, UiTheme.font(true, true))
			UiTheme.text(box, Vector2(220, y), tips[i][1], 30, UiTheme.MUTED, UiTheme.font()))
	list.content.add_child(box)

func _player() -> void:
	name_box = LineEdit.new()
	name_box.text = Game.settings.player
	name_box.max_length = 14
	name_box.context_menu_enabled = false
	name_box.placeholder_text = "Oyuncu"
	var field := name_box
	var keep := func() -> void:
		var n := field.text.strip_edges()
		if n == "":
			n = "Oyuncu"
		if n != Game.settings.player:
			Game.set_setting("player", n)
	name_box.text_submitted.connect(func(_t: String) -> void:
		keep.call()
		field.release_focus())
	name_box.focus_exited.connect(keep)
	name_box.tree_exiting.connect(keep)
	var row := _row("Oyuncu adı", name_box, "En çok 14 harf")
	row.add_child(UiWidgets.KeyboardLift.new(name_box, func(y: float) -> void: position.y = y))
	var stats := Control.new()
	stats.custom_minimum_size = Vector2(ROW_W, 190)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stats.draw.connect(func() -> void:
		var items := [["YARIŞ", int(Game.stats.get("races", 0))], ["GALİBİYET", int(Game.stats.get("wins", 0))]]
		for i in items.size():
			var x := 10.0 + i * 330.0
			UiTheme.slab(stats, Rect2(x, 30, 300, 130), Color(1, 1, 1, 0.06), 0.12, UiTheme.LINE)
			UiTheme.text(stats, Vector2(x + 150, 108), str(items[i][1]), 76, UiTheme.ACCENT, UiTheme.font(true, true, true), 1)
			UiTheme.text(stats, Vector2(x + 140, 146), items[i][0], 26, UiTheme.MUTED, UiTheme.font(false, true), 1))
	list.content.add_child(stats)
