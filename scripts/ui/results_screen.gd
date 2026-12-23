class_name ResultsScreen
extends CanvasLayer
## Finishing order with a banner for the player's place.

signal again
signal menu

const ROW_H := 68.0

var _root: Control

func _init() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS

func show_results(rows: Array, info: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	visible = true
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.78)
	add_child(dim)
	UiTheme.full(dim)
	_root = UiTheme.safe_root(self)

	var place := 0
	for r in rows:
		if r.get("is_player", false):
			place = int(r.pos)

	var body := Control.new()
	_root.add_child(body)
	UiTheme.place(body, Vector2(0.5, 0.5), Vector2(-540, -346), Vector2(1080, 692))

	var banner := Control.new()
	body.add_child(banner)
	UiTheme.place(banner, Vector2.ZERO, Vector2(0, 0), Vector2(1080, 170))
	banner.draw.connect(_paint_banner.bind(banner, place, info))
	banner.pivot_offset = Vector2(540, 70)
	banner.scale = Vector2(1.4, 1.4)
	banner.modulate.a = 0.0
	var bt := create_tween().set_parallel()
	bt.tween_property(banner, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	bt.tween_property(banner, "modulate:a", 1.0, 0.15)

	var y := 224.0
	var head := Control.new()
	body.add_child(head)
	UiTheme.place(head, Vector2.ZERO, Vector2(0, y - 40), Vector2(1080, 36))
	head.draw.connect(func() -> void:
		var f := UiTheme.font(false, true)
		UiTheme.text(head, Vector2(70, 28), "SIRA", 22, UiTheme.MUTED, f, 1)
		UiTheme.text(head, Vector2(190, 28), "SÜRÜCÜ", 22, UiTheme.MUTED, f)
		UiTheme.text(head, Vector2(800, 28), "SÜRE", 22, UiTheme.MUTED, f, 2)
		UiTheme.text(head, Vector2(1030, 28), "EN İYİ TUR", 22, UiTheme.MUTED, f, 2))

	for i in mini(rows.size(), 5):
		var row := Control.new()
		body.add_child(row)
		UiTheme.place(row, Vector2.ZERO, Vector2(0, y + i * ROW_H), Vector2(1080, ROW_H - 8))
		row.draw.connect(_paint_row.bind(row, rows[i]))
		row.modulate.a = 0.0
		var t := create_tween()
		t.tween_interval(0.15 + i * 0.09)
		t.tween_property(row, "modulate:a", 1.0, 0.14)
		t.parallel().tween_property(row, "offset_left", 0.0, 0.22).from(140.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

	var by := 224.0 + mini(rows.size(), 5) * ROW_H + 30.0
	var back := UiTheme.button("ANA MENÜ", func() -> void: menu.emit(), "Ghost", Vector2(320, 100))
	back.add_theme_font_size_override("font_size", 40)
	body.add_child(back)
	UiTheme.place(back, Vector2.ZERO, Vector2(190, by), Vector2(320, 100))
	var redo := UiTheme.button("LOBİYE DÖN" if info.get("is_net", false) else "TEKRAR YARIŞ", func() -> void: again.emit(), "Primary", Vector2(320, 100))
	redo.add_theme_font_size_override("font_size", 46)
	body.add_child(redo)
	UiTheme.place(redo, Vector2.ZERO, Vector2(570, by), Vector2(320, 100))

func _paint_banner(c: Control, place: int, info: Dictionary) -> void:
	var f := UiTheme.font(true, true)
	var won := place == 1
	var title := "KAZANDIN!" if won else ("%d. OLDUN" % place if place > 0 else "YARIŞ BİTTİ")
	if str(info.get("mode", "")) == "zaman":
		won = info.get("new_record", false)
		title = "YENİ REKOR!" if won else "SÜRE TAMAM"
	var w := UiTheme.text_width(title, 104, f) + 130.0
	var x := 540.0 - w * 0.5
	UiTheme.slab(c, Rect2(x, 6, w, 120), UiTheme.ACCENT if won else UiTheme.PANEL)
	for i in 3:
		var col := Color(UiTheme.ACCENT, 1.0 - i * 0.3)
		UiTheme.slab(c, Rect2(x - 44 - i * 36, 6, 34, 120), col)
		UiTheme.slab(c, Rect2(x + w + 10 + i * 36, 6, 34, 120), col)
	UiTheme.text(c, Vector2(540, 103), title, 104, UiTheme.INK if won else UiTheme.TEXT, f, 1, not won)
	var sub := str(info.get("track", ""))
	var record: bool = info.get("new_record", false) and str(info.get("mode", "")) != "zaman"
	if record:
		var rf := UiTheme.text_width("YENİ REKOR", 30, f) + 50.0
		var sw := UiTheme.text_width(sub, 32, UiTheme.font(false, true))
		var sx := 540.0 - (sw + 24.0 + rf) * 0.5
		UiTheme.text(c, Vector2(sx, 164), sub, 32, UiTheme.TEXT, UiTheme.font(false, true))
		UiTheme.slab(c, Rect2(sx + sw + 24, 133, rf, 38), Color.WHITE)
		UiTheme.text(c, Vector2(sx + sw + 24 + rf * 0.5, 163), "YENİ REKOR", 30, UiTheme.INK, f, 1, false)
	else:
		UiTheme.text(c, Vector2(540, 164), sub, 32, UiTheme.MUTED, UiTheme.font(false, true), 1)

func _paint_row(c: Control, r: Dictionary) -> void:
	var mine: bool = r.get("is_player", false)
	var ink := UiTheme.INK if mine else UiTheme.TEXT
	var num := UiTheme.font(true, true, true)
	var sh := not mine
	UiTheme.slab(c, Rect2(0, 0, 1080, c.size.y), UiTheme.ACCENT if mine else UiTheme.PANEL)
	UiTheme.text(c, Vector2(70, 45), str(r.pos), 44, ink, num, 1, sh)
	UiTheme.slab(c, Rect2(136, 13, 24, 34), r.get("color", Color.WHITE), 0.3, Color(0, 0, 0, 0.7), 2.0)
	UiTheme.text(c, Vector2(190, 43), str(r.get("name", "")), 38, ink, UiTheme.font(true, true), 0, sh)
	var t: float = r.get("time", -1.0)
	var result := UiTheme.time_text(t) if t >= 0.0 else "BİTİREMEDİ"
	var bad := t < 0.0
	if r.get("left", false):
		result = "AYRILDI"
		bad = true
	elif r.get("out", false):
		result = "ELENDİ"
		bad = true
	UiTheme.text(c, Vector2(800, 43), result, 38, (ink if mine else UiTheme.MUTED) if bad else ink, num, 2, sh)
	var bl: float = r.get("best_lap", -1.0)
	UiTheme.text(c, Vector2(1030, 43), UiTheme.time_text(bl) if bl > 0.0 else "--:--.--", 32,
		ink if mine else UiTheme.MUTED, UiTheme.font(false, true, true), 2, sh)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible and get_child_count() > 0:
		menu.emit()
