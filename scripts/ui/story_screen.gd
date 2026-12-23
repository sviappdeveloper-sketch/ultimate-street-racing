class_name StoryScreen
extends UiScreen
## EFSANE MODU: one chapter at a time as a winding road with its events, the boss beside it
## and the chosen event underneath. BAŞLA plays the lines, then emits `start`.

signal start(opts: Dictionary)

const ROAD := Rect2(0, 98, 952, 362)

var chapters: Array = []
var chapter := 0
var selected := ""
var dialogue: DialogueBox
var tabs: UiWidgets.Segmented
var nodes: Array[Button] = []
var go: Button

var _road: Control
var _boss: Control
var _info: Control
var _portrait: UiPortrait

func build() -> void:
	chapters = UiCareer.chapters()
	header("EFSANE MODU")
	painted(Rect2(1090, 0, 310, 76), UiScreen.paint_wallet)
	if chapters.is_empty():
		painted(Rect2(0, 200, 1400, 100), func(c: Control) -> void:
			UiTheme.text(c, Vector2(700, 60), "Hikâye henüz yüklenmedi.", 36, UiTheme.MUTED, UiTheme.font(), 1))
		return
	for i in chapters.size():
		if chapters[i].get("open", false):
			chapter = i
	var names := []
	for i in chapters.size():
		names.append("%d" % (i + 1))
	tabs = UiWidgets.Segmented.new(names, chapter, 440.0, 76.0)
	tabs.picked.connect(show_chapter)
	add(tabs, Rect2(628, 0, 440, 76))

	_road = painted(ROAD, _paint_road)
	_boss = painted(Rect2(976, 98, 424, 362), _paint_boss)
	_portrait = UiPortrait.new()
	add(_portrait, Rect2(988, 108, 150, 176))
	_info = painted(Rect2(0, 476, 1400, 214), _paint_info)
	go = button("BAŞLA", begin, "Primary", Rect2(1048, 510, 330, 146), 72)
	show_chapter(chapter)

func node_pos(i: int, n: int) -> Vector2:
	var u := float(i) / maxf(n - 1, 1)
	return Vector2(76 + u * (ROAD.size.x - 164), 206 + (64 if i % 2 == 0 else -46))

func show_chapter(i: int) -> void:
	chapter = i
	tabs.select(i)
	for b in nodes:
		b.queue_free()
	nodes.clear()
	var ch: Dictionary = chapters[i]
	var events: Array = ch.get("events", [])
	selected = ""
	for k in events.size():
		var id := str(events[k].id)
		var e := UiCareer.event(id)
		# the first open race without a star is the one to do next
		if selected == "" and e.get("open", false) and int(e.get("stars", 0)) == 0:
			selected = id
		var boss := k == events.size() - 1
		var r := 62.0 if boss else 50.0
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		UiTheme.press_fx(b)
		b.pressed.connect(func() -> void:
			Sfx.play("click")
			select_event(id))
		b.draw.connect(_paint_node.bind(b, id, k, boss, r))
		add(b, Rect2(ROAD.position + node_pos(k, events.size()) - Vector2(r + 4, r + 4), Vector2(r + 4, r + 4) * 2 + Vector2(0, 30)))
		nodes.append(b)
	if selected == "" and not events.is_empty():
		selected = str(events[0].id)
		for e in events:
			if UiCareer.event(str(e.id)).get("open", false):
				selected = str(e.id)
	_portrait.setup(_boss_look(ch), true)
	select_event(selected)
	_road.queue_redraw()
	_boss.queue_redraw()

func select_event(id: String) -> void:
	selected = id
	var ok := UiCareer.can_play(id)
	go.disabled = not ok
	go.text = "BAŞLA" if ok else "KİLİTLİ"
	go.modulate.a = 1.0 if ok else 0.45
	for b in nodes:
		b.queue_redraw()
	_info.queue_redraw()

func _boss_look(ch: Dictionary) -> Dictionary:
	var b: Dictionary = ch.get("boss", {})
	var look := UiCareer.cast(str(b.get("name", "")))
	for k in ["helmet", "suit", "accent", "style"]:
		if b.has(k):
			look[k] = b[k]
	return look

func _paint_road(c: Control) -> void:
	var ch: Dictionary = chapters[chapter]
	UiTheme.slab(c, Rect2(Vector2.ZERO, ROAD.size), UiTheme.PANEL, 0.04)
	var n: int = ch.get("events", []).size()
	var curve := Curve2D.new()
	var pts := [Vector2(14, 320)]
	for i in n:
		pts.append(node_pos(i, n))
	pts.append(Vector2(ROAD.size.x - 16, 140))
	for i in pts.size():
		var tan := Vector2.ZERO
		if i > 0 and i < pts.size() - 1:
			tan = (pts[i + 1] - pts[i - 1]) * 0.2
		curve.add_point(pts[i], -tan, tan)
	var line := curve.tessellate(5, 3.0)
	c.draw_polyline(line, Color(0, 0, 0, 0.55), 46.0, true)
	c.draw_polyline(line, Color(0.2, 0.23, 0.34), 36.0, true)
	var walked := 0.0
	for i in range(1, line.size()):
		var a := line[i - 1]
		var b := line[i]
		walked += a.distance_to(b)
		if fmod(walked, 30.0) < 15.0:
			c.draw_line(a, b, Color(1, 1, 1, 0.55), 3.0)
	UiTheme.text(c, Vector2(34, 48), "BÖLÜM %d" % (chapter + 1), 24, UiTheme.ACCENT, UiTheme.font(false, true))
	UiTheme.text(c, Vector2(32, 92), UiTheme.upper(str(ch.get("title", ""))), 46, UiTheme.TEXT, UiTheme.font(true, true))
	UiTheme.text(c, Vector2(ROAD.size.x - 40, 48), str(ch.get("place", "")), 28, UiTheme.MUTED, UiTheme.font(false, true), 2)
	var stars := 0
	for e in ch.get("events", []):
		stars += int(UiCareer.event(str(e.id)).get("stars", 0))
	var sw := UiTheme.text_width("%d / %d" % [stars, n * 3], 32, UiTheme.font(true, true, true))
	UiTheme.star(c, Vector2(ROAD.size.x - 64 - sw, 77), 15.0, UiTheme.ACCENT)
	UiTheme.text(c, Vector2(ROAD.size.x - 40, 88), "%d / %d" % [stars, n * 3], 32, UiTheme.TEXT, UiTheme.font(true, true, true), 2)

func _paint_node(b: Button, id: String, k: int, boss: bool, r: float) -> void:
	var e := UiCareer.event(id)
	var open: bool = e.get("open", false)
	var stars := int(e.get("stars", 0))
	var c := Vector2(r + 4, r + 4)
	var sel := id == selected
	if sel:
		b.draw_circle(c, r + 4, Color.WHITE)
	b.draw_circle(c, r - 2, UiTheme.INK)
	b.draw_circle(c, r - 8, UiTheme.ACCENT if stars > 0 else (Color(0.16, 0.2, 0.34) if open else Color(0.1, 0.11, 0.17)))
	if open and stars == 0:
		b.draw_arc(c, r - 8, 0, TAU, 48, UiTheme.ACCENT, 5.0, true)
	if not open:
		UiTheme.lock(b, c + Vector2(0, 4), r * 0.44)
	elif boss:
		var look := _boss_look(chapters[chapter])
		UiTheme.helmet(b, c + Vector2(-2, -2), r * 0.56, look.helmet, look.accent)
	else:
		UiTheme.text(b, c + Vector2(-3, 18), str(k + 1), 50, UiTheme.INK if stars > 0 else UiTheme.TEXT, UiTheme.font(true, true, true), 1, false)
	if open:
		UiTheme.stars(b, c + Vector2(0, r + 14), stars, 3, 13.0)

func _paint_boss(c: Control) -> void:
	var ch: Dictionary = chapters[chapter]
	var boss: Dictionary = ch.get("boss", {})
	UiTheme.slab(c, Rect2(0, 0, 424, 362), UiTheme.PANEL, 0.04)
	var f := UiTheme.font(true, true)
	UiTheme.text(c, Vector2(178, 50), "PATRON", 24, UiTheme.ACCENT, UiTheme.font(false, true))
	var name := str(boss.get("name", "?"))
	var s := 44
	while s > 26 and UiTheme.text_width(name, s, f) > 232.0:
		s -= 2
	UiTheme.text(c, Vector2(176, 96), name, s, UiTheme.TEXT, f)
	var nick := str(boss.get("nick", ""))
	if nick != "" and nick != name:
		UiTheme.text(c, Vector2(172, 132), "“%s”" % nick, 30, UiTheme.MUTED, UiTheme.font(false, true))
	UiTheme.paragraph(c, Vector2(24, 218), str(boss.get("text", "")), 25, UiTheme.TEXT, UiTheme.font(), 380, 3)
	c.draw_line(Vector2(20, 300), Vector2(400, 300), UiTheme.LINE, 2.0)
	var prize := prize_of(chapter)
	UiTheme.text(c, Vector2(20, 340), "ÖDÜL", 22, UiTheme.ACCENT, UiTheme.font(false, true))
	UiTheme.text(c, Vector2(92, 342), prize if prize != "" else "Sonraki bölüm açılır", 30, UiTheme.TEXT, f)

## The car won from this chapter's boss, if any.
static func prize_of(i: int) -> String:
	for car in Game.CARS:
		if int(car.get("boss", 0)) == i + 1:
			return str(car.name)
	return ""

func _paint_info(c: Control) -> void:
	UiTheme.slab(c, Rect2(0, 0, 1400, 214), Color(0.06, 0.078, 0.14, 0.97), 0.04, UiTheme.LINE)
	var e := UiCareer.event(selected)
	if e.is_empty():
		return
	var f := UiTheme.font(true, true)
	var cap := UiTheme.font(false, true)
	UiTheme.text(c, Vector2(30, 58), str(e.get("title", "")), 48, UiTheme.TEXT, f)
	var mode := str(e.get("mode", "klasik"))
	var facts := [UiCareer.mode_name(mode), str(TrackDefs.get_def(str(e.get("track", "bogaz"))).title)]
	if mode != "eleme" and e.has("laps"):
		facts.append("%d tur" % int(e.laps))
	if int(e.get("rivals", 0)) > 0:
		facts.append("%d rakip" % int(e.rivals))
	facts.append(UiCareer.conditions(str(e.get("weather", "acik")), str(e.get("tod", "aksam"))))
	if e.get("traffic", false):
		facts.append("trafik")
	UiTheme.text(c, Vector2(28, 98), "  ·  ".join(PackedStringArray(facts)), 27, UiTheme.ACCENT, cap)
	var open := UiCareer.can_play(selected)
	UiTheme.paragraph(c, Vector2(26, 136), str(e.get("brief", "")) if open else "Önceki yarışta en az bir yıldız kazan.", 28, UiTheme.TEXT if open else UiTheme.MUTED, UiTheme.font(), 700, 2)
	# reward column
	c.draw_line(Vector2(766, 30), Vector2(750, 188), UiTheme.LINE, 2.0)
	var target := target_text(e)
	if target != "":
		UiTheme.text(c, Vector2(796, 52), "HEDEF", 22, UiTheme.MUTED, cap)
		UiTheme.text(c, Vector2(794, 92), target, 36, UiTheme.TEXT, f)
	UiTheme.coin(c, Vector2(810, 134), 16.0)
	UiTheme.text(c, Vector2(836, 147), UiTheme.num(float(e.get("money", 0))), 36, UiTheme.TEXT, UiTheme.font(true, true, true))
	UiTheme.text(c, Vector2(794, 188), "+%s TP" % UiTheme.num(float(e.get("xp", 0))), 30, UiTheme.MUTED, cap)

static func target_text(e: Dictionary) -> String:
	var t: Variant = e.get("target", 0)
	if not (t is int or t is float) or t <= 0:
		return ""
	match str(e.get("mode", "")):
		"klasik", "eleme":
			return {1: "Birinci ol", 2: "İlk 2'ye gir", 3: "İlk 3'e gir"}.get(int(t), "Yarışı bitir")
		"zaman":
			return UiTheme.time_text(float(t))
		"drift":
			return "%s puan" % UiTheme.num(t)
		"hiz":
			return "%s km/h" % UiTheme.num(t)
	return ""

func begin() -> void:
	if dialogue or not UiCareer.can_play(selected):
		return
	var id := selected
	var lines := UiCareer.lines(id, "before")
	# the chapter's opening scene plays once, before its first race
	var ch: Dictionary = chapters[chapter]
	var key := "intro_%s" % ch.get("id", chapter)
	if not Game.seen.has(key):
		lines = ch.get("intro", []) + lines
	if lines.is_empty():
		start.emit(UiCareer.opts_for(id))
		return
	dialogue = DialogueBox.make(lines)
	dialogue.finished.connect(func() -> void:
		dialogue = null
		Game.seen[key] = true
		Game.save()
		start.emit(UiCareer.opts_for(id)))
	add_child(dialogue)

## Back during the talk drops it without starting the race.
func handle_back() -> bool:
	if dialogue:
		dialogue.queue_free()
		dialogue = null
		return true
	return false
