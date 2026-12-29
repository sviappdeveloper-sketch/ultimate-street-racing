class_name ChaseScreen
extends UiScreen
## KOVALAMACA: pick a side, then one of its twelve nights. The only page with police colours.

signal start(opts: Dictionary)

const SIDES := {"kacak": ["KAÇAK", "Şehir dışında uzun yollar. Paket teslim et, yarışı kazan, polisten kurtul."],
	"polis": ["POLİS", "Kaçakları durdur. Takip et, sıkıştır, etkisiz bırak."]}

var side := ""             # "" = choosing
var episodes: Array = []
var selected := ""
var dialogue: DialogueBox
var cards := {}            # episode id -> Button
var side_buttons := {}
var go: Button

var _page: Control
var _info: Control

static func make(which := "") -> ChaseScreen:
	var s := ChaseScreen.new()
	s.side = which
	return s

static func side_color(which: String) -> Color:
	return UiTheme.COP_RED if which == "kacak" else UiTheme.COP_BLUE

func build() -> void:
	_page = Control.new()
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(_page, Rect2(Vector2.ZERO, STAGE))
	show_side(side)

func show_side(which: String) -> void:
	side = which
	cards.clear()
	side_buttons.clear()
	go = null
	for c in _page.get_children():
		_page.remove_child(c)
		c.queue_free()
	var top := Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add(top, Rect2(Vector2.ZERO, STAGE), _page)
	var b := UiTheme.button("GERİ", press_back, "Ghost", Vector2(200, 76))
	add(b, Rect2(0, 0, 200, 76), top)
	painted(Rect2(232, 0, 860, 76), func(c: Control) -> void:
		var col := side_color(side) if side != "" else UiTheme.ACCENT
		if side == "":
			UiTheme.slab(c, Rect2(0, 8, 14, 60), UiTheme.COP_RED)
			UiTheme.slab(c, Rect2(18, 8, 14, 60), UiTheme.COP_BLUE)
		else:
			UiTheme.slab(c, Rect2(0, 8, 14, 60), col)
		var t: String = "KOVALAMACA" if side == "" else "KOVALAMACA  ·  " + SIDES[side][0]
		UiTheme.text(c, Vector2(52, 62), t, 58, UiTheme.TEXT, UiTheme.font(true, true)), top)
	painted(Rect2(1090, 0, 310, 76), UiScreen.paint_wallet, top)
	if side == "":
		_build_choice()
	else:
		_build_list()

func _build_choice() -> void:
	var x := 0.0
	for which in ["kacak", "polis"]:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		UiTheme.press_fx(b)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			show_side(which))
		b.draw.connect(_paint_side.bind(b, which))
		add(b, Rect2(x, 112, 688, 578), _page)
		side_buttons[which] = b
		x += 712.0

func _paint_side(b: Button, which: String) -> void:
	var col := side_color(which)
	var w := b.size.x
	var h := b.size.y
	UiTheme.slab(b, Rect2(0, 0, w, h), Color(col.darkened(0.72), 0.97), 0.08, col, 4.0)
	# beacon rays
	var o := Vector2(w * 0.5, 190)
	for i in 9:
		var a := PI + 0.2 + i * (PI - 0.4) / 8.0
		b.draw_colored_polygon(PackedVector2Array([o + Vector2.from_angle(a - 0.05) * 120, o + Vector2.from_angle(a - 0.02) * 185,
			o + Vector2.from_angle(a + 0.02) * 185, o + Vector2.from_angle(a + 0.05) * 120]), Color(col, 0.5))
	UiTheme.helmet(b, o + Vector2(-6, -4), 92.0, Color(0.11, 0.12, 0.17) if which == "kacak" else Color(0.92, 0.94, 0.98), col)
	var f := UiTheme.font(true, true)
	UiTheme.text(b, Vector2(w * 0.5, 376), SIDES[which][0], 104, Color.WHITE, f, 1)
	var sf := UiTheme.font()
	b.draw_multiline_string(sf, Vector2(70, 424), SIDES[which][1], HORIZONTAL_ALIGNMENT_CENTER, w - 140, 29, 2, UiTheme.TEXT)
	var list := UiCareer.chase_series(which)
	var done := 0
	var stars := 0
	for e in list:
		stars += int(e.get("stars", 0))
		done += 1 if int(e.get("stars", 0)) > 0 else 0
	UiTheme.slab(b, Rect2(w * 0.5 - 190, 498, 380, 56), Color(0, 0, 0, 0.45))
	UiTheme.text(b, Vector2(w * 0.5 - 60, 537), "%d/%d GECE" % [done, list.size()], 32, Color.WHITE, f, 1)
	UiTheme.star(b, Vector2(w * 0.5 + 66, 526), 15.0, UiTheme.ACCENT)
	UiTheme.text(b, Vector2(w * 0.5 + 90, 537), "%d/%d" % [stars, list.size() * 3], 32, Color.WHITE, f)

func _build_list() -> void:
	episodes = UiCareer.chase_series(side)
	selected = ""
	for i in episodes.size():
		var e: Dictionary = episodes[i]
		var id := str(e.id)
		if selected == "" and e.get("open", false) and int(e.get("stars", 0)) == 0:
			selected = id
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		UiTheme.press_fx(b)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			select(id))
		b.draw.connect(_paint_card.bind(b, i, e))
		add(b, Rect2((i % 3) * 290.0, 100 + (i / 3) * 149.0, 278, 139), _page)
		cards[id] = b
	if selected == "" and not episodes.is_empty():
		selected = str(episodes[-1].id)
	_info = painted(Rect2(884, 100, 516, 590), _paint_info, _page)
	if side == "kacak":
		var any := UiTheme.button("RASTGELE GÖREV", begin_random, "Ghost", Vector2(290, 76))
		add(any, Rect2(790, 0, 290, 76), _page)
		side_buttons["rastgele"] = any
	go = UiTheme.button("BAŞLA", begin, "Primary", Vector2(468, 122))
	go.add_theme_font_size_override("font_size", 66)
	add(go, Rect2(908, 548, 468, 122), _page)
	select(selected)

func episode(id: String) -> Dictionary:
	for e in episodes:
		if str(e.id) == id:
			return e
	return {}

func select(id: String) -> void:
	selected = id
	var ok := id != "" and UiCareer.can_play(id)
	go.disabled = not ok
	go.text = "BAŞLA" if ok else "KİLİTLİ"
	go.modulate.a = 1.0 if ok else 0.45
	for k in cards:
		cards[k].queue_redraw()
	_info.queue_redraw()

func _paint_card(b: Button, i: int, e: Dictionary) -> void:
	var col := side_color(side)
	var open: bool = e.get("open", false)
	var sel := str(e.id) == selected
	var r := Rect2(Vector2.ZERO, b.size)
	b.draw_rect(r, Color(col.darkened(0.62), 0.97) if sel else Color(0.06, 0.075, 0.13, 0.95 if open else 0.6))
	b.draw_rect(Rect2(0, 0, 8, r.size.y), col if open else Color(1, 1, 1, 0.15))
	if sel:
		b.draw_rect(r.grow(-2), Color.WHITE, false, 4.0)
	var f := UiTheme.font(true, true)
	UiTheme.text(b, Vector2(24, 44), "%d" % (i + 1), 40, col.lightened(0.35) if open else UiTheme.MUTED, UiTheme.font(true, true, true))
	var title := str(e.get("title", ""))
	b.draw_multiline_string(f, Vector2(24, 76), title, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, 29, 2, UiTheme.TEXT if open else UiTheme.MUTED)
	UiTheme.text(b, Vector2(22, r.size.y - 14), {"paket": "Paket teslimi", "yaris": "Kaçak yarışı", "patlat": "Polis patlat"}.get(str(e.get("goal", "")), "Uzun kaçış") if side == "kacak" else str(TrackDefs.get_def(str(e.get("track", "bogaz"))).title), 22,
		UiTheme.MUTED if open else Color(UiTheme.MUTED, 0.55), UiTheme.font(false, true))
	if open:
		UiTheme.stars(b, Vector2(r.size.x - 62, 30), int(e.get("stars", 0)), 3, 13.0)
	else:
		UiTheme.lock(b, Vector2(r.size.x - 34, 32), 17.0)

func _paint_info(c: Control) -> void:
	var col := side_color(side)
	UiTheme.slab(c, Rect2(0, 0, 516, 590), UiTheme.PANEL, 0.03)
	c.draw_rect(Rect2(10, 0, 500, 8), col)
	var e := episode(selected)
	if e.is_empty():
		UiTheme.text(c, Vector2(258, 200), "Bu seri henüz yüklenmedi.", 32, UiTheme.MUTED, UiTheme.font(), 1)
		return
	var f := UiTheme.font(true, true)
	var cap := UiTheme.font(false, true)
	c.draw_multiline_string(f, Vector2(28, 62), str(e.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, 470, 44, 1, UiTheme.TEXT)
	UiTheme.text(c, Vector2(28, 102), "%s  ·  %s" % ["İstanbul dışı" if side == "kacak" else TrackDefs.get_def(str(e.get("track", "bogaz"))).title,
		UiCareer.conditions(str(e.get("weather", "acik")), str(e.get("tod", "gece")))], 26, UiTheme.MUTED, cap)
	UiTheme.text(c, Vector2(28, 148), "ARANMA" if side == "kacak" else "TEHLİKE", 22, UiTheme.MUTED, cap)
	UiTheme.stars(c, Vector2(212, 141), int(e.get("heat", 1)), 5, 13.0, col.lightened(0.25))
	var goal := ""
	if side == "kacak":
		goal = Career.kacak_goal_text(str(e.get("goal", "kac")), int(e.get("goal_n", 0)))
	else:
		var t: Variant = e.get("targets", 0)
		var n: int = t.size() if t is Array else int(t)
		if n > 0:
			goal = "%d kaçağı durdur" % n
		if int(e.get("seconds", 0)) > 0:
			goal += ("  ·  " if goal != "" else "") + "%d sn" % int(e.seconds)
	UiTheme.text(c, Vector2(26, 196), goal, 34, UiTheme.TEXT, f)
	UiTheme.paragraph(c, Vector2(28, 244), str(e.get("brief", "")), 27, UiTheme.TEXT, UiTheme.font(), 466, 4)
	UiTheme.coin(c, Vector2(42, 408), 16.0)
	UiTheme.text(c, Vector2(68, 421), UiTheme.num(float(e.get("money", 0))), 36, UiTheme.TEXT, UiTheme.font(true, true, true))
	UiTheme.text(c, Vector2(216, 420), "+%s TP" % UiTheme.num(float(e.get("xp", 0))), 30, UiTheme.MUTED, cap)

func begin() -> void:
	if dialogue or not UiCareer.can_play(selected):
		return
	var id := selected
	var lines := UiCareer.lines(id, "before")
	if lines.is_empty():
		start.emit(UiCareer.opts_for(id))
		return
	dialogue = DialogueBox.make(lines)
	dialogue.finished.connect(func() -> void:
		dialogue = null
		start.emit(UiCareer.opts_for(id)))
	add_child(dialogue)

## A new job every time: a delivery, a race or a long escape, as hard as the nights already won.
static func random_job() -> Dictionary:
	var done := 0
	for e in UiCareer.chase_series("kacak"):
		done += 1 if int(e.get("stars", 0)) > 0 else 0
	var o := Game.RACE_DEFAULTS.duplicate()
	var goal: String = ["paket", "paket", "yaris", "yaris", "paket", "kac"][randi() % 6]
	var top := clampi(1 + done / 3, 1, 5)
	o.merge({"mode": "kacak", "city": true, "track": "istanbul", "traffic": true, "laps": 5, "skills": true, "seconds": 90,
		"goal": goal, "goal_n": 1 + randi() % 2 if goal == "paket" else 0, "heat": maxi(1, top - randi() % 2),
		"tod": ["gece", "aksam", "gunduz"][randi() % 3], "weather": ["acik", "acik", "acik", "yagmur"][randi() % 4],
		"title": {"paket": "Kurye İşi", "yaris": "Kaçak Yarışı", "kac": "Uzun Kaçış"}[goal]}, true)
	return o

func begin_random() -> void:
	if dialogue == null:
		start.emit(random_job())

## Talk -> episode list -> side choice -> hub.
func handle_back() -> bool:
	if dialogue:
		dialogue.queue_free()
		dialogue = null
		return true
	if side != "":
		show_side("")
		return true
	return false
