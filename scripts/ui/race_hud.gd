class_name RaceHud
extends CanvasLayer
## In-race overlay. Reads the race node each frame and redraws a widget only when it changes.

signal pause_pressed

const PAD := 24.0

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
	_speed = _board(_paint_speed, Vector2(1, 1), Vector2(-626, -222), Vector2(260, 154))
	_nitro = _board(_paint_nitro, Vector2(0.5, 1), Vector2(-200, -52), Vector2(400, 40))
	_draft = _board(_paint_tag, Vector2(0.5, 0), Vector2(-190, 132), Vector2(380, 40))

	controls = TouchControls.new()
	controls.theme = UiTheme.theme()
	add_child(controls)

	_wrong = _board(_paint_wrong, Vector2(0.5, 0.5), Vector2(-230, -96), Vector2(460, 108))
	_wrong.put({"t": "TERS YÖN"})
	_wrong.visible = false
	_toast = _board(_paint_toast, Vector2(0.5, 0.25), Vector2(-350, 56), Vector2(700, 80))
	_toast.modulate.a = 0.0
	_count = _board(_paint_count, Vector2(0.5, 0.42), Vector2(-400, -160), Vector2(800, 320))
	_count.modulate.a = 0.0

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

	var lap := int(race.get("lap"))
	var laps := int(race.get("laps"))
	_pos.put({"p": _my_place(), "n": int(race.get("total")), "lap": clampi(lap, 1, maxi(laps, 1)), "laps": laps})
	_timer.put({"t": UiTheme.time_text(maxf(float(race.get("time")), 0.0)), "l": UiTheme.time_text(maxf(float(race.get("lap_time")), 0.0))})
	_update_list()

	_speed.put({"kmh": int(round(sim.kmh())), "gear": "R" if sim.speed() < -0.5 else str(sim.gear),
		"rpm": int(round(clampf(sim.rpm, 0.0, 1.0) * 80.0)), "n": sim.nitro_on})
	var charge := sim.nitro / CarSim.NITRO_MAX
	_nitro.put({"v": int(round(charge * 100.0)), "on": sim.nitro_on})
	controls.set_nitro_charge(charge)

	_wrong.visible = racing and sim.wrong_way
	if _wrong.visible:
		_wrong.modulate.a = 1.0 if Time.get_ticks_msec() % 600 < 420 else 0.55
	_draft.visible = racing and sim.draft
	_draft.put({"t": "RÜZGÂR KORİDORU  +NİTRO"})
	_fx_amount = move_toward(_fx_amount, 1.0 if sim.nitro_on and not done else 0.0, dt * 5.0)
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
	var st: Array = race.get("standings")
	var my_gap := 0.0
	for e in st:
		if e.get("is_player", false):
			my_gap = e.get("gap", 0.0)
	for e in st:
		var mine: bool = e.get("is_player", false)
		var g: float = float(e.get("gap", 0.0)) - my_gap
		rows.append([str(e.get("name", "")), e.get("color", Color.WHITE), mine, "" if mine else "%+.1f" % g])
	_list.put({"rows": rows})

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
	UiTheme.slab(c, Rect2(0, 0, 196, 100), UiTheme.PANEL)
	UiTheme.slab(c, Rect2(0, 0, 30, 100), UiTheme.ACCENT)
	var w := UiTheme.text(c, Vector2(40, 85), str(d.p), 100, UiTheme.TEXT, num)
	UiTheme.text(c, Vector2(48 + w, 83), "/%d" % d.n, 44, UiTheme.MUTED, num)
	UiTheme.text(c, Vector2(176, 30), "SIRA", 21, UiTheme.ACCENT, cap, 2)
	UiTheme.slab(c, Rect2(194, 0, 130, 70), UiTheme.PANEL_SOFT)
	UiTheme.text(c, Vector2(262, 24), "TUR", 21, UiTheme.MUTED, cap, 1)
	UiTheme.text(c, Vector2(256, 63), "%d/%d" % [d.lap, d.laps], 42, UiTheme.TEXT, num, 1)

func _paint_list(c: Control, d: Dictionary) -> void:
	var f := UiTheme.font(false, true)
	var num := UiTheme.font(true, true, true)
	var y := 0.0
	var i := 1
	for row in d.rows:
		var mine: bool = row[2]
		UiTheme.slab(c, Rect2(0, y, 300, 38), Color(UiTheme.ACCENT, 0.92) if mine else UiTheme.PANEL_SOFT)
		var ink := UiTheme.INK if mine else UiTheme.TEXT
		UiTheme.text(c, Vector2(26, y + 29), str(i), 28, ink, num, 1, not mine)
		UiTheme.slab(c, Rect2(46, y + 8, 14, 22), row[1], 0.3, Color(0, 0, 0, 0.6), 1.5)
		UiTheme.text(c, Vector2(70, y + 28), str(row[0]).left(14), 26, ink, f, 0, not mine)
		UiTheme.text(c, Vector2(282, y + 28), row[3], 25, ink if mine else UiTheme.MUTED, num, 2, not mine)
		y += 44.0
		i += 1

func _paint_timer(c: Control, d: Dictionary) -> void:
	var num := UiTheme.font(true, true, true)
	UiTheme.slab(c, Rect2(50, 0, 240, 64), UiTheme.PANEL)
	UiTheme.slab(c, Rect2(60, 62, 220, 4), UiTheme.ACCENT, 1.0)
	UiTheme.text(c, Vector2(170, 52), d.t, 52, UiTheme.TEXT, num, 1)
	UiTheme.slab(c, Rect2(72, 72, 184, 32), UiTheme.PANEL_SOFT)
	UiTheme.text(c, Vector2(164, 97), "TUR  " + d.l, 28, UiTheme.TEXT, UiTheme.font(false, true, true), 1)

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
			col = UiTheme.DANGER if red else (UiTheme.ACCENT if d.n or i > n / 2 else UiTheme.TEXT)
		var inner := r - lerpf(9.0, 20.0, float(i) / n)
		c.draw_line(mid + dir * inner, mid + dir * r, col, 5.5, true)
	UiTheme.text(c, Vector2(mid.x - 4, 108), str(d.kmh), 80, UiTheme.TEXT, UiTheme.font(true, true, true), 1)
	UiTheme.slab(c, Rect2(mid.x - 54, 116, 46, 34), UiTheme.ACCENT)
	UiTheme.text(c, Vector2(mid.x - 32, 144), d.gear, 32, UiTheme.INK, UiTheme.font(true, true), 1, false)
	UiTheme.text(c, Vector2(mid.x + 4, 142), "km/h", 26, UiTheme.MUTED, UiTheme.font(false, true))

func _paint_nitro(c: Control, d: Dictionary) -> void:
	var n := 14
	var w := 326.0 / n
	UiTheme.slab(c, Rect2(0, 6, 400, 34), UiTheme.PANEL)
	UiTheme.text(c, Vector2(17, 33), "N2O", 24, UiTheme.ACCENT, UiTheme.font(true, true))
	var v: float = d.v / 100.0 * n
	for i in n:
		var r := Rect2(60 + i * w, 12, w - 2.0, 22)
		UiTheme.slab(c, r, Color(1, 1, 1, 0.13), 0.45)
		var part := clampf(v - i, 0.0, 1.0)
		if part > 0.0:
			UiTheme.slab(c, Rect2(r.position, Vector2(maxf(r.size.x * part, 11.0), r.size.y)),
				Color(1.0, 0.95, 0.78) if d.on else UiTheme.ACCENT, 0.45)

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
		if _pause.get_global_rect().grow(14.0).has_point(e.position):
			_request_pause()
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		_request_pause()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and visible and _pause.visible:
		_request_pause()

func _request_pause() -> void:
	Sfx.play("click")
	_pause.put({"down": true})
	_pause.create_tween().tween_interval(0.12).finished.connect(func() -> void: _pause.put({"down": false}))
	pause_pressed.emit()
