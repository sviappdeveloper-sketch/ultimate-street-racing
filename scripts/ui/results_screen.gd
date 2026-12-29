class_name ResultsScreen
extends CanvasLayer
## End of a race: the verdict, the order or the run's numbers, the rewards counting up and,
## for story and chase races, the closing lines and the way to the next one.

signal again
signal menu
signal next_event(opts: Dictionary)

const ROW_H := 62.0

var dialogue: DialogueBox
var next_button: Button
var won := false
var money_shown := 0.0
var xp_shown := 0.0
var _root: Control
var _reward: Control
var _info := {}
var _next_talk := false

func _init() -> void:
	layer = 4
	process_mode = Node.PROCESS_MODE_ALWAYS

static func place_of(rows: Array) -> int:
	for r in rows:
		if r.get("is_player", false):
			return int(r.pos)
	return 0

func show_results(rows: Array, info: Dictionary) -> void:
	for c in get_children():
		c.queue_free()
	visible = true
	# the race hands over its options: the story or chase id may only be in there
	var ran: Variant = info.get("opts")
	if ran is Dictionary:
		info = info.duplicate()
		for k in ["event", "chase"]:
			if not info.has(k) and ran.has(k):
				info[k] = ran[k]
	_info = info
	next_button = null
	_reward = null
	dialogue = null
	_next_talk = false
	money_shown = 0.0
	xp_shown = 0.0
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.82)
	add_child(dim)
	UiTheme.full(dim)
	_root = UiTheme.safe_root(self)

	var place := place_of(rows)
	var mode := str(info.get("mode", "klasik"))
	var career := str(info.get("event", "")) != "" or str(info.get("chase", "")) != ""
	var stars := int(info.get("stars", -1))
	won = bool(info.get("won", stars > 0 if career and stars >= 0 else place == 1))

	var body := Control.new()
	_root.add_child(body)
	UiTheme.place(body, Vector2(0.5, 0.5), Vector2(-540, -350), Vector2(1080, 700))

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

	var y := 180.0
	var has_reward: bool = info.has("money") or info.has("xp") or not info.get("unlocked", []).is_empty()
	# the order only matters where there was a race against others
	var table: bool = not mode in ["drift", "hiz", "serbest", "kacak", "polis"] and rows.size() > 1
	# stars, order and rewards together do not fit at full size
	var compact: bool = table and has_reward and career and stars >= 0
	var row_h := 54.0 if compact else ROW_H
	if career and stars >= 0:
		var st := Control.new()
		body.add_child(st)
		UiTheme.place(st, Vector2.ZERO, Vector2(340, y), Vector2(400, 84))
		if compact:
			st.pivot_offset = Vector2(200, 0)
			st.scale = Vector2(0.8, 0.8)
		for i in 3:
			var one := Control.new()
			st.add_child(one)
			UiTheme.place(one, Vector2.ZERO, Vector2(62 + i * 100.0, 0), Vector2(84, 84))
			one.pivot_offset = Vector2(42, 42)
			one.draw.connect(func() -> void:
				UiTheme.star(one, Vector2(42, 44 if i != 1 else 38), 40.0 if i == 1 else 34.0, UiTheme.ACCENT if i < stars else Color(0.2, 0.22, 0.32)))
			if i < stars:
				one.scale = Vector2.ZERO
				var t := create_tween()
				t.tween_interval(0.4 + i * 0.25)
				t.tween_property(one, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				t.tween_callback(UiTheme.sfx.bind("star"))
		y += 72.0 if compact else 92.0

	if table:
		var head := Control.new()
		body.add_child(head)
		UiTheme.place(head, Vector2.ZERO, Vector2(0, y), Vector2(1080, 36))
		head.draw.connect(func() -> void:
			var f := UiTheme.font(false, true)
			UiTheme.text(head, Vector2(70, 28), "SIRA", 22, UiTheme.MUTED, f, 1)
			UiTheme.text(head, Vector2(190, 28), "SÜRÜCÜ", 22, UiTheme.MUTED, f)
			UiTheme.text(head, Vector2(800, 28), "SÜRE", 22, UiTheme.MUTED, f, 2)
			UiTheme.text(head, Vector2(1030, 28), "EN İYİ TUR", 22, UiTheme.MUTED, f, 2))
		y += 34.0 if compact else 40.0
		var list := rows.slice(0, 3 if compact else 4)
		# the player's own line is always there
		if place > list.size():
			for r in rows:
				if r.get("is_player", false):
					list[list.size() - 1] = r
		var shown := list.size()
		for i in shown:
			var row := Control.new()
			body.add_child(row)
			UiTheme.place(row, Vector2.ZERO, Vector2(0, y + i * row_h), Vector2(1080, row_h - 6))
			row.draw.connect(_paint_row.bind(row, list[i]))
			row.modulate.a = 0.0
			var t := create_tween()
			t.tween_interval(0.15 + i * 0.09)
			t.tween_property(row, "modulate:a", 1.0, 0.14)
			t.parallel().tween_property(row, "offset_left", 0.0, 0.22).from(140.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		y += shown * row_h + (4.0 if compact else 10.0)
	else:
		var sum := Control.new()
		body.add_child(sum)
		UiTheme.place(sum, Vector2.ZERO, Vector2(190, y + 6), Vector2(700, 120))
		sum.draw.connect(_paint_summary.bind(sum, rows, info))
		y += 142.0

	if has_reward:
		_reward = Control.new()
		body.add_child(_reward)
		UiTheme.place(_reward, Vector2.ZERO, Vector2(0, y + 4), Vector2(1080, 90))
		_reward.draw.connect(_paint_reward)
		var count := create_tween()
		count.tween_interval(0.5)
		count.tween_method(func(u: float) -> void:
			money_shown = u * float(info.get("money", 0))
			xp_shown = u * float(info.get("xp", 0))
			_reward.queue_redraw(), 0.0, 1.0, 1.1)
		y += 94.0 if compact else 100.0

	var by := minf(y + (8.0 if compact else 16.0), 600.0)
	var next := _next_of(info)
	var back_text := "ANA MENÜ"
	if str(info.get("event", "")) != "":
		back_text = "BÖLÜME DÖN"
	elif str(info.get("chase", "")) != "":
		back_text = "GECELERE DÖN"
	var redo_text := "LOBİYE DÖN" if info.get("is_net", false) else "TEKRAR YARIŞ"
	var defs := [[back_text, func() -> void: menu.emit(), "Ghost"],
		[redo_text, func() -> void: again.emit(), "Ghost" if next != "" else "Primary"]]
	if next != "":
		defs.append(["SONRAKİ", go_next, "Primary"])
	var bw := 320.0
	var x := 540.0 - (defs.size() * (bw + 30.0) - 30.0) * 0.5
	for d in defs:
		var b := UiTheme.button(d[0], d[1], d[2], Vector2(bw, 100))
		b.add_theme_font_size_override("font_size", 46 if d[2] == "Primary" else 38)
		body.add_child(b)
		UiTheme.place(b, Vector2.ZERO, Vector2(x, by), Vector2(bw, 100))
		if d[0] == "SONRAKİ":
			next_button = b
		x += bw + 30.0

	_talk(info)

## The story's words after the race, in front of the results.
func _talk(info: Dictionary) -> void:
	var id := str(info.get("event", info.get("chase", "")))
	if id == "":
		return
	var lines := UiCareer.lines(id, "after_win" if won else "after_lose")
	if lines.is_empty():
		return
	dialogue = DialogueBox.make(lines)
	dialogue.finished.connect(func() -> void: dialogue = null)
	add_child(dialogue)

func _next_of(info: Dictionary) -> String:
	var id := str(info.get("event", info.get("chase", "")))
	if id == "" or not won:
		return ""
	# Career names the next race only on a first win: a replay finds it itself
	var n := str(info.get("next", ""))
	if n == "":
		n = UiCareer.next_id(id)
	return n if n != "" and UiCareer.can_play(n) else ""

## SONRAKİ: the next race's lines, then its options go to the app.
func go_next() -> void:
	var id := _next_of(_info)
	if id == "" or dialogue:
		return
	var go := func() -> void:
		if next_event.get_connections().is_empty():
			menu.emit()
		else:
			next_event.emit(UiCareer.opts_for(id))
	var lines := UiCareer.lines(id, "before")
	if lines.is_empty():
		go.call()
		return
	_next_talk = true
	dialogue = DialogueBox.make(lines)
	dialogue.finished.connect(func() -> void:
		dialogue = null
		_next_talk = false
		go.call())
	add_child(dialogue)

func verdict(place: int, info: Dictionary) -> String:
	var mode := str(info.get("mode", "klasik"))
	match mode:
		"kacak":
			var goal := str(info.get("goal", ""))
			if won:
				return "GÖREV TAMAM!" if goal == "paket" else ("KAZANDIN!" if goal == "yaris" else "KAÇTIN!")
			return {"sure": "SÜRE DOLDU", "gec": "GEÇ KALDIN"}.get(str(info.get("verdict", "")), "YAKALANDIN")
		"polis":
			return "YAKALADIN!" if won else "KAÇIRDIN"
		"zaman":
			return "YENİ REKOR!" if info.get("new_record", false) else "SÜRE TAMAM"
		"drift", "hiz":
			if info.has("won") or info.has("stars"):
				return "HEDEF TAMAM!" if won else "HEDEF KAÇTI"
			return "YARIŞ BİTTİ"
		"serbest":
			return "SÜRÜŞ BİTTİ"
	return "KAZANDIN!" if place == 1 else ("%d. OLDUN" % place if place > 0 else "YARIŞ BİTTİ")

func _paint_banner(c: Control, place: int, info: Dictionary) -> void:
	var f := UiTheme.font(true, true)
	var mode := str(info.get("mode", ""))
	var bright := won if mode != "zaman" else bool(info.get("new_record", false))
	var title := verdict(place, info)
	var col := UiTheme.ACCENT
	if mode in ["kacak", "polis"]:
		col = UiTheme.COP_RED if mode == "kacak" else UiTheme.COP_BLUE
	var w := UiTheme.text_width(title, 104, f) + 130.0
	var x := 540.0 - w * 0.5
	var ink := Color.WHITE if col != UiTheme.ACCENT else UiTheme.INK
	UiTheme.slab(c, Rect2(x, 6, w, 120), col if bright else UiTheme.PANEL)
	for i in 3:
		var side := Color(col, 1.0 - i * 0.3)
		UiTheme.slab(c, Rect2(x - 44 - i * 36, 6, 34, 120), side)
		UiTheme.slab(c, Rect2(x + w + 10 + i * 36, 6, 34, 120), side)
	UiTheme.text(c, Vector2(540, 103), title, 104, ink if bright else UiTheme.TEXT, f, 1, not bright)
	var sub := str(info.get("track", ""))
	var record: bool = info.get("new_record", false) and mode != "zaman"
	if record:
		var rf := UiTheme.text_width("YENİ REKOR", 30, f) + 50.0
		var sw := UiTheme.text_width(sub, 32, UiTheme.font(false, true))
		var sx := 540.0 - (sw + 24.0 + rf) * 0.5
		UiTheme.text(c, Vector2(sx, 164), sub, 32, UiTheme.TEXT, UiTheme.font(false, true))
		UiTheme.slab(c, Rect2(sx + sw + 24, 133, rf, 38), Color.WHITE)
		UiTheme.text(c, Vector2(sx + sw + 24 + rf * 0.5, 163), "YENİ REKOR", 30, UiTheme.INK, f, 1, false)
	else:
		UiTheme.text(c, Vector2(540, 164), sub, 32, UiTheme.MUTED, UiTheme.font(false, true), 1)

## One run's own numbers: time, and the score where there is one.
func _paint_summary(c: Control, rows: Array, info: Dictionary) -> void:
	var t := float(info.get("time", -1.0))
	for r in rows:
		if r.get("is_player", false) and t < 0.0:
			t = float(r.get("time", -1.0))
	var items := []
	var mode := str(info.get("mode", ""))
	if info.has("score"):
		items.append(["TOPLAM HIZ" if mode == "hiz" else "PUAN", UiTheme.num(float(info.score))])
	if int(info.get("score_target", 0)) > 0:
		items.append(["HEDEF", UiTheme.num(float(info.score_target))])
	if info.has("caught"):
		items.append(["YAKALANAN", str(info.caught)])
	if t >= 0.0:
		items.append(["SÜRE", UiTheme.time_text(t)])
	var cs: Variant = info.get("chase_sum")
	if cs is Dictionary:
		# a chase in the open city: the bounty and what happened on the way
		items = [["KELLE ÖDÜLÜ", UiTheme.num(float(cs.get("bounty", 0)))], ["KOVALAMACA", UiTheme.time_text(float(cs.get("time", 0.0)))],
			["PATLATILAN", str(int(cs.get("takedowns", 0)))], ["BARİKAT", str(int(cs.get("blocks", 0)))]]
	var n := items.size()
	for i in n:
		var w := 700.0 / maxi(n, 1)
		UiTheme.slab(c, Rect2(i * w + 6, 0, w - 12, 116), UiTheme.PANEL, 0.12, UiTheme.LINE)
		UiTheme.text(c, Vector2(i * w + w * 0.5, 36), items[i][0], 24, UiTheme.MUTED, UiTheme.font(false, true), 1)
		UiTheme.text(c, Vector2(i * w + w * 0.5 - 4, 96), items[i][1], 56 if n < 4 else 44, UiTheme.TEXT, UiTheme.font(true, true, true), 1)

func _paint_reward() -> void:
	var c := _reward
	var f := UiTheme.font(true, true)
	var num := UiTheme.font(true, true, true)
	var unlocked: Array = _info.get("unlocked", [])
	var w := 1080.0 if not unlocked.is_empty() else 560.0
	var x := 540.0 - w * 0.5
	UiTheme.slab(c, Rect2(x, 0, w, 86), Color(0.07, 0.09, 0.16, 0.96), 0.12, UiTheme.LINE)
	UiTheme.coin(c, Vector2(x + 56, 43), 24.0)
	UiTheme.text(c, Vector2(x + 90, 60), "+%s" % UiTheme.num(money_shown), 52, UiTheme.ACCENT, num)
	UiTheme.text(c, Vector2(x + 310, 60), "+%s TP" % UiTheme.num(xp_shown), 44, UiTheme.TEXT, num)
	if unlocked.is_empty():
		return
	c.draw_line(Vector2(x + 540, 16), Vector2(x + 532, 70), UiTheme.LINE, 2.0)
	UiTheme.text(c, Vector2(x + 566, 34), "YENİ AÇILDI", 22, UiTheme.GOOD, UiTheme.font(false, true))
	var names := PackedStringArray()
	for u in unlocked:
		names.append(unlock_name(u))
	var s := ", ".join(names)
	var size := 36
	while size > 22 and UiTheme.text_width(s, size, f) > 480.0:
		size -= 2
	while s.length() > 4 and UiTheme.text_width(s, size, f) > 480.0:
		s = s.left(-2) + "…"
	UiTheme.text(c, Vector2(x + 564, 70), s, size, UiTheme.TEXT, f)

## Career may send ids or dictionaries: show a readable name either way.
static func unlock_name(u: Variant) -> String:
	if u is Dictionary:
		return str(u.get("title", u.get("name", u.get("id", ""))))
	var id := str(u)
	for car in Game.CARS:
		if car.id == id:
			return str(car.name)
	var e := UiCareer.event(id)
	if e.is_empty():
		e = UiCareer.episode(id)
	return str(e.get("title", id))

func _paint_row(c: Control, r: Dictionary) -> void:
	var mine: bool = r.get("is_player", false)
	var ink := UiTheme.INK if mine else UiTheme.TEXT
	var num := UiTheme.font(true, true, true)
	var sh := not mine
	UiTheme.slab(c, Rect2(0, 0, 1080, c.size.y), UiTheme.ACCENT if mine else UiTheme.PANEL)
	c.draw_set_transform(Vector2(0, (c.size.y - (ROW_H - 6)) * 0.5))
	UiTheme.text(c, Vector2(70, 42), str(r.pos), 42, ink, num, 1, sh)
	UiTheme.slab(c, Rect2(136, 12, 24, 32), r.get("color", Color.WHITE), 0.3, Color(0, 0, 0, 0.7), 2.0)
	UiTheme.text(c, Vector2(190, 41), str(r.get("name", "")), 36, ink, UiTheme.font(true, true), 0, sh)
	var t: float = r.get("time", -1.0)
	var result := UiTheme.time_text(t) if t >= 0.0 else "BİTİREMEDİ"
	var bad := t < 0.0
	if r.get("left", false):
		result = "AYRILDI"
		bad = true
	elif r.get("out", false):
		result = "ELENDİ"
		bad = true
	UiTheme.text(c, Vector2(800, 41), result, 36, (ink if mine else UiTheme.MUTED) if bad else ink, num, 2, sh)
	var bl: float = r.get("best_lap", -1.0)
	UiTheme.text(c, Vector2(1030, 41), UiTheme.time_text(bl) if bl > 0.0 else "--:--.--", 32,
		ink if mine else UiTheme.MUTED, UiTheme.font(false, true, true), 2, sh)

## Back ends the talk first; pressed again it leaves the results.
func handle_back() -> void:
	if ConfirmBox.busy():
		return
	if dialogue:
		# the talk before the next race is dropped: back never starts a race
		if _next_talk:
			_next_talk = false
			dialogue.queue_free()
			dialogue = null
		else:
			dialogue.finish()
		return
	menu.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and visible and get_child_count() > 0:
		handle_back.call_deferred()
