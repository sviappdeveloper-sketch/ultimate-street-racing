class_name Room
extends RefCounted
## One room on the server: lobby, authoritative race, results. In "sehir" mode there is no race:
## everybody drives in the open city and the room passes each car's position on to the others.

const SLOTS := 4
const BOT_NAMES := ["Kaan", "Baran", "Mert", "Tolga"]

class Player:
	var slot := 0
	var token := ""
	var name := "Oyuncu"
	var paint := 0
	var look := {}
	var skill := "turbo"
	var ready := false
	var ping := 0
	var peer: RefCounted = null       # GameServer.Client or null while disconnected
	var lost_at := 0.0
	var loaded := false
	var left := false
	var inputs := {}                  # tick -> packed input
	var last_input := 0x7f            # neutral
	var newest := -1
	var roaming := false              # driving in the open city
	var pose := []                    # [x, y, z, yaw, vx, vz, heat]

var code := ""
var server: Object        # the GameServer that owns this room
var lan := false
var phase := "lobby"                  # lobby | loading | racing | roaming
var host := 0
var players: Array[Player] = []
var opts := NetConfig.clean_opts({})
var now := 0.0
var empty_since := -1.0

var core: RaceCore
var grid: Array = []                  # car index -> {slot (-1 = bot), name, paint}
var ais: Array[AiDriver] = []
var _load_t := 0.0
var _first_done := -1.0
var _pose_t := 0.0

func by_slot(s: int) -> Player:
	for p in players:
		if p.slot == s:
			return p
	return null

func free_slot() -> int:
	for s in SLOTS:
		if by_slot(s) == null:
			return s
	return -1

func add(peer: RefCounted, nm: String, paint: int) -> Player:
	var s := free_slot()
	if s < 0:
		return null
	var p := Player.new()
	p.slot = s
	p.token = Crypto.new().generate_random_bytes(16).hex_encode()
	p.name = nm
	p.paint = paint
	p.peer = peer
	if players.is_empty():
		host = s
	players.append(p)
	return p

func humans_connected() -> int:
	var n := 0
	for p in players:
		if p.peer != null:
			n += 1
	return n

func remove(p: Player) -> void:
	if phase == "roaming":
		p.roaming = false
		broadcast({"t": "gone_roam", "s": p.slot})
	if phase == "racing" or phase == "loading":
		p.left = true          # the bot keeps driving the car to the end of the race
		p.peer = null
	else:
		players.erase(p)
	_pick_host()
	broadcast_room()

func lost(p: Player) -> void:
	p.peer = null
	p.lost_at = now
	p.ready = false
	_pick_host()
	broadcast_room()

func _pick_host() -> void:
	var h := by_slot(host)
	if h != null and not h.left and h.peer != null:
		return
	for p in players:
		if p.peer != null and not p.left:
			host = p.slot
			return

func room_msg() -> Dictionary:
	var a := []
	for p in players:
		if not p.left:
			a.append({"slot": p.slot, "name": p.name, "paint": p.paint, "look": p.look, "ready": p.ready, "ping": p.ping, "connected": p.peer != null, "bot": false})
	return {"t": "room", "code": code, "lan": lan, "host": host, "phase": phase, "players": a, "opts": opts}

func broadcast(d: Dictionary) -> void:
	var s := JSON.stringify(d)
	for p in players:
		if p.peer != null:
			p.peer.send_text(s)

func broadcast_room() -> void:
	broadcast(room_msg())

## Returns an error text, or "" when the race is starting.
func start(track: TrackData) -> String:
	if phase != "lobby":
		return "Yarış zaten başladı."
	for p in players:
		if p.peer != null and p.slot != host and not p.ready:
			return "Herkes hazır olmadan yarış başlamaz."
	var humans := players.filter(func(p: Player) -> bool: return p.peer != null)
	if opts.mode == "sehir":
		# driving together in the open city: only people, no race and no bots
		if humans.size() < 2:
			return "Şehirde birlikte dolaşmak için en az iki oyuncu gerekli."
		grid.clear()
		for p: Player in humans:
			grid.append({"slot": p.slot, "name": p.name, "paint": p.paint, "look": p.look, "skill": p.skill})
			p.roaming = true
			p.pose = []
		phase = "roaming"
		_pose_t = 0.0
		broadcast_room()
		broadcast(start_msg())
		return ""
	if humans.size() < 2 and not opts.fill:
		return "En az iki oyuncu gerekli."
	grid.clear()
	for p: Player in humans:
		grid.append({"slot": p.slot, "name": p.name, "paint": p.paint, "look": p.look, "skill": p.skill})
	var bi := 0
	while opts.fill and grid.size() < SLOTS:
		var used := grid.map(func(g: Dictionary) -> int: return g.paint)
		var paint := 1
		while paint in used:
			paint += 1
		grid.append({"slot": -1, "name": BOT_NAMES[bi], "paint": paint, "look": {"body": ["atmaca", "karayel", "kivilcim", "yildirim"][bi], "rim": bi, "stripe": bi + 1, "wing": 0},
			"skill": Game.ABILITIES.keys()[randi() % 4]})
		bi += 1
	grid.shuffle()
	core = RaceCore.new()
	var stats := []
	for g in grid:
		stats.append(Game.car_stats("falkon"))
	core.setup(track, grid.size(), opts, stats)
	for i in grid.size():
		core.set_ability(i, grid[i].skill)
	ais.clear()
	for i in grid.size():
		var ai := AiDriver.new()
		ai.setup(core.cars[i], (0.985 - 0.03 * (i % 3)) * float(Game.LEVEL_SKILL[opts.level]), randi())
		ai.core = core
		ai.perfect = Game.LEVEL_PERFECT[opts.level]
		ais.append(ai)
	for p in players:
		p.loaded = false
		p.inputs.clear()
		p.newest = -1
		p.last_input = 0x7f
	phase = "loading"
	_load_t = 0.0
	_first_done = -1.0
	broadcast_room()
	broadcast(start_msg())
	return ""

func start_msg() -> Dictionary:
	return {"t": "start", "grid": grid, "opts": opts}

func on_input(p: Player, b: PackedByteArray) -> void:
	# [type u8][tick u32][count u8][count * u24 newest first]
	if phase != "racing" or b.size() < 6:
		return
	var t := b.decode_u32(1)
	var n := mini(b[5], 14)
	if b.size() < 6 + n * 3 or t > core.tick + 90:
		return
	p.newest = maxi(p.newest, t)
	for i in n:
		var k := t - i
		if k < core.tick or p.inputs.has(k):
			continue
		var o := 6 + i * 3
		p.inputs[k] = (b[o] | (b[o + 1] << 8) | (b[o + 2] << 16)) & 0x7ffff

func tick(dt: float) -> void:
	now += dt
	if phase == "lobby":
		for p in players.duplicate():
			if p.peer == null and now - p.lost_at > 25.0:
				players.erase(p)
				_pick_host()
				broadcast_room()
		return
	if phase == "roaming":
		_roam_tick(dt)
		return
	if phase == "loading":
		_load_t += dt
		var ok := true
		for p in players:
			if p.peer != null and not p.loaded:
				ok = false
		if ok or _load_t > 30.0:
			phase = "racing"
			_pick_host()
			broadcast_room()
		return
	_race_tick()

## Ten times a second everybody gets everybody's position; when nobody drives any more,
## the room goes back to the lobby.
func _roam_tick(dt: float) -> void:
	_pose_t += dt
	var driving := 0
	for p in players:
		if p.roaming and (p.peer != null or now - p.lost_at < 25.0):
			driving += 1
		elif p.roaming:
			p.roaming = false
	if driving == 0:
		phase = "lobby"
		for p in players:
			p.ready = false
		_pick_host()
		broadcast_room()
		return
	if _pose_t < 0.1:
		return
	_pose_t = 0.0
	var list := []
	for p in players:
		if p.roaming and p.peer != null and not p.pose.is_empty():
			list.append({"s": p.slot, "q": p.pose})
	if not list.is_empty():
		broadcast({"t": "poses", "l": list})

## A car's position from its own phone, checked before it goes to the others.
func on_pose(p: Player, d: Dictionary) -> void:
	if phase != "roaming" or not p.roaming:
		return
	var q: Variant = d.get("q")
	if not q is Array or (q as Array).size() != 7:
		return
	var out := []
	for k in 7:
		var v := float(q[k])
		if is_nan(v) or is_inf(v):
			return
		out.append(snappedf(clampf(v, -9000.0, 9000.0), 0.01))
	p.pose = out

func back_from_city(p: Player) -> void:
	p.roaming = false
	p.pose = []
	broadcast({"t": "gone_roam", "s": p.slot})

func _race_tick() -> void:
	if core.tick == NetConfig.GO_TICK:
		core.go()
	var t := core.tick
	for i in core.cars.size():
		var p: Player = by_slot(grid[i].slot) if grid[i].slot >= 0 else null
		if p != null and p.peer != null and not p.left and not core.car_done(i):
			if p.inputs.has(t):
				p.last_input = p.inputs[t]
				p.inputs.erase(t)
			core.inputs[i].unpack(p.last_input)
		else:
			ais[i].pace = 1.0
			core.inputs[i].unpack(ais[i].tick(core.cars, RaceCore.TICK).pack())
	core.step()
	_send_snapshots()
	# the race ends when all humans are done, or 45 s after the first one
	var waiting := false
	for i in core.cars.size():
		var p: Player = by_slot(grid[i].slot) if grid[i].slot >= 0 else null
		if p != null and p.peer != null and not p.left:
			if core.car_done(i):
				if _first_done < 0.0:
					_first_done = core.time
			else:
				waiting = true
	if humans_connected() == 0 and core.time > 900.0:
		waiting = false
	if (not waiting and _first_done >= 0.0) or (_first_done >= 0.0 and core.time > _first_done + 45.0) or core.time > 1200.0:
		_finish_race()

func _send_snapshots() -> void:
	var direct := core.tick % NetConfig.SNAP_EVERY == 0
	var relayed := core.tick % NetConfig.RELAY_SNAP_EVERY == 0 and server != null and server.relay != null
	if not direct and not relayed:
		return
	var b := StreamPeerBuffer.new()
	b.put_u8(1)
	b.put_8(0)
	core.write_state(b)
	var data := b.data_array
	var margins := PackedByteArray([3, 0, 0, 0, 0])
	var any := false
	for p in players:
		if p.peer == null:
			continue
		# how many ticks ahead of the simulation this client's inputs arrive
		var m := clampi(p.newest - core.tick + 1, -120, 120)
		if p.peer.relay:
			margins.encode_s8(1 + p.slot, m)
			any = true
		elif direct:
			data.encode_s8(1, m)
			p.peer.send_bytes(data)
		for k in p.inputs.keys():
			if k < core.tick:
				p.inputs.erase(k)
	if relayed and any:
		server.relay.send_snapshot(margins + data.slice(2))

func _finish_race() -> void:
	# bots that are still driving finish for real, just faster than real time
	var guard := 0
	while not core.all_done() and guard < 60 * 40:
		guard += 1
		for i in core.cars.size():
			core.inputs[i].unpack(ais[i].tick(core.cars, RaceCore.TICK).pack())
		core.step()
	var rows := []
	var ids := core.rank()
	for k in ids.size():
		var i: int = ids[k]
		var p: Player = by_slot(grid[i].slot) if grid[i].slot >= 0 else null
		rows.append({"pos": k + 1, "car": i, "name": grid[i].name, "paint": grid[i].paint, "time": core.finish[i], "best_lap": core.best_lap[i],
			"out": core.cars[i].out, "left": p != null and p.left})
	broadcast({"t": "result", "rows": rows})
	phase = "lobby"
	core = null
	ais.clear()
	for p in players.duplicate():
		p.ready = false
		if p.left:
			players.erase(p)
	_pick_host()
	broadcast_room()
