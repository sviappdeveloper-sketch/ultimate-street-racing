class_name RaceHud
extends CanvasLayer
## In-race overlay. Reads the race node each frame and redraws a widget only when it changes.

signal pause_pressed

const PAD := 24.0
const CAMERAS := ["YAKIN", "UZAK", "KAPUT"]

var controls: TouchControls
var race: Node

var _root: Control
var _fx: ColorRect
var _fx_amount := 0.0
var _pos: Board
var _timer: Board
var _list: Board
var _speed: Board
var _nitro: Board
var _map: Control
var _dots: Board
var _pause: Board
var _toast: Board
var _count: Board
var _wrong: Board
var _draft: Board
var _cam: Board
var _timing: Board
var _burst: Board
var _elim: Board
var _net: Board
var _ping: Board
var _tags: Board
var _burst_tween: Tween
var _level := 0
var _locked := false

var _track: TrackData
var _map_xf := Transform2D()
var _toast_tween: Tween
var _count_tween: Tween
var _last_toast := {}
var _dot_clock := 0.0

## A widget that owns a small dictionary and draws itself through a callable.
class Board extends Control:
	var data := {}
	var painter: Callable

	func _init(p: Callable) -> void:
		painter = p
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func put(d: Dictionary) -> void:
		if d != data:
			data = d
			queue_redraw()

	func _draw() -> void:
		if not data.is_empty():
			painter.call(self, data)

func _ready() -> void:
	_fx = ColorRect.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scripts/ui/speed_fx.gdshader")
	_fx.material = mat
	_fx.visible = false
	add_child(_fx)
	UiTheme.full(_fx)

	_tags = Board.new(_paint_tags)
	add_child(_tags)
	UiTheme.full(_tags)

	_root = UiTheme.safe_root(self)
	_pos = _board(_paint_pos, Vector2(0, 0), Vector2(PAD, 18), Vector2(350, 104))
	_list = _board(_paint_list, Vector2(0, 0), Vector2(PAD - 8, 134), Vector2(312, 190))
	_timer = _board(_paint_timer, Vector2(0.5, 0), Vector2(-170, 14), Vector2(340, 112))
	_map = Control.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_map)
	UiTheme.place(_map, Vector2(1, 0), Vector2(-PAD - 210, 14), Vector2(210, 210))
	_map.draw.connect(_paint_map)
	_dots = Board.new(_paint_dots)
	_map.add_child(_dots)
	UiTheme.full(_dots)
	_pause = _board(_paint_pause, Vector2(1, 0), Vector2(-PAD - 210 - 92, 18), Vector2(76, 76))
	_pause.put({"down": false})
	_cam = _board(_paint_cam, Vector2(1, 0), Vector2(-PAD - 210 - 92 - 94, 18), Vector2(76, 76))
	_cam.put({"down": false})
	_ping = _board(_paint_ping, Vector2(1, 0), Vector2(-PAD - 210 - 186, 104), Vector2(170, 30))
	_elim = _board(_paint_elim, Vector2(0.5, 0), Vector2(-190, 128), Vector2(380, 48))
	_net = _board(_paint_net, Vector2(0.5, 0), Vector2(-420, 182), Vector2(840, 52))
	_speed = _board(_paint_speed, Vector2(1, 1), Vector2(-626, -222), Vector2(260, 154))
	_nitro = _board(_paint_nitro, Vector2(0.5, 1), Vector2(-200, -52), Vector2(400, 40))
	_draft = _board(_paint_tag, Vector2(0.5, 0), Vector2(-190, 132), Vector2(380, 40))

	controls = TouchControls.new()
	controls.theme = UiTheme.theme()
	add_child(controls)

	_timing = _board(_paint_timing, Vector2(0.5, 1), Vector2(-210, -62), Vector2(420, 50))
	_burst = _board(_paint_burst, Vector2(0.5, 1), Vector2(-330, -238), Vector2(660, 76))
	_burst.modulate.a = 0.0

	_wrong = _board(_paint_wrong, Vector2(0.5, 0.5), Vector2(-230, -96), Vector2(460, 108))
	_wrong.put({"t": "TERS YÖN"})
	_wrong.visible = false
	_toast = _board(_paint_toast, Vector2(0.5, 0.25), Vector2(-350, 56), Vector2(700, 80))
	_toast.modulate.a = 0.0
	_count = _board(_paint_count, Vector2(0.5, 0.42), Vector2(-400, -160), Vector2(800, 320))
	_count.modulate.a = 0.0

	Game.settings_changed.connect(_arrange)
	controls.resized.connect(_arrange)
	_arrange()

## Speedometer and top buttons make room for the controls of the chosen layout.
func _arrange() -> void:
	controls.layout()
	var m := UiTheme.safe_margins(controls)
	var width := controls.size.x - m.x - m.z
	var lefty := bool(Game.settings.lefty)
	# inner edge of the pedal side
	var edge := 0.0 if lefty else width
	for role in ["gas", "brake", "nitro"]:
		var r := controls.zone(role)
		# only what reaches down to the speedometer's height is in its way
		if r.size.x <= 0.0 or r.end.y < controls.size.y - 222.0 or (Game.settings.control == "easy" and role == "brake"):
			continue
		edge = maxf(edge, r.end.x - m.x) if lefty else minf(edge, r.position.x - m.x)
	var x := edge + 24.0 if lefty else edge - 260.0 - 24.0
	_speed.offset_left = x - width
	_speed.offset_right = x - width + 260.0
	var a := clampf(float(Game.settings.hud_alpha), 0.4, 1.0)
	for c in [_pos, _list, _timer, _map, _speed, _nitro, _pause, _cam, _ping]:
		(c as Control).modulate.a = a

func _board(painter: Callable, anchor: Vector2, offset: Vector2, size: Vector2) -> Board:
	var b := Board.new(painter)
	_root.add_child(b)
	UiTheme.place(b, anchor, offset, size)
	b.pivot_offset = size * 0.5
	return b

func bind(r: Node) -> void:
	race = r
	_track = null
	_last_toast.clear()
	controls.set_active(true)
	_level = 0
	_locked = false
	_burst.modulate.a = 0.0
	_arrange()

## Read a race field, with a default while the race does not provide it.
func _field(n: String, fallback: Variant) -> Variant:
	var v: Variant = race.get(n)
	return fallback if v == null else v

func countdown(n: int) -> void:
	_count.put({"n": n})
	if _count_tween:
		_count_tween.kill()
	_count.modulate.a = 1.0
	_count.scale = Vector2(1.7, 1.7)
	_count_tween = _count.create_tween()
	_count_tween.tween_property(_count, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_count_tween.tween_interval(0.45 if n > 0 else 0.7)
	_count_tween.tween_property(_count, "modulate:a", 0.0, 0.22)

func toast(text: String) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_last_toast.get(text, -10000)) < 2000:
		return
	_last_toast[text] = now
	_toast.put({"t": text})
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 0.0
	_toast.scale = Vector2(1.35, 0.6)
	_toast_tween = _toast.create_tween()
	_toast_tween.tween_property(_toast, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.parallel().tween_property(_toast, "modulate:a", 1.0, 0.1)
	_toast_tween.tween_interval(1.3)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.3)

func _process(dt: float) -> void:
	if race == null or not is_instance_valid(race):
		return
	var sim: CarSim = race.get("player")
	if sim == null:
		return
	var state: String = str(race.get("state"))
	var racing := state == "racing"
	var done := state == "finished"
	controls.visible = not done
	_speed.visible = not done
	_nitro.visible = not done
	_pause.visible = not done

	_cam.visible = not done
	var mode := str(_field("mode", "klasik"))
	var lap := int(_field("lap", 1))
	var laps := int(_field("laps", 1))
	var st: Array = _field("standings", [])
	var alive := 0
	for e in st:
		if not e.get("out", false):
			alive += 1
	var pos := {"mode": mode, "p": _my_place(), "n": int(_field("total", st.size())),
		"lap": clampi(lap, 1, maxi(laps, 1)), "laps": laps, "alive": alive}
	if mode == "zaman":
		pos["best"] = RaceSetup.best_time(Game.race_opts)
	_pos.put(pos)
	var lt := UiTheme.time_text(maxf(float(_field("lap_time", 0.0)), 0.0))
	_timer.put({"t": UiTheme.time_text(maxf(float(_field("time", 0.0)), 0.0)), "l": "" if mode == "eleme" else lt})
	_list.visible = mode != "zaman"
	_update_list()

	var mph := str(Game.settings.unit) == "mph"
	_speed.put({"kmh": int(round(sim.kmh() * (0.621371 if mph else 1.0))), "gear": "R" if sim.speed() < -0.5 else str(sim.gear),
		"rpm": int(round(clampf(sim.rpm, 0.0, 1.0) * 80.0)), "n": sim.nitro_level, "unit": "mph" if mph else "km/h"})
	var charge := sim.nitro / CarSim.NITRO_MAX
	_nitro.put({"v": int(round(charge * 100.0)), "on": sim.nitro_level})
	controls.set_nitro_charge(charge)
	controls.set_nitro_state(sim.nitro_level, sim.nitro_t, sim.nitro_full, sim.nitro_locked)
	_nitro_feedback(sim)
	_timing.visible = not done and sim.nitro_level > 0 and not sim.nitro_locked and sim.nitro_t < TouchControls.RING_T
	if _timing.visible:
		_timing.put({"t": snappedf(sim.nitro_t, 0.01), "full": sim.nitro_full})
	# the tank gauge turns into the timing strip while a second tap is possible
	_nitro.visible = not done and not _timing.visible

	var left := float(_field("elim_left", -1.0))
	_elim.visible = not done and mode == "eleme" and left >= 0.0
	if _elim.visible:
		var me_out := false
		var last := false
		for i in st.size():
			if st[i].get("is_player", false):
				me_out = st[i].get("out", false)
				last = not me_out and i == alive - 1
		_elim.put({"s": ceili(left), "last": last, "out": me_out})
	var status := str(_field("net_status", ""))
	_net.visible = status != ""
	_net.offset_top = 182.0 if _elim.visible else 132.0
	_net.offset_bottom = _net.offset_top + 52.0
	if _net.visible:
		_net.put({"t": status})
	# toasts stay under whatever banners are showing
	var down := 56.0
	if _net.visible:
		down = maxf(down, _net.offset_bottom + 14.0 - _root.size.y * 0.25)
	_toast.offset_top = down
	_toast.offset_bottom = down + 80.0
	var ping := int(_field("ping", -1))
	_ping.visible = bool(_field("is_net", false)) and ping >= 0
	if _ping.visible:
		_ping.put({"ms": ping})
	_update_tags()

	_wrong.visible = racing and sim.wrong_way
	if _wrong.visible:
		_wrong.modulate.a = 1.0 if Time.get_ticks_msec() % 600 < 420 else 0.55
	_draft.visible = racing and sim.draft and not _net.visible
	_draft.offset_top = 182.0 if _elim.visible else 132.0
	_draft.offset_bottom = _draft.offset_top + 40.0
	_draft.put({"t": "RÜZGÂR KORİDORU  +NİTRO"})
	_fx_amount = move_toward(_fx_amount, [0.0, 0.75, 0.9, 1.0][sim.nitro_level] if not done else 0.0, dt * 5.0)
	_fx.visible = _fx_amount > 0.01
	if _fx.visible:
		var m: ShaderMaterial = _fx.material
		m.set_shader_parameter("intensity", _fx_amount)
		m.set_shader_parameter("aspect", _fx.size.x / maxf(_fx.size.y, 1.0))

	var trk: TrackData = race.get("track")
	if trk != _track:
		_track = trk
		_fit_map()
	_dot_clock -= dt
	if _dot_clock <= 0.0:
		_dot_clock = 1.0 / 30.0
		_update_dots(sim)

## Read from the standings so the HUD does not depend on how the race names its own field
## (a Node3D race cannot declare `position`).
func _my_place() -> int:
	var st: Array = race.get("standings")
	for i in st.size():
		if st[i].get("is_player", false):
			return i + 1
	return 1

func _update_list() -> void:
	var rows := []
	var st: Array = _field("standings", [])
	var my_gap := 0.0
	for e in st:
		if e.get("is_player", false):
			my_gap = e.get("gap", 0.0)
	for e in st:
		var mine: bool = e.get("is_player", false)
		var out: bool = e.get("out", false)
		var g: float = float(e.get("gap", 0.0)) - my_gap
		var note := "ELENDİ" if out else ("" if mine else "%+.1f" % g)
		rows.append([str(e.get("name", "")), e.get("color", Color.WHITE), mine, note, out])
	_list.put({"rows": rows})

## Second-tap result, read from the car's state so no one-tick event can be missed.
func _nitro_feedback(sim: CarSim) -> void:
	if sim.nitro_level >= 2 and sim.nitro_level != _level:
		_shout("FIRTINA!" if sim.nitro_level == 3 else "TAM NİTRO!", UiTheme.VIOLET if sim.nitro_level == 3 else UiTheme.CYAN)
	elif sim.nitro_level == 1 and sim.nitro_locked and not _locked:
		_shout("KAÇTI", Color(0.75, 0.78, 0.86))
	_level = sim.nitro_level
	_locked = sim.nitro_locked and sim.nitro_level > 0

func _shout(word: String, col: Color) -> void:
	_burst.put({"t": word, "c": col})
	if _burst_tween:
		_burst_tween.kill()
	_burst.modulate.a = 1.0
	_burst.scale = Vector2(1.6, 1.6)
	_burst_tween = _burst.create_tween()
	_burst_tween.tween_property(_burst, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_burst_tween.tween_interval(0.7)
	_burst_tween.tween_property(_burst, "modulate:a", 0.0, 0.25)

## Names above rival cars.
func _update_tags() -> void:
	var out := []
	var cam := get_viewport().get_camera_3d()
	var tags: Array = _field("tags", [])
	if cam != null and bool(Game.settings.names) and str(_field("state", "")) != "finished":
		for t in tags:
			var p: Vector3 = t.pos
			var d: float = t.get("dist", cam.global_position.distance_to(p))
			if d > 110.0 or cam.is_position_behind(p):
				continue
			out.append([cam.unproject_position(p).round(), str(t.name), t.get("color", Color.WHITE),
				snappedf(clampf((110.0 - d) / 50.0, 0.0, 1.0), 0.05)])
	_tags.put({"tags": out})

# ---------------------------------------------------------------- minimap

func _fit_map() -> void:
	_map.set_meta("line", PackedVector2Array())
	if _track == null or _track.count < 3:
		_map.queue_redraw()
		return
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p in _track.pos:
		lo = lo.min(Vector2(p.x, p.z))
		hi = hi.max(Vector2(p.x, p.z))
	var box := Vector2(210, 210) - Vector2(28, 28)
	var k := minf(box.x / maxf(hi.x - lo.x, 1.0), box.y / maxf(hi.y - lo.y, 1.0))
	_map_xf = Transform2D(Vector2(k, 0), Vector2(0, k), Vector2(105, 105) - (lo + hi) * 0.5 * k)
	var line := PackedVector2Array()
	for i in range(0, _track.count, 4):
		line.append(_map_xf * Vector2(_track.pos[i].x, _track.pos[i].z))
	line.append(line[0])
	_map.set_meta("line", line)
	_map.queue_redraw()

func _paint_map() -> void:
	UiTheme.slab(_map, Rect2(0, 0, 210, 210), UiTheme.PANEL_SOFT, 0.06)
	var line: PackedVector2Array = _map.get_meta("line", PackedVector2Array())
	if line.size() < 3:
		return
	_map.draw_polyline(line, Color(0, 0, 0, 0.8), 11.0, true)
	_map.draw_polyline(line, Color(1, 1, 1, 0.85), 5.0, true)
	var a := line[0]
	var n := (line[1] - a).normalized().orthogonal()
	_map.draw_line(a - n * 9.0, a + n * 9.0, UiTheme.ACCENT, 5.0)

func _update_dots(player: CarSim) -> void:
	if _track == null:
		return
	var st: Array = race.get("standings")
	var cars: Array = race.get("cars")
	var infos: Variant = race.get("infos")  # optional: {color} per entry of race.cars
	var dots := []
	var mine := []
	for i in cars.size():
		var c: CarSim = cars[i]
		var p: Vector2 = (_map_xf * Vector2(c.pos.x, c.pos.z)).round()
		if c == player:
			mine = [p, UiTheme.ACCENT, true]
			continue
		var col := Color.WHITE
		if infos is Array and i < (infos as Array).size():
			col = infos[i].color
		else:
			# no per-car colour: take the standing with the closest progress
			var bd := INF
			for e in st:
				var d := absf(float(e.get("progress", 0.0)) - c.progress)
				if not e.get("is_player", false) and d < bd:
					bd = d
					col = e.get("color", Color.WHITE)
		dots.append([p, col, false])
	if not mine.is_empty():
		dots.append(mine)
	_dots.put({"dots": dots})

func _paint_dots(c: Control, d: Dictionary) -> void:
	for e in d.dots:
		var p: Vector2 = e[0]
		if e[2]:
			c.draw_circle(p, 11.0, UiTheme.INK)
			c.draw_circle(p, 8.0, UiTheme.ACCENT)
			c.draw_arc(p, 11.0, 0, TAU, 24, Color.WHITE, 2.0, true)
		else:
			c.draw_circle(p, 8.0, UiTheme.INK)
			c.draw_circle(p, 6.0, e[1])

# ---------------------------------------------------------------- painters

func _paint_pos(c: Control, d: Dictionary) -> void:
	var num := UiTheme.font(true, true, true)
	var cap := UiTheme.font(false, true)
	if d.mode == "zaman":
		UiTheme.slab(c, Rect2(0, 0, 150, 100), UiTheme.PANEL)
		UiTheme.slab(c, Rect2(0, 0, 30, 100), UiTheme.ACCENT)
		UiTheme.text(c, Vector2(86, 30), "TUR", 21, UiTheme.ACCENT, cap, 1)
		UiTheme.text(c, Vector2(80, 84), "%d/%d" % [d.lap, d.laps], 60, UiTheme.TEXT, num, 1)
		UiTheme.slab(c, Rect2(148, 0, 184, 70), UiTheme.PANEL_SOFT)
		UiTheme.text(c, Vector2(244, 24), "REKOR", 21, UiTheme.MUTED, cap, 1)
		UiTheme.text(c, Vector2(238, 60), UiTheme.time_text(d.best) if d.best > 0.0 else "--:--.--", 34, UiTheme.TEXT, num, 1)
		return
	UiTheme.slab(c, Rect2(0, 0, 196, 100), UiTheme.PANEL)
	UiTheme.slab(c, Rect2(0, 0, 30, 100), UiTheme.ACCENT)
	var w := UiTheme.text(c, Vector2(40, 85), str(d.p), 100, UiTheme.TEXT, num)
	UiTheme.text(c, Vector2(48 + w, 83), "/%d" % d.n, 44, UiTheme.MUTED, num)
	UiTheme.text(c, Vector2(176, 30), "SIRA", 21, UiTheme.ACCENT, cap, 2)
	var elim: bool = d.mode == "eleme"
	UiTheme.slab(c, Rect2(194, 0, 130, 70), UiTheme.PANEL_SOFT)
	UiTheme.text(c, Vector2(262, 24), "KALAN" if elim else "TUR", 21, UiTheme.MUTED, cap, 1)
	UiTheme.text(c, Vector2(256, 63), str(d.alive) if elim else "%d/%d" % [d.lap, d.laps], 42, UiTheme.TEXT, num, 1)

func _paint_list(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(false, true)
	var num := UiTheme.font(true, true, true)
	var y := 0.0
	var i := 1
	for row in d.rows:
		var mine: bool = row[2]
		var out: bool = row[4]
		var fill := Color(UiTheme.ACCENT, 0.92) if mine else UiTheme.PANEL_SOFT
		if out:
			fill = Color(UiTheme.DANGER, 0.55) if mine else Color(UiTheme.PANEL, 0.4)
		UiTheme.slab(c, Rect2(0, y, 300, 38), fill)
		var solid := mine and not out
		var ink := UiTheme.INK if solid else (UiTheme.MUTED if out and not mine else UiTheme.TEXT)
		UiTheme.text(c, Vector2(26, y + 29), str(i), 28, ink, num, 1, not solid)
		UiTheme.slab(c, Rect2(46, y + 8, 14, 22), Color(row[1], 0.4 if out else 1.0), 0.3, Color(0, 0, 0, 0.6), 1.5)
		UiTheme.text(c, Vector2(70, y + 28), str(row[0]).left(14), 26, ink, f, 0, not solid)
		UiTheme.text(c, Vector2(282, y + 28), row[3], 25, ink if solid or out else UiTheme.MUTED, num, 2, not solid)
		y += 44.0
		i += 1

func _paint_timer(c: Control, d: Dictionary) -> void:
	var num := UiTheme.font(true, true, true)
	UiTheme.slab(c, Rect2(50, 0, 240, 64), UiTheme.PANEL)
	UiTheme.slab(c, Rect2(60, 62, 220, 4), UiTheme.ACCENT, 1.0)
	UiTheme.text(c, Vector2(170, 52), d.t, 52, UiTheme.TEXT, num, 1)
	if d.l != "":
		UiTheme.slab(c, Rect2(72, 72, 184, 32), UiTheme.PANEL_SOFT)
		UiTheme.text(c, Vector2(164, 97), "TUR  " + d.l, 28, UiTheme.TEXT, UiTheme.font(false, true, true), 1)

func _paint_elim(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(true, true, true)
	var urgent: bool = d.s <= 5 or d.last
	var s := "ELENDİN" if d.out else "%s  %d sn" % ["SONDASIN!" if d.last else "ELEME", d.s]
	var w := UiTheme.text_width(s, 34, f) + 60.0
	UiTheme.slab(c, Rect2((c.size.x - w) * 0.5, 0, w, 46), Color(UiTheme.DANGER, 0.92) if urgent or d.out else UiTheme.PANEL,
		UiTheme.SKEW, Color.WHITE if urgent else UiTheme.DANGER)
	UiTheme.text(c, Vector2(c.size.x * 0.5, 35), s, 34, UiTheme.TEXT, f, 1)

func _paint_net(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(true, true)
	var w := minf(UiTheme.text_width(d.t, 30, f) + 90.0, c.size.x)
	var x := (c.size.x - w) * 0.5
	UiTheme.slab(c, Rect2(x, 0, w, 50), Color(UiTheme.DANGER, 0.94), UiTheme.SKEW, Color.WHITE)
	UiTheme.text(c, Vector2(c.size.x * 0.5, 36), d.t, 30, Color.WHITE, f, 1)

func _paint_ping(c: Control, d: Dictionary) -> void:
	var ms: int = d.ms
	var col := UiTheme.GOOD if ms < 90 else (UiTheme.ACCENT if ms < 180 else UiTheme.DANGER)
	var f := UiTheme.font(false, true, true)
	UiTheme.slab(c, Rect2(40, 0, 126, 28), UiTheme.PANEL_SOFT)
	for i in 3:
		var on := i == 0 or (i == 1 and ms < 180) or ms < 90
		c.draw_rect(Rect2(56 + i * 8, 20 - i * 6, 5, 4 + i * 6), col if on else Color(1, 1, 1, 0.2))
	UiTheme.text(c, Vector2(154, 22), "%d ms" % ms, 22, UiTheme.TEXT, f, 2)

func _paint_timing(c: Control, d: Dictionary) -> void:
	var x0 := 18.0
	var w := c.size.x - 36.0
	var at := func(t: float) -> float: return x0 + w * t / TouchControls.RING_T
	var cap := UiTheme.font(true, true)
	UiTheme.slab(c, Rect2(0, 4, c.size.x, 42), Color(UiTheme.INK, 0.92), 0.3, Color(1, 1, 1, 0.5))
	var pa: float = at.call(CarSim.NITRO_PERFECT.x)
	var pb: float = at.call(CarSim.NITRO_PERFECT.y)
	var sb: float = at.call(CarSim.NITRO_STORM)
	UiTheme.slab(c, Rect2(pa, 7, pb - pa, 36), UiTheme.CYAN, 0.3)
	if d.full:
		UiTheme.slab(c, Rect2(x0, 7, sb - x0, 36), UiTheme.VIOLET, 0.3)
	var x: float = at.call(d.t)
	c.draw_line(Vector2(x + 6, -4), Vector2(x - 6, 54), UiTheme.INK, 15.0, true)
	c.draw_line(Vector2(x + 6, -4), Vector2(x - 6, 54), Color.WHITE, 9.0, true)
	var words := [[(pa + pb) * 0.5, "TAM"]]
	if d.full:
		words.append([(x0 + sb) * 0.5, "FIRTINA"])
	for e in words:
		var p := Vector2(e[0] - UiTheme.text_width(e[1], 30, cap) * 0.5, 36)
		c.draw_string_outline(cap, p, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, 8, UiTheme.INK)
		c.draw_string(cap, p, e[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color.WHITE)

func _paint_burst(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(true, true)
	var size := 46 if d.t == "KAÇTI" else 68
	var p := Vector2(c.size.x * 0.5 - UiTheme.text_width(d.t, size, f) * 0.5, 62)
	c.draw_string_outline(f, p, d.t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 16, UiTheme.INK)
	UiTheme.text(c, p, d.t, size, d.c, f, 0, false)

func _paint_tags(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(false, true)
	for t in d.tags:
		var p: Vector2 = t[0]
		var a: float = t[3]
		var w := UiTheme.text_width(t[1], 24, f) + 48.0
		var r := Rect2(p.x - w * 0.5, p.y - 40, w, 30)
		UiTheme.slab(c, r, Color(UiTheme.PANEL, 0.78 * a))
		UiTheme.slab(c, Rect2(r.position.x + 10, r.position.y + 6, 12, 18), Color(t[2], a), 0.3)
		UiTheme.text(c, Vector2(r.position.x + 30, r.position.y + 23), t[1], 24, Color(UiTheme.TEXT, a), f)
		c.draw_colored_polygon(PackedVector2Array([p + Vector2(-7, -10), p + Vector2(7, -10), p]), Color(t[2], a))

func _paint_cam(c: Control, d: Dictionary) -> void:
	UiTheme.slab(c, Rect2(0, 0, 76, 76), UiTheme.ACCENT if d.down else UiTheme.PANEL, 0.14, UiTheme.LINE)
	var ink := UiTheme.INK if d.down else UiTheme.TEXT
	c.draw_rect(Rect2(17, 27, 34, 26), ink)
	c.draw_colored_polygon(PackedVector2Array([Vector2(50, 40), Vector2(64, 28), Vector2(64, 52)]), ink)
	c.draw_rect(Rect2(22, 20, 12, 8), ink)
	c.draw_circle(Vector2(34, 40), 8.0, UiTheme.ACCENT if not d.down else UiTheme.PANEL)

func _paint_pause(c: Control, d: Dictionary) -> void:
	UiTheme.slab(c, Rect2(0, 0, 76, 76), UiTheme.ACCENT if d.down else UiTheme.PANEL, 0.14, UiTheme.LINE)
	for x in [23.0, 43.0]:
		UiTheme.slab(c, Rect2(x, 21, 12, 34), UiTheme.TEXT, 0.14)

func _paint_speed(c: Control, d: Dictionary) -> void:
	var mid := Vector2(130, 104)
	var r := 100.0
	var a0 := deg_to_rad(168.0)
	var a1 := deg_to_rad(372.0)
	# soft dome behind the numbers for legibility
	var dome := PackedVector2Array()
	for i in 25:
		dome.append(mid + Vector2.from_angle(lerpf(a0, a1, i / 24.0)) * (r + 8.0))
	dome.append(Vector2(mid.x + 80, 152))
	dome.append(Vector2(mid.x - 80, 152))
	c.draw_colored_polygon(dome, Color(UiTheme.INK, 0.55))
	var n := 36
	var lit: int = int(round(d.rpm / 80.0 * n))
	for i in n:
		var a := lerpf(a0, a1, (i + 0.5) / n)
		var dir := Vector2.from_angle(a)
		var red := i >= n - 5
		var col := Color(1, 1, 1, 0.2)
		if red:
			col = Color(UiTheme.DANGER, 0.45)
		if i < lit:
			col = UiTheme.DANGER if red else (UiTheme.ACCENT if i > n / 2 else UiTheme.TEXT)
			if d.n > 0 and not red:
				col = [UiTheme.ACCENT, UiTheme.CYAN, UiTheme.VIOLET][d.n - 1]
		var inner := r - lerpf(9.0, 20.0, float(i) / n)
		c.draw_line(mid + dir * inner, mid + dir * r, col, 5.5, true)
	UiTheme.text(c, Vector2(mid.x - 4, 108), str(d.kmh), 80, UiTheme.TEXT, UiTheme.font(true, true, true), 1)
	UiTheme.slab(c, Rect2(mid.x - 54, 116, 46, 34), UiTheme.ACCENT)
	UiTheme.text(c, Vector2(mid.x - 32, 144), d.gear, 32, UiTheme.INK, UiTheme.font(true, true), 1, false)
	UiTheme.text(c, Vector2(mid.x + 4, 142), d.unit, 26, UiTheme.MUTED, UiTheme.font(false, true))

func _paint_nitro(c: Control, d: Dictionary) -> void:
	var n := 14
	var w := 326.0 / n
	UiTheme.slab(c, Rect2(0, 6, 400, 34), UiTheme.PANEL)
	UiTheme.text(c, Vector2(17, 33), "N2O", 24, UiTheme.ACCENT, UiTheme.font(true, true))
	var v: float = d.v / 100.0 * n
	var lit: Color = [UiTheme.ACCENT, Color(1.0, 0.95, 0.78), UiTheme.CYAN, UiTheme.VIOLET][d.on]
	for i in n:
		var r := Rect2(60 + i * w, 12, w - 2.0, 22)
		UiTheme.slab(c, r, Color(1, 1, 1, 0.13), 0.45)
		var part := clampf(v - i, 0.0, 1.0)
		if part > 0.0:
			UiTheme.slab(c, Rect2(r.position, Vector2(maxf(r.size.x * part, 11.0), r.size.y)),
				lit, 0.45)

func _paint_tag(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(true, true)
	var w := UiTheme.text_width(d.t, 27, f) + 56.0
	var hot: bool = d.get("hot", false)
	UiTheme.slab(c, Rect2((c.size.x - w) * 0.5, 0, w, 38), UiTheme.ACCENT if hot else UiTheme.PANEL, UiTheme.SKEW,
		Color.TRANSPARENT if hot else UiTheme.ACCENT)
	UiTheme.text(c, Vector2(c.size.x * 0.5, 29), d.t, 27, UiTheme.INK if hot else UiTheme.TEXT, f, 1, not hot)

func _paint_toast(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(true, true)
	var w := clampf(UiTheme.text_width(d.t, 52, f) + 100.0, 260.0, c.size.x)
	var x := (c.size.x - w) * 0.5
	UiTheme.slab(c, Rect2(x, 0, w, 72), UiTheme.PANEL)
	UiTheme.slab(c, Rect2(x - 26, 0, 18, 72), UiTheme.ACCENT, 0.2)
	UiTheme.slab(c, Rect2(x + w + 8, 0, 18, 72), UiTheme.ACCENT, 0.2)
	UiTheme.text(c, Vector2(c.size.x * 0.5, 55), d.t, 52, UiTheme.TEXT, f, 1)

func _paint_count(c: Control, d: Dictionary) -> void:
	var go: bool = d.n <= 0
	var s := "BAŞLA!" if go else str(d.n)
	var f := UiTheme.font(true, true)
	var size := 190 if go else 260
	var base := Vector2(c.size.x * 0.5, c.size.y * 0.5 + size * 0.36)
	var w := 620.0 if go else 260.0
	UiTheme.slab(c, Rect2(c.size.x * 0.5 - w * 0.5, c.size.y * 0.5 - 110, w, 220), Color(UiTheme.INK, 0.55))
	c.draw_string_outline(f, base - Vector2(UiTheme.text_width(s, size, f) * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 14, UiTheme.INK)
	UiTheme.text(c, base, s, size, UiTheme.ACCENT if go else UiTheme.TEXT, f, 1, false)
	if not go:
		for i in 3:
			UiTheme.slab(c, Rect2(c.size.x * 0.5 - 116 + i * 80, c.size.y * 0.5 + 126, 70, 16),
				UiTheme.ACCENT if i <= 3 - d.n else Color(1, 1, 1, 0.3), 0.8)

func _paint_wrong(c: Control, d: Dictionary) -> void:
	UiTheme.slab(c, Rect2(0, 0, c.size.x, c.size.y), Color(UiTheme.DANGER, 0.92), 0.2, Color.WHITE, 3.0)
	UiTheme.text(c, Vector2(c.size.x * 0.5 + 34, 78), d.t, 66, Color.WHITE, UiTheme.font(true, true), 1)
	# U-turn sign
	var o := Vector2(78, 54)
	c.draw_arc(o + Vector2(0, -6), 20, PI, TAU, 20, Color.WHITE, 9.0, true)
	c.draw_line(o + Vector2(20, -7), o + Vector2(20, 30), Color.WHITE, 9.0)
	c.draw_line(o + Vector2(-20, -7), o + Vector2(-20, 10), Color.WHITE, 9.0)
	c.draw_colored_polygon(PackedVector2Array([o + Vector2(-36, 8), o + Vector2(-4, 8), o + Vector2(-20, 32)]), Color.WHITE)

# ---------------------------------------------------------------- pause and back

func _input(e: InputEvent) -> void:
	if not visible or not _pause.is_visible_in_tree():
		return
	if e is InputEventScreenTouch and e.pressed:
		# handled by hand so a second finger can pause while another holds the gas
		if _pause.get_global_rect().grow(8.0).has_point(e.position):
			_request_pause()
		elif _cam.get_global_rect().grow(8.0).has_point(e.position):
			cycle_camera()
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_ESCAPE:
			_request_pause()
		elif e.keycode == KEY_C:
			cycle_camera()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and visible and _pause.visible:
		_request_pause()

func cycle_camera() -> void:
	Sfx.play("click")
	var n := (int(Game.settings.camera) + 1) % CAMERAS.size()
	_flash(_cam)
	Game.set_setting("camera", n)
	_last_toast.clear()
	toast("KAMERA: " + CAMERAS[n])

func _flash(b: Board) -> void:
	b.put({"down": true})
	b.create_tween().tween_interval(0.12).finished.connect(func() -> void: b.put({"down": false}))

func _request_pause() -> void:
	Sfx.play("click")
	_flash(_pause)
	pause_pressed.emit()
