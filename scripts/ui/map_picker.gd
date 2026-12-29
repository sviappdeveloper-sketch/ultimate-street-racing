class_name MapPicker
extends UiScreen
## Every track as a card: small outline, name, place, length, theme colours and best time.
## Used by quick race, free ride and the multiplayer host.

signal picked(id: String)

const COLS := 4
const CARD := Vector2(336, 228)

# sky, horizon, ground per theme
const COLOURS := {
	"bogaz": ["1b2350", "e27a5f", "2b3550"], "istanbul_gunduz": ["3f7fd0", "bcd9ee", "5d6f62"], "kapadokya": ["4a8ad4", "f1d7a6", "b98558"],
	"toros": ["3d5a9c", "f0a060", "5a6a3a"], "karadeniz": ["58708a", "a9bcc4", "2f5a3c"], "ege": ["2a8ad8", "bfe6f2", "3a8f9c"],
	"dubai_col": ["4a4a8c", "f4a657", "c99355"], "dubai_marina": ["0d1438", "3a4f8c", "1d2745"], "tokyo": ["0c0a24", "7a2a86", "1a1c34"],
	"japon_dag": ["46508c", "f08a5a", "8c3a2c"], "alp": ["3a78c8", "d7e8f6", "8a9a8c"], "kutup": ["07122e", "1f8a7a", "a8c4dc"],
	"kanyon": ["4a86c8", "f2c08a", "a4472c"], "sahra": ["b9854c", "e8c38a", "c08a4a"], "tropik": ["2496d8", "b8eee4", "2f9a5a"],
	"volkan": ["35182c", "e2522c", "2c2226"], "liman": ["141c30", "46566e", "333c4a"], "havaalani": ["0b1230", "344a78", "262d3c"],
	"ring": ["4a8ed8", "cfe4f4", "58884a"], "ring_gece": ["0a1030", "2c3c74", "222c40"], "metropol": ["3f78b8", "c6d6e4", "59606c"],
	"gercek_sehir": ["5f8fc8", "e4e6e6", "6f7a58"], "gercek_orman": ["5a8ac4", "dfe8ec", "2f5a34"], "gercek_kir": ["6a98cc", "ece6d4", "a89a52"],
	"ova": ["4a92d8", "d8ecf4", "c8a22c"],
}

var current := ""
var cards := {}       # id -> Button
var list: UiWidgets.DragList

static func make(selected: String) -> MapPicker:
	var m := MapPicker.new()
	m.current = selected
	m.dim_alpha = 1.0
	return m

func build() -> void:
	header("PİST SEÇ")
	painted(Rect2(700, 0, 700, 76), func(c: Control) -> void:
		UiTheme.text(c, Vector2(700, 50), "%d PİST  ·  kaydır, dokun" % TrackDefs.all().size(), 28, UiTheme.MUTED, UiTheme.font(false, true), 2))
	list = UiWidgets.DragList.new()
	add(list, Rect2(0, 96, 1424, 594))
	list.content.add_theme_constant_override("separation", 12)
	var row: HBoxContainer
	# the motorways first, then the city's streets, then the circuits
	var all: Array = TrackReal.all() + TrackCity.ALL
	for d: Dictionary in TrackDefs.all():
		if not d.get("city", false) and not d.get("real", false):
			all.append(d)
	for i in all.size():
		if i % COLS == 0:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			list.content.add_child(row)
		var card := card_for(all[i])
		card.pressed.connect(func() -> void:
			Sfx.play("click")
			picked.emit(str(all[i].id)))
		row.add_child(card)
		cards[str(all[i].id)] = card
	var at := 0
	for i in all.size():
		if all[i].id == current:
			at = i / COLS
	(func() -> void: list.set_scroll((at - 0.5) * (CARD.y + 12))).call_deferred()

func card_for(def: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	UiTheme.press_fx(b)
	b.draw.connect(func() -> void: paint_card(b, Rect2(Vector2.ZERO, b.size), def, def.id == current))
	return b

static func length_km(def: Dictionary) -> float:
	var total := 0.0
	var p: Array = def.points
	for i in p.size():
		var a: Array = p[i]
		var b: Array = p[(i + 1) % p.size()]
		total += Vector2(a[0] - b[0], a[2] - b[2]).length()
	return total / 1000.0

## The circuit drawn from its control points, fitted into r.
static func outline(ci: CanvasItem, def: Dictionary, r: Rect2, col: Color, w := 4.0) -> void:
	var pts := PackedVector2Array()
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in def.points:
		var v := Vector2(p[0], p[2])
		pts.append(v)
		lo = lo.min(v)
		hi = hi.max(v)
	var k := minf(r.size.x / maxf(hi.x - lo.x, 1.0), r.size.y / maxf(hi.y - lo.y, 1.0))
	for i in pts.size():
		pts[i] = r.get_center() + (pts[i] - (lo + hi) * 0.5) * k
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(0, 0, 0, 0.65), w + 4.0, true)
	ci.draw_polyline(pts, col, w, true)
	ci.draw_circle(pts[0], w * 1.4, UiTheme.INK)
	ci.draw_circle(pts[0], w, UiTheme.ACCENT)

## Sky and ground of the track's theme as a little postcard.
static func scenery(ci: CanvasItem, r: Rect2, theme_id: String) -> void:
	var col: Array = COLOURS.get(theme_id, COLOURS.bogaz)
	var sky := Color(col[0])
	var hor := Color(col[1])
	var mid := r.position.y + r.size.y * 0.66
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), Vector2(r.end.x, mid), Vector2(r.position.x, mid)]),
		PackedColorArray([sky, sky, hor, hor]))
	ci.draw_rect(Rect2(r.position.x, mid, r.size.x, r.end.y - mid), Color(col[2]))
	ci.draw_rect(Rect2(r.position.x, mid, r.size.x, r.end.y - mid), Color(0, 0, 0, 0.18))

static func paint_card(c: CanvasItem, r: Rect2, def: Dictionary, selected: bool) -> void:
	var w := r.size.x
	var art := Rect2(r.position, Vector2(w, r.size.y - 92))
	scenery(c, art, str(def.get("theme", "bogaz")))
	outline(c, def, Rect2(art.position + Vector2(w * 0.18, 14), Vector2(w * 0.64, art.size.y - 28)), Color.WHITE, 4.5)
	var y := r.position.y + art.size.y
	c.draw_rect(Rect2(r.position.x, y, w, 92), Color(0.06, 0.075, 0.13))
	var f := UiTheme.font(true, true)
	var size := 36
	while size > 24 and UiTheme.text_width(def.title, size, f) > w - 24.0:
		size -= 2
	UiTheme.text(c, Vector2(r.position.x + 14, y + 38), def.title, size, UiTheme.TEXT, f)
	UiTheme.text(c, Vector2(r.position.x + 12, y + 66), "%s  ·  %.1f km" % [def.get("place", ""), length_km(def)], 24, UiTheme.MUTED, UiTheme.font(false, true))
	var o := Game.race_opts.duplicate()
	o.track = def.id
	var best := RaceSetup.best_time(o)
	if best > 0.0:
		var tag := "EN İYİ " + UiTheme.time_text(best)
		var tf := UiTheme.font(false, true, true)
		var tw := UiTheme.text_width(tag, 24, tf) + 26.0
		c.draw_rect(Rect2(r.position.x + w - tw - 8, r.position.y + 8, tw, 34), UiTheme.PANEL)
		UiTheme.text(c, Vector2(r.position.x + w - 20, r.position.y + 33), tag, 24, UiTheme.ACCENT, tf, 2)
	if def.get("city", false):
		var cf := UiTheme.font(true, true)
		var cw := UiTheme.text_width("İSTANBUL SOKAKLARI", 22, cf) + 24.0
		c.draw_rect(Rect2(r.position.x + 8, r.position.y + 8, cw, 32), UiTheme.ACCENT)
		UiTheme.text(c, Vector2(r.position.x + 20, r.position.y + 32), "İSTANBUL SOKAKLARI", 22, UiTheme.INK, cf, 0, false)
	if selected:
		c.draw_rect(r.grow(-3), UiTheme.ACCENT, false, 6.0)
	else:
		c.draw_rect(r.grow(-1), UiTheme.LINE, false, 2.0)
