class_name NetLink
extends RefCounted
## A two-way message pipe between a player and the room host. Text and binary messages.
enum {CONNECTING, OPEN, CLOSED}
func state() -> int: return CLOSED
func poll(_dt: float) -> void: pass
func send(_v: Variant) -> void: pass
func receive() -> Array: return []      # messages since the last call
func close() -> void: pass


## Direct WebSocket: Wi-Fi rooms and a dedicated server.
class Ws extends NetLink:
	var ws := WebSocketPeer.new()
	var _ok := false
	func _init(url: String) -> void:
		ws.inbound_buffer_size = 131072
		ws.max_queued_packets = 1024
		_ok = ws.connect_to_url(url) == OK
	func state() -> int:
		if not _ok:
			return CLOSED
		match ws.get_ready_state():
			WebSocketPeer.STATE_OPEN: return OPEN
			WebSocketPeer.STATE_CONNECTING: return CONNECTING
		return CLOSED
	func poll(_dt: float) -> void:
		if _ok:
			ws.poll()
	func send(v: Variant) -> void:
		if state() != OPEN:
			return
		if v is String:
			ws.send_text(v)
		else:
			ws.send(v)
	func receive() -> Array:
		var a := []
		while ws.get_available_packet_count() > 0:
			var b := ws.get_packet()
			a.append(b.get_string_from_utf8() if ws.was_string_packet() else b)
		return a
	func close() -> void:
		if _ok:
			ws.close()
			ws.poll()
