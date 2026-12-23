class_name RaceSetup
extends Control
## Race options before a solo race. The Form inside is shared with the multiplayer lobby.

signal closed
signal start

const TRACK := "bogaz"
const MODES := ["klasik", "eleme", "zaman"]
const MODE_NAMES := {"klasik": "Klasik", "eleme": "Eleme", "zaman": "Zamana Karşı"}
const MODE_TEXT := {"klasik": "Turları ilk bitiren kazanır.", "eleme": "Sırayla sonuncu elenir, tek kalan kazanır.", "zaman": "Rakip yok. En iyi süreni geç."}
const WEATHER_NAMES := {"acik": "Açık", "yagmur": "Yağmurlu"}
const TOD_NAMES := {"aksam": "Akşam", "gece": "Gece"}

## Option rows. `lobby` swaps the rival count for bot fill and drops the solo mode.
class Form extends VBoxContainer:
	signal changed(key: String, value: Variant)
	const TITLE_W := 190.0
	var lobby := false
	var width := 880.0
	var rows := {}       # key -> {row, seg, values}
	var values := {}

	func _init(in_lobby := false, w := 880.0) -> void:
		lobby = in_lobby
		width = w
		add_theme_constant_override("separation", 12)
		var modes: Array = RaceSetup.MODES.slice(0, 2 if lobby else 3)
		_add("mode", "MOD", modes, modes.map(func(m: String) -> String: return RaceSetup.MODE_NAMES[m]))
		_add("laps", "TUR", [1, 2, 3, 4, 5], ["1", "2", "3", "4", "5"])
		if lobby:
			_add("fill", "BOŞ YERLER", [false, true], ["Boş kalsın", "Bot doldursun"])
		else:
			_add("rivals", "RAKİP", [1, 2, 3], ["1", "2", "3"])
		_add("level", "BOT ZORLUĞU" if lobby else "ZORLUK", [0, 1, 2], Game.LEVELS)
		_add("weather", "HAVA", ["acik", "yagmur"], RaceSetup.WEATHER_NAMES.values())
		_add("tod", "SAAT", ["aksam", "gece"], RaceSetup.TOD_NAMES.values())
		_add("knock", "DEVİRME", [false, true], ["Kapalı", "Açık"])

	func _add(key: String, title: String, vals: Array, names: Array) -> void:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var l := UiTheme.label(title, 28, UiTheme.MUTED, false, true)
		l.custom_minimum_size = Vector2(TITLE_W, 64)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		var seg := UiWidgets.Segmented.new(names, -1, width - TITLE_W)
		seg.picked.connect(func(i: int) -> void:
			values[key] = vals[i]
			_visibility()
			changed.emit(key, vals[i]))
		row.add_child(seg)
		add_child(row)
		rows[key] = {"row": row, "seg": seg, "values": vals}

	func set_values(o: Dictionary, read_only := false) -> void:
		values = o.duplicate()
		for key in rows:
			var r: Dictionary = rows[key]
			var fallback: Variant = false if key == "fill" else Game.RACE_DEFAULTS.get(key)
			r.seg.select((r.values as Array).find(o.get(key, fallback)))
			r.seg.set_enabled(not read_only)
		_visibility()

	func _visibility() -> void:
		var mode: String = values.get("mode", "klasik")
		rows.laps.row.visible = mode != "eleme"
		if rows.has("rivals"):
			rows.rivals.row.visible = mode != "zaman"
			rows.level.row.visible = mode != "zaman"
			rows.knock.row.visible = mode != "zaman"

var form: Form
var _info: Control

static func best_time(o: Dictionary) -> float:
	return float(Game.best.get(Game.record_key(TRACK, o), -1.0))

func _ready() -> void:
	theme = UiTheme.theme()
	UiTheme.full(self)
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.03, 0.88)
	add_child(dim)
	UiTheme.full(dim)
	var safe := UiTheme.safe_root(self)

	var sheet := Control.new()
	safe.add_child(sheet)
	UiTheme.place(sheet, Vector2(0.5, 0.5), Vector2(-700, -342), Vector2(1400, 684))
	sheet.draw.connect(func() -> void:
		UiTheme.slab(sheet, Rect2(0, 0, 1400, 684), Color(0.045, 0.058, 0.1, 0.97), 0.04, UiTheme.LINE)
		UiTheme.slab(sheet, Rect2(56, 28, 14, 58), UiTheme.ACCENT)
		UiTheme.text(sheet, Vector2(92, 80), "YARIŞ AYARI", 58, UiTheme.TEXT, UiTheme.font(true, true))
		sheet.draw_line(Vector2(48, 104), Vector2(1356, 104), UiTheme.LINE, 2.0))

	var back := UiTheme.button("GERİ", func() -> void: closed.emit(), "Ghost", Vector2(200, 76))
	sheet.add_child(back)
	UiTheme.place(back, Vector2.ZERO, Vector2(1150, 18), Vector2(200, 72))

	form = Form.new(false, 840.0)
	sheet.add_child(form)
	UiTheme.place(form, Vector2.ZERO, Vector2(52, 128), Vector2(840, 540))
	form.set_values(Game.race_opts)
	form.changed.connect(func(k: String, v: Variant) -> void:
		Game.set_race_opt(k, v)
		_info.queue_redraw())

	_info = Control.new()
	_info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(_info)
	UiTheme.place(_info, Vector2.ZERO, Vector2(928, 128), Vector2(424, 368))
	_info.draw.connect(_paint_info)

	var go := UiTheme.button("YARIŞA BAŞLA", func() -> void: start.emit(), "Primary", Vector2(424, 140))
	go.add_theme_font_size_override("font_size", 58)
	sheet.add_child(go)
	UiTheme.place(go, Vector2.ZERO, Vector2(912, 516), Vector2(424, 140))

	sheet.pivot_offset = Vector2(700, 342)
	sheet.scale = Vector2(0.95, 0.95)
	create_tween().tween_property(sheet, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _paint_info() -> void:
	var o := Game.race_opts
	var mode: String = o.mode
	UiTheme.slab(_info, Rect2(0, 0, 424, 368), UiTheme.PANEL, 0.05)
	UiTheme.text(_info, Vector2(40, 60), UiTheme.upper(MODE_NAMES.get(mode, "")),
		46, UiTheme.ACCENT, UiTheme.font(true, true))
	var f := UiTheme.font()
	_info.draw_multiline_string(f, Vector2(34, 104), str(MODE_TEXT.get(mode, "")), HORIZONTAL_ALIGNMENT_LEFT, 360, 29, 3, UiTheme.TEXT)
	_info.draw_line(Vector2(30, 192), Vector2(394, 192), UiTheme.LINE, 2.0)
	UiTheme.text(_info, Vector2(30, 230), "PİST", 22, UiTheme.MUTED, UiTheme.font(false, true))
	UiTheme.text(_info, Vector2(30, 268), str(TrackDefs.get_def(TRACK).title), 38, UiTheme.TEXT, UiTheme.font(true, true))
	var best := best_time(o)
	UiTheme.text(_info, Vector2(26, 302), "EN İYİ SÜREN", 22, UiTheme.MUTED, UiTheme.font(false, true))
	UiTheme.text(_info, Vector2(24, 350), UiTheme.time_text(best) if best > 0.0 else "Henüz yok", 46,
		UiTheme.TEXT, UiTheme.font(true, true, true))
