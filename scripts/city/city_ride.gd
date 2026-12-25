class_name CityRide
extends Node3D
## Free driving in the open city: one car, no laps, no start line. Starts somewhere in Istanbul;
## the HUD shows the district, the distance and a turning minimap.

signal pause_requested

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
var district := ""
var traffic: CityTraffic
var heat := 0
var bust := 0.0
var escape := 0.0
var chase_score := 0
var _backup_toast := -100.0

var _input := CarInput.new()
var _prev := Transform3D.IDENTITY
var _curr := Transform3D.IDENTITY
var _district_t := 0.0
var _look := {}
var _emitted := false
var autopilot := false       # tests: follow the roads by itself
var _ap_target := Vector3.ZERO
var _ap_node := -1

func setup(o: Dictionary, prebuilt_map: CityMap = null) -> void:
	opts = Game.RACE_DEFAULTS.duplicate()
	opts.merge(o, true)
	opts.mode = "serbest"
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
	if bool(opts.get("traffic", true)):
		traffic = CityTraffic.new()
		add_child(traffic)
		traffic.setup(map, player, self)
		minimap.traffic = traffic
	Sfx.ambience({"yagmur": "rain", "firtina": "storm", "kar": "wind"}.get(str(opts.weather), ""))
	district = CityMap.district_of(player.pos.x, player.pos.z)
	place_name = district
	hud.toast(UiTheme.upper(district))

func _exit_tree() -> void:
	Sfx.ambience("")

func _pose() -> Transform3D:
	var f := player.forward()
	var n := (Vector3.UP - f * clampf(player.slope, -0.4, 0.4)).normalized()
	f = (f - n * f.dot(n)).normalized()
	var right := f.cross(n).normalized()
	return Transform3D(Basis(right, n, -f), player.pos)

func _physics_process(_dt: float) -> void:
	if state != "racing":
		return
	_input.skill = false
	if autopilot:
		_drive_self()
	else:
		hud.controls.read(_input)
	player.step(_input, TICK)
	if traffic:
		traffic.step(TICK)
		heat = traffic.heat
		bust = traffic.bust
		escape = traffic.escape
		chase_score = traffic.chase_score
		mode = "kacak" if heat > 0 else "serbest"
	time += TICK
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
	_district_t -= dt
	if _district_t <= 0.0:
		_district_t = 0.5
		var d := CityMap.district_of(player.pos.x, player.pos.z)
		if player.edge >= 0:
			match map.ekind[player.edge]:
				"bridge":
					d = "Boğaziçi Köprüsü"
				"tunnel":
					d = "Dolmabahçe Tüneli"
				"lowbridge":
					d = "Galata Köprüsü" if player.pos.x > -650.0 else "Atatürk Köprüsü"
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
			hud.shout("+%s PUAN" % text)
		"boom":
			var fx := Explosion.new()
			add_child(fx)
			fx.global_position = at
			var d: float = (at as Vector3).distance_to(player.pos)
			Sfx.play("hit_big", clampf(1.4 - d / 120.0, 0.35, 1.0), 0.62)
			cam.add_shake(clampf(1.0 - d / 60.0, 0.15, 0.9))
			Game.vibrate(120)
			hud.toast("POLİS ARACI PATLADI!  +%s PUAN" % UiTheme.num(int(text)))
		"heat":
			hud.toast("ARANMA SEVİYESİ %s" % text)
			Sfx.play("unlock")
		"backup":
			if time - _backup_toast > 12.0:
				_backup_toast = time
				hud.toast("TAKVİYE EKİP GELİYOR")
		"caught":
			hud.toast("YAKALANDIN!  PUANLAR GİTTİ")
			Sfx.music("free")
		"escaped":
			hud.toast("KAÇTIN!  +%s PUAN" % UiTheme.num(int(text)))
			Sfx.play("unlock")
			Sfx.music("free")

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
	var score := player.odo * 0.03 + player.drift_score * 0.02 + (traffic.banked * 0.3 if traffic else 0.0)
	return Career.finish(opts, {"place": 1, "time": time, "score": score, "margin": 0.0, "verdict": "", "hp": 1.0, "left": 0.0, "escaped": false})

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
