class_name Race
extends Node3D
## Presents one race: input, camera, cars, sounds, HUD. Rules and physics live in RaceCore,
## which runs locally (single player) or as a prediction of the server's race (online).

signal finished(rows: Array, info: Dictionary)
signal pause_requested

const TICK := RaceCore.TICK
const INTRO := 5.4
const COUNT_TICKS := 171

var track: TrackData
var world: Node3D        # TrackWorld, or CityWorld on a city route
var cam: ChaseCamera
var hud: RaceHud
var core: RaceCore
var opts: Dictionary = {}

var cars: Array[CarSim] = []
var player: CarSim
var me := 0
var infos: Array = []        # {name, color, is_player, slot}
var visuals: Array[CarVisual] = []
var audios: Array[CarAudio] = []

# read by the HUD
var state := "intro"         # intro | countdown | racing | finished
var race_position := 4
var total := 4
var lap := 1
var laps := 2
var time := 0.0
var lap_time := 0.0
var standings: Array = []
var mode := "klasik"
var elim_left := -1.0
var tags: Array = []
var is_net := false
var net_status := ""
var title := ""
var objective := ""
var heat := 0
var chase_score := 0
var bust := 0.0
var escape := 0.0
var time_left := -1.0
var targets: Array = []
var score := 0.0
var score_target := 0.0
var cams: Array = []
var ping := -1

var ais: Array = []          # AiDriver per rival, null for people
var bot: AiDriver            # replaces the human (tests, after the finish)
var _helper: AiDriver        # driving aids and easy mode
var _input := CarInput.new()
var _net: NetClient
var _pred: NetPredictor
var _net_rows: Array = []

var _prev: Array = []
var _curr: Array = []
var _off: Array = []         # visual correction per car: position
var _off_yaw: Array = []
var _clock := 0.0
var _count := 4
var _end_t := 0.0
var _emitted := false
var _drift_toast := false
var _order_t := 0.0
var _skip := false
var _go_seen := false
var looks: Array = []
var traffic_vis: Array = []
var _strip_n := -1
var _slow := 0.0             # slow-motion moment after a takedown, seconds of real time
var _near_n := 0
var _start_s := 0.0
var district := ""           # place name on big maps, read by the HUD
var _district_t := 0.0
var _backup_toast := 0.0
const COP_POOL := 6           # patrol cars in a pursuit, called in as the heat rises

func setup(t: TrackData, w: Node3D, player_color: Color, player_name: String, o: Dictionary = {}) -> void:
	opts = Game.RACE_DEFAULTS.duplicate()
	opts.merge(o, true)
	if t.open_world and not opts.has("start_s"):
		opts["start_s"] = _random_start(t)
		_skip = true          # no grid and no fly-over: the drive starts somewhere in the city
	var story: String = opts.get("event", opts.get("chase", ""))
	var m: String = opts.mode
	var n := 0
	match m:
		"klasik":
			n = int(opts.rivals)
		"eleme":
			n = maxi(int(opts.rivals), 2)
		"kacak":
			n = COP_POOL
		"polis":
			n = clampi(int(opts.get("targets", 1)), 1, 4)
	var mine := Game.my_stats() if m != "polis" else Game.car_stats("devriye")
	var my_car := ""
	if m == "serbest" and opts.has("car"):
		# free ride: any car, owned or not
		my_car = str(opts.car)
		mine = Game.car_stats(my_car, Game.owned.get(my_car, {}).get("up", {}))
	var foe := _rival_stats(story, mine, m)
	var stats := []
	me = n
	var boss := {}
	if opts.has("event") and Career.event(story).get("boss", false):
		boss = StoryData.CHAPTERS[Career.event(story).chapter].boss
	var used := [Game.paint]
	for i in n:
		var st := foe.duplicate()
		var look := _rival_look(st, i, used)
		var nm: String = Game.RIVALS[i % 3].name
		var skill: float = 1.0 - 0.025 * i
		if m == "kacak":
			look = {"body": "devriye", "paint": Color(0.02, 0.05, 0.25), "rim": 0, "stripe": 0, "wing": 0, "helmet": Color(0.9, 0.92, 0.95), "police": true}
			nm = "Devriye %d" % (i + 1)
		elif m == "polis":
			nm = ["Kaçak", "2. araç", "3. araç", "4. araç"][i]
		elif not boss.is_empty():
			nm = boss.nick
			look.body = Game.car_def(boss.car).body
			look.paint = boss.helmet
			look.helmet = boss.helmet
			skill = 1.02
		infos.append({"name": nm, "color": look.paint, "is_player": false, "slot": -1, "skill": skill})
		looks.append(look)
		stats.append(st)
	var my_look := Game.my_look("devriye" if m == "polis" else my_car)
	infos.append({"name": player_name, "color": player_color if m != "polis" else Color(0.1, 0.45, 0.95), "is_player": true, "slot": 0})
	looks.append(my_look)
	stats.append(mine)
	_build(t, w, stats)
	var base := _rival_skill(story)
	var kinds := Game.ABILITIES.keys()
	for i in total:
		if i == me:
			ais.append(null)
			core.set_ability(i, Game.ability if m != "polis" else "civi")
			continue
		var ai := AiDriver.new()
		ai.setup(cars[i], infos[i].skill * base, randi())
		ai.perfect = clampf((base - 0.88) * 5.0, 0.03, 0.8)
		ai.core = core
		if m == "kacak":
			ai.hunt = player
			core.set_ability(i, ["sok", "civi"][i % 2] if int(opts.get("heat", 1)) >= 2 else "")
		else:
			core.set_ability(i, kinds[randi() % kinds.size()] if base > 0.93 or m == "polis" else "")
		ais.append(ai)
	if m == "kacak" or m == "polis":
		core.setup_chase(me)
		for i in total:
			_prev[i] = _pose(cars[i])
			_curr[i] = _prev[i]
	_describe(story)

## A start point on a big map: a calm, open stretch of road, never on the bridge or in the tunnel.
func _random_start(t: TrackData) -> float:
	for _k in 40:
		var s := randf() * t.length
		var ok := not t.zone_at(s + 60.0) in ["tunnel", "bridge"] and not t.zone_at(s - 60.0) in ["tunnel", "bridge"]
		for r in t.ramps:
			if absf(wrapf(s - r.s, -t.length * 0.5, t.length * 0.5)) < 220.0:
				ok = false
		if ok:
			return s
	return 0.0

## Quick races scale with the player's own car and level, the story has its own curve.
func _rival_stats(story: String, mine: Dictionary, m: String) -> Dictionary:
	var st: Dictionary = {}
	if story != "" and not opts.has("chase"):
		return Career.rival_stats(story)
	var u := 1.0
	match m:
		"kacak":
			u = 0.985 + 0.014 * int(opts.get("heat", 1))
		"polis":
			u = 0.86 + 0.022 * int(opts.get("heat", 1))
		_:
			u = [0.955, 0.985, 1.005][int(opts.level)] + minf(Game.level(), 25) * 0.0012
	for k in ["top_kmh", "accel", "grip", "handling", "nitro"]:
		st[k] = mine[k] * (u if k != "handling" else 1.0)
	return st

func _rival_skill(story: String) -> float:
	if story != "":
		return Career.rival_skill(story)
	return float(Game.LEVEL_SKILL[int(opts.level)]) * (0.985 + minf(Game.level(), 25) * 0.0014)

func _rival_look(st: Dictionary, i: int, used: Array) -> Dictionary:
	# a body that suits the strength of the car
	var best := []
	for c in Game.CARS:
		best.append([absf(c.top_kmh - st.top_kmh) + randf() * 26.0, c])
	best.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	var p := randi() % Game.PAINTS.size()
	while p in used:
		p = (p + 1) % Game.PAINTS.size()
	used.append(p)
	return {"body": best[i % 3][1].body, "paint": Game.PAINTS[p], "rim": randi() % 5, "stripe": randi() % 6, "wing": randi() % 3,
		"helmet": Game.PAINTS[(p + 3) % Game.PAINTS.size()], "police": false}

func _describe(story: String) -> void:
	title = opts.get("title", "")
	var e: Dictionary = Career.event(story) if story != "" else {}
	var tg := float(e.get("target", opts.get("target", 0)))
	match String(opts.mode):
		"klasik":
			objective = "Rakibini geç" if total == 2 else ("İlk %d'e gir" % int(tg) if story != "" and tg > 1.0 else "Birinci ol")
		"eleme":
			objective = "Sona kalma"
		"zaman":
			objective = "%s altında bitir" % _clock_text(tg) if tg > 0.0 else "En iyi süreni geç"
		"drift":
			score_target = tg
			objective = "%d drift puanı topla" % int(tg) if tg > 0.0 else "Drift puanı topla"
		"hiz":
			score_target = tg
			objective = "5 kamerada toplam %d km/h" % int(tg) if tg > 0.0 else "5 hız kamerasından en hızlı geç"
		"kacak":
			objective = "%d saniye yakalanma ya da izini kaybettir" % int(opts.get("seconds", 90))
		"polis":
			objective = "Süre bitmeden %d aracı durdur" % (total - 1) if total > 2 else "Süre bitmeden aracı durdur"
		"serbest":
			objective = "Dilediğin gibi sür"

func _clock_text(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]

func setup_net(t: TrackData, w: Node3D, net: NetClient, msg: Dictionary) -> void:
	is_net = true
	_net = net
	opts = NetConfig.clean_opts(msg.opts)
	var stats := []
	for i in msg.grid.size():
		var g: Dictionary = msg.grid[i]
		var mine := int(g.slot) == int(net.room.you)
		if mine:
			me = i
		infos.append({"name": str(g.name), "color": Game.PAINTS[int(g.paint)], "is_player": mine, "slot": int(g.slot)})
		var lk := NetConfig.clean_look(g.get("look"))
		lk["paint"] = Game.PAINTS[int(g.paint)]
		lk["helmet"] = Game.PAINTS[(int(g.paint) + 3) % Game.PAINTS.size()]
		lk["police"] = false
		looks.append(lk)
		stats.append(Game.car_stats("falkon"))
	_build(t, w, stats)
	for i in total:
		core.set_ability(i, str(msg.grid[i].get("skill", "")))
	_pred = NetPredictor.new()
	_pred.setup(core, me, net)
	net.snapshot.connect(_on_snapshot)
	net.race_result.connect(func(rows: Array) -> void: _net_rows = rows)
	state = "countdown"
	hud.visible = true
	hud.controls.set_active(true)
	net_status = "Oyuncular bekleniyor…"
	net.send({"t": "loaded"})

func _build(t: TrackData, w: Node3D, stats: Array) -> void:
	track = t
	world = w
	mode = opts.mode
	core = RaceCore.new()
	core.setup(t, stats.size(), opts, stats)
	cars = core.cars
	core.hero = me
	player = cars[me]
	laps = core.laps
	total = cars.size()
	race_position = total
	cam = ChaseCamera.new()
	add_child(cam)
	cam.current = true
	for i in total:
		var v := CarVisual.new()
		add_child(v)
		if v.has_method("setup_car"):
			v.call("setup_car", looks[i], i == me)
		else:
			v.setup(infos[i].color, i == me)
		if v.has_method("set_headlights"):
			v.set_headlights(true)
		visuals.append(v)
		var a := CarAudio.new()
		v.add_child(a)
		_setup_audio(a, i)
		audios.append(a)
		_prev.append(_pose(cars[i]))
		_curr.append(_pose(cars[i]))
		_off.append(Vector3.ZERO)
		_off_yaw.append(0.0)
	_helper = AiDriver.new()
	_helper.setup(player, 1.0, 1)
	_helper.use_lane = true
	hud = RaceHud.new()
	add_child(hud)
	hud.bind(self)
	hud.visible = false
	hud.pause_pressed.connect(func() -> void: pause_requested.emit())
	world.set_start_lights(0)
	Sfx.ambience({"yagmur": "rain", "firtina": "storm", "kar": "wind"}.get(opts.weather, ""))
	cams = core.cams
	if world.has_method("set_speed_cams"):
		world.call("set_speed_cams", cams.map(func(c: Dictionary) -> float: return c.s))
		world.call("set_roadblocks", [])
		world.call("set_strips", [])
	for q in core.traffic:
		var tv := TrafficVisual.new()
		add_child(tv)
		tv.setup(q.type, Game.PAINTS[randi() % Game.PAINTS.size()])
		tv.visible = false
		traffic_vis.append(tv)
	_update_order()

func _setup_audio(a: CarAudio, i: int) -> void:
	var eng := "v10"
	for c in Game.CARS + [Game.COP_CAR]:
		if c.body == looks[i].body:
			eng = c.engine
	for m in a.get_script().get_script_method_list():
		if m.name == "setup" and m.args.size() >= 3:
			a.callv("setup", [i == me, eng, looks[i].get("police", false)])
			return
	a.setup(i == me)

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Sfx.ambience("")

func _pose(c: CarSim) -> Transform3D:
	# align to the road surface, then turn by the car's heading
	var n := track.up[c.idx].lerp(track.up[(c.idx + 1) % track.count], 0.5).normalized()
	var ri := track.ramp_at(c.s, c.lateral)
	if ri >= 0 and not c.airborne:
		var r: Dictionary = track.ramps[ri]
		var slope: float = r.h * 1.6 * pow(clampf((c.s - r.s) / r.len, 0.0, 1.0), 0.6) / r.len
		n = (n - track.tan[c.idx] * slope).normalized()
	if c.airborne:
		n = (Vector3.UP - c.forward() * clampf(c.vy / 60.0, -0.12, 0.16)).normalized()
	var f := c.forward()
	f = (f - n * f.dot(n)).normalized()
	var right := f.cross(n).normalized()
	return Transform3D(Basis(right, n, -f), c.pos)

func _unhandled_input(e: InputEvent) -> void:
	if state == "intro" and _clock > 0.6 and e is InputEventScreenTouch and e.pressed:
		_skip = true

# ---------------------------------------------------------------- one tick

func _physics_process(dt: float) -> void:
	_clock += dt
	if is_net:
		_net_flow(dt)
	else:
		_local_flow(dt)
	if state == "finished":
		_end_t += dt
	time = core.time
	lap = clampi(int(floorf(player.progress / track.length)) + 1, 1, laps)
	if state == "racing":
		lap_time = time - core.lap_start[me]
	heat = core.heat if core.chase() else 0
	chase_score = core.chase_score if core.chase() else 0
	bust = core.bust
	escape = core.escape
	time_left = core.time_left
	score = _score()
	elim_left = maxf(0.0, core.next_elimination() - time) if mode == "eleme" and core.running and core.active().size() > 1 else -1.0
	_order_t -= dt
	if _order_t <= 0.0:
		_order_t = 0.1
		_update_order()
		_update_targets()

func _local_flow(dt: float) -> void:
	match state:
		"intro":
			if _clock >= INTRO or _skip:
				state = "countdown"
				_clock = 0.0
				hud.visible = true
				hud.controls.set_active(true)
				cam.snap()
		"countdown":
			_countdown(int(_clock / dt + 0.5))
			if _clock >= COUNT_TICKS * dt:
				core.go()
	if state == "finished" and _end_t > 4.0:
		if not _emitted:
			_settle()
		return
	_read_input(dt)
	core.inputs[me].unpack(_input.pack())
	for i in total:
		if ais[i] != null:
			var gap := cars[i].progress - player.progress
			ais[i].pace = _pace(gap)
			core.inputs[i].unpack(ais[i].tick(cars, dt).pack())
	core.step()
	_after_step(dt)

func _net_flow(dt: float) -> void:
	ping = _net.rtt
	if _net.state == "reconnecting":
		net_status = "Bağlantı koptu, yeniden bağlanılıyor…"
	elif _pred.synced and _net.last_snap > 1.2 and _net_rows.is_empty():
		net_status = "Bağlantı zayıf…"
	elif _pred.synced and net_status != "":
		net_status = ""
	if state == "countdown" and _pred.synced:
		_countdown(core.tick - (NetConfig.GO_TICK - COUNT_TICKS))
	if _net.last_snap < 6.0 or not _pred.synced:
		var n := _pred.steps_now()
		for k in n:
			_read_input(dt)
			_pred.advance(_input)
			_after_step(dt)
	if state == "finished" and _net_rows.is_empty() and _end_t > 5.0:
		net_status = "Diğer oyuncular yarışı bitiriyor…"
	if not _net_rows.is_empty() and not _emitted and (state != "finished" or _end_t > 3.6):
		_emit_net_result()

## Soft catch-up. Police stay close, fugitives let themselves be caught up a little.
func _pace(gap: float) -> float:
	if state == "finished":
		return 1.0
	if mode == "kacak":
		return clampf(1.0 - gap * 0.0011, 0.94, 1.09)
	if mode == "polis":
		return clampf(1.0 - gap * 0.0013, 0.82, 1.04)
	return clampf(1.0 - gap * 0.00045, 0.95, 1.05)

func _score() -> float:
	match mode:
		"drift":
			return player.drift_score + player.chain
		"hiz":
			return core.cam_score()
		"serbest":
			return _free_score()
		"kacak":
			return float(core.chase_score)
	return 0.0

func _free_score() -> float:
	return maxf(player.progress, 0.0) * 0.03 + player.drift_score * 0.02 + _near_n * 15.0

func _update_targets() -> void:
	targets.clear()
	if mode != "polis":
		return
	for i in total:
		if i != me:
			targets.append({"name": infos[i].name, "hp": cars[i].hp, "caught": cars[i].out, "color": infos[i].color,
				"dist": cars[i].progress - player.progress})

func _countdown(t: int) -> void:
	if t < 0:
		return
	var n := 3 - t / 57
	if n < _count and n >= 1:
		_count = n
		hud.countdown(n)
		world.set_start_lights(4 - n)
		Sfx.play("count")

func _on_snapshot(data: PackedByteArray) -> void:
	var old := []
	for c in cars:
		old.append([c.pos, c.yaw])
	var first := not _pred.synced
	_pred.on_snapshot(data)
	for i in total:
		var pose := _pose(cars[i])
		var d: Vector3 = old[i][0] - cars[i].pos
		if first or d.length() > 9.0:
			_off[i] = Vector3.ZERO
			_off_yaw[i] = 0.0
			_prev[i] = pose
		else:
			# keep showing the car where it was and let the difference fade out
			_off[i] += d
			_off_yaw[i] += wrapf(old[i][1] - cars[i].yaw, -PI, PI)
			_prev[i].origin -= d
		_curr[i] = pose
	if first:
		cam.snap()
		if core.running:
			_go_seen = true
			state = "racing"

func _after_step(dt: float) -> void:
	if core.running and not _go_seen:
		_go_seen = true
		state = "racing"
		hud.countdown(0)
		world.set_start_lights(4)
		Sfx.play("go")
		Game.vibrate(60)
	for i in total:
		var c := cars[i]
		_prev[i] = _curr[i]
		_curr[i] = _pose(c)
		audios[i].sync(c, dt)
		if c.ev_hit > 1.5 or c.ev_nitro_up != 0 or c.ev_wreck or c.ev_nitro_start:
			visuals[i].sync(c, core.inputs[i], 0.0)  # one-tick events must not be missed between frames
	_player_events()
	for x in core.crossings:
		if x[0] == me and state == "racing":
			if x[1] >= laps and mode != "eleme":
				continue
			if mode != "eleme":
				Sfx.play("lap")
				hud.toast("SON TUR" if x[1] == laps - 1 else "TUR %d" % (x[1] + 1))
	_world_events()
	if core.knocked_out >= 0 and core.knocked_out != me:
		hud.toast("%s ELENDİ" % infos[core.knocked_out].name.to_upper())
		Sfx.play("eliminated")
	if state == "racing" and core.car_done(me):
		_player_finished()

func _world_events() -> void:
	if core.strips.size() != _strip_n:
		_strip_n = core.strips.size()
		if world.has_method("set_strips"):
			world.call("set_strips", core.strips.map(func(x: Array) -> Dictionary: return {"s": x[0], "lat": x[1]}))
	if core.ev_blocks and world.has_method("set_roadblocks"):
		world.call("set_roadblocks", core.blocks.map(func(x: Array) -> Dictionary: return {"s": x[0], "lat": x[1]}))
		if not core.blocks.is_empty():
			hud.toast("BARİKAT KURULUYOR")
	if core.ev_flash >= 0:
		if world.has_method("flash_cam"):
			world.call("flash_cam", core.ev_flash)
		hud.toast("%d KM/H" % int(core.cams[core.ev_flash].speed))
	if core.ev_caught >= 0:
		hud.toast("%s DURDURULDU" % str(infos[core.ev_caught].name).to_upper())
		_moment()
	for p: Vector3 in core.ev_booms:
		var fx := Explosion.new()
		add_child(fx)
		fx.global_position = p
		var d := p.distance_to(player.pos)
		Sfx.play("hit_big", clampf(1.4 - d / 120.0, 0.35, 1.0), 0.62)
		cam.add_shake(clampf(1.0 - d / 60.0, 0.15, 0.9))
		Game.vibrate(120)
		hud.toast("POLİS ARACI PATLADI!  +%s PUAN" % UiTheme.num(1000 * core.heat))
		_moment()
	for pts: int in core.ev_points:
		if pts < 1000:
			hud.shout("+%d PUAN" % pts)
	if core.ev_heat:
		hud.toast("ARANMA SEVİYESİ %d" % core.heat)
		Sfx.play("unlock")
	if core.ev_backup and core.time - _backup_toast > 12.0:
		_backup_toast = core.time
		hud.toast("TAKVİYE EKİP GELİYOR")

## A short slow-motion beat, only when nobody else has to wait for it.
func _moment() -> void:
	if not is_net and Game.settings.get("shake", true):
		_slow = 0.55

func _player_events() -> void:
	var p := player
	if p.ev_near:
		_near_n += 1
		hud.toast("KIL PAYI!  +NİTRO")
	if p.ev_spiked:
		hud.toast("ÇİVİYE BASTIN")
	if p.ev_bank > 400.0 and mode in ["drift", "serbest"]:
		hud.toast("+%d DRIFT" % int(p.ev_bank))
	if p.ev_hit > 1.5:
		cam.add_shake(clampf(p.ev_hit * 0.055, 0.15, 0.8))
		Game.vibrate(int(clampf(p.ev_hit * 8.0, 20.0, 120.0)))
	if p.ev_land > 3.0:
		cam.add_shake(0.35)
	if p.ev_nitro_start or p.ev_nitro_up > 0:
		cam.add_shake(0.35 if p.ev_nitro_up < 3 else 0.8)
		Game.vibrate(35 if p.ev_nitro_up < 3 else 90)
	if p.ev_bottle:
		for i in track.bottles.size():
			if absf(wrapf(track.bottles[i].s - p.s, -track.length * 0.5, track.length * 0.5)) < 8.0:
				world.hide_bottle(i, 6.0)
	if state != "racing":
		return
	if p.ev_trick == 1:
		hud.toast("TAKLA!  +NİTRO")
	elif p.ev_trick == 2:
		hud.toast("GİRDAP!  +NİTRO")
	if p.ev_knock and mode == "kacak":
		Game.stats.takedowns += 1
	elif p.ev_knock:
		hud.toast("DEVİRDİN!  +NİTRO")
		Game.stats.takedowns += 1
		_moment()
	elif p.ev_wreck:
		hud.toast("SENİ DEVİRDİLER")
	if p.drifting and p.drift_time > 0.7 and not _drift_toast:
		_drift_toast = true
		hud.toast("DRIFT")
	elif not p.drifting:
		_drift_toast = false

# ---------------------------------------------------------------- input and driving aids

func _read_input(dt: float) -> void:
	if bot != null:
		_input.unpack(bot.tick(cars, dt).pack())
		return
	_input.skill = false
	hud.controls.read(_input)
	if state == "finished":
		return
	var s: Dictionary = Game.settings
	var easy: bool = s.control == "easy"
	var assist: int = int(s.steer_assist)
	if not easy and assist == 0 and not s.brake_assist:
		return
	_helper.lane = 0.0
	if easy:
		_helper.lane = float(hud.controls.lane) * (track.half_width(player.s) - 2.6) * 0.75
	var h := _helper.tick([] as Array[CarSim], dt)
	if easy:
		var wants_drift := _input.brake > 0.3
		_input.steer = h.steer
		if wants_drift:
			# drift into whichever way the road turns next
			var k := track.curv[int(track.wrap_s(player.s + 25.0) / track.step_len()) % track.count]
			if player.drifting:
				_input.steer = clampf(h.steer * 1.4, -1.0, 1.0)
			elif absf(k) > 0.0025:
				_input.steer = signf(k) * maxf(absf(h.steer), 0.6)
			_input.throttle = 1.0
			_input.brake = 1.0 if not player.drifting else 0.0
		else:
			_input.throttle = h.throttle
			_input.brake = minf(h.brake, 0.28 if absf(h.steer) > 0.35 else 1.0) if not player.nitro_on else 0.0
		return
	if assist > 0 and not player.drifting and player.vel.length() > 12.0:
		var free := 1.0 - absf(_input.steer)
		var pull := clampf(h.steer, -1.0, 1.0) * (0.32 if assist == 1 else 0.75)
		if _input.steer == 0.0 or signf(pull) == signf(_input.steer):
			_input.steer = clampf(_input.steer + pull * free, -1.0, 1.0)
		elif assist == 2:
			_input.steer = clampf(_input.steer + pull * 0.35, -1.0, 1.0)
	if s.brake_assist and not player.nitro_on and h.brake > 0.05 and _input.brake < 0.3:
		_input.brake = minf(h.brake, 0.28)
		_input.throttle = 0.0

# ---------------------------------------------------------------- order and results

func _update_order() -> void:
	var ids := core.rank()
	var out := []
	var lead := cars[ids[0]].progress
	for k in ids.size():
		var i: int = ids[k]
		if i == me and state != "finished":
			race_position = k + 1
		out.append({"name": infos[i].name, "color": infos[i].color, "is_player": i == me, "out": cars[i].out,
			"gap": (lead - cars[i].progress) / maxf(cars[i].vel.length(), 20.0), "progress": cars[i].progress})
	standings = out

func _player_finished() -> void:
	_update_order()
	race_position = core.rank().find(me) + 1
	if core.chase():
		race_position = 1 if core.verdict in ["kactin", "tamam"] else 2
	state = "finished"
	hud.controls.set_active(false)
	hud.visible = is_net
	bot = AiDriver.new()
	bot.setup(player, 0.8, 7)
	bot.core = core
	if player.out:
		hud.visible = true
		hud.toast("ELENDİN")
		Sfx.play("eliminated")
	else:
		Sfx.play("win" if race_position == 1 else "lose")

## Rivals still on the road finish for real: their simulation just runs faster than real time.
func _settle() -> void:
	for _k in 90:
		if core.all_done() or core.time > 1200.0 or core.chase():
			break
		core.inputs[me].unpack(bot.tick(cars, TICK).pack())
		for i in total:
			if ais[i] != null:
				core.inputs[i].unpack(ais[i].tick(cars, TICK).pack())
		core.step()
	if not core.all_done() and core.time <= 1200.0 and not core.chase():
		return
	_emitted = true
	var rows := []
	var ids := core.rank()
	for k in ids.size():
		var i: int = ids[k]
		rows.append({"pos": k + 1, "name": infos[i].name, "color": infos[i].color, "is_player": i == me,
			"time": core.finish[i], "best_lap": core.best_lap[i], "out": cars[i].out, "left": false})
		if i == me and not core.chase():
			race_position = k + 1
	var rec := false
	var key := Game.record_key(track.id, opts)
	var t := core.finish[me]
	if mode in ["klasik", "zaman"] and t >= 0.0:
		rec = not Game.best.has(key) or t < Game.best[key]
		if rec:
			Game.best[key] = t
		if not Game.best_lap.has(track.id) or core.best_lap[me] < Game.best_lap[track.id]:
			Game.best_lap[track.id] = core.best_lap[me]
	elif mode in ["drift", "hiz"]:
		rec = _score() > float(Game.best.get(key, 0.0))
		if rec:
			Game.best[key] = _score()
	_emit_result(rows, rec)

## Free ride has no finish line: leaving it pays out.
func end_free_ride() -> Dictionary:
	_emitted = true
	return Career.finish(opts, _result())

func _result() -> Dictionary:
	var margin := 0.0
	if race_position == 1 and total > 1:
		var ids := core.rank()
		margin = absf(core.finish[ids[1]] - core.finish[me])
	return {"place": race_position, "time": core.finish[me], "score": _score(), "margin": margin, "verdict": core.verdict, "hp": player.hp,
		"left": core.time_left / maxf(float(opts.get("seconds", 1.0)), 1.0), "escaped": core.escape >= 1.0}

func _emit_result(rows: Array, rec: bool) -> void:
	Game.stats.distance += maxf(player.progress, 0.0) / 1000.0
	Game.stats.drift = maxi(int(Game.stats.drift), int(player.drift_score))
	if core.verdict == "kactin":
		Game.stats.escapes += 1
	elif core.verdict == "tamam":
		Game.stats.arrests += total - 1
	_count_race(mode in ["klasik", "eleme"])
	var info := {"track": track.title, "new_record": rec, "mode": mode, "is_net": false, "verdict": core.verdict, "score": _score(),
		"score_target": score_target, "opts": opts, "place": race_position}
	info.merge(Career.finish(opts, _result()), true)
	finished.emit(rows, info)

func _emit_net_result() -> void:
	_emitted = true
	var rows := []
	for r: Dictionary in _net_rows:
		var i := int(r.car)
		if i == me:
			race_position = int(r.pos)
		rows.append({"pos": int(r.pos), "name": str(r.name), "color": Game.PAINTS[int(r.paint)], "is_player": i == me,
			"time": float(r.time), "best_lap": float(r.best_lap), "out": bool(r.out), "left": bool(r.left)})
	state = "finished"
	hud.visible = false
	hud.controls.set_active(false)
	_count_race(true)
	finished.emit(rows, {"track": track.title, "new_record": false, "mode": mode, "is_net": true})

func _count_race(counts: bool) -> void:
	if counts:
		Game.stats.races += 1
		if race_position == 1:
			Game.stats.wins += 1
	Game.save()

# ---------------------------------------------------------------- presentation

func _process(dt: float) -> void:
	var a := Engine.get_physics_interpolation_fraction()
	var fade := exp(-9.0 * dt)
	for i in total:
		if mode == "kacak" and cars[i].out:
			# blown up or still on the way: out of sight and out of earshot
			if visuals[i].visible:
				visuals[i].visible = false
				visuals[i].global_position = Vector3(0, -5000, 0)
			continue
		if not visuals[i].visible:
			visuals[i].visible = true
			_prev[i] = _pose(cars[i])
			_curr[i] = _prev[i]
		var xf: Transform3D = _prev[i].interpolate_with(_curr[i], a)
		_off[i] *= fade
		_off_yaw[i] *= fade
		xf.origin += _off[i]
		if absf(_off_yaw[i]) > 0.0005:
			xf.basis = Basis(xf.basis.y, _off_yaw[i]) * xf.basis
		visuals[i].global_transform = xf
		if visuals[i].has_method("set_trick"):
			visuals[i].set_trick(cars[i].trick_angles())
		visuals[i].sync(cars[i], core.inputs[i], dt)
	world.update_bottles(core.time, player.progress)
	_update_district(dt)
	_update_traffic(dt)
	if _slow > 0.0:
		_slow -= dt / maxf(Engine.time_scale, 0.05)
		Engine.time_scale = 0.35 if _slow > 0.0 else 1.0
	var pxf := visuals[me].global_transform
	_update_tags(pxf.origin)
	match state:
		"intro":
			_intro_cam(pxf)
		"finished":
			var spec := _spectate()
			if spec >= 0:
				cam.view = 0
				cam.follow(visuals[spec].global_transform, cars[spec], dt)
			else:
				cam.orbit(pxf.origin, player.yaw + PI * 0.75 + _end_t * 0.32, 5.6, 1.3, 50.0)
		_:
			cam.view = int(Game.settings.camera)
			cam.follow(pxf, player, dt)

## After our own race is over online, watch the best car that is still driving.
func _spectate() -> int:
	if _end_t < 4.0 or (not is_net and not player.out) or _emitted:
		return -1
	for i in core.rank():
		if i != me and not core.car_done(i):
			return i
	return -1

func _update_traffic(dt: float) -> void:
	for i in traffic_vis.size():
		var v: Node3D = traffic_vis[i]
		var q: Array = core.traffic_at(i)
		var d := absf(wrapf(q[0] - player.s, -track.length * 0.5, track.length * 0.5))
		var gone := core.traffic_gone(i)
		var since: float = core.time - core.traffic_hit[i] if gone else 0.0
		if d > 260.0 or since > 1.6:
			v.visible = false
			continue
		v.visible = true
		if gone:
			# thrown aside: spins away and leaves
			v.global_position += v.get_meta("fly", Vector3.UP) * dt
			v.set_meta("fly", v.get_meta("fly", Vector3.UP) + Vector3.DOWN * 16.0 * dt)
			v.rotate_object_local(Vector3(0.3, 1.0, 0.4).normalized(), 5.0 * dt)
			continue
		var f := track.frame(q[0], q[1])
		if q[2] < 0.0:
			f.basis = f.basis.rotated(f.basis.y.normalized(), PI)
		v.global_transform = f
		v.set_meta("fly", -f.basis.z * 14.0 + Vector3.UP * 7.0 + track.right[int(q[0] / track.step_len()) % track.count] * (9.0 if q[1] > 0.0 else -9.0))
		v.roll(absf(core.traffic[i].v) * dt)

func _update_district(dt: float) -> void:
	if track.districts.is_empty():
		return
	_district_t -= dt
	if _district_t > 0.0:
		return
	_district_t = 0.4
	var d := track.district_at(player.s)
	if d != district and d != "":
		district = d
		if state != "intro":
			hud.toast(UiTheme.upper(d))

func _update_tags(from: Vector3) -> void:
	tags.clear()
	for i in total:
		if i == me or cars[i].out:
			continue
		var p := visuals[i].global_position
		var d := p.distance_to(from)
		if d < 120.0:
			tags.append({"pos": p + Vector3.UP * 1.7, "name": infos[i].name, "color": infos[i].color, "dist": d})

func _intro_cam(pxf: Transform3D) -> void:
	var t := _clock
	cam.h_offset = 0.0
	cam.v_offset = 0.0
	if t < 2.0:
		# fly over the grid
		var f := track.frame(track.length + 26.0 - t * 9.0, -2.0 + t)
		cam.fov = 58.0
		cam.global_position = f.origin + Vector3.UP * (4.6 - t * 1.3)
		cam.look_at(track.frame(track.length - 20.0, 0.0).origin + Vector3.UP, Vector3.UP)
	elif t < 3.7:
		# low pass along the player's flank
		var u := (t - 2.0) / 1.7
		cam.fov = 40.0
		cam.global_position = pxf * Vector3(-3.4, 0.55, lerpf(-4.2, -1.2, u))
		cam.look_at(pxf * Vector3(0, 0.55, lerpf(-0.9, 0.2, u)), Vector3.UP)
	else:
		# settle behind the car
		var u := smoothstep(0.0, 1.0, (t - 3.7) / (INTRO - 3.7))
		cam.fov = lerpf(48.0, 62.0, u)
		cam.global_position = pxf * Vector3(lerpf(2.8, 0.0, u), lerpf(0.7, 1.95, u), lerpf(3.8, 5.5, u))
		cam.look_at(pxf * Vector3(0, 0.95, lerpf(0.0, -7.0, u)), Vector3.UP)
