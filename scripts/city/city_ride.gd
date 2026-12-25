class_name CityRide
extends Node3D
## Free driving in the open city: one car, no laps, no start line. Starts somewhere in Istanbul;
## the HUD shows the district, the distance and a turning minimap.

signal pause_requested
signal finished(rows: Array, info: Dictionary)

const TICK := RaceCore.TICK

var map: CityMap
var world: CityWorld
var player: CityCar
var visual: CarVisual
var audio: CarAudio
var cam: ChaseCamera
var hud: RaceHud
var minimap: CityMinimap
var opts := {}

# read by the HUD and the main scene
var state := "racing"
var mode := "serbest"
var is_net := false
var total := 1
var cars: Array[CarSim] = []
var standings: Array = []
var tags: Array = []
var time := 0.0
var place_name := "İstanbul"
var repair: CityRepair
var district := ""
var traffic: CityTraffic
var heat := 0
var bust := 0.0
var escape := 0.0
var chase_score := 0
var night := false           # a fugitive's chase night: wanted from the start, ends on escape or arrest
var objective := ""
var title := ""
var chase_phase := ""
var search := []             # [centre, radius] of the police search, for the minimap
var _backup_toast := -100.0
var _cool_toast := -100.0

var _input := CarInput.new()
var _prev := Transform3D.IDENTITY
var _curr := Transform3D.IDENTITY
var _district_t := 0.0
var _look := {}
var _emitted := false
var autopilot := false       # tests: follow the roads by itself
var _ap_target := Vector3.ZERO
var _ap_node := -1

# driving together online: the others' cars, drawn where their phones say they are
class Friend:
	var slot := 0
	var name := ""
	var vis: CarVisual
	var tag: Label3D
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var yaw := 0.0
	var heat := 0
	var shown_pos := Vector3.ZERO
	var shown_yaw := 0.0
	var age := 0.0
	var sim: CarSim            # only for the wheels and lights of its visual

var net: NetClient
var friends := {}            # slot -> Friend
var _grid: Array = []
var _pose_tick := 0

func setup(o: Dictionary, prebuilt_map: CityMap = null) -> void:
	opts = Game.RACE_DEFAULTS.duplicate()
	opts.merge(o, true)
	night = str(opts.get("mode", "")) == "kacak"
	opts.mode = "kacak" if night else "serbest"
	mode = opts.mode
	map = prebuilt_map
	if map == null:
		map = CityMap.new()
		map.build()
	world = CityWorld.new()
	add_child(world)
	world.build(map, str(opts.get("tod", "gece")), str(opts.get("weather", "acik")))
	var my_car := str(opts.get("car", ""))
	var stats := Game.my_stats()
	if my_car != "":
		stats = Game.car_stats(my_car, Game.owned.get(my_car, {}).get("up", {}))
	_look = Game.my_look(my_car)
	player = CityCar.new()
	player.setup_city(stats, map)
	player.ability = Game.ability
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var spot := map.random_spot(rng)
	player.place_at(spot[0], spot[1])
	player.frozen = false
	cars = [player]
	standings = [{"name": Game.settings.player, "is_player": true, "color": Game.paint_color(), "progress": 0.0}]
	cam = ChaseCamera.new()
	add_child(cam)
	cam.current = true
	cam.keep_out = _keep_camera_out
	visual = CarVisual.new()
	add_child(visual)
	visual.call("setup_car", _look, true)
	visual.set_headlights(true)
	audio = CarAudio.new()
	visual.add_child(audio)
	var eng := "v10"
	for c in Game.CARS + [Game.COP_CAR]:
		if c.body == _look.body:
			eng = c.engine
	audio.callv("setup", [true, eng, _look.get("police", false)])
	_prev = _pose()
	_curr = _prev
	visual.global_transform = _curr
	hud = RaceHud.new()
	add_child(hud)
	hud.bind(self)
	hud.pause_pressed.connect(func() -> void: pause_requested.emit())
	hud._map.visible = false
	minimap = CityMinimap.new()
	hud._root.add_child(minimap)
	UiTheme.place(minimap, Vector2(1, 0), Vector2(-RaceHud.PAD - 210, 14), Vector2(210, 210))
	minimap.map = map
	minimap.car = player
	if bool(opts.get("traffic", true)) or night:
		traffic = CityTraffic.new()
		add_child(traffic)
		traffic.setup(map, player, self)
		minimap.traffic = traffic
	repair = CityRepair.new()
	add_child(repair)
	repair.setup(map)
	minimap.repairs = repair.positions()
	if night:
		title = str(opts.get("title", ""))
		objective = Career.kacak_goal_text(str(opts.get("goal", "kac")), int(opts.get("goal_n", 0)))
		traffic.goal_ok = _goal_met
		traffic.start_chase(int(opts.get("heat", 1)))
	Sfx.ambience({"yagmur": "rain", "firtina": "storm", "kar": "wind"}.get(str(opts.weather), ""))
	district = CityMap.district_of(player.pos.x, player.pos.z)
	place_name = district
	hud.toast(UiTheme.upper(objective) if night else UiTheme.upper(district))

func _exit_tree() -> void:
	Sfx.ambience("")

## Online: everybody in the room drives here too, each on their own phone.
func join_net(n: NetClient, grid: Array) -> void:
	net = n
	is_net = true
	_grid = grid
	net.poses.connect(on_poses)
	net.left_city.connect(_friend_gone)
	minimap.friends = friend_dots
	# everybody starts on the same street, one behind the other
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(net.room.get("code", "")))
	var spot := map.random_spot(rng)
	var order := 0
	for k in grid.size():
		if int(grid[k].get("slot", -1)) == int(net.room.get("you", -1)):
			order = k
	var back := Vector3(sin(float(spot[1])), 0.0, cos(float(spot[1])))
	var at: Vector3 = spot[0] + back * 14.0 * order
	var q := map.locate(at.x, at.y, at.z, 6.0)
	if q[0] >= 0:
		at.y = float(q[3])
		player.place_at(at, float(spot[1]))
	var names := []
	for g: Dictionary in grid:
		if int(g.get("slot", -1)) != int(net.room.get("you", -1)):
			names.append(str(g.get("name", "")))
	if not names.is_empty():
		hud.toast("ŞEHİRDE: %s" % UiTheme.upper(", ".join(names)))

func _friend(slot: int) -> Friend:
	if friends.has(slot):
		return friends[slot]
	var g := {}
	for x: Dictionary in _grid:
		if int(x.get("slot", -1)) == slot:
			g = x
	var f := Friend.new()
	f.slot = slot
	f.name = str(g.get("name", "Oyuncu"))
	f.vis = CarVisual.new()
	add_child(f.vis)
	var look := NetConfig.clean_look(g.get("look", {}))
	look["paint"] = Game.PAINTS[clampi(int(g.get("paint", 0)), 0, Game.PAINTS.size() - 1)]
	look["helmet"] = look.paint
	look["police"] = false
	f.vis.call("setup_car", look, false)
	f.vis.set_headlights(true)
	f.tag = Label3D.new()
	f.tag.text = f.name
	f.tag.font_size = 56
	f.tag.outline_size = 12
	f.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.tag.no_depth_test = true
	f.tag.fixed_size = false
	f.tag.pixel_size = 0.012
	f.tag.position = Vector3(0, 2.6, 0)
	f.tag.modulate = look.paint.lightened(0.35)
	f.vis.add_child(f.tag)
	var cs := CityCar.new()
	cs.setup_city(Game.car_stats("falkon"), map)
	f.sim = cs
	friends[slot] = f
	return f

func _friend_gone(slot: int) -> void:
	if friends.has(slot):
		var f: Friend = friends[slot]
		hud.toast("%s ŞEHİRDEN AYRILDI" % UiTheme.upper(f.name))
		f.vis.queue_free()
		friends.erase(slot)

func on_poses(list: Array) -> void:
	var me := int(net.room.get("you", -1)) if net else 0
	for item: Variant in list:
		if not item is Dictionary:
			continue
		var slot := int(item.get("s", -1))
		var q: Variant = item.get("q")
		if slot == me or not q is Array or (q as Array).size() != 7:
			continue
		var f := _friend(slot)
		var first := f.age == 0.0 and f.pos == Vector3.ZERO
		f.pos = Vector3(float(q[0]), float(q[1]), float(q[2]))
		f.yaw = float(q[3])
		f.vel = Vector3(float(q[4]), 0.0, float(q[5]))
		f.heat = int(q[6])
		f.age = 0.0
		if first:
			f.shown_pos = f.pos
			f.shown_yaw = f.yaw

## Draw the others smoothly between their updates, and bump into them.
func _update_friends(dt: float) -> void:
	for slot: int in friends:
		var f: Friend = friends[slot]
		f.age += dt
		var want := f.pos + f.vel * minf(f.age, 0.4)
		var k := 1.0 - exp(-dt * 10.0)
		if f.shown_pos.distance_to(want) > 40.0:
			f.shown_pos = want
		f.shown_pos = f.shown_pos.lerp(want, k)
		f.shown_yaw = lerp_angle(f.shown_yaw, f.yaw, k)
		f.vis.visible = f.shown_pos.distance_to(player.pos) < 600.0
		if not f.vis.visible:
			continue
		var b := Basis(Vector3.UP, f.shown_yaw)
		f.vis.global_transform = Transform3D(b, f.shown_pos)
		f.sim.pos = f.shown_pos
		f.sim.yaw = f.shown_yaw
		f.sim.vel = f.vel
		f.vis.sync(f.sim, _input_none, dt)
		if f.vis.has_method("set_siren"):
			pass
		# a light push apart when the cars touch: each phone moves only its own car
		var d := player.pos - f.shown_pos
		d.y = 0.0
		if d.length() < 3.8 and absf(player.pos.y - f.shown_pos.y) < 2.0:
			var n := d.normalized() if d.length() > 0.01 else Vector3.RIGHT
			player.pos += n * (3.8 - d.length()) * 0.5
			var rel := (player.vel - f.vel).dot(n)
			if rel < 0.0:
				player.vel -= n * rel * 1.2
				if -rel > 6.0:
					cam.add_shake(clampf(-rel / 30.0, 0.1, 0.5))

var _input_none := CarInput.new()

func _send_pose() -> void:
	_pose_tick += 1
	if _pose_tick % 6 != 0 or net == null:
		return
	net.send({"t": "pose", "q": [snappedf(player.pos.x, 0.01), snappedf(player.pos.y, 0.01), snappedf(player.pos.z, 0.01),
		snappedf(player.yaw, 0.001), snappedf(player.vel.x, 0.01), snappedf(player.vel.z, 0.01), heat]})

## For the minimap: [position, colour] of the friends.
func friend_dots() -> Array:
	var out := []
	for slot: int in friends:
		var f: Friend = friends[slot]
		out.append([f.shown_pos, f.tag.modulate])
	return out

func _pose() -> Transform3D:
	var f := player.forward()
	var n := (Vector3.UP - f * clampf(player.slope, -0.4, 0.4)).normalized()
	f = (f - n * f.dot(n)).normalized()
	var right := f.cross(n).normalized()
	return Transform3D(Basis(right, n, -f), player.pos)

func _physics_process(_dt: float) -> void:
	_input.skill = false
	if state != "racing":
		# the night is over: the car rolls to a stop while the police close in
		_input.throttle = 0.0
		_input.steer = 0.0
		_input.brake = 1.0
		_input.nitro = false
	elif autopilot:
		_drive_self()
	else:
		hud.controls.read(_input)
		if Game.settings.control == "easy":
			_easy_drive()
	player.step(_input, TICK)
	if repair and state == "racing":
		match repair.step(player, TICK):
			"start":
				hud.toast("TAMİR EDİLİYOR...")
				Sfx.play("click", 0.6)
			"done":
				hud.shout("ARAÇ ONARILDI")
				Sfx.play("unlock", 0.8)
			"slow":
				hud.toast("TAMİR İÇİN YAVAŞLA")
	if traffic:
		traffic.step(TICK)
		heat = traffic.heat
		bust = traffic.bust
		escape = traffic.escape
		chase_score = traffic.chase_score
		chase_phase = traffic.phase
		search = traffic.search_circle()
		mode = "kacak" if heat > 0 or night else "serbest"
	time += TICK
	if is_net:
		_send_pose()
	standings[0].progress = player.progress
	_prev = _curr
	_curr = _pose()
	if player.ev_hit > 6.0:
		cam.add_shake(clampf(player.ev_hit / 30.0, 0.1, 0.6))
		if OS.has_feature("mobile") and bool(Game.settings.get("vibrate", true)):
			Input.vibrate_handheld(40)
	audio.sync(player, TICK)
	visual.sync(player, _input, 0.0)

func _process(dt: float) -> void:
	var a := Engine.get_physics_interpolation_fraction()
	var xf: Transform3D = _prev.interpolate_with(_curr, a)
	visual.global_transform = xf
	if visual.has_method("set_trick"):
		visual.set_trick(player.trick_angles())
	visual.sync(player, _input, dt)
	cam.view = int(Game.settings.camera)
	cam.follow(xf, player, dt)
	if traffic:
		traffic.present(dt)
	if is_net:
		_update_friends(dt)
	_district_t -= dt
	if _district_t <= 0.0:
		_district_t = 0.5
		var d := map.place_at(player.edge, player.pos)
		if d != district:
			district = d
			place_name = d
			hud.toast(UiTheme.upper(d))

## Called by the city traffic when the police chase changes.
func on_chase(kind: String, text: String, at: Variant = null) -> void:
	match kind:
		"start":
			hud.toast(text)
			hud.shout("POLİS PEŞİNDE!")
			Sfx.music("chase")
		"points":
			hud.shout("+%s" % text)
		"cop_hit":
			# a hard hit that did not finish it: show how much it has left
			var left := int(text)
			hud.toast("POLİS ARACI %s" % ("AĞIR HASARLI" if left <= 35 else "HASAR ALDI"))
			cam.add_shake(0.25)
		"boom":
			var fx := Explosion.new()
			add_child(fx)
			fx.global_position = at
			var d: float = (at as Vector3).distance_to(player.pos)
			Sfx.play("hit_big", clampf(1.4 - d / 120.0, 0.35, 1.0), 0.62)
			cam.add_shake(clampf(1.0 - d / 60.0, 0.15, 0.9))
			Game.vibrate(120)
			hud.toast("POLİS ARACI PATLADI!  +%s KELLE" % UiTheme.num(int(text)))
		"heat":
			hud.toast("ARANMA SEVİYESİ %s" % text)
			Sfx.play("unlock")
		"backup":
			if time - _backup_toast > 12.0:
				_backup_toast = time
				hud.toast("AĞIR EKİP GELİYOR" if text == "heavy" else "TAKVİYE EKİP GELİYOR")
		"heli":
			hud.toast("HELİKOPTER HAVADA!  TÜNELE YA DA KÖPRÜ ALTINA GİR")
		"block":
			hud.toast("İLERİDE BARİKAT VAR, ÇİVİLİ ŞERİT!" if text == "spikes" else "İLERİDE BARİKAT VAR!")
		"block_passed":
			hud.shout("BARİKAT AŞILDI  +%s" % text)
		"spiked":
			hud.toast("LASTİKLER PATLADI!")
			Sfx.play("hit_big", 0.7, 1.3)
		"cooldown":
			if time - _cool_toast > 6.0:
				_cool_toast = time
				hud.toast("İZİNİ KAYBETTİLER  ·  SAKLAN")
		"spotted":
			hud.toast("SENİ GÖRDÜLER!")
		"caught":
			hud.toast("YAKALANDIN!  KELLE ÖDÜLÜ GİTTİ" if not night else "YAKALANDIN!")
			Sfx.music("free")
			if night:
				_finish_night(false)
		"escaped":
			hud.toast("KAÇTIN!  +%s KELLE" % UiTheme.num(int(text)))
			Sfx.play("unlock")
			Sfx.music("free")
			if night:
				_finish_night(true)

## The night's own goal: met once the bounty or the takedowns are there.
func _goal_met() -> bool:
	var n := int(opts.get("goal_n", 0))
	match str(opts.get("goal", "kac")):
		"odul":
			return traffic.chase_score >= n
		"patlat":
			return traffic.takedowns >= n
	return true

func _finish_night(won: bool) -> void:
	if _emitted:
		return
	_emitted = true
	state = "finished"
	traffic.triggers = false
	hud.controls.set_active(false)
	var sum := traffic.summary()
	var bounty := int(sum.get("bounty", 0))
	var start_heat := int(opts.get("heat", 1))
	var line := 3000 * start_heat
	if str(opts.get("goal", "")) == "odul":
		line = int(int(opts.get("goal_n", 0)) * 1.5)
	Game.stats.distance += player.odo / 1000.0
	if won:
		Game.stats.escapes += 1
	Game.save()
	var res := {"place": 1 if won else 2, "time": time, "score": bounty if won else 0, "margin": 0.0,
		"verdict": "kactin" if won else "yakalandin", "hp": player.hp, "left": 0.0, "escaped": won and bounty >= line}
	var rows := [{"pos": 1, "name": Game.settings.player, "color": Game.paint_color(), "is_player": true, "time": time, "best_lap": -1.0, "out": false, "left": false}]
	var info := {"track": "Açık İstanbul", "new_record": false, "mode": "kacak", "is_net": false, "verdict": res.verdict,
		"score": bounty, "opts": opts, "place": res.place, "chase_sum": sum}
	info.merge(Career.finish(opts, res), true)
	# a moment to see it happen before the results
	var t := get_tree().create_timer(1.6)
	await t.timeout
	if is_inside_tree():
		hud.visible = false
		finished.emit(rows, info)

## Pull the camera towards the car until it stands over a road, not inside a building.
func _keep_camera_out(car_at: Vector3, p: Vector3) -> Vector3:
	var q := map.locate(p.x, p.y - 1.5, p.z, 9.0)
	if q[0] >= 0 and float(q[2]) < map.drive_hw(q[0]) + CityMap.WALK + 1.0:
		return p
	var lo := 0.0
	var hi := 1.0
	for k in 5:
		var mid := (lo + hi) * 0.5
		var t := car_at.lerp(p, mid)
		var r := map.locate(t.x, t.y - 1.5, t.z, 9.0)
		if r[0] >= 0 and float(r[2]) < map.drive_hw(r[0]) + CityMap.WALK + 1.0:
			lo = mid
		else:
			hi = mid
	var out := car_at.lerp(p, maxf(lo, 0.25))
	out.y = maxf(out.y, p.y)
	return out

func end_free_ride() -> Dictionary:
	if _emitted:
		return {}
	_emitted = true
	if night:
		return {}        # leaving a chase night half way pays nothing
	var score := player.odo * 0.03 + player.drift_score * 0.02 + (traffic.banked * 0.3 if traffic else 0.0)
	return Career.finish(opts, {"place": 1, "time": time, "score": score, "margin": 0.0, "verdict": "", "hp": 1.0, "left": 0.0, "escaped": false})

# easy driving: the car follows the road; a tap changes lane, a tap before a junction turns there
var _ez_from := -1
var _ez_to := -1
var _ez_next := -1
var _ez_lane := 0
var _ez_turn := 0
var _ez_stuck := 0.0
var _ez_turn_next := false

func _easy_drive() -> void:
	var e := player.edge
	var f := player.forward()
	if e >= 0 and (_ez_to < 0 or not (_ez_to in [map.ea[e], map.eb[e]] and _ez_from in [map.ea[e], map.eb[e]])):
		# on a new road: head for its end in front of the car
		var b := map.eb[e]
		var a := map.ea[e]
		var ahead := b if (map.nodes[b] - player.pos).dot(f) > 0.0 else a
		_ez_from = a if ahead == b else b
		_ez_to = ahead
		_ez_next = -1
	if _ez_to < 0:
		return
	var from := map.nodes[_ez_from]
	var to := map.nodes[_ez_to]
	var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	var dist := Vector2(to.x - player.pos.x, to.z - player.pos.z).length()
	# a lane tap close to a junction says which way to turn there
	var lane: int = hud.controls.lane
	var taps: int = hud.controls.taps
	if taps != _ez_lane:
		var vv := player.vel.length()
		var room := (vv * vv - 196.0) / 19.0 + 8.0      # metres to slow down for a square turn
		if dist < maxf(150.0, room + 60.0):
			_ez_turn = hud.controls.tap_dir
			# too late for this junction (or it has no side road): turn at the next one
			_ez_turn_next = dist < room or map.adj[_ez_to].size() < 3
			if not _ez_turn_next:
				_ez_next = -1
		_ez_lane = taps
	var v0 := player.vel.length()
	if _ez_next < 0 and dist < maxf(80.0, v0 * v0 / 20.0 + 30.0):
		_ez_next = _pick_way(_ez_to, _ez_from, dir, 0 if _ez_turn_next else _ez_turn)
	# a dead end: turn the car round instead of grinding against the barrier
	if _ez_next == _ez_from and dist < 16.0:
		player.place_at(player.pos, player.yaw + PI)
		player.vel = Vector3.ZERO
		var tmp := _ez_from
		_ez_from = _ez_to
		_ez_to = tmp
		_ez_next = -1
		return
	# stuck against something: put the car back on the road, facing the way it was going
	_ez_stuck = _ez_stuck + TICK if v0 < 2.5 and _input.brake < 0.3 else 0.0
	if _ez_stuck > 2.0:
		_ez_stuck = 0.0
		var ab := Vector3(to.x - from.x, 0, to.z - from.z)
		var u := clampf(Vector3(player.pos.x - from.x, 0, player.pos.z - from.z).dot(ab) / maxf(ab.length_squared(), 1.0), 0.05, 0.95)
		var at := from.lerp(to, u)
		var ce := _edge_of(_ez_from, _ez_to)
		if ce >= 0:
			at.y = map.height_at(ce, u if map.ea[ce] == _ez_from else 1.0 - u)
		player.place_at(at, atan2(-ab.x, -ab.z))
		player.vel = Vector3.ZERO
		return
	# past the junction: carry on down the chosen road
	if dist < 7.0 + player.vel.length() * 0.15 and _ez_next >= 0:
		_ez_from = _ez_to
		_ez_to = _ez_next
		_ez_next = -1
		if _ez_turn_next:
			_ez_turn_next = false      # the asked turn is for this next junction
		elif _ez_turn != 0:
			_ez_turn = 0
			hud.controls.lane = 0
		return
	var hw := 5.0
	var cur := _edge_of(_ez_from, _ez_to)
	if cur >= 0:
		hw = map.ehw[cur]
	var offset := float(lane) * maxf(hw - 2.4, 0.0) * 0.7
	var along := Vector3(player.pos.x - from.x, 0, player.pos.z - from.z).dot(dir)
	var L := Vector2(to.x - from.x, to.z - from.z).length()
	var look := along + 9.0 + player.vel.length() * 0.45
	var aim := from + dir * minf(look, L) + right * offset
	var turn := 0.0
	if _ez_next >= 0:
		var nd := Vector3(map.nodes[_ez_next].x - to.x, 0, map.nodes[_ez_next].z - to.z).normalized()
		turn = acos(clampf(nd.dot(dir), -1.0, 1.0))
		if look > L:
			# the lookahead runs into the next road
			aim = to + nd * minf(look - L, 40.0) + Vector3(-nd.z, 0, nd.x) * offset
	var to_aim := aim - player.pos
	var want := atan2(-to_aim.x, -to_aim.z)
	var diff := wrapf(want - player.yaw, -PI, PI)
	var steer := clampf(-diff * 2.6, -1.0, 1.0)
	if player.drifting:
		steer = clampf(steer * 1.3, -1.0, 1.0)
	_input.steer = steer
	# ease off before a sharp turn, unless the player is drifting through it
	var v := player.vel.length()
	var corner := lerpf(60.0, 13.0, clampf(turn / 1.6, 0.0, 1.0))
	var need := (v * v - corner * corner) / 20.0 + 12.0
	if dist < need and v > corner and _input.brake < 0.3:
		_input.throttle = 0.0
		if v > corner + 5.0:
			_input.brake = 0.25
	elif _ez_turn != 0 and not _ez_turn_next and v > corner and dist < need * 1.4 + 20.0 and _input.brake < 0.3:
		# asked to turn and a little late: brake harder to make it
		_input.throttle = 0.0
		_input.brake = 0.28
	if absf(diff) > 0.9 and v > 18.0 and _input.brake < 0.3:
		_input.throttle = 0.3

## The road out of a junction: the one on the asked side, or the straightest.
func _pick_way(node: int, came: int, dir: Vector3, side: int) -> int:
	var right := Vector3(-dir.z, 0, dir.x)
	var best := -1
	var score := -1.0e9
	for o: int in map.adj[node]:
		var other := map.eb[o] if map.ea[o] == node else map.ea[o]
		if other == came and map.adj[node].size() > 1:
			continue
		var d := Vector3(map.nodes[other].x - map.nodes[node].x, 0, map.nodes[other].z - map.nodes[node].z).normalized()
		if d.dot(dir) < -0.4 and map.adj[node].size() > 2:
			continue          # never a hairpin back
		var sc := d.dot(dir) if side == 0 else d.dot(right) * float(side)
		if sc > score:
			score = sc
			best = other
	if side != 0 and score < 0.3:
		return _pick_way(node, came, dir, 0)      # nothing on that side: carry on
	return best if best >= 0 else came

func _edge_of(u: int, v: int) -> int:
	for e: int in map.adj[u]:
		if map.ea[e] == v or map.eb[e] == v:
			return e
	return -1

## Test driver: heads for the next junction, then takes a random road from there.
func _drive_self() -> void:
	if _ap_node < 0 or Vector2(player.pos.x - _ap_target.x, player.pos.z - _ap_target.z).length() < 12.0:
		var e := player.edge
		if e < 0:
			e = 0
		var a := map.ea[e]
		var b := map.eb[e]
		var f := player.forward()
		var to_b := map.nodes[b] - player.pos
		var nxt := b if to_b.dot(f) > 0.0 else a
		if _ap_node >= 0 and Vector2(player.pos.x - map.nodes[_ap_node].x, player.pos.z - map.nodes[_ap_node].z).length() < 14.0:
			# at a junction: pick a road that does not go straight back
			var options := []
			for o: int in map.adj[_ap_node]:
				var other := map.eb[o] if map.ea[o] == _ap_node else map.ea[o]
				var d := map.nodes[other] - map.nodes[_ap_node]
				if Vector2(d.x, d.z).normalized().dot(Vector2(f.x, f.z)) > -0.5:
					options.append(other)
			nxt = options[randi() % options.size()] if not options.is_empty() else nxt
		_ap_node = nxt
		_ap_target = map.nodes[nxt]
	var f2 := player.forward()
	var to := _ap_target - player.pos
	var want := atan2(-to.x, -to.z)
	var diff := wrapf(want - player.yaw, -PI, PI)
	_input.steer = clampf(-diff * 2.2, -1.0, 1.0)
	var v := player.vel.length()
	var dist := Vector2(to.x, to.z).length()
	var limit := 52.0 if dist > 90.0 else 20.0
	_input.throttle = 1.0 if v < limit and absf(diff) < 1.0 else 0.4
	_input.brake = 1.0 if v > limit + 4.0 or (absf(diff) > 0.7 and v > 16.0) else 0.0
	_input.nitro = false
	_input.reset = false
	f2 = f2
