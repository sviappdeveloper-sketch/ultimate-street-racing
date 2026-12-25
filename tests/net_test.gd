extends Node
## Headless: one server and 4 clients in one process, with artificial delay. Args after --: delay jitter
var srv: GameServer
var nets: Array[NetClient] = []
var preds := {}
var bots := {}
var results := {}
var starts := {}
var fails: Array = []
var bad := 0
var code := ""
func check(ok: bool, w: String) -> void:
	print(("ok   " if ok else "FAIL ") + w)
	if not ok: bad += 1
func frames(n: int) -> void:
	for i in n: await get_tree().physics_frame
func mk(delay: float, jit: float) -> NetClient:
	var n := NetClient.new()
	n.fake_delay = delay; n.fake_jitter = jit
	add_child(n)
	n.failed.connect(func(m: String) -> void: fails.append(m))
	n.race_starting.connect(func(m: Dictionary) -> void: begin(n, m))
	n.snapshot.connect(func(d: PackedByteArray) -> void: if preds.has(n): preds[n].on_snapshot(d))
	n.race_result.connect(func(r: Array) -> void: results[n] = r)
	nets.append(n)
	return n
func begin(n: NetClient, m: Dictionary) -> void:
	starts[n] = m
	if preds.has(n) and m.get("resumed", false): return
	var c := RaceCore.new()
	var st := []
	for g in m.grid: st.append(Game.CARS[0])
	c.setup(srv.track(str(NetConfig.clean_opts(m.opts).get("track", "bogaz"))), m.grid.size(), NetConfig.clean_opts(m.opts), st)
	var me := 0
	for i in m.grid.size(): if int(m.grid[i].slot) == n.room.you: me = i
	var p := NetPredictor.new(); p.setup(c, me, n)
	preds[n] = p
	var b := AiDriver.new(); b.setup(c.cars[me], 0.97, me + 5); b.perfect = 0.5
	bots[n] = b
	n.send({"t": "loaded"})
func _physics_process(dt: float) -> void:
	for n in preds:
		if n.state == "idle" or results.has(n): continue
		var p: NetPredictor = preds[n]
		for k in p.steps_now():
			p.advance(bots[n].tick(p.core.cars, dt))
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var delay := float(a[0]) if a.size() > 0 else 50.0
	var jit := float(a[1]) if a.size() > 1 else 20.0
	for ip in ["192.168.1.34", "10.0.0.7", "172.20.10.1"]:
		if NetConfig.code_to_ip(NetConfig.ip_to_code(ip)) != ip: check(false, "code " + ip)
	srv = GameServer.new(); add_child(srv)
	check(srv.listen(18080, false) == OK, "server listens")
	var h := mk(delay, jit)
	h._connect("ws://127.0.0.1:18080", {"t": "create", "name": "Ali", "paint": 0, "o": {"laps": 1, "fill": true, "track": OS.get_environment("NET_TRACK") if OS.get_environment("NET_TRACK") != "" else "bogaz"}})
	await frames(60)
	check(h.state == "lobby" and h.room.players.size() == 1, "room created, code " + str(h.room.get("code")))
	code = h.room.code
	var w := mk(delay, jit)
	w._connect("ws://127.0.0.1:18080", {"t": "join", "code": "ZZZZZ", "name": "x"})
	await frames(60)
	check(fails.size() == 1 and w.state == "idle", "wrong code refused: %s" % [fails])
	nets.erase(w); w.queue_free()
	for k in 3:
		mk(delay, jit)._connect("ws://127.0.0.1:18080", {"t": "join", "code": code, "name": "P%d" % k, "paint": k + 1})
	await frames(60)
	check(h.room.players.size() == 4, "4 players in the room")
	var five := mk(delay, jit)
	five._connect("ws://127.0.0.1:18080", {"t": "join", "code": code, "name": "besinci"})
	await frames(60)
	check(five.state == "idle", "fifth player refused: " + str(fails.back()))
	nets.erase(five); five.queue_free()
	h.start(); await frames(40)
	check(starts.is_empty(), "no start until everybody is ready: " + str(fails.back()))
	for k in range(1, 4): nets[k].set_ready(true)
	nets[1].set_opts({"laps": 5}); await frames(40)
	check(h.room.opts.laps == 1, "only the host changes the options")
	h.start(); await frames(60)
	check(starts.size() == 4, "race starts for all")
	var room: Room = srv.rooms[code]
	await frames(60 * 12)
	var worst := 0.0
	for n in nets:
		var p: NetPredictor = preds[n]
		print("   client: ahead %d ticks, margin %d, mean correction %.3f m, max %.2f m, rtt %d" % [p.core.tick - room.core.tick, p.margin, p.err_sum / maxi(p.corrections, 1), p.err_max, n.rtt])
		worst = maxf(worst, p.err_sum / maxi(p.corrections, 1))
	check(worst < 0.5, "own car prediction is close to the server")
	# cheating: absurd inputs must not beat the physics
	var evil := PackedByteArray([2, 0, 0, 0, 0, 1, 255, 255, 255]); evil.encode_u32(1, room.core.tick + 5)
	nets[3].send_input(evil)
	# drop one client hard and let it come back
	var d := nets[2]
	d._link.close(); d._closed()
	check(d.state == "reconnecting", "client notices the lost connection")
	await frames(20)
	await frames(180)
	check(d.state == "racing" or d.state == "lobby", "reconnected, state " + d.state)
	var c0: int = preds[d].corrections
	await frames(60)
	check(preds[d].corrections > c0, "snapshots continue after the reconnect")
	# one player leaves for good
	nets[3].leave()
	var g := 0
	while results.size() < 3 and g < 60 * 150: g += 1; await frames(1)
	check(results.size() == 3, "results reach the remaining players")
	if results.size() > 0:
		var times := []
		for r in results[h]: times.append([r.name, snappedf(r.time, 0.01), r.left])
		print("   ", times)
		check(JSON.stringify(results[h]) == JSON.stringify(results[nets[1]]), "everybody sees the same results")
	await frames(60)
	print("   phase=%s players=%d" % [room.phase, h.room.players.size()])
	check(room.phase == "lobby" and h.room.players.size() == 3, "back in the lobby for a rematch")
	h.leave(); await frames(60)
	check(nets[1].room.host == nets[1].room.you or nets[2].room.host == nets[2].room.you, "host moves on when the host leaves")
	print("NET RESULT ", "PASS" if bad == 0 else "FAIL")
	get_tree().quit(bad)
