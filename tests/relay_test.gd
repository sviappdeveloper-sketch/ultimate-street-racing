extends Node
## Internet room through a Firebase-compatible test server: args --net-fb=http://127.0.0.1:5055 [delay jitter]
var nets: Array[NetClient] = []
var preds := {}
var bots := {}
var results := {}
var fails: Array = []
var bad := 0
var trk: TrackData
func check(ok: bool, w: String) -> void:
	print(("ok   " if ok else "FAIL ") + w)
	if not ok: bad += 1
func secs(t: float) -> void: await get_tree().create_timer(t).timeout
func mk() -> NetClient:
	var n := NetClient.new(); add_child(n)
	n.failed.connect(func(m: String) -> void: fails.append(m))
	n.race_starting.connect(func(m: Dictionary) -> void: begin(n, m))
	n.snapshot.connect(func(d: PackedByteArray) -> void: if preds.has(n): preds[n].on_snapshot(d))
	n.race_result.connect(func(r: Array) -> void: results[n] = r)
	nets.append(n)
	return n
func begin(n: NetClient, m: Dictionary) -> void:
	if preds.has(n) and m.get("resumed", false): return
	var c := RaceCore.new(); var st := []; var me := 0
	for i in m.grid.size():
		st.append(Game.CARS[0])
		if int(m.grid[i].slot) == n.room.you: me = i
	c.setup(trk, m.grid.size(), NetConfig.clean_opts(m.opts), st)
	var p := NetPredictor.new(); p.setup(c, me, n); preds[n] = p
	var b := AiDriver.new(); b.setup(c.cars[me], 0.97, me + 5); bots[n] = b
	n.send({"t": "loaded"})
func _physics_process(dt: float) -> void:
	for n in preds:
		if n.state == "idle" or results.has(n): continue
		var p: NetPredictor = preds[n]
		for k in p.steps_now(): p.advance(bots[n].tick(p.core.cars, dt))
func _ready() -> void:
	trk = TrackData.create(TrackDefs.get_def("bogaz"))
	Game.race_opts = {"mode": "klasik", "laps": 1, "level": 1, "weather": "acik", "tod": "aksam", "knock": true}
	var w := mk(); w.join("ZZZZZ"); await secs(2)
	check(fails.size() == 1 and w.state == "idle", "wrong code refused %s" % [fails]); nets.erase(w)
	var h := mk(); h.create(false); await secs(2)
	check(h.state == "lobby", "internet room opened: %s %s" % [h.room.get("code"), fails])
	for k in 3:
		mk().join(h.room.code)
	await secs(2.5)
	check(h.room.players.size() == 4, "3 guests joined through the relay")
	for k in range(1, 4): nets[k].set_ready(true); nets[k].send_chat(k)
	await secs(1); h.start(); await secs(1)
	check(preds.size() == 4, "race starts for all")
	await secs(16)
	for n in nets:
		var p: NetPredictor = preds[n]
		print("   ahead %d ticks, margin %d, snapshots %d, mean correction %.3f m, max %.2f m, rtt %d" % [p.core.tick - h.server.rooms[h.room.code].core.tick, p.margin, p.corrections, p.err_sum / maxi(p.corrections, 1), p.err_max, n.rtt])
		check(p.err_sum / maxi(p.corrections, 1) < 0.5 and p.corrections > 150, "prediction works")
	var d := nets[2]; d._link._db._ws.close(); await secs(0.6)
	check(d.state == "reconnecting" or preds[d].corrections > 0, "drop noticed: " + d.state)
	await secs(4)
	var c0: int = preds[d].corrections; await secs(1)
	check(d.state == "racing" and preds[d].corrections > c0, "guest is back in the race: " + d.state)
	h.server.relay._db._ws.close(); await secs(6)
	c0 = preds[nets[1]].corrections; await secs(1)
	check(preds[nets[1]].corrections > c0, "host line dropped and recovered")
	nets[3].leave()
	var t := 0.0
	while results.size() < 3 and t < 90.0: t += 0.5; await secs(0.5)
	check(results.size() == 3 and JSON.stringify(results[h]) == JSON.stringify(results.get(nets[1])), "same results for all")
	await secs(1.5)
	check(h.room.players.size() == 3 and nets[1].state == "racing" or nets[1].state == "lobby", "lobby again")
	h.leave(); await secs(2)
	check(nets[1].state == "idle" and nets[2].state == "idle", "host closed the room: %s" % [fails.slice(-2)])
	print("RELAY RESULT ", "PASS" if bad == 0 else "FAIL"); get_tree().quit(bad)
