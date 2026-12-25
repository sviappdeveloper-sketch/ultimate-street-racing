class_name GameServer
extends Node
## WebSocket game server. Runs headless in the cloud or inside the host's phone for Wi-Fi rooms.

class Client:
	var room: Room
	var player: Room.Player
	var hello := false
	var born := 0.0
	var budget := 0.0
	var relay := false        # reached through Firebase: snapshots go out once for everybody
	func send_text(_s: String) -> void: pass
	func send_bytes(_b: PackedByteArray) -> void: pass
	func kick() -> void: pass
	func send(d: Dictionary) -> void:
		send_text(JSON.stringify(d))

class WsClient extends Client:
	var ws := WebSocketPeer.new()
	func send_text(s: String) -> void:
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			ws.send_text(s)
	func send_bytes(b: PackedByteArray) -> void:
		# a stalled phone must not fill the buffers: skip snapshots until it catches up
		if ws.get_ready_state() == WebSocketPeer.STATE_OPEN and ws.get_current_outbound_buffered_amount() < 24000:
			ws.send(b)
	func kick() -> void:
		ws.close()

const MAX_CLIENTS := 400
const MAX_ROOMS := 100

var lan := false
var port := 0
var rooms := {}
var clients: Array[WsClient] = []
var relay: RelayHost        # set on a phone that hosts an internet room
var _tcp := TCPServer.new()
var _tracks := {}
var _t := 0.0
var _log_t := 0.0
var _busy_us := 0

func listen(p: int, is_lan: bool, address := "*") -> Error:
	lan = is_lan
	port = p
	return _tcp.listen(p, address)

func track(id: String) -> TrackData:
	if not _tracks.has(id):
		_tracks[id] = TrackData.create(TrackDefs.get_def(id))
	return _tracks[id]

func stop() -> void:
	for r: Room in rooms.values():
		r.broadcast({"t": "closed"})
	if relay != null:
		relay.stop()
	for c in clients:
		c.ws.poll()
		c.ws.close()
	clients.clear()
	rooms.clear()
	_tcp.stop()

func _physics_process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_t += dt
	if relay != null:
		relay.poll(dt)
	while _tcp.is_connection_available():
		var s := _tcp.take_connection()
		s.set_no_delay(true)
		if clients.size() >= MAX_CLIENTS:
			s.disconnect_from_host()
			continue
		var c := WsClient.new()
		c.ws.inbound_buffer_size = 16384
		c.ws.outbound_buffer_size = 65536
		c.ws.max_queued_packets = 512
		c.born = _t
		if c.ws.accept_stream(s) == OK:
			clients.append(c)
	for c in clients.duplicate():
		_poll(c, dt)
	for code in rooms.keys():
		var r: Room = rooms[code]
		r.tick(dt)
		if r.humans_connected() == 0:
			if r.empty_since < 0.0:
				r.empty_since = _t
			elif _t - r.empty_since > NetConfig.RESUME_SECONDS:
				rooms.erase(code)
		else:
			r.empty_since = -1.0
	_busy_us += Time.get_ticks_usec() - t0
	_log_t += dt
	if _log_t > 60.0:
		if not lan and not rooms.is_empty():
			print("rooms=%d clients=%d load=%.1f%%" % [rooms.size(), clients.size(), _busy_us / (_log_t * 1e4)])
		_log_t = 0.0
		_busy_us = 0

func _poll(c: WsClient, dt: float) -> void:
	c.ws.poll()
	c.budget = minf(c.budget + 150.0 * dt, 200.0)
	# read first: a goodbye may arrive together with the close
	while c.ws.get_available_packet_count() > 0:
		var b := c.ws.get_packet()
		c.budget -= 1.0
		if c.budget < 0.0 or b.size() > 1024:
			if c.budget < -100.0:
				c.ws.close(1008, "rate")
				return
			continue
		handle(c, b.get_string_from_utf8() if c.ws.was_string_packet() else b)
	var st := c.ws.get_ready_state()
	if st == WebSocketPeer.STATE_CLOSED or (not c.hello and _t - c.born > 10.0):
		clients.erase(c)
		if st != WebSocketPeer.STATE_CLOSED:
			c.ws.close()
		if c.player != null and c.player.peer == c:
			c.room.lost(c.player)

## One message from any kind of client.
func handle(c: Client, v: Variant) -> void:
	if v is String:
		var j := JSON.new()
		if j.parse(v) == OK and j.data is Dictionary:
			_on_msg(c, j.data)
	elif c.player != null and v.size() > 0 and v[0] == 2:
		c.room.on_input(c.player, v)

func client_gone(c: Client) -> void:
	if c.player != null and c.player.peer == c:
		c.room.lost(c.player)
		c.player = null

func _err(c: Client, m: String) -> void:
	c.send({"t": "err", "m": m})

func _on_msg(c: Client, d: Dictionary) -> void:
	var t: String = str(d.get("t", ""))
	if not c.hello:
		if t != "hello" or int(d.get("v", 0)) != NetConfig.PROTOCOL:
			_err(c, "Oyun sürümünüz farklı. Lütfen herkes aynı sürümü kursun.")
			return
		c.hello = true
		return
	if t == "p":
		c.send({"t": "p", "c": d.get("c", 0)})
		if c.player != null:
			c.player.ping = clampi(int(d.get("r", 0)), 0, 9999)
		return
	if c.player == null:
		match t:
			"create":
				_create(c, d)
			"join":
				_join(c, d)
			"resume":
				_resume(c, d)
		return
	var r := c.room
	var p := c.player
	match t:
		"ready":
			p.ready = bool(d.get("on", false))
			r.broadcast_room()
		"opts":
			if p.slot == r.host and r.phase == "lobby" and d.get("o") is Dictionary:
				r.opts = NetConfig.clean_opts(d.o)
				r.broadcast_room()
		"me":
			if r.phase == "lobby":
				p.name = NetConfig.clean_name(d.get("name", p.name))
				p.paint = clampi(int(d.get("paint", p.paint)), 0, Game.PAINTS.size() - 1)
				_dress(p, d)
				r.broadcast_room()
		"start":
			if p.slot == r.host:
				var e := r.start(track(r.opts.track))
				if e != "":
					_err(c, e)
		"loaded":
			p.loaded = true
		"pose":
			r.on_pose(p, d)
		"back":
			r.back_from_city(p)
		"chat":
			r.broadcast({"t": "chat", "slot": p.slot, "id": clampi(int(d.get("id", 0)), 0, 7)})
		"leave":
			c.player = null
			c.room = null
			r.remove(p)

func _enter(c: Client, r: Room, p: Room.Player) -> void:
	c.room = r
	c.player = p
	c.send({"t": "in", "you": p.slot, "token": p.token, "code": r.code})
	r.broadcast_room()

func _create(c: Client, d: Dictionary) -> void:
	if rooms.size() >= (1 if lan or relay != null else MAX_ROOMS):
		_err(c, "Sunucu şu an dolu. Biraz sonra tekrar deneyin.")
		return
	var r := Room.new()
	r.lan = lan
	r.code = "LAN" if lan else (relay.code if relay != null else _new_code())
	r.server = self
	if d.get("o") is Dictionary:
		r.opts = NetConfig.clean_opts(d.o)
	rooms[r.code] = r
	var p := r.add(c, NetConfig.clean_name(d.get("name", "")), clampi(int(d.get("paint", 0)), 0, 9))
	_dress(p, d)
	_enter(c, r, p)

func _join(c: Client, d: Dictionary) -> void:
	var code := "LAN" if lan else str(d.get("code", "")).to_upper()
	if not rooms.has(code):
		_err(c, "Bu kodla açık bir oda bulunamadı.")
		return
	var r: Room = rooms[code]
	if r.phase != "lobby":
		_err(c, "Bu odada yarış sürüyor. Bitince tekrar deneyin.")
		return
	var p := r.add(c, NetConfig.clean_name(d.get("name", "")), clampi(int(d.get("paint", 0)), 0, 9))
	if p == null:
		_err(c, "Oda dolu (en fazla 4 oyuncu).")
		return
	_dress(p, d)
	_enter(c, r, p)

func _dress(p: Room.Player, d: Dictionary) -> void:
	p.look = NetConfig.clean_look(d.get("look"))
	p.skill = str(d.get("skill", "turbo")) if Game.ABILITIES.has(str(d.get("skill", ""))) else "turbo"

func _resume(c: Client, d: Dictionary) -> void:
	var code := "LAN" if lan else str(d.get("code", ""))
	var tok := str(d.get("token", ""))
	if rooms.has(code) and tok.length() == 32:
		var r: Room = rooms[code]
		for p in r.players:
			if p.token == tok and not p.left:
				if p.peer != null and p.peer != c:
					p.peer.player = null      # the old connection is dead or replaced
					p.peer.kick()
				p.peer = c
				p.inputs.clear()
				p.newest = -1
				p.last_input = 0x7f
				_enter(c, r, p)
				if r.phase != "lobby":
					var m := r.start_msg()
					m["resumed"] = true
					c.send(m)
				return
	c.send({"t": "gone"})

func _new_code() -> String:
	var s := NetConfig.new_code()
	while rooms.has(s):
		s = NetConfig.new_code()
	return s
