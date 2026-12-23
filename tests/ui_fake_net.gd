extends RefCounted
## Stand-in for NetClient with the same surface, recording what the UI asks for.

signal state_changed(state: String)
signal room_changed()
signal failed(message: String)
signal chat(slot: int, text_id: int)

const ALPHABET := "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"

var state := "idle"
var room := {}
var internet := true
var resumable := false
var calls: Array = []

func has_internet() -> bool:
	return internet

func create(lan: bool) -> void:
	calls.append(["create", lan])
	_go("connecting")

func join(code: String) -> void:
	calls.append(["join", code])
	_go("connecting")

func leave() -> void:
	calls.append(["leave"])
	room = {}
	_go("idle")

func set_ready(on: bool) -> void:
	calls.append(["ready", on])
	for p in room.players:
		if p.slot == room.you:
			p.ready = on
	room_changed.emit()

func set_opts(d: Dictionary) -> void:
	calls.append(["opts", d.duplicate()])
	room.opts = d.duplicate()
	room_changed.emit()

func start() -> void:
	calls.append(["start"])
	_go("racing")

func send_chat(id: int) -> void:
	calls.append(["chat", id])

func can_resume() -> bool:
	return resumable

func resume() -> void:
	calls.append(["resume"])
	_go("connecting")

func _go(s: String) -> void:
	state = s
	state_changed.emit(s)

# ---- test drivers

func opened(lan := false, host := 0, you := 0) -> void:
	room = {"code": "K7M2QXD" if lan else "K7M2Q", "lan": lan, "host": host, "you": you,
		"players": [], "opts": {"mode": "klasik", "laps": 2, "rivals": 3, "level": 1, "weather": "acik", "tod": "aksam", "knock": true, "fill": false}}
	add(you, Game.settings.player, 0)
	_go("lobby")
	room_changed.emit()

func add(slot: int, name: String, paint: int, ready := false, ping := 45) -> void:
	room.players.append({"slot": slot, "name": name, "paint": paint, "ready": ready, "ping": ping, "connected": true, "bot": false})
	room_changed.emit()

func fail(msg: String) -> void:
	_go("idle")
	failed.emit(msg)
