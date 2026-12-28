class_name MultiplayerScreen
extends CanvasLayer
## Name and room choice, code entry and the lobby. Talks to `net` (NetClient or a stand-in).

signal closed

const QUICK := ["Selam!", "Hazır mısın?", "İyi yarıştı", "Bir daha!"]
const CODE_NET := 5
const CODE_LAN := 7
const HOTSPOT := "Telefonlar aynı Wi-Fi'da ya da birinin internet paylaşımında (hotspot) olmalı."

var net: Object
var page := "choose"          # choose | code | lobby
var lan := false
var code := ""
var error := ""
var last_copied := ""
var name_box: LineEdit
var toast: UiWidgets.Toast

var _root: Control
var _body: Control
var _busy: Control
var _options: Control
var _form: RaceSetup.Form
var _slots: Array[Control] = []
var _head: Control
var _side: Control
var _ready_btn: Button
var _start_btn: Button
var _join_btn: Button
var _boxes: Control
var _status: Control
var _toasting := false
var picker: MapPicker
var _track_btn: Button
var _chat := {}              # slot -> [text, seconds left]

func _init() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("ui_multiplayer")

func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.042, 0.95)
	add_child(dim)
	UiTheme.full(dim)
	var stripes := Control.new()
	stripes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stripes)
	UiTheme.full(stripes)
	stripes.draw.connect(func() -> void:
		var w := stripes.size.x
		var h := stripes.size.y
		for i in 3:
			UiTheme.slab(stripes, Rect2(w * 0.72 + i * 120, 0, h * 0.3 + 46, h), Color(1, 1, 1, 0.018), 0.3))
	_root = UiTheme.safe_root(self)
	_body = Control.new()
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_body)
	UiTheme.place(_body, Vector2(0.5, 0.5), Vector2(-710, -346), Vector2(1420, 692))
	toast = UiWidgets.Toast.new()
	_root.add_child(toast)
	UiTheme.place(toast, Vector2(0.5, 0.5), Vector2(-600, 234), Vector2(700, 76))
	visibility_changed.connect(func() -> void:
		if visible:
			_sync())
	_sync()

func bind(n: Object) -> void:
	net = n
	net.state_changed.connect(_on_state)
	net.room_changed.connect(_on_room)
	net.failed.connect(_on_failed)
	net.chat.connect(_on_chat)
	if is_node_ready():
		_sync()

func has_internet() -> bool:
	return net != null and net.has_internet()

func code_length() -> int:
	return CODE_LAN if lan else CODE_NET

func _room() -> Dictionary:
	var r: Variant = net.room if net != null else null
	return r if r is Dictionary else {}

func _state() -> String:
	return str(net.state) if net != null else "idle"

func _is_host() -> bool:
	var r := _room()
	return int(r.get("host", -1)) == int(r.get("you", -2))

func _me() -> Dictionary:
	for p in _room().get("players", []):
		if int(p.slot) == int(_room().get("you", -1)):
			return p
	return {}

# ---------------------------------------------------------------- state

## Show what the connection is doing now.
func _sync() -> void:
	if not is_node_ready():
		return
	if not has_internet():
		lan = true
	var s := _state()
	if (s == "lobby" or s == "racing" or s == "reconnecting") and not _room().is_empty():
		show_page("lobby")
	else:
		show_page("choose" if page == "lobby" else page)
	_set_busy(s)

func _on_state(s: String) -> void:
	if s == "racing":
		_set_busy("")
		visible = false
		return
	if s == "lobby":
		visible = true
		error = ""
		if page != "lobby":
			UiTheme.sfx("join")
			show_page("lobby")
		else:
			_refresh_lobby()
	elif s == "idle" and page == "lobby":
		show_page("choose")
	_set_busy(s)
	if page == "lobby":
		_refresh_lobby()

func _on_room() -> void:
	if page == "lobby":
		_refresh_lobby()
	elif _state() == "lobby":
		show_page("lobby")

func _on_failed(message: String) -> void:
	error = message
	_set_busy(_state() if _state() != "connecting" else "")
	if page == "lobby":
		toast.pop(message)
	else:
		if page == "code":
			_boxes.queue_redraw()
		else:
			show_page(page)

## The app uses this when a race ends with a connection error.
func show_error(message: String) -> void:
	_on_failed(message)

func _on_chat(slot: int, id: int) -> void:
	if id < 0 or id >= QUICK.size():
		return
	_chat[slot] = [QUICK[id], 3.0]
	UiTheme.sfx("chat")
	if slot < _slots.size():
		_slots[slot].queue_redraw()

func _process(dt: float) -> void:
	var toasting := toast.modulate.a > 0.0
	if toasting != _toasting:
		_toasting = toasting
		if _status:
			_status.queue_redraw()
	for slot in _chat.keys():
		_chat[slot][1] -= dt
		if _chat[slot][1] <= 0.0:
			_chat.erase(slot)
			if page == "lobby" and slot < _slots.size():
				_slots[slot].queue_redraw()

func back() -> void:
	if ConfirmBox.busy():
		return
	error = ""
	if picker:
		close_picker()
		return
	if _busy:
		net.leave()
		_set_busy("")
	elif _options and _options.visible:
		_options.visible = false
	elif page == "code":
		show_page("choose")
	elif page == "lobby":
		ConfirmBox.ask(self, "ODADAN ÇIKILSIN MI?", "Arkadaşların odada kalır, kodla geri dönebilirsin.", func() -> void:
			if page == "lobby":
				net.leave()
				show_page("choose"))
	else:
		closed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_inside_tree() and visible:
		back.call_deferred()

func _unhandled_input(e: InputEvent) -> void:
	if visible and e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_ESCAPE:
		back()

func _set_busy(s: String) -> void:
	if s != "connecting":
		if _busy:
			_busy.queue_free()
			_busy = null
		return
	if _busy:
		return
	_busy = ColorRect.new()
	_busy.color = Color(0.008, 0.012, 0.03, 0.9)
	_busy.theme = UiTheme.theme()
	add_child(_busy)
	UiTheme.full(_busy)
	var l := UiTheme.label("BAĞLANILIYOR…", 64, UiTheme.TEXT, true, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_busy.add_child(l)
	UiTheme.place(l, Vector2(0.5, 0.5), Vector2(-500, -110), Vector2(1000, 90))
	var cancel := UiTheme.button("İPTAL", back, "Ghost", Vector2(300, 96))
	_busy.add_child(cancel)
	UiTheme.place(cancel, Vector2(0.5, 0.5), Vector2(-150, 30), Vector2(300, 96))

# ---------------------------------------------------------------- pages

func show_page(p: String) -> void:
	page = p
	name_box = null
	_form = null
	_options = null
	_slots.clear()
	_status = null
	_track_btn = null
	close_picker()
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	offset.y = 0.0
	match p:
		"choose":
			_page_choose()
		"code":
			_page_code()
		"lobby":
			_page_lobby()

func _add(c: Control, x: float, y: float, w: float, h: float, parent: Control = null) -> Control:
	(parent if parent else _body).add_child(c)
	UiTheme.place(c, Vector2.ZERO, Vector2(x, y), Vector2(w, h))
	return c

func _painted(x: float, y: float, w: float, h: float, painter: Callable) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(c, x, y, w, h)
	c.draw.connect(painter.bind(c))
	return c

func _button(text: String, cb: Callable, variation: String, x: float, y: float, w: float, h: float, font_size := 36, parent: Control = null) -> Button:
	var b := UiTheme.button(text, cb, variation, Vector2(w, h))
	b.add_theme_font_size_override("font_size", font_size)
	_add(b, x, y, w, h, parent)
	return b

func _header(title: String, back_text := "GERİ") -> void:
	_button(back_text, back, "Ghost", 0, 8, 210, 84)
	_painted(246, 8, 700, 90, func(c: Control) -> void:
		UiTheme.slab(c, Rect2(0, 14, 14, 60), UiTheme.ACCENT)
		UiTheme.text(c, Vector2(34, 70), title, 62, UiTheme.TEXT, UiTheme.font(true, true)))

func _page_choose() -> void:
	_header("ÇOK OYUNCULU")
	_painted(250, 118, 400, 34, func(c: Control) -> void:
		UiTheme.text(c, Vector2(0, 28), "ADIN", 26, UiTheme.ACCENT, UiTheme.font(false, true)))
	name_box = LineEdit.new()
	name_box.text = Game.settings.player
	name_box.max_length = 14
	name_box.context_menu_enabled = false
	name_box.placeholder_text = "Oyuncu"
	name_box.alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_box.add_theme_font_size_override("font_size", 44)
	_add(name_box, 250, 156, 920, 88)
	var field := name_box
	name_box.text_submitted.connect(func(_t: String) -> void:
		_keep_name()
		field.release_focus())
	name_box.focus_exited.connect(_keep_name)
	var lift := UiWidgets.KeyboardLift.new(name_box, func(y: float) -> void: offset.y = y)
	name_box.add_child(lift)

	if has_internet():
		var seg := UiWidgets.Segmented.new(["İnternet", "Aynı Wi-Fi"], int(lan), 920.0, 76.0)
		seg.picked.connect(func(i: int) -> void:
			lan = i == 1
			error = ""
			show_page("choose"))
		_add(seg, 250, 266, 920, 76)
	_painted(150, 352, 1120, 40, func(c: Control) -> void:
		var t := error if error != "" else (HOTSPOT if lan else "Arkadaşların nerede olursa olsun katılabilir.")
		UiTheme.text(c, Vector2(560, 28), t, 27, UiTheme.DANGER.lightened(0.25) if error != "" else UiTheme.MUTED, UiTheme.font(), 1))
	_button("ODA KUR", func() -> void:
		_keep_name()
		error = ""
		net.create(lan), "Primary", 250, 420, 450, 156, 62)
	_button("ODAYA KATIL", func() -> void:
		_keep_name()
		error = ""
		code = ""
		show_page("code"), "Ghost", 720, 420, 450, 156, 52)
	if net != null and net.can_resume():
		_button("YARIŞA GERİ DÖN", func() -> void: net.resume(), "Ghost", 420, 596, 580, 92, 40)

func _keep_name() -> void:
	if not is_instance_valid(name_box):
		return
	var n := name_box.text.strip_edges()
	if n == "":
		n = "Oyuncu"
	if n != Game.settings.player:
		Game.set_setting("player", n)

# ---------------------------------------------------------------- code entry

func _page_code() -> void:
	_header("ODA KODU")
	code = code.left(code_length())
	_button("YAPIŞTIR", func() -> void: paste(DisplayServer.clipboard_get()), "Ghost", 1180, 8, 240, 84, 34)
	_boxes = _painted(0, 112, 1420, 148, _paint_boxes)
	var alphabet: String = net.ALPHABET
	var cols := 10 if alphabet.length() <= 40 else 12
	var rows := ceili((alphabet.length() + 2) / float(cols))
	var gap := 10.0
	var w := (1420.0 - gap * (cols - 1)) / cols
	var h := minf(88.0, (326.0 - gap * (rows - 1)) / rows)
	for i in alphabet.length():
		var ch := alphabet[i]
		var b := _button(ch, type_char.bind(ch), "Ghost", (i % cols) * (w + gap), 262 + (i / cols) * (h + gap), w, h, 46)
		b.name = "key_" + ch
	# delete takes the free cells of the last row
	var used := alphabet.length() % cols
	var free := cols - used if used > 0 else cols
	var row := alphabet.length() / cols
	_button("SİL", erase_char, "Ghost", (cols - free) * (w + gap) + 6, 262 + row * (h + gap), free * (w + gap) - gap - 6, h, 40)
	_join_btn = _button("KATIL", submit_code, "Primary", 460, 262 + rows * (h + gap) + 4, 500, 92, 52)
	_update_join()

func _paint_boxes(c: Control) -> void:
	var n := code_length()
	var w := 112.0
	var x0 := (c.size.x - n * (w + 14.0)) * 0.5
	var f := UiTheme.font(true, true, true)
	for i in n:
		var r := Rect2(x0 + i * (w + 14.0), 0, w, 108)
		var cursor := i == code.length()
		UiTheme.slab(c, r, Color(1, 1, 1, 0.08), 0.12, UiTheme.ACCENT if cursor else Color(1, 1, 1, 0.25), 4.0 if cursor else 2.0)
		if i < code.length():
			UiTheme.text(c, Vector2(r.get_center().x - 3, 86), code[i], 80, UiTheme.TEXT, f, 1)
	var t := error if error != "" else ("%d harfli oda kodunu yaz." % n)
	UiTheme.text(c, Vector2(c.size.x * 0.5, 140), t, 28,
		UiTheme.DANGER.lightened(0.25) if error != "" else UiTheme.MUTED, UiTheme.font(), 1)

func type_char(ch: String) -> void:
	if code.length() < code_length():
		code += ch
		error = ""
		_update_join()

func erase_char() -> void:
	code = code.left(-1)
	error = ""
	_update_join()

## Takes a bare code or a whole invitation message.
func paste(text: String) -> void:
	var alphabet: String = net.ALPHABET
	var up := text.strip_edges().to_upper()
	var at := up.find("KODU:")
	if at >= 0:
		up = up.substr(at + 5).strip_edges().get_slice("\n", 0)
	var out := ""
	for ch in up:
		if alphabet.contains(ch):
			out += ch
		elif ch != " " and ch != "-":
			out = ""
			break
	if out.length() != code_length():
		error = "Kopyalanan metinde oda kodu yok."
		_boxes.queue_redraw()
		return
	code = out
	error = ""
	_update_join()

func _update_join() -> void:
	_join_btn.disabled = code.length() != code_length()
	_join_btn.modulate.a = 0.4 if _join_btn.disabled else 1.0
	_boxes.queue_redraw()

func submit_code() -> void:
	if code.length() == code_length():
		error = ""
		net.join(code)

# ---------------------------------------------------------------- lobby

func _page_lobby() -> void:
	_button("AYRIL", back, "Ghost", 0, 8, 190, 84)
	_head = _painted(206, 4, 690, 112, _paint_code)
	_button("KOPYALA", copy_code, "Ghost", 908, 12, 236, 90, 34)
	_button("PAYLAŞ", share, "Primary", 1160, 12, 260, 90, 40)
	for i in 4:
		var s := _painted(0, 130 + i * 106.0, 920, 96, _paint_slot.bind(i))
		_slots.append(s)
	_side = _painted(944, 130, 476, 200, _paint_side)
	_button("YARIŞ AYARLARI", open_options, "Ghost", 944, 340, 476, 74, 34)
	for i in QUICK.size():
		_button(QUICK[i], say.bind(i), "Segment", 944 + (i % 2) * 242, 430 + (i / 2) * 78, 234, 68, 30)
	_ready_btn = _button("HAZIRIM", toggle_ready, "Primary", 944, 586, 476, 104, 56)
	_start_btn = _button("YARIŞI BAŞLAT", func() -> void: net.start(), "Primary", 944, 586, 476, 104, 52)
	_status = _painted(0, 566, 920, 130, _paint_status)
	_build_options()
	_refresh_lobby()

func _player(slot: int) -> Dictionary:
	for p in _room().get("players", []):
		if int(p.slot) == slot:
			return p
	return {}

## Why the host cannot start yet, or "" when the race can start.
func start_blocker() -> String:
	var r := _room()
	if str(r.get("phase", "lobby")) == "roaming":
		return "Arkadaşların hâlâ şehirde dolaşıyor."
	var humans := 0
	for p in r.get("players", []):
		if p.get("bot", false):
			continue
		humans += 1
		if int(p.slot) == int(r.get("host", -1)):
			continue
		if not p.get("connected", true):
			return "%s bağlantısını bekliyoruz." % p.name
		if not p.get("ready", false):
			return "Herkes hazır olunca başlatabilirsin."
	if humans < 2 and not r.get("opts", {}).get("fill", false) and r.get("players", []).size() < 2:
		return "Arkadaşını bekle ya da bot ekle."
	return ""

func _refresh_lobby() -> void:
	if page != "lobby" or _room().is_empty():
		return
	var host := _is_host()
	var opts: Dictionary = _room().get("opts", {})
	if host and str(opts.get("mode", "klasik")) == "zaman":
		_send_opt("mode", "klasik")
		return
	_form.set_values(opts, not host)
	if _track_btn:
		var city := str(opts.get("mode", "")) == "sehir"
		_track_btn.text = "HARİTA:  Açık İstanbul" if city else "PİST:  %s" % TrackDefs.get_def(str(opts.get("track", "bogaz"))).title
		_track_btn.disabled = not host or city
	_ready_btn.visible = not host
	_start_btn.visible = host
	var mine: bool = _me().get("ready", false)
	_ready_btn.text = "HAZIRIM ✓" if mine else "HAZIRIM"
	_ready_btn.theme_type_variation = "Ghost" if mine else "Primary"
	_start_btn.disabled = start_blocker() != ""
	_start_btn.modulate.a = 0.4 if _start_btn.disabled else 1.0
	for c in _body.get_children():
		c.queue_redraw()

func toggle_ready() -> void:
	net.set_ready(not _me().get("ready", false))

func say(id: int) -> void:
	_on_chat(int(_room().get("you", 0)), id)
	net.send_chat(id)

func invitation() -> String:
	var r := _room()
	var t := "Ultimate Street Racing'de yarışalım!\nOda kodu: %s\nOyunda ÇOK OYUNCULU > ODAYA KATIL." % r.get("code", "")
	if r.get("lan", false):
		t += "\nAynı Wi-Fi'da olmamız gerekiyor."
	return t

func copy_code() -> void:
	_copy(str(_room().get("code", "")), "Kod kopyalandı")

func share() -> void:
	_copy(invitation(), "Davet kopyalandı")

func _copy(text: String, note: String) -> void:
	last_copied = text
	if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
		DisplayServer.clipboard_set(text)
	toast.pop(note)

func _paint_code(c: Control) -> void:
	var r := _room()
	var s := str(r.get("code", ""))
	var f := UiTheme.font(true, true, true)
	var cap := UiTheme.font(false, true)
	UiTheme.slab(c, Rect2(0, 0, c.size.x, 112), UiTheme.PANEL, 0.14)
	UiTheme.slab(c, Rect2(0, 0, 30, 112), UiTheme.ACCENT, 0.14)
	UiTheme.text(c, Vector2(52, 50), "ODA KODU", 28, UiTheme.ACCENT, cap)
	UiTheme.text(c, Vector2(48, 86), "AYNI Wi-Fi" if r.get("lan", false) else "İNTERNET", 24, UiTheme.MUTED, cap)
	# spaced out so it can be read aloud
	var size := 104 if s.length() <= 5 else 88
	var step := 76.0 if s.length() <= 5 else 62.0
	var x := 230.0 + (440.0 - step * s.length()) * 0.5
	for i in s.length():
		UiTheme.text(c, Vector2(x + step * (i + 0.5), 92), s[i], size, UiTheme.TEXT, f, 1)

static func paint_of(p: Dictionary) -> Color:
	var v: Variant = p.get("paint", 0)
	if v is Color:
		return v
	return Game.PAINTS[clampi(int(v), 0, Game.PAINTS.size() - 1)]

func _paint_slot(c: Control, slot: int) -> void:
	var r := _room()
	var p := _player(slot)
	var w := c.size.x
	var name_font := UiTheme.font(true, true)
	var cap := UiTheme.font(false, true)
	if p.is_empty():
		var bot: bool = r.get("opts", {}).get("fill", false)
		UiTheme.slab(c, Rect2(0, 0, w, 96), Color(1, 1, 1, 0.035), 0.12, Color(1, 1, 1, 0.16))
		UiTheme.text(c, Vector2(60, 62), str(slot + 1), 44, UiTheme.MUTED, UiTheme.font(true, true, true), 1)
		UiTheme.text(c, Vector2(130, 62), "BOT" if bot else "Boş yer", 40, UiTheme.MUTED, name_font)
		UiTheme.text(c, Vector2(w - 40, 60), "Yarışta bot sürecek" if bot else "Arkadaşın bekleniyor…", 26, Color(UiTheme.MUTED, 0.7), cap, 2)
		return
	var you := slot == int(r.get("you", -1))
	var on: bool = p.get("connected", true)
	UiTheme.slab(c, Rect2(0, 0, w, 96), UiTheme.PANEL if not you else Color(0.11, 0.13, 0.23, 0.96), 0.12,
		UiTheme.ACCENT if you else UiTheme.LINE, 3.0)
	UiTheme.slab(c, Rect2(26, 16, 70, 64), paint_of(p) if on else paint_of(p).darkened(0.6), 0.2, Color(1, 1, 1, 0.45), 2.0)
	var x := 118.0
	var nm := str(p.get("name", ""))
	var nw := UiTheme.text(c, Vector2(x, 60), nm, 44, UiTheme.TEXT if on else UiTheme.MUTED, name_font)
	var sub := "SEN" if you else ("BOT" if p.get("bot", false) else "")
	if int(r.get("host", -1)) == slot:
		_crown(c, Vector2(x + nw + 34, 48))
		sub = "KURUCU" if sub == "" else sub + " · KURUCU"
	if sub != "":
		UiTheme.text(c, Vector2(x + 2, 86), sub, 22, UiTheme.ACCENT, cap)
	var chip := Rect2(w - 210, 22, 180, 52)
	if not on:
		UiTheme.slab(c, Rect2(w - 320, 22, 290, 52), Color(UiTheme.DANGER, 0.9))
		UiTheme.text(c, Vector2(w - 176, 58), "Bağlantı koptu", 30, Color.WHITE, name_font, 1)
	else:
		var ready: bool = p.get("ready", false) or int(r.get("host", -1)) == slot or p.get("bot", false)
		UiTheme.slab(c, chip, UiTheme.GOOD if ready else Color(1, 1, 1, 0.1))
		if ready:
			c.draw_polyline(PackedVector2Array([chip.position + Vector2(26, 27), chip.position + Vector2(38, 39), chip.position + Vector2(62, 13)]), UiTheme.INK, 7.0, true)
		UiTheme.text(c, Vector2(chip.position.x + (116 if ready else 90), 60), "HAZIR" if ready else "BEKLİYOR", 32,
			UiTheme.INK if ready else UiTheme.MUTED, name_font, 1, not ready)
		var ms := int(p.get("ping", -1))
		if ms >= 0 and not p.get("bot", false):
			var col := UiTheme.GOOD if ms < 90 else (UiTheme.ACCENT if ms < 180 else UiTheme.DANGER)
			for i in 3:
				var lit := i == 0 or (i == 1 and ms < 180) or ms < 90
				c.draw_rect(Rect2(w - 320 + i * 10, 54 - i * 9, 7, 9 + i * 9), col if lit else Color(1, 1, 1, 0.18))
			UiTheme.text(c, Vector2(w - 228, 60), "%d ms" % ms, 24, UiTheme.MUTED, UiTheme.font(false, true, true), 2)
	if _chat.has(slot):
		var t: String = _chat[slot][0]
		var bw := UiTheme.text_width(t, 34, name_font) + 56.0
		var br := Rect2(w - 350 - bw, 20, bw, 56)
		UiTheme.slab(c, br, Color.WHITE)
		c.draw_colored_polygon(PackedVector2Array([Vector2(br.position.x + 6, 34), Vector2(br.position.x - 14, 48), Vector2(br.position.x + 4, 56)]), Color.WHITE)
		UiTheme.text(c, Vector2(br.get_center().x, 60), t, 34, UiTheme.INK, name_font, 1, false)

func _crown(c: Control, at: Vector2) -> void:
	c.draw_colored_polygon(PackedVector2Array([at + Vector2(-20, 12), at + Vector2(-22, -14), at + Vector2(-9, -2),
		at + Vector2(0, -18), at + Vector2(9, -2), at + Vector2(22, -14), at + Vector2(20, 12)]), UiTheme.ACCENT)

func _paint_side(c: Control) -> void:
	var o: Dictionary = _room().get("opts", {})
	var mode := str(o.get("mode", "klasik"))
	var cap := UiTheme.font(false, true)
	UiTheme.slab(c, Rect2(0, 0, c.size.x, c.size.y), UiTheme.PANEL, 0.08)
	UiTheme.text(c, Vector2(34, 56), UiTheme.upper(str(RaceSetup.MODE_NAMES.get(mode, mode))), 46, UiTheme.ACCENT, UiTheme.font(true, true))
	var lines := [
		["PİST", "Açık İstanbul" if mode == "sehir" else str(TrackDefs.get_def(str(o.get("track", "bogaz"))).title)],
		["TUR", "Yok, serbest" if mode == "sehir" else ("Eleme sonuna kadar" if mode == "eleme" else str(o.get("laps", 2)))],
		["HAVA", "%s, %s" % [RaceSetup.WEATHER_NAMES.get(o.get("weather", "acik"), ""), str(RaceSetup.TOD_NAMES.get(o.get("tod", "aksam"), ""))]],
		["DEVİRME", "Açık" if o.get("knock", true) else "Kapalı"],
	]
	for i in lines.size():
		var y := 94.0 + i * 31.0
		UiTheme.text(c, Vector2(28 - i * 2, y), lines[i][0], 24, UiTheme.MUTED, cap)
		UiTheme.text(c, Vector2(c.size.x - 36, y), lines[i][1], 28, UiTheme.TEXT, cap, 2)

func _paint_status(c: Control) -> void:
	if toast.modulate.a > 0.0:
		return
	var t := ""
	var col := UiTheme.MUTED
	if _state() == "reconnecting":
		t = "Bağlantı koptu, yeniden bağlanılıyor…"
		col = UiTheme.DANGER.lightened(0.25)
	elif _is_host():
		t = start_blocker()
		if t == "":
			t = "Herkes hazır."
			col = UiTheme.GOOD
	elif _me().get("ready", false):
		t = "Kurucunun başlatması bekleniyor."
	else:
		t = "Hazır olunca HAZIRIM'a dokun."
	UiTheme.text(c, Vector2(20, 74), t, 30, col, UiTheme.font(false, true))

func _build_options() -> void:
	_options = ColorRect.new()
	_options.color = Color(0.008, 0.012, 0.03, 0.93)
	_options.visible = false
	_body.add_child(_options)
	_options.anchor_right = 1.0
	_options.anchor_bottom = 1.0
	_options.offset_left = -600
	_options.offset_top = -500
	_options.offset_right = 600
	_options.offset_bottom = 500
	var sheet := Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add(sheet, 600, 500, 1420, 700, _options)
	sheet.draw.connect(func() -> void:
		UiTheme.slab(sheet, Rect2(0, 0, 1420, 700), Color(0.045, 0.058, 0.1, 0.98), 0.04, UiTheme.LINE)
		UiTheme.slab(sheet, Rect2(56, 28, 14, 58), UiTheme.ACCENT)
		UiTheme.text(sheet, Vector2(92, 80), "YARIŞ AYARLARI", 54, UiTheme.TEXT, UiTheme.font(true, true))
		if not _is_host():
			UiTheme.text(sheet, Vector2(520, 76), "Sadece kurucu değiştirebilir", 28, UiTheme.MUTED, UiTheme.font(false, true)))
	_button("TAMAM", func() -> void: _options.visible = false, "Primary", 1150, 20, 220, 76, 40, sheet)
	_form = RaceSetup.Form.new(true, 1180.0)
	_form.changed.connect(_send_opt)
	var y := 128.0
	# the map row appears once the network code carries the track through
	if NetConfig.clean_opts({"track": "halic"}).get("track", "") == "halic":
		_track_btn = _button("", open_picker, "Ghost", 280, y - 8, 1020, 68, 34, sheet)
		y += 68.0
	_add(_form, 120, y, 1180, 540, sheet)

func open_options() -> void:
	_refresh_lobby()
	_options.visible = true
	_options.get_child(0).queue_redraw()

func open_picker() -> void:
	if picker or not _is_host():
		return
	picker = MapPicker.make(str(_room().get("opts", {}).get("track", "bogaz")))
	add_child(picker)
	picker.picked.connect(func(id: String) -> void:
		_send_opt("track", id)
		close_picker())
	picker.closed.connect(close_picker)

func close_picker() -> void:
	if picker:
		picker.queue_free()
		picker = null

func _send_opt(key: String, value: Variant) -> void:
	var o: Dictionary = _room().get("opts", {}).duplicate()
	o[key] = value
	net.set_opts(o)
