extends Node
## Headless: "easy" controls in the open city. The car follows the roads by itself through
## junctions for a minute, a tap before a junction turns there.
var ride: CityRide
var t := 0.0
var log_t := 0.0
var off := 0
var samples := 0
var hits := 0
var turns_asked := 0
var turns_made := 0
var _tap_yaw := 0.0
var _tap_t := -1.0
var _tap_node := -1
var _pass_t := -1.0
var _tap_side := 1
var _last_tap := 0.0
var _saved := ""

func _ready() -> void:
	_saved = str(Game.settings.control)
	Game.settings.control = "easy"
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": false})
	ride.hud.controls.set_active(true)

func _physics_process(dt: float) -> void:
	t += dt
	var p := ride.player
	var q := ride.map.locate(p.pos.x, p.pos.y, p.pos.z, 5.0)
	samples += 1
	if q[0] < 0 or float(q[2]) > ride.map.drive_hw(q[0]) + 0.5:
		off += 1
	if p.ev_hit > 8.0:
		hits += 1
	# every 12 s, tap right shortly before a junction and see whether the car turns
	if _tap_t < 0.0 and t - _last_tap > 7.0 and t > 4.0 and ride._ez_to >= 0:
		var to := ride.map.nodes[ride._ez_to]
		var d := Vector2(to.x - p.pos.x, to.z - p.pos.z).length()
		# tap towards a side road that is really there, early enough to make the turn
		var v := p.vel.length()
		var room := (v * v - 196.0) / 19.0 + 8.0
		var side := _side_road(ride._ez_to, ride._ez_from)
		if side != 0 and d < room + 50.0 and d > room + 5.0:
			ride.hud.controls.shift_lane(side)
			_tap_side = side
			_last_tap = t
			print("  tap side=%d d=%.0f v=%.0f room=%.0f next_flag=%s deg=%d" % [side, d, v, room, ride._ez_turn_next, ride.map.adj[ride._ez_to].size()])
			_tap_t = t
			_tap_yaw = p.yaw
			_tap_node = ride._ez_to
			turns_asked += 1
	if _tap_t >= 0.0 and _pass_t < 0.0 and ride._ez_from == _tap_node:
		_pass_t = t
	if _tap_t >= 0.0 and (t - _tap_t > 9.0 or (_pass_t >= 0.0 and t - _pass_t > 2.5)):
		_pass_t = -1.0
		var dy := wrapf(atan2(-p.vel.x, -p.vel.z) - _tap_yaw, -PI, PI)
		if dy * -_tap_side > 0.6:      # yaw goes down when turning right
			turns_made += 1
		print("  turn asked at %.0f: yaw change %.2f passed=%s from=%d tapnode=%d" % [_tap_t, dy, _pass_t >= 0.0, ride._ez_from, _tap_node])
		_tap_t = -1.0
	log_t -= dt
	if log_t <= 0.0:
		log_t = 10.0
		print("  t=%.0f odo=%.0f speed=%.0f off=%d hits=%d place=%s" % [t, p.odo, p.vel.length() * 3.6, off, hits, ride.place_name])
	if t > 75.0:
		var ok := p.odo > 900.0 and float(off) / samples < 0.03 and hits <= 10 and turns_made >= 1
		print("EASY %s odo=%.0f off=%.3f hits=%d turns=%d/%d" % ["OK" if ok else "FAIL", p.odo, float(off) / samples, hits, turns_made, turns_asked])
		Game.settings.control = _saved
		get_tree().quit(0 if ok else 1)

func _side_road(node: int, came: int) -> int:
	var m := ride.map
	var dir := m.nodes[node] - m.nodes[came]
	dir.y = 0
	dir = dir.normalized()
	var right := Vector3(-dir.z, 0, dir.x)
	for o: int in m.adj[node]:
		var other := m.eb[o] if m.ea[o] == node else m.ea[o]
		if other == came:
			continue
		var d := m.nodes[other] - m.nodes[node]
		d.y = 0
		var x := d.normalized().dot(right)
		if absf(x) > 0.6:
			return 1 if x > 0.0 else -1
	return 0
