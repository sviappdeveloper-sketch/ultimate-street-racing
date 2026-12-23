class_name SettingsPanel
extends Control
## Modal settings sheet, shared by the menu and the pause screen.

signal closed

const CONTROLS := ["tilt", "wheel", "buttons"]

func _ready() -> void:
	theme = UiTheme.theme()
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiTheme.full(self)
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.86)
	add_child(dim)
	UiTheme.full(dim)

	var sheet := Control.new()
	add_child(sheet)
	UiTheme.place(sheet, Vector2(0.5, 0.5), Vector2(-620, -330), Vector2(1240, 660))
	sheet.draw.connect(func() -> void:
		UiTheme.slab(sheet, Rect2(0, 0, 1240, 660), Color(0.045, 0.058, 0.1, 0.97), 0.05, UiTheme.LINE)
		UiTheme.slab(sheet, Rect2(56, 34, 14, 58), UiTheme.ACCENT)
		UiTheme.text(sheet, Vector2(92, 86), "AYARLAR", 60, UiTheme.TEXT, UiTheme.font(true, true))
		sheet.draw_line(Vector2(54, 114), Vector2(1190, 114), UiTheme.LINE, 2.0))

	var done := UiTheme.button("TAMAM", func() -> void: closed.emit(), "Primary", Vector2(220, 74))
	sheet.add_child(done)
	UiTheme.place(done, Vector2.ZERO, Vector2(964, 26), Vector2(220, 74))

	var s: Dictionary = Game.settings
	var left := _column(sheet, 60)
	var right := _column(sheet, 660)

	var ctl := UiWidgets.Segmented.new(["Eğerek", "Direksiyon", "Butonlar"], maxi(CONTROLS.find(s.control), 0))
	ctl.picked.connect(func(i: int) -> void: Game.set_setting("control", CONTROLS[i]))
	_row(left, "KONTROL", ctl)

	var sens := UiWidgets.BarSlider.new(s.tilt_sens, 0.5, 2.0, 0.1)
	sens.changed.connect(func(v: float) -> void: Game.set_setting("tilt_sens", v))
	_row(left, "EĞİM HASSASİYETİ", sens)

	var auto := UiWidgets.Segmented.new(["Kapalı", "Açık"], int(s.auto_gas))
	auto.picked.connect(func(i: int) -> void: Game.set_setting("auto_gas", i == 1))
	_row(left, "OTOMATİK GAZ", auto)

	var q := UiWidgets.Segmented.new(["Düşük", "Orta", "Yüksek"], int(s.quality))
	q.picked.connect(func(i: int) -> void: Game.set_setting("quality", i))
	_row(left, "GRAFİK KALİTESİ", q)

	var music := UiWidgets.BarSlider.new(s.music)
	music.changed.connect(func(v: float) -> void: Game.set_setting("music", v))
	_row(right, "MÜZİK", music)

	var sfx := UiWidgets.BarSlider.new(s.sfx)
	sfx.changed.connect(func(v: float) -> void: Game.set_setting("sfx", v))
	_row(right, "EFEKTLER", sfx)

	var vib := UiWidgets.Segmented.new(["Kapalı", "Açık"], int(s.vibrate))
	vib.picked.connect(func(i: int) -> void:
		Game.set_setting("vibrate", i == 1)
		Game.vibrate(40))
	_row(right, "TİTREŞİM", vib)

	var name_box := LineEdit.new()
	name_box.text = s.player
	name_box.max_length = 14
	name_box.context_menu_enabled = false
	name_box.placeholder_text = "Oyuncu"
	name_box.custom_minimum_size = Vector2(500, 64)
	var keep := func() -> void:
		var n := name_box.text.strip_edges()
		if n == "":
			n = "Oyuncu"
		if n != Game.settings.player:
			Game.set_setting("player", n)
	name_box.text_submitted.connect(func(_t: String) -> void:
		keep.call()
		name_box.release_focus())
	name_box.focus_exited.connect(keep)
	name_box.tree_exiting.connect(keep)
	_row(right, "OYUNCU ADI", name_box)

	sheet.pivot_offset = Vector2(620, 330)
	sheet.scale = Vector2(0.95, 0.95)
	create_tween().tween_property(sheet, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _column(parent: Control, x: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	parent.add_child(v)
	UiTheme.place(v, Vector2.ZERO, Vector2(x, 136), Vector2(520, 500))
	return v

func _row(col: VBoxContainer, title: String, widget: Control) -> void:
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 6)
	r.add_child(UiTheme.label(title, 26, UiTheme.MUTED, false, true))
	r.custom_minimum_size.y = 106
	widget.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if not widget is HBoxContainer:
		widget.custom_minimum_size.x = 500
	r.add_child(widget)
	col.add_child(r)
