class_name NetClient
extends Node
## Connection, lobby state and reconnecting. The race itself reads snapshots through `snapshot`.

signal state_changed(state: String)
signal room_changed
signal failed(message: String)
signal chat(slot: int, text_id: int)
signal race_starting(msg: Dictionary)
signal snapshot(data: PackedByteArray)
signal race_result(rows: Array)
signal poses(list: Array)          # open city: where the others are
signal left_city(slot: int)

const ALPHABET := NetConfig.ALPHABET
const SAVE := "user://session.json"

var state := "idle"
var room := {}
var rtt := 0
var in_race := false:          # set by main while a Race node exists
	set(v):
		in_race = v
		if not v and state == "racing" and room.get("phase", "") == "lobby":
			_set_state("lobby")
var server: GameServer          # only on the phone that hosts a Wi-Fi room

# test hooks: artificial one-way delay in ms and jitter
var fake_delay := 0.0
var fake_jitter := 0.0

var relayed := false           # our own messages travel through Firebase
var last_snap := 0.0           # seconds since the last snapshot
var _link: NetLink
var _url := ""
var _first: Dictionary = {}
var _opened := false
var _token := ""
var _code := ""
var _you := 0
var _t := 0.0
var _wait := 0.0
var _retry := 0.0
var _retry_left := 0.0
var _ping_t := 0.0
var _in_q: Array = []
var _out_q: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func has_internet() -> bool:
	return NetConfig.url() != "" or NetConfig.firebase_db() != ""

func _set_state(s: String) -> void:
	if s != state:
		state = s
		state_changed.emit(s)

func _me() -> Dictionary:
	return {"name": NetConfig.clean_name(Game.settings.player), "paint": Game.paint, "look": Game.my_look(), "skill": Game.ability}

func create(lan: bool) -> void:
	leave()
	var m := _me()
	m["t"] = "create"
	m["o"] = Game.race_opts
	if lan:
		if NetConfig.local_ip() == "":
			failed.emit("Wi-Fi bağlantısı bulunamadı. Wi-Fi'ya bağlanın ya da telefonunuzun internet paylaşımını (hotspot) açın.")
			return
		server = GameServer.new()
		server.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(server)
		if server.listen(NetConfig.LAN_PORT, true) != OK:
			server.queue_free()
			server = null
			failed.emit("Oda açılamadı. Uygulamayı kapatıp yeniden deneyin.")
			return
		_connect("ws://127.0.0.1:%d" % NetConfig.LAN_PORT, m)
	elif NetConfig.firebase_db() != "":
		_host_relay(m)
	else:
		_connect(NetConfig.url(), m)

## Internet room without a server of our own: this phone runs the race, Firebase carries the messages.
func _host_relay(m: Dictionary) -> void:
	server = GameServer.new()
	server.process_mode = Node.PROCESS_MODE_ALWAYS
	server.relay = RelayHost.new()
	add_child(server)
	var port := NetConfig.RELAY_PORT
	while server.listen(port, false, "127.0.0.1") != OK:
		port += 1
		if port > NetConfig.RELAY_PORT + 8:
			_drop("Oda açılamadı. Uygulamayı kapatıp yeniden deneyin.")
			return
	_set_state("connecting")
	var s := server
	s.relay.opened.connect(func() -> void:
		if server == s:
			_connect("ws://127.0.0.1:%d" % port, m))
	s.relay.failed.connect(func(t: String) -> void:
		if server == s:
			_drop.call_deferred(t))
	s.relay.start(s)

func join(code: String) -> void:
	leave()
	code = code.to_upper().strip_edges()
	var m := _me()
	m["t"] = "join"
	m["code"] = code
	if code.length() == 7:
		var ip := NetConfig.code_to_ip(code)
		if ip == "":
			failed.emit("Kod hatalı. Harfleri kontrol edip yeniden yazın.")
			return
		_connect("ws://%s:%d" % [ip, NetConfig.LAN_PORT], m)
	elif code.length() == 5 and has_internet():
		_connect("fb:" + code if NetConfig.firebase_db() != "" else NetConfig.url(), m)
	else:
		failed.emit("Kod hatalı. Harfleri kontrol edip yeniden yazın.")

func _connect(url: String, first: Dictionary) -> void:
	_url = url
	_first = first
	_opened = false
	_wait = 0.0
	_in_q.clear()
	_out_q.clear()
	relayed = url.begins_with("fb:")
	_link = RelayLink.new(self, url.substr(3)) if relayed else NetLink.Ws.new(url)
	if state != "reconnecting":
		_set_state("connecting")

func leave() -> void:
	if _link != null:
		_link.send("{\"t\":\"leave\"}")
		_link.poll(0.0)
		_link.close()
	_link = null
	_in_q.clear()
	_out_q.clear()
	if server != null:
		server.stop()
		server.queue_free()
		server = null
	_token = ""
	room = {}
	DirAccess.remove_absolute(SAVE)
	_set_state("idle")

func set_ready(on: bool) -> void:
	send({"t": "ready", "on": on})

func set_opts(d: Dictionary) -> void:
	send({"t": "opts", "o": d})

func update_me() -> void:
	var m := _me()
	m["t"] = "me"
	send(m)

func start() -> void:
	send({"t": "start"})

func send_chat(id: int) -> void:
	send({"t": "chat", "id": id})

func can_resume() -> bool:
	if not FileAccess.file_exists(SAVE):
		return false
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return d is Dictionary and Time.get_unix_time_from_system() - float(d.get("at", 0)) < NetConfig.RESUME_SECONDS

func resume() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if not d is Dictionary:
		return
	_token = d.token
	_code = d.code
	_url = d.url
	_connect(_url, {"t": "resume", "code": _code, "token": _token})

func _save_session() -> void:
	if server != null or _token == "":
		return      # the hosting phone cannot rejoin a room that ended with it
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"url": _url, "code": _code, "token": _token, "at": Time.get_unix_time_from_system()}))

func send(d: Dictionary) -> void:
	_queue(JSON.stringify(d))

func send_input(b: PackedByteArray) -> void:
	_queue(b)

func _queue(v: Variant) -> void:
	if fake_delay > 0.0:
		_out_q.append([_t + (fake_delay + randf() * fake_jitter) / 1000.0, v])
	else:
		_send_now(v)

func _send_now(v: Variant) -> void:
	if _link != null:
		_link.send(v)

## Called every physics tick, before the race.
func _physics_process(dt: float) -> void:
	_t += dt
	if state == "reconnecting":
		_retry_left -= dt
		_retry -= dt
		if _retry_left <= 0.0:
			_drop("Bağlantı geri gelmedi.")
			return
		if _link == null and _retry <= 0.0:
			_retry = 1.5
			_connect(_url, {"t": "resume", "code": _code, "token": _token})
	if _link == null:
		return
	last_snap += dt
	_link.poll(dt)
	var st := _link.state()
	if st == NetLink.OPEN:
		if not _opened:
			_opened = true
			_send_now(JSON.stringify({"t": "hello", "v": NetConfig.PROTOCOL}))
			_send_now(JSON.stringify(_first))
		_ping_t -= dt
		if _ping_t <= 0.0:
			_ping_t = 3.0 if relayed else 1.0
			send({"t": "p", "c": Time.get_ticks_msec(), "r": rtt})
			if state == "racing" or state == "lobby":
				_save_session()
		while not _out_q.is_empty() and _out_q[0][0] <= _t:
			_send_now(_out_q.pop_front()[1])
		for v: Variant in _link.receive():
			if fake_delay > 0.0:
				_in_q.append([_t + (fake_delay + randf() * fake_jitter) / 1000.0, v])
			else:
				_receive(v)
			if _link == null:
				return
		while not _in_q.is_empty() and _in_q[0][0] <= _t:
			_receive(_in_q.pop_front()[1])
	elif st == NetLink.CONNECTING:
		_wait += dt
		if _wait > (14.0 if relayed else 6.0):
			_closed()
	elif st == NetLink.CLOSED:
		_closed()

func _closed() -> void:
	var why := ""
	if _link != null:
		why = _link.get("reason") if relayed else ""
		_link.close()
	_link = null
	if why == "gone":
		_drop("Oda kapanmış." if _token != "" else "Bu kodla açık bir oda bulunamadı.")
		return
	if state == "reconnecting":
		return
	if _token != "" and server == null and state in ["lobby", "racing"]:
		_retry = 0.3
		_retry_left = NetConfig.RESUME_SECONDS - 5.0
		_set_state("reconnecting")
		return
	var lan := _url.begins_with("ws://")
	_drop("Odaya ulaşılamadı. İki telefon da aynı Wi-Fi'da mı? Oda hâlâ açık mı?" if lan else "Sunucuya bağlanılamadı. İnternetinizi kontrol edin.")

func _drop(m: String) -> void:
	leave()
	failed.emit(m)

func _receive(v: Variant) -> void:
	if v is PackedByteArray:
		if v.size() > 5 and v[0] == 3:
			# relayed snapshots carry the timing byte of all four slots
			v = PackedByteArray([1, v[1 + _you]]) + v.slice(5)
		if v.size() > 2 and v[0] == 1:
			last_snap = 0.0
			snapshot.emit(v)
		return
	var d: Variant = JSON.parse_string(v)
	if not d is Dictionary:
		return
	match str(d.get("t", "")):
		"p":
			var r := Time.get_ticks_msec() - int(d.c)
			rtt = r if rtt == 0 else int(lerpf(rtt, r, 0.3))
		"in":
			_token = d.token
			_code = d.code
			_you = int(d.you)
		"room":
			room = d
			room["you"] = _you
			room["host"] = int(d.host)
			for p: Dictionary in room.players:
				for k in ["slot", "paint", "ping"]:
					p[k] = int(p[k])
			room["opts"] = NetConfig.clean_opts(d.opts)
			if d.lan:
				room["code"] = NetConfig.ip_to_code(NetConfig.local_ip()) if server != null else NetConfig.ip_to_code(_url.trim_prefix("ws://").split(":")[0])
			if not in_race and d.phase == "lobby":
				_set_state("lobby")
			elif state in ["connecting", "reconnecting"]:
				_set_state("racing" if in_race else "lobby")
			room_changed.emit()
		"start":
			_set_state("racing")
			race_starting.emit(d)
		"result":
			race_result.emit(d.rows)
		"poses":
			if d.get("l") is Array:
				poses.emit(d.l)
		"gone_roam":
			left_city.emit(int(d.get("s", -1)))
		"chat":
			chat.emit(int(d.slot), int(d.id))
		"err":
			failed.emit(str(d.m))
			if _token == "":
				leave()
		"gone":
			_drop("Oda kapanmış.")
		"closed":
			_drop("Oda sahibi odayı kapattı.")
