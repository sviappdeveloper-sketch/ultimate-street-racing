extends Node
## Headless: a room in "sehir" mode. Two players start, each sees where the other is, and the
## room goes back to the lobby once both have left the city.
var srv: GameServer
var a: NetClient
var b: NetClient
var got := {}
var bad := 0
func check(ok: bool, w: String) -> void:
	print(("ok   " if ok else "FAIL ") + w)
	if not ok: bad += 1
func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func mk() -> NetClient:
	var n := NetClient.new()
	add_child(n)
	n.poses.connect(func(l: Array) -> void: got[n] = l)
	return n
func _ready() -> void:
	srv = GameServer.new(); add_child(srv)
	check(srv.listen(18081, false) == OK, "server listens")
	a = mk()
	a._connect("ws://127.0.0.1:18081", {"t": "create", "name": "Ali", "paint": 0, "o": {"mode": "sehir", "fill": false}})
	await frames(60)
	check(a.room.get("opts", {}).get("mode", "") == "sehir", "room in city mode")
	b = mk()
	b._connect("ws://127.0.0.1:18081", {"t": "join", "code": a.room.code, "name": "Veli", "paint": 2})
	await frames(60)
	var starts := []
	a.race_starting.connect(func(m: Dictionary) -> void: starts.append(m))
	b.race_starting.connect(func(m: Dictionary) -> void: starts.append(m))
	b.send({"t": "ready", "on": true})
	await frames(20)
	a.send({"t": "start"})
	await frames(60)
	check(starts.size() == 2 and starts[0].grid.size() == 2, "both start driving, no bots")
	var room: Room = srv.rooms.values()[0]
	check(room.phase == "roaming", "room is roaming")
	for k in 30:
		a.send({"t": "pose", "q": [10.0 + k, 0.0, 20.0, 0.5, 12.0, 0.0, 0]})
		b.send({"t": "pose", "q": [-5.0, 0.0, -7.0 - k, 1.5, 0.0, -9.0, 2]})
		await frames(6)
	check(got.has(a) and got.has(b), "both get positions")
	var seen_b := false
	for it in got.get(a, []):
		if int(it.s) != a.room.you and float(it.q[0]) == -5.0:
			seen_b = true
	check(seen_b, "Ali sees Veli's car")
	b.send({"t": "pose", "q": [NAN, 0, 0, 0, 0, 0, 0]})
	await frames(10)
	check(room.by_slot(b.room.you).pose[0] == -5.0, "a bad position is ignored")
	a.send({"t": "back"})
	await frames(20)
	check(room.phase == "roaming", "still roaming while Veli drives")
	b.send({"t": "back"})
	await frames(30)
	check(room.phase == "lobby", "back in the lobby when nobody drives")
	print("NETCITY %s" % ("PASS" if bad == 0 else "FAIL"))
	get_tree().quit(0 if bad == 0 else 1)
