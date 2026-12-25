class_name RaceSetup
extends UiScreen
## Quick race (and, with `free`, free ride): map choice, mode and options. The Form inside is
## shared with the multiplayer lobby.

signal start

const MODES := ["klasik", "eleme", "zaman", "drift", "hiz"]
const MODE_NAMES := {"klasik": "Klasik", "eleme": "Eleme", "zaman": "Zamana Karşı", "drift": "Drift", "hiz": "Hız Kamerası", "sehir": "Şehirde Dolaş"}
const MODE_TEXT := {"klasik": "Turları ilk bitiren kazanır.", "eleme": "Sırayla sonuncu elenir, tek kalan kazanır.",
	"zaman": "Rakip yok. En iyi süreni geç.", "drift": "Yan yan kay, puan topla.", "hiz": "Kameralardan en hızlı geç, hızların toplanır.",
	"serbest": "Bitiş yok. Trafiğin arasında keyfine sür."}
const WEATHER_NAMES := {"acik": "Açık", "yagmur": "Yağmur", "kar": "Kar", "sis": "Sis", "firtina": "Fırtına"}
const TOD_NAMES := {"gunduz": "Gündüz", "aksam": "Akşam", "gece": "Gece"}
const EXTRAS := {"traffic": "Trafik", "skills": "Yetenek", "knock": "Devirme"}

## Option rows. `lobby` swaps the rival count for bot fill and offers only what the net race supports.
class Form extends VBoxContainer:
	signal changed(key: String, value: Variant)
	const TITLE_W := 160.0
	var lobby := false
	var free := false
	var width := 880.0
	var rows := {}       # key -> {row, seg, values}
	var extras := {}     # key -> toggle Button
	var values := {}

	func _init(in_lobby := false, w := 880.0, free_ride := false) -> void:
		lobby = in_lobby
		free = free_ride
		width = w
		add_theme_constant_override("separation", 8)
		var weathers: Array = RaceSetup.WEATHER_NAMES.keys()
		var tods: Array = RaceSetup.TOD_NAMES.keys()
		if lobby:
			# offer only what the network code passes through
			weathers = weathers.filter(func(x: String) -> bool: return NetConfig.clean_opts({"weather": x}).weather == x)
			tods = tods.filter(func(x: String) -> bool: return NetConfig.clean_opts({"tod": x}).tod == x)
		if not free:
			var modes: Array = RaceSetup.MODES.duplicate()
			if lobby:
				modes = ["klasik", "eleme", "sehir"]
			_add("mode", "MOD", modes, modes.map(func(m: String) -> String: return RaceSetup.MODE_NAMES[m]))
			_add("laps", "TUR", [1, 2, 3, 4, 5], ["1", "2", "3", "4", "5"])
			if lobby:
				_add("fill", "BOŞ YERLER", [false, true], ["Boş kalsın", "Bot doldursun"])
			else:
				_add("rivals", "RAKİP", [1, 2, 3], ["1", "2", "3"])
			_add("level", "BOT ZORLUĞU" if lobby else "ZORLUK", [0, 1, 2], Game.LEVELS)
		_add("weather", "HAVA", weathers, weathers.map(func(x: String) -> String: return RaceSetup.WEATHER_NAMES[x]))
		_add("tod", "SAAT", tods, tods.map(func(x: String) -> String: return RaceSetup.TOD_NAMES[x]))
		if lobby:
			_add("knock", "DEVİRME", [false, true], ["Kapalı", "Açık"])
		else:
			_add_extras(["traffic"] if free else ["traffic", "skills", "knock"])

	func _title(title: String) -> HBoxContainer:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 0)
		var l := UiTheme.label(title, 28, UiTheme.MUTED, false, true)
		l.custom_minimum_size = Vector2(TITLE_W, 66)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(l)
		add_child(row)
		return row

	func _add(key: String, title: String, vals: Array, names: Array) -> void:
		var row := _title(title)
		var seg := UiWidgets.Segmented.new(names, -1, width - TITLE_W, 66.0)
		seg.picked.connect(func(i: int) -> void:
			values[key] = vals[i]
			_visibility()
			changed.emit(key, vals[i]))
		row.add_child(seg)
		rows[key] = {"row": row, "seg": seg, "values": vals}

	## Independent on/off chips in one row.
	func _add_extras(keys: Array) -> void:
		var row := _title("EKSTRA")
		row.add_theme_constant_override("separation", 6 if keys.size() > 1 else 0)
		var w := (width - TITLE_W - 6.0 * (keys.size() - 1)) / keys.size()
		for key in keys:
			var b := UiTheme.button("", func() -> void: pass, "Segment", Vector2(w, 66))
			b.toggle_mode = true
			b.toggled.connect(func(on: bool) -> void:
				values[key] = on
				_name_chip(key)
				changed.emit(key, on))
			row.add_child(b)
			extras[key] = b
			rows[key] = {"row": row, "seg": null, "values": [false, true]}

	func _name_chip(key: String) -> void:
		extras[key].text = "%s: %s" % [RaceSetup.EXTRAS[key], "açık" if extras[key].button_pressed else "kapalı"]

	func set_values(o: Dictionary, read_only := false) -> void:
		values = o.duplicate()
		for key in rows:
			var r: Dictionary = rows[key]
			var fallback: Variant = false if key == "fill" else Game.RACE_DEFAULTS.get(key)
			if r.seg == null:
				extras[key].set_pressed_no_signal(bool(o.get(key, fallback)))
				extras[key].disabled = read_only
				_name_chip(key)
				continue
			r.seg.select((r.values as Array).find(o.get(key, fallback)))
			r.seg.set_enabled(not read_only)
		_visibility()

	func _visibility() -> void:
		if free or not rows.has("mode"):
			return
		var mode: String = values.get("mode", "klasik")
		rows.laps.row.visible = mode != "eleme" and mode != "sehir"
		for k in ["fill", "knock"]:
			if rows.has(k):
				rows[k].row.visible = mode != "sehir"
		if rows.has("level") and lobby:
			rows.level.row.visible = mode != "sehir"
		if rows.has("rivals"):
			rows.rivals.row.visible = mode != "zaman" and mode != "eleme"
			rows.level.row.visible = mode != "zaman"
			if extras.has("knock"):
				extras.knock.visible = mode != "zaman"

var free := false
var opts := {}
var form: Form
var picker: MapPicker
var _map: Button
var _info: Control

static func best_time(o: Dictionary) -> float:
	return float(Game.best.get(Game.record_key(str(o.get("track", "bogaz")), o), -1.0))

static func make(free_ride := false) -> RaceSetup:
	var s := RaceSetup.new()
	s.free = free_ride
	return s

func build() -> void:
	opts = Game.race_opts.duplicate()
	# what an earlier story or chase race may have left behind
	for k in ["event", "chase", "title", "target", "heat", "seconds", "targets"]:
		opts.erase(k)
	if not opts.has("track"):
		opts["track"] = "bogaz"
	if free:
		opts.mode = "serbest"
		opts.traffic = Game.seen.get("free_traffic", true)
		opts.track = "istanbul"      # free ride is the whole city, no other map
		opts.car = str(Game.seen.get("free_car", Game.car_id))
	elif not opts.mode in MODES:
		opts.mode = "klasik"
	header("SERBEST SÜRÜŞ" if free else "HIZLI YARIŞ")

	_map = Button.new()
	_map.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_map.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	UiTheme.press_fx(_map)
	_map.pressed.connect(func() -> void:
		if free:
			return
		Sfx.play("click")
		open_picker())
	add(_map, Rect2(0, 96, 500, 344))
	_map.draw.connect(_paint_map)

	_info = painted(Rect2(0, 448, 500, 100), func(c: Control) -> void:
		var mode: String = opts.mode
		UiTheme.text(c, Vector2(4, 34), UiTheme.upper(str(UiCareer.mode_name(mode))), 36, UiTheme.ACCENT, UiTheme.font(true, true))
		UiTheme.paragraph(c, Vector2(2, 66), str(MODE_TEXT.get(mode, "")), 27, UiTheme.TEXT, UiTheme.font(), 490, 2))

	var go := button("SÜRÜŞE BAŞLA" if free else "YARIŞA BAŞLA", func() -> void: start.emit(), "Primary", Rect2(0, 560, 500, 130), 60)
	go.name = "go"

	if free:
		_build_car_choice()
	form = Form.new(false, 862.0, free)
	add(form, Rect2(536, 110 if not free else 428, 862, 560))
	form.set_values(opts)
	form.changed.connect(func(k: String, v: Variant) -> void:
		opts[k] = v
		if k == "traffic" and free:
			Game.seen["free_traffic"] = v
			Game.save()
		else:
			Game.set_race_opt(k, v)
		_map.queue_redraw()
		_info.queue_redraw())

func _paint_map() -> void:
	var def := TrackDefs.get_def(opts.track)
	var r := Rect2(Vector2.ZERO, _map.size)
	MapPicker.scenery(_map, Rect2(0, 0, r.size.x, 248), str(def.get("theme", "bogaz")))
	MapPicker.outline(_map, def, Rect2(34, 24, 220, 200), Color.WHITE, 6.0)
	_map.draw_rect(Rect2(0, 248, r.size.x, 96), Color(0.06, 0.075, 0.13))
	UiTheme.text(_map, Vector2(20, 294), def.title, 46, UiTheme.TEXT, UiTheme.font(true, true))
	var best := best_time(opts)
	UiTheme.text(_map, Vector2(18, 328), "%s  ·  %.1f km%s" % [def.get("place", ""), MapPicker.length_km(def),
		"  ·  en iyi " + UiTheme.time_text(best) if best > 0.0 and not free else ""], 25, UiTheme.MUTED, UiTheme.font(false, true, true))
	if not free:
		UiTheme.slab(_map, Rect2(r.size.x - 224, 14, 212, 52), UiTheme.PANEL, 0.2, UiTheme.ACCENT)
		UiTheme.text(_map, Vector2(r.size.x - 118, 51), "PİSTİ DEĞİŞTİR", 28, UiTheme.TEXT, UiTheme.font(true, true), 1)
	_map.draw_rect(r.grow(-1), UiTheme.LINE, false, 2.0)

## Free ride: every car, the police car too, whether it is in the garage or not.
static func free_cars() -> Array:
	return Game.CARS.map(func(c: Dictionary) -> String: return str(c.id)) + ["devriye"]

func _build_car_choice() -> void:
	var cars := free_cars()
	if not opts.car in cars:
		opts.car = Game.car_id
	var cap := UiTheme.label("ARABA SEÇ  ·  hepsi serbest", 26, UiTheme.MUTED, false, true)
	add(cap, Rect2(536, 92, 600, 34))
	var pic := TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shown := painted(Rect2(640, 128, 654, 230), func(c: Control) -> void:
		var d := Game.car_def(str(opts.car))
		UiTheme.slab(c, Rect2(0, 0, c.size.x, c.size.y), UiTheme.PANEL, 0.06, UiTheme.LINE)
		UiTheme.text(c, Vector2(c.size.x * 0.5, 208), "%s  ·  SINIF %s  ·  GÜÇ %d" % [UiTheme.upper(str(d.name)), d.class,
			Game.power(Game.car_stats(str(opts.car), Game.owned.get(opts.car, {}).get("up", {})))], 30, UiTheme.TEXT, UiTheme.font(true, true), 1))
	shown.add_child(pic)
	UiTheme.place(pic, Vector2.ZERO, Vector2(120, 4), Vector2(414, 172))
	var thumbs := {}
	var pick := func(id: String) -> void:
		opts.car = id
		Game.seen["free_car"] = id
		Game.save()
		pic.texture = load("res://assets/ui/cars/%s.png" % id)
		shown.queue_redraw()
		for k in thumbs:
			thumbs[k].queue_redraw()
	var step := func(k: int) -> void:
		Sfx.play("click")
		pick.call(cars[(cars.find(opts.car) + k + cars.size()) % cars.size()])
	button("<", step.bind(-1), "", Rect2(536, 128, 96, 230), 56)
	button(">", step.bind(1), "", Rect2(1302, 128, 96, 230), 56)
	# every car as a small picture: one tap picks it
	var x := 536.0
	for id: String in cars:
		var t := Button.new()
		t.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			t.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var tex: Texture2D = load("res://assets/ui/cars/%s.png" % id)
		t.draw.connect(func() -> void:
			var on: bool = opts.car == id
			t.draw_rect(Rect2(Vector2.ZERO, t.size), Color(0.12, 0.15, 0.26) if on else Color(1, 1, 1, 0.05))
			t.draw_texture_rect(tex, Rect2(2, 4, t.size.x - 4, t.size.y - 8), false)
			if on:
				t.draw_rect(Rect2(Vector2.ZERO, t.size).grow(-1), UiTheme.ACCENT, false, 3.0))
		t.pressed.connect(func() -> void:
			Sfx.play("click")
			pick.call(id))
		add(t, Rect2(x, 368, 74, 46))
		thumbs[id] = t
		x += 78.5
	pick.call(str(opts.car))

func open_picker() -> void:
	if picker:
		return
	picker = MapPicker.make(opts.track)
	add_child(picker)
	picker.picked.connect(func(id: String) -> void:
		pick_track(id)
		close_picker())
	picker.closed.connect(close_picker)

## A new map also brings the weather and hour it was designed for.
func pick_track(id: String) -> void:
	var def := TrackDefs.get_def(id)
	opts.track = id
	Game.set_race_opt("track", id)
	for k in ["weather", "tod"]:
		opts[k] = def.get(k, Game.RACE_DEFAULTS[k])
		Game.set_race_opt(k, opts[k])
	form.set_values(opts)
	_map.queue_redraw()

func close_picker() -> void:
	if picker:
		picker.queue_free()
		picker = null

func handle_back() -> bool:
	if picker:
		close_picker()
		return true
	return false
