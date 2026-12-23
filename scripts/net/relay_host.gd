class_name RelayHost
extends RefCounted
## Host side of an internet room: turns the room's Firebase node into clients of the local GameServer.
##   rooms/CODE/meta  {host, at, on, v}
##   rooms/CODE/up/UID   {n: session, on, m: {k: text}, i: newest input}
##   rooms/CODE/down/UID {n: session, m: {k: text}}
##   rooms/CODE/s     newest snapshot

signal opened
signal failed(message: String)

class RelayClient extends GameServer.Client:
	var host: RelayHost
	var uid := ""
	var session := 0
	var seen := 0       # last message number received
	var sent := 0
	func send_text(s: String) -> void:
		sent += 1
		host.send_down(self, s)

var code := ""
var _server: GameServer
var _db: FirebaseDb
var _clients := {}
var _uid := ""
var _claimed := false
var _tries := 0
var _retry := 0.0
var _down_t := 0.0
var _outbox: Array = []
var _stopped := false

func start(s: GameServer) -> void:
	_server = s
	code = NetConfig.new_code()
	_dial()

func _dial() -> void:
	_db = FirebaseDb.new()
	_db.uid = _uid
	_db.ready_changed.connect(_on_ready)
	_db.event.connect(_on_event)
	_db.acked.connect(_on_ack)
	_db.denied.connect(_on_denied)
	_db.open(_server, NetConfig.firebase_db(), NetConfig.FIREBASE_KEY)

func _path(p := "") -> String:
	return "rooms/" + code + p

func _on_ready(on: bool) -> void:
	if not on or _stopped:
		return
	_down_t = 0.0
	_uid = _db.uid
	if not _claimed:
		_db.put(_path(), {"meta": {"host": _db.uid, "at": {".sv": "timestamp"}, "on": true, "v": NetConfig.PROTOCOL}})
	else:
		_listen()
		for m in _outbox:
			_db.put(m[0], m[1])
		_outbox.clear()

func _listen() -> void:
	_db.put(_path("/meta/on"), true)
	_db.on_disconnect_put(_path("/meta/on"), false)
	_db.listen(_path("/up"))

func _on_ack(a: String, p: String) -> void:
	if a == "p" and p == _path() and not _claimed and not _stopped:
		_claimed = true
		_listen()
		opened.emit()

func _on_denied(a: String, p: String, why: String) -> void:
	if a == "p" and p == _path() and not _claimed:
		_tries += 1
		if _tries > 4:
			failed.emit("Oda açılamadı (%s)." % why)
			return
		code = NetConfig.new_code()
		_on_ready(true)

func poll(dt: float) -> void:
	if _stopped:
		return
	if _db != null:
		_db.poll(dt)
		if _db.failed != "":
			var m := _db.failed
			_db.close()
			_db = null
			if not _claimed:
				failed.emit(m)
				return
	else:
		_down_t += dt
		_retry -= dt
		if _retry <= 0.0:
			_retry = 2.0
			_dial()

func _on_event(path: String, data: Variant, _merge: bool) -> void:
	var base := _path("/up")
	if not path.begins_with(base) or data == null:
		return
	for l: Array in FirebaseDb.leaves(path, data):
		var seg: PackedStringArray = str(l[0]).trim_prefix(base).trim_prefix("/").split("/")
		if seg.size() < 2 or l[1] == null:
			continue
		_leaf(seg, l[1])

func _leaf(seg: PackedStringArray, v: Variant) -> void:
	var uid := seg[0]
	var c: RelayClient = _clients.get(uid)
	match seg[1]:
		"n":
			if c != null and c.session == int(v):
				return
			if c != null:
				_server.client_gone(c)
			if _clients.size() >= 12 and c == null:
				return
			c = RelayClient.new()
			c.host = self
			c.uid = uid
			c.relay = true
			c.session = int(v)
			_clients[uid] = c
			_put(_path("/down/" + uid), {"n": c.session})
		"on":
			if c != null and v == false:
				_server.client_gone(c)
				_clients.erase(uid)
		"m":
			if c == null or seg.size() < 3:
				return
			var k := int(seg[2])
			_put(_path("/up/%s/m/%s" % [uid, seg[2]]), null)
			if k > c.seen and v is String:
				c.seen = k
				_server.handle(c, v)
		"i":
			if c != null and v is String:
				var b := Marshalls.base64_to_raw(v)
				if b.size() > 0:
					_server.handle(c, b)

func _put(p: String, v: Variant) -> void:
	if _db != null and _db.online:
		_db.put(p, v)
	elif _outbox.size() < 200:
		_outbox.append([p, v])

func send_down(c: RelayClient, s: String) -> void:
	if _clients.get(c.uid) != c:
		return
	_put(_path("/down/%s/m/%06d" % [c.uid, c.sent]), s)
	if c.sent > 20:
		_put(_path("/down/%s/m/%06d" % [c.uid, c.sent - 20]), null)

func send_snapshot(b: PackedByteArray) -> void:
	if _db != null and _db.online and _db.backlog() < 12000:
		_db.put(_path("/s"), Marshalls.raw_to_base64(b))

func stop() -> void:
	_stopped = true
	if _db != null:
		if _claimed and _db.online:
			_db.on_disconnect_cancel(_path("/meta/on"))
			_db.put(_path(), null)
			_db.poll(0.0)
		_db.close()
	_db = null
