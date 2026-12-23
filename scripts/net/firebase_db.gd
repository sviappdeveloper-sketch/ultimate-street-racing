class_name FirebaseDb
extends RefCounted
## Minimal Firebase Realtime Database client over one WebSocket (the protocol of the official SDKs):
## anonymous sign-in, put, merge, listen, onDisconnect.

signal event(path: String, data: Variant, merge: bool)
signal ready_changed(on: bool)
signal acked(action: String, path: String)
signal denied(action: String, path: String, why: String)

var uid := ""
var online := false
var failed := ""             # fatal error text

static var _shared_token := ""
static var _shared_uid := ""
static var _token_until := 0.0
const ID_FILE := "user://net_id"      # refresh token, so that one phone stays one anonymous user

var _http: HTTPRequest
var _ws: WebSocketPeer
var _host := ""              # e.g. usr-xxx-default-rtdb.europe-west1.firebasedatabase.app
var _ns := ""
var _key := ""
var _insecure := false
var _req := 0
var _pending := {}
var _listens: Array[String] = []
var _parts := 0
var _buf := ""
var _alive := 0.0
var _wait := 0.0
var _greeted := false

func open(owner: Node, db_url: String, api_key: String) -> void:
	_key = api_key
	_insecure = db_url.begins_with("http://")
	_host = db_url.trim_prefix("https://").trim_prefix("http://").trim_suffix("/")
	_ns = _host.split(".")[0].split(":")[0]
	if _insecure:                       # local test server, no sign-in
		if uid == "":
			uid = "test%d" % (randi() % 1000000)
		_dial()
		return
	if _shared_token != "" and Time.get_unix_time_from_system() < _token_until:
		uid = _shared_uid
		_dial()
		return
	_http = HTTPRequest.new()
	_http.timeout = 10.0
	owner.add_child(_http)
	_http.request_completed.connect(_on_auth)
	var refresh := FileAccess.get_file_as_string(ID_FILE) if FileAccess.file_exists(ID_FILE) else ""
	if refresh != "":
		_http.request("https://securetoken.googleapis.com/v1/token?key=" + _key, ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, "grant_type=refresh_token&refresh_token=" + refresh.uri_encode())
	else:
		_sign_up()

func _sign_up() -> void:
	_http.request("https://identitytoolkit.googleapis.com/v1/accounts:signUp?key=" + _key, ["Content-Type: application/json"], HTTPClient.METHOD_POST, "{\"returnSecureToken\":true}")

func _on_auth(_r: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	var d: Variant = JSON.parse_string(body.get_string_from_utf8())
	var ok := code == 200 and d is Dictionary
	if not ok and code >= 400 and code < 500 and FileAccess.file_exists(ID_FILE):
		DirAccess.remove_absolute(ID_FILE)      # the stored identity is no longer valid
		_sign_up()
		return
	_http.queue_free()
	_http = null
	if not ok:
		failed = "Sunucuya giriş yapılamadı. İnternetinizi kontrol edin."
		return
	_shared_token = d.get("idToken", d.get("id_token", ""))
	_shared_uid = d.get("localId", d.get("user_id", ""))
	_token_until = Time.get_unix_time_from_system() + float(d.get("expiresIn", d.get("expires_in", "3600"))) - 300.0
	var f := FileAccess.open(ID_FILE, FileAccess.WRITE)
	if f:
		f.store_string(d.get("refreshToken", d.get("refresh_token", "")))
	uid = _shared_uid
	_dial()

func _dial() -> void:
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 262144
	_ws.outbound_buffer_size = 131072
	_ws.max_queued_packets = 2048
	_greeted = false
	_wait = 0.0
	if _ws.connect_to_url("%s://%s/.ws?v=5&ns=%s" % ["ws" if _insecure else "wss", _host, _ns]) != OK:
		_ws = null
		failed = "Sunucuya bağlanılamadı."

func close() -> void:
	if _ws != null:
		_ws.close()
		_ws.poll()
	_ws = null
	if _http != null:
		_http.queue_free()
		_http = null
	_set_online(false)

func _set_online(on: bool) -> void:
	if on != online:
		online = on
		ready_changed.emit(on)

## Splits an event into (path, leaf value) pairs, "n" before everything else, keys in order.
static func leaves(path: String, v: Variant) -> Array:
	if not v is Dictionary:
		return [[path, v]]
	var keys: Array = v.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return (a if a != "n" else "") < (b if b != "n" else ""))
	var out := []
	for k in keys:
		out.append_array(leaves(path + "/" + str(k), v[k]))
	return out

func poll(dt: float) -> void:
	if _ws == null:
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED:
		_ws = null
		failed = "Bağlantı koptu."
		_set_online(false)
		return
	if not online:
		_wait += dt
		if _wait > 9.0:
			failed = "Sunucu yanıt vermedi."
			close()
			return
	_alive += dt
	if _alive > 40.0 and st == WebSocketPeer.STATE_OPEN:
		_alive = 0.0
		_ws.send_text("0")
	while _ws != null and _ws.get_available_packet_count() > 0:
		_frame(_ws.get_packet().get_string_from_utf8())

func _frame(s: String) -> void:
	# long messages arrive as a number of parts, then the parts
	if _parts > 0:
		_buf += s
		_parts -= 1
		if _parts > 0:
			return
		s = _buf
		_buf = ""
	elif s.length() <= 6 and s.is_valid_int():
		_parts = int(s)
		_buf = ""
		return
	var d: Variant = JSON.parse_string(s)
	if not d is Dictionary or not d.get("d") is Dictionary:
		return
	var m: Dictionary = d.d
	if d.t == "c":
		match m.get("t"):
			"h":
				if not _greeted:
					_greeted = true
					_hello()
			"r":
				_host = str(m.d)            # server asks us to use another host
				_ws.close()
				_dial()
			"s", "e":
				failed = "Sunucu bağlantıyı kapattı."
		return
	if m.has("r"):
		var act: Array = _pending.get(int(m.r), [])
		_pending.erase(int(m.r))
		var b: Dictionary = m.b if m.get("b") is Dictionary else {}
		var ok: bool = b.get("s") == "ok"
		if act.size() > 0:
			if act[0] == "auth":
				if ok:
					_set_online(true)
				else:
					_shared_token = ""
					failed = "Sunucuya giriş yapılamadı."
			elif not ok:
				denied.emit(act[0], act[1], str(b.get("s")))
			else:
				acked.emit(act[0], act[1])
		return
	if m.get("a") in ["d", "m"] and m.get("b") is Dictionary:
		event.emit(str(m.b.p).trim_prefix("/"), m.b.get("d"), m.a == "m")
	elif m.get("a") == "ac":
		_shared_token = ""                      # sign-in expired after an hour: reconnect with a fresh one
		failed = "Oturum yenileniyor."
	elif m.get("a") == "c":
		denied.emit("listen", str(m.b.get("p", "")), "revoked")

func _hello() -> void:
	_request("auth", {"cred": uid if _insecure else _shared_token}, "")

func _request(a: String, b: Dictionary, path: String) -> void:
	if _ws == null or _ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return
	_req += 1
	_pending[_req] = [a, path]
	_alive = 0.0
	_ws.send_text(JSON.stringify({"t": "d", "d": {"r": _req, "a": a, "b": b}}))

func put(path: String, data: Variant) -> void:
	_request("p", {"p": "/" + path, "d": data}, path)

func listen(path: String) -> void:
	_listens.append(path)
	_request("q", {"p": "/" + path, "h": ""}, path)

func on_disconnect_put(path: String, data: Variant) -> void:
	_request("o", {"p": "/" + path, "d": data}, path)

func on_disconnect_cancel(path: String) -> void:
	_request("oc", {"p": "/" + path, "d": null}, path)

func backlog() -> int:
	return _ws.get_current_outbound_buffered_amount() if _ws != null else 0
