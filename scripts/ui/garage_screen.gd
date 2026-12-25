class_name GarageScreen
extends UiScreen
## GARAJ: cars, upgrades, looks and the driver's skill. The 3D car shows on the right.

signal look(look: Dictionary)

const TABS := ["ARAÇLAR", "GELİŞTİR", "GÖRÜNÜM", "YETENEK"]
const PANEL_W := 660.0
const RIMS := ["Beş Kol", "Çok Kol", "Türbin", "Örgü", "Düz"]
const STRIPES := ["Yok", "Çift", "Tek", "Yan", "Ok", "Dama"]
const WINGS := ["Yok", "Kısa", "Büyük"]
const WHAT := {"motor": "Son hız", "sanziman": "Hızlanma", "lastik": "Yol tutuşu", "nitro": "Nitro gücü",
	"fren": "Fren mesafesi", "suspansiyon": "Viraj ve denge", "turbo": "Hızlanma ve son hız", "govde": "Çarpışma dayanıklılığı"}

static var tab := 0
## Finger turning of the showroom car: x = turn around it, y = look from higher or lower. Read by main.gd.
static var spin := Vector2.ZERO
static var spin_ms := -100000

var car := ""                # the car being looked at (not always the one driven)
var confirm := ""            # car id waiting for the second tap of a purchase
var tabs: UiWidgets.Segmented
var list: UiWidgets.DragList
var cards := {}
var action: Button
var rows := {}               # upgrade kind / ability id / look key -> button or widget
var toast: UiWidgets.Toast
var _body: Control
var _side: Control
var _head: Control

static func look_of(id: String) -> Dictionary:
	var o: Dictionary = Game.owned.get(id, {})
	var paint := int(o.get("paint", Game.paint if id == Game.car_id else 0))
	return {"body": Game.car_def(id).body, "paint": Game.PAINTS[clampi(paint, 0, Game.PAINTS.size() - 1)],
		"rim": int(o.get("rim", 0)), "stripe": int(o.get("stripe", 0)), "wing": int(o.get("wing", 0)),
		"helmet": Color(0.95, 0.96, 1.0), "police": false}

func build() -> void:
	dim_alpha = 0.0
	(get_child(0) as ColorRect).color.a = 0.0
	car = Game.car_id
	# this page hugs the screen edges so the car keeps the middle
	stage.anchor_left = 0.0
	stage.anchor_right = 1.0
	stage.anchor_top = 0.0
	stage.anchor_bottom = 1.0
	stage.offset_left = 24
	stage.offset_right = -24
	stage.offset_top = 16
	stage.offset_bottom = -16
	var back_panel := Panel.new()
	back_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_panel.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.042, 0.078, 0.93), 0.0))
	stage.add_child(back_panel)
	back_panel.anchor_bottom = 1.0
	back_panel.offset_left = -200
	back_panel.offset_top = -40
	back_panel.offset_right = PANEL_W + 16
	back_panel.offset_bottom = 40
	button("GERİ", press_back, "Ghost", Rect2(0, 0, 180, 76), 36)
	painted(Rect2(206, 0, 300, 76), func(c: Control) -> void:
		UiTheme.slab(c, Rect2(0, 8, 14, 60), UiTheme.ACCENT)
		UiTheme.text(c, Vector2(34, 62), "GARAJ", 58, UiTheme.TEXT, UiTheme.font(true, true)))
	_head = Control.new()
	_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_head)
	UiTheme.place(_head, Vector2(1, 0), Vector2(-310, 0), Vector2(310, 76))
	_head.draw.connect(UiScreen.paint_wallet.bind(_head))
	tabs = UiWidgets.Segmented.new(TABS, tab, PANEL_W, 72.0)
	tabs.picked.connect(show_tab)
	add(tabs, Rect2(0, 92, PANEL_W, 72))
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_body)
	_body.anchor_bottom = 1.0
	_body.offset_top = 180
	_body.offset_right = PANEL_W
	_side = Control.new()
	_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_side)
	UiTheme.place(_side, Vector2(1, 1), Vector2(-560, -340), Vector2(560, 340))
	_side.draw.connect(_paint_side)
	action = UiTheme.button("", press_action, "Primary", Vector2(520, 104))
	action.add_theme_font_size_override("font_size", 50)
	_side.add_child(action)
	UiTheme.place(action, Vector2.ZERO, Vector2(20, 230), Vector2(520, 104))
	# the free part of the screen turns the car with a finger; arrows step through the cars
	var pad := Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.add_child(pad)
	pad.anchor_right = 1.0
	pad.anchor_bottom = 1.0
	pad.offset_left = PANEL_W + 30
	pad.offset_top = 90
	pad.offset_bottom = -20
	pad.gui_input.connect(_on_pad)
	for k in [-1, 1]:
		var a := UiTheme.button("<" if k < 0 else ">", step_car.bind(k), "", Vector2(100, 120))
		a.add_theme_font_size_override("font_size", 64)
		stage.add_child(a)
		UiTheme.place(a, Vector2(0.0 if k < 0 else 1.0, 0.5), Vector2(PANEL_W + 50 if k < 0 else -110, -220), Vector2(100, 120))
	toast = UiWidgets.Toast.new()
	stage.add_child(toast)
	UiTheme.place(toast, Vector2(1, 0), Vector2(-760, 110), Vector2(700, 76))
	show_tab(tab)

func _on_pad(e: InputEvent) -> void:
	var rel := Vector2.ZERO
	if e is InputEventScreenDrag:
		rel = (e as InputEventScreenDrag).relative
	elif e is InputEventMouseMotion and (e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		rel = (e as InputEventMouseMotion).relative
	if rel == Vector2.ZERO:
		return
	spin.x -= rel.x * 0.009
	spin.y = clampf(spin.y + rel.y * 0.012, -0.9, 3.4)
	spin_ms = Time.get_ticks_msec()

## The arrows: on the cars tab every car, elsewhere the cars you own (and you drive the one shown).
func step_car(k: int) -> void:
	Sfx.play("click")
	if tab == 0:
		var ids: Array = Game.CARS.map(func(c: Dictionary) -> String: return str(c.id))
		browse(ids[(ids.find(car) + k + ids.size()) % ids.size()])
		if list:
			list.set_scroll((ids.find(car) - 1) * 104.0)
		return
	var mine: Array = Game.CARS.map(func(c: Dictionary) -> String: return str(c.id)).filter(func(id: String) -> bool: return Game.owned.has(id))
	if mine.size() < 2:
		toast.pop("Başka araban yok, ARAÇLAR'dan satın al")
		return
	Game.select_car(mine[(mine.find(Game.car_id) + k + mine.size()) % mine.size()])
	show_tab(tab)
	toast.pop(str(Game.car_def(Game.car_id).name))

func _list() -> UiWidgets.DragList:
	var l := UiWidgets.DragList.new()
	_body.add_child(l)
	l.anchor_bottom = 1.0
	l.offset_right = PANEL_W + 6
	return l

func show_tab(i: int) -> void:
	tab = i
	tabs.select(i)
	confirm = ""
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	cards.clear()
	rows.clear()
	list = null
	if tab != 0:
		car = Game.car_id
	_side.visible = tab == 0
	match tab:
		0:
			_tab_cars()
		1:
			_tab_upgrades()
		2:
			_tab_look()
		3:
			_tab_skill()
	_changed()

func _changed() -> void:
	_head.queue_redraw()
	_side.queue_redraw()
	_update_action()
	look.emit(look_of(car))

# ---------------------------------------------------------------- cars

## Why a car cannot be had yet, or "".
static func lock_reason(d: Dictionary) -> String:
	if Game.owned.has(d.id):
		return ""
	if d.has("boss"):
		return "%d. bölümün patronunu yen" % int(d.boss)
	return ""

func _card(h: float, painter: Callable, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(PANEL_W - 18, h)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	UiTheme.press_fx(b)
	b.pressed.connect(func() -> void:
		Sfx.play("click")
		cb.call())
	b.draw.connect(painter.bind(b))
	return b

func _tab_cars() -> void:
	list = _list()
	var at := 0
	for i in Game.CARS.size():
		var d: Dictionary = Game.CARS[i]
		if d.id == car:
			at = i
		var b := _card(96.0, _paint_car_card.bind(d), browse.bind(str(d.id)))
		list.content.add_child(b)
		cards[d.id] = b
	(func() -> void: list.set_scroll((at - 1) * 104.0)).call_deferred()

func browse(id: String) -> void:
	car = id
	confirm = ""
	for k in cards:
		cards[k].queue_redraw()
	_changed()

func _paint_car_card(b: Button, d: Dictionary) -> void:
	var sel: bool = d.id == car
	var mine := Game.owned.has(d.id)
	var w := b.size.x
	b.draw_rect(Rect2(Vector2.ZERO, b.size), Color(0.12, 0.15, 0.26) if sel else Color(1, 1, 1, 0.05))
	if sel:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(-2), UiTheme.ACCENT, false, 4.0)
	var f := UiTheme.font(true, true)
	UiTheme.slab(b, Rect2(14, 22, 56, 52), UiTheme.ACCENT if mine else Color(1, 1, 1, 0.14))
	UiTheme.text(b, Vector2(40, 62), str(d.class), 40, UiTheme.INK if mine else UiTheme.TEXT, f, 1, false)
	UiTheme.text(b, Vector2(90, 45), str(d.name), 40, UiTheme.TEXT, f)
	UiTheme.text(b, Vector2(88, 79), "GÜÇ %d" % Game.power(Game.car_stats(str(d.id), Game.owned.get(d.id, {}).get("up", {}))), 24, UiTheme.MUTED, UiTheme.font(false, true))
	if d.id == Game.car_id:
		UiTheme.text(b, Vector2(w - 24, 60), "SÜRÜYORSUN", 30, UiTheme.ACCENT, f, 2)
	elif mine:
		UiTheme.text(b, Vector2(w - 24, 60), "SENİN", 30, UiTheme.MUTED, f, 2)
	elif lock_reason(d) != "":
		UiTheme.lock(b, Vector2(w - 40, 48), 20.0)
		UiTheme.text(b, Vector2(w - 70, 57), "PATRON ARABASI", 24, UiTheme.MUTED, UiTheme.font(false, true), 2)
	else:
		var p := UiTheme.num(float(d.price))
		var nf := UiTheme.font(true, true, true)
		UiTheme.text(b, Vector2(w - 24, 62), p, 36, UiTheme.TEXT if int(d.price) <= Game.money else Color(1, 0.5, 0.45), nf, 2)
		UiTheme.coin(b, Vector2(w - 48 - UiTheme.text_width(p, 36, nf), 49), 14.0)

static func stat_values(st: Dictionary) -> Array:
	return [["SON HIZ", (st.top_kmh - 220.0) / 160.0, "%d" % int(st.top_kmh)],
		["HIZLANMA", (st.accel - 8.0) / 12.0, "%d" % roundi((st.accel - 8.0) / 12.0 * 100.0)],
		["YOL TUTUŞU", (st.grip - 4.0) / 6.0, "%d" % roundi((st.grip - 4.0) / 6.0 * 100.0)],
		["NİTRO", (st.nitro - 0.5) / 1.1, "%d" % roundi((st.nitro - 0.5) / 1.1 * 100.0)]]

## [fraction 0..1, shown number] of the stat an upgrade raises.
static func upgrade_value(kind: String, st: Dictionary) -> Array:
	match kind:
		"motor":
			return [(st.top_kmh - 220.0) / 160.0, "%d" % int(st.top_kmh)]
		"sanziman":
			return [(st.accel - 8.0) / 12.0, "%d" % roundi((st.accel - 8.0) / 12.0 * 100.0)]
		"lastik":
			return [(st.grip - 4.0) / 6.0, "%d" % roundi((st.grip - 4.0) / 6.0 * 100.0)]
		"nitro":
			return [(st.nitro - 0.5) / 1.1, "%d" % roundi((st.nitro - 0.5) / 1.1 * 100.0)]
		"fren":
			return [(float(st.brake) - 1.0) / 0.6, "%d%%" % roundi(float(st.brake) * 100.0)]
		"suspansiyon":
			return [(st.handling - 0.9) / 0.35, "%d" % roundi((st.handling - 0.9) / 0.35 * 100.0)]
		"turbo":
			var p: float = (st.accel - 8.0) / 12.0 * 0.5 + (st.top_kmh - 220.0) / 160.0 * 0.5
			return [p, "%d" % roundi(p * 100.0)]
		"govde":
			return [float(st.armor) / 0.4, "%%%d" % roundi(float(st.armor) * 100.0)]
	return [0.0, ""]

func _paint_side() -> void:
	var d := Game.car_def(car)
	var c := _side
	UiTheme.slab(c, Rect2(0, 0, 560, 340), Color(0.03, 0.042, 0.078, 0.9), 0.04, UiTheme.LINE)
	var f := UiTheme.font(true, true)
	UiTheme.text(c, Vector2(26, 46), UiTheme.upper(str(d.name)), 44, UiTheme.TEXT, f)
	var why := lock_reason(d)
	UiTheme.text(c, Vector2(24, 76), why if why != "" else str(d.text), 24, UiTheme.ACCENT if why != "" else UiTheme.MUTED, UiTheme.font(false, true))
	var values := stat_values(Game.car_stats(car, Game.owned.get(car, {}).get("up", {})))
	for i in values.size():
		var y := 96.0 + i * 32.0
		UiTheme.text(c, Vector2(24, y + 20), values[i][0], 22, UiTheme.MUTED, UiTheme.font())
		for k in 20:
			UiTheme.slab(c, Rect2(170 + k * 15.0, y + 4, 14, 17), UiTheme.ACCENT if k < roundi(clampf(values[i][1], 0.0, 1.0) * 20) else Color(1, 1, 1, 0.15), 0.35)
		UiTheme.text(c, Vector2(536, y + 22), values[i][2], 28, UiTheme.TEXT, UiTheme.font(true, true, true), 2)

func _update_action() -> void:
	var d := Game.car_def(car)
	var text := ""
	var on := true
	if car == Game.car_id:
		text = "SÜRÜYORSUN"
		on = false
	elif Game.owned.has(car):
		text = "BU ARABAYI SÜR"
	elif lock_reason(d) != "":
		text = "KİLİTLİ"
		on = false
	elif int(d.price) > Game.money:
		text = "%s PARA EKSİK" % UiTheme.num(float(d.price) - Game.money)
		on = false
	elif confirm == car:
		text = "ONAYLA: %s" % UiTheme.num(float(d.price))
	else:
		text = "SATIN AL  %s" % UiTheme.num(float(d.price))
	action.text = text
	action.disabled = not on
	action.modulate.a = 1.0 if on else 0.55

## The main button of the cars tab: choose an owned car, or buy with a second tap to confirm.
func press_action() -> void:
	if Game.owned.has(car):
		Game.select_car(car)
	elif confirm != car:
		confirm = car
		_update_action()
		return
	elif Game.buy_car(car):
		UiTheme.sfx("cash")
		toast.pop("%s senin oldu!" % Game.car_def(car).name)
	confirm = ""
	for k in cards:
		cards[k].queue_redraw()
	_changed()

# ---------------------------------------------------------------- upgrades

func _tab_upgrades() -> void:
	list = _list()
	for kind in Game.UPGRADES:
		var row := Control.new()
		row.custom_minimum_size = Vector2(PANEL_W - 18, 118)
		row.draw.connect(_paint_upgrade.bind(row, kind))
		list.content.add_child(row)
		var b := UiTheme.button("", buy_upgrade.bind(kind), "Primary", Vector2(196, 90))
		b.add_theme_font_size_override("font_size", 36)
		row.add_child(b)
		UiTheme.place(b, Vector2.ZERO, Vector2(PANEL_W - 226, 14), Vector2(196, 90))
		rows[kind] = b
	_update_upgrades()

func _update_upgrades() -> void:
	for kind in Game.UPGRADES:
		var b: Button = rows[kind]
		var p := Game.upgrade_price(car, kind)
		b.text = "TAMAM" if p < 0 else UiTheme.num(p)
		b.disabled = p < 0 or p > Game.money
		b.theme_type_variation = "Ghost" if b.disabled else "Primary"
		b.add_theme_font_size_override("font_size", 36)
		b.modulate.a = 0.5 if b.disabled else 1.0
		(b.get_parent() as Control).queue_redraw()

func buy_upgrade(kind: String) -> void:
	if Game.buy_upgrade(car, kind):
		UiTheme.sfx("cash")
		toast.pop("%s güçlendi" % Game.UPGRADE_NAMES[kind])
	_update_upgrades()
	_changed()

func _paint_upgrade(row: Control, kind: String) -> void:
	row.draw_rect(Rect2(0, 0, PANEL_W - 18, 118), Color(1, 1, 1, 0.05))
	var up: Dictionary = Game.owned[car].up
	var lv := int(up.get(kind, 0))
	var f := UiTheme.font(true, true)
	var cap := UiTheme.font(false, true)
	UiTheme.text(row, Vector2(18, 40), UiTheme.upper(Game.UPGRADE_NAMES[kind]), 38, UiTheme.TEXT, f)
	var nw := UiTheme.text_width(UiTheme.upper(Game.UPGRADE_NAMES[kind]), 38, f)
	UiTheme.text(row, Vector2(32 + nw, 40), "%d/%d" % [lv, Game.UPGRADE_MAX], 28, UiTheme.ACCENT, cap)
	UiTheme.text(row, Vector2(16, 70), WHAT[kind], 23, UiTheme.MUTED, cap)
	# now against the next level
	var now: Array = upgrade_value(kind, Game.car_stats(car, up))
	var more := up.duplicate()
	more[kind] = mini(lv + 1, Game.UPGRADE_MAX)
	var then: Array = upgrade_value(kind, Game.car_stats(car, more))
	var bar := Rect2(16, 86, 270, 18)
	row.draw_rect(bar, Color(1, 1, 1, 0.14))
	row.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(then[0], 0.0, 1.0), bar.size.y)), UiTheme.GOOD)
	row.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(now[0], 0.0, 1.0), bar.size.y)), UiTheme.ACCENT)
	var nf := UiTheme.font(true, true, true)
	var x := 304.0 + UiTheme.text(row, Vector2(304, 104), now[1], 30, UiTheme.TEXT, nf)
	if lv < Game.UPGRADE_MAX:
		UiTheme.text(row, Vector2(x + 8, 104), "› %s" % then[1], 30, UiTheme.GOOD, nf)

# ---------------------------------------------------------------- look

func _tab_look() -> void:
	list = _list()
	var o: Dictionary = Game.owned[car]
	_caption("RENK")
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 2)
	var group := ButtonGroup.new()
	var swatches := []
	for i in Game.PAINTS.size():
		var sw := UiWidgets.Swatch.new(Game.PAINTS[i])
		sw.custom_minimum_size = Vector2(118, 70)
		sw.button_group = group
		sw.button_pressed = i == int(o.get("paint", Game.paint))
		sw.pressed.connect(pick_look.bind("paint", i))
		grid.add_child(sw)
		swatches.append(sw)
	list.content.add_child(grid)
	rows["paint"] = swatches
	for d in [["rim", "JANT", RIMS], ["stripe", "ŞERİT", STRIPES], ["wing", "KANAT", WINGS]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var l := UiTheme.label(d[1], 26, UiTheme.ACCENT, false, true)
		l.custom_minimum_size = Vector2(90, 76)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		var seg := UiWidgets.Segmented.new(d[2], -1, PANEL_W - 114, 76.0)
		seg.picked.connect(func(i: int) -> void: pick_look(d[0], i))
		row.add_child(seg)
		list.content.add_child(row)
		rows[d[0]] = seg
	_show_look()

func _caption(text: String) -> void:
	var l := UiTheme.label(text, 26, UiTheme.ACCENT, false, true)
	l.custom_minimum_size = Vector2(0, 32)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	list.content.add_child(l)

func _show_look() -> void:
	for key in ["rim", "stripe", "wing"]:
		(rows[key] as UiWidgets.Segmented).select(int(Game.owned[car].get(key, 0)))

func pick_look(key: String, i: int) -> void:
	if key == "paint":
		Sfx.play("click")
		Game.set_paint(i)
	else:
		Game.owned[car][key] = i
		Game.save()
		_show_look()
	_changed()

# ---------------------------------------------------------------- skill

func _tab_skill() -> void:
	list = _list()
	for id in Game.ABILITIES:
		var b := _card(122.0, _paint_skill.bind(id), pick_skill.bind(id))
		list.content.add_child(b)
		rows[id] = b

func pick_skill(id: String) -> void:
	Game.ability = id
	Game.save()
	for k in rows:
		rows[k].queue_redraw()

func _paint_skill(b: Button, id: String) -> void:
	var d: Dictionary = Game.ABILITIES[id]
	var sel: bool = Game.ability == id
	b.draw_rect(Rect2(Vector2.ZERO, b.size), Color(0.12, 0.15, 0.26) if sel else Color(1, 1, 1, 0.05))
	if sel:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(-2), UiTheme.ACCENT, false, 4.0)
	b.draw_circle(Vector2(62, 61), 42, UiTheme.ACCENT if sel else Color(1, 1, 1, 0.1))
	TouchControls.skill_icon(b, Vector2(62, 61), 30.0, id, UiTheme.INK if sel else UiTheme.TEXT)
	var f := UiTheme.font(true, true)
	UiTheme.text(b, Vector2(122, 44), UiTheme.upper(str(d.name)), 36, UiTheme.TEXT, f)
	UiTheme.text(b, Vector2(b.size.x - 16, 40), "%d sn" % int(d.cd), 26, UiTheme.MUTED, UiTheme.font(false, true), 2)
	b.draw_multiline_string(UiTheme.font(), Vector2(122, 76), str(d.text), HORIZONTAL_ALIGNMENT_LEFT, b.size.x - 136, 25, 2, UiTheme.MUTED)

func handle_back() -> bool:
	if confirm != "":
		confirm = ""
		_update_action()
		return true
	return false
