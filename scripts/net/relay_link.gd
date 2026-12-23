class_name RelayLink
extends NetLink
## Guest side of an internet room that runs on the host's phone (see relay_host.gd).

var reason := ""             # "gone" when the room does not exist
var _db: FirebaseDb
var _code := ""
var _session := 0
var _state := CONNECTING
var _sent := 0
var _seen := 0
var _down_ok := false
var _in: Array = []
var _host_off := 0.0
var _host_on := true
var _t := 0.0

func _init(owner: Node, code: String) -> void:
	_code = code
	_session = (randi() & 0x3fffffff) + 1
	_db = FirebaseDb.new()
	_db.ready_changed.connect(_on_ready)
	_db.event.connect(_on_event)
	_db.denied.connect(func(_a: String, _p: String, _w: String) -> void:
		if _state == CONNECTING:
			reason = "gone"
			_state = CLOSED)
	_db.open(owner, NetConfig.firebase_db(), NetConfig.FIREBASE_KEY)

func _path(p: String) -> String:
	return "rooms/" + _code + p

func _on_ready(on: bool) -> void:
	if on:
		_db.listen(_path("/meta"))
	else:
		_state = CLOSED

func _enter() -> void:
	var up := _path("/up/" + _db.uid)
	_db.put(up, {"n": _session, "on": true})
	_db.on_disconnect_put(up + "/on", false)
	_db.listen(_path("/down/" + _db.uid))
	_db.listen(_path("/s"))
	_state = OPEN

func _on_event(path: String, data: Variant, _merge: bool) -> void:
	if path == _path("/s"):
		if data is String and _down_ok:
			_in.append(Marshalls.base64_to_raw(data))
		return
	if path.begins_with(_path("/meta")):
		if path == _path("/meta"):
			if data == null:
				reason = "gone"
				_state = CLOSED
				return
			_host_on = bool(data.get("on", true)) if data is Dictionary else _host_on
			if _state == CONNECTING:
				_enter()
		elif path == _path("/meta/on"):
			_host_on = bool(data)
		return
	var base := _path("/down/" + _db.uid)
	if not path.begins_with(base) or data == null:
		return
	for l: Array in FirebaseDb.leaves(path, data):
		var seg: PackedStringArray = str(l[0]).trim_prefix(base).trim_prefix("/").split("/")
		if seg[0] == "n":
			_down_ok = int(l[1]) == _session      # older messages belong to a previous connection
		elif seg[0] == "m" and seg.size() > 1 and _down_ok and l[1] is String:
			var k := int(seg[1])
			if k > _seen:
				_seen = k
				_in.append(l[1])

func state() -> int:
	return _state

func poll(dt: float) -> void:
	if _db == null:
		return
	_db.poll(dt)
	if _db.failed != "":
		_state = CLOSED
	_host_off = 0.0 if _host_on else _host_off + dt
	if _host_off > 20.0:
		_state = CLOSED

func send(v: Variant) -> void:
	if _state != OPEN:
		return
	var up := _path("/up/" + _db.uid)
	if v is String:
		_sent += 1
		_db.put("%s/m/%06d" % [up, _sent], v)
	elif _db.backlog() < 6000:
		_db.put(up + "/i", Marshalls.raw_to_base64(v))

func receive() -> Array:
	var a := _in
	_in = []
	return a

func close() -> void:
	if _db != null:
		if _db.online and _state == OPEN:
			_db.put(_path("/up/" + _db.uid + "/on"), false)
			_db.poll(0.0)
		_db.close()
	_db = null
	_state = CLOSED
