class_name CityMission
extends Node3D
## A chase night with somewhere to go, on the long roads outside the city:
##   paket  fetch the package, then bring it to one or more places before the time runs out
##   yaris  be the first at a far place, against other drivers, with the police behind everyone
## The place itself is watched: extra patrol cars, always with a way through.

signal event(kind: String, text: String)

const RING := 15.0               # metres around the spot that count
const HOLD := 0.7                # seconds inside the ring
const SPEED := [31.0, 32.0, 33.0, 34.0, 35.0]     # average speed the clock allows, per heat
const SLACK := 14.0
const GUARDS := [2, 3, 3, 4, 5]
const LEGS := {"al": Vector2(1100, 1900), "gotur": Vector2(2600, 4200), "yaris": Vector2(5200, 7600)}
const RIVAL_NAMES := ["Siyah 1", "Siyah 2", "Siyah 3"]

class Rival:
	var agent: CityTraffic.Agent
	var name := ""
	var leg := 0                 # index in the route of the node it heads for
	var left := 0.0              # metres to the finish
	var done := false

var map: CityMap
var ride: Node
var player: CityCar
var kind := "paket"
var heat := 1
var stage := 0                   # paket: 0 fetch, 1.. deliver; yaris: 0
var stages := 1
var spot := Vector3.ZERO
var spot_edge := -1
var time_left := 0.0
var active := false
var carrying := false
var place := 1
var rivals: Array[Rival] = []
var rng := RandomNumberGenerator.new()

var _to := PackedFloat32Array()  # metres to the spot, per junction
var _hold := 0.0
var _guards_up := false
var _woken := false
var _guards: Array = []
var _tip_t := 0.0
var _last_beep := 99
var _root: Node3D
var _spin: Node3D
var _full := 1.0
var _route: PackedInt32Array = []
var _icon: Label3D

func setup(m: CityMap, r: Node, kind_: String, n: int, heat_: int, seed_ := 0) -> void:
	map = m
	ride = r
	player = r.player
	kind = kind_
	heat = clampi(heat_, 1, 5)
	stages = 1 if kind == "yaris" else 1 + maxi(n, 1)
	if seed_ != 0:
		rng.seed = seed_
	else:
		rng.randomize()

## Puts the car on a long road and chooses the first place.
func begin() -> void:
	for tries in 40:
		var s := map.random_spot(rng)
		player.place_at(s[0], s[1])
		if _next_spot():
			break
	# face the way to go
	var ahead := next_point(30.0) - player.pos
	if ahead.dot(player.forward()) < 0.0:
		player.place_at(player.pos, player.yaw + PI)
	active = true

func _next_spot() -> bool:
	var want: Vector2 = LEGS.yaris if kind == "yaris" else (LEGS.al if stage == 0 else LEGS.gotur)
	var from := _field(player.pos, player.edge)
	var cands := []
	for e in map.ea.size():
		if map.ekind[e] in CityMap.SPECIAL or map.edge_len(e) < 34.0 or map.nodes[map.ea[e]].y != 0.0 or map.nodes[map.eb[e]].y != 0.0:
			continue
		var d := minf(from[map.ea[e]], from[map.eb[e]]) + map.edge_len(e) * 0.5
		if d >= want.x and d <= want.y:
			cands.append([e, d])
	if cands.is_empty():
		return false
	var c: Array = cands[rng.randi() % cands.size()]
	spot_edge = c[0]
	spot = map.nodes[map.ea[spot_edge]].lerp(map.nodes[map.eb[spot_edge]], 0.5)
	_to = _field(spot, spot_edge)
	_full = float(c[1])
	time_left = _full / float(SPEED[heat - 1]) + SLACK + (8.0 if stage == 0 else 0.0)
	_hold = 0.0
	_guards_up = false
	_woken = false
	_last_beep = 99
	_mark()
	if kind == "yaris":
		_make_rivals()
	return true

## Metres along the roads from a point to every junction (the traffic's own search).
func _field(at: Vector3, e: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(map.nodes.size())
	out.fill(1.0e9)
	if e < 0:
		return out
	var heap: Array = []
	for n: int in [map.ea[e], map.eb[e]]:
		out[n] = Vector2(at.x - map.nodes[n].x, at.z - map.nodes[n].z).length()
		CityTraffic._push(heap, [out[n], n])
	while not heap.is_empty():
		var top: Array = CityTraffic._pop(heap)
		var u: int = top[1]
		if top[0] > out[u] + 0.01:
			continue
		for f: int in map.adj[u]:
			var v := map.eb[f] if map.ea[f] == u else map.ea[f]
			var nd: float = out[u] + map.edge_len(f)
			if nd < out[v]:
				out[v] = nd
				CityTraffic._push(heap, [nd, v])
	return out

## Metres left by road from where a car is.
func distance_from(c: CityCar) -> float:
	if c.edge < 0 or _to.is_empty():
		return c.pos.distance_to(spot)
	if c.edge == spot_edge:
		return c.pos.distance_to(spot)
	var a := map.ea[c.edge]
	var b := map.eb[c.edge]
	return minf(_to[a] + c.pos.distance_to(map.nodes[a]), _to[b] + c.pos.distance_to(map.nodes[b]))

func distance() -> float:
	return distance_from(player)

## The way to the spot as points, from the car on.
func route(limit := 1200.0) -> PackedVector3Array:
	return _way(player, limit)

func _way(c: CityCar, limit: float) -> PackedVector3Array:
	var out := PackedVector3Array([c.pos])
	if c.edge < 0 or _to.is_empty():
		out.push_back(spot)
		return out
	if c.edge != spot_edge:
		var a := map.ea[c.edge]
		var b := map.eb[c.edge]
		var at := a if _to[a] + c.pos.distance_to(map.nodes[a]) < _to[b] + c.pos.distance_to(map.nodes[b]) else b
		var gone := 0.0
		for guard in 200:
			gone += out[-1].distance_to(map.nodes[at])
			out.push_back(map.nodes[at])
			if gone > limit:
				return out
			if at == map.ea[spot_edge] or at == map.eb[spot_edge]:
				break
			var best := -1
			for f: int in map.adj[at]:
				var v := map.eb[f] if map.ea[f] == at else map.ea[f]
				if best < 0 or _to[v] + map.edge_len(f) < _to[best] + map.edge_len(_edge(at, best)):
					best = v
			if best < 0:
				break
			at = best
	out.push_back(spot)
	return out

func _edge(u: int, v: int) -> int:
	for e: int in map.adj[u]:
		if map.ea[e] == v or map.eb[e] == v:
			return e
	return -1

## A point on the way, d metres ahead of the car: what the arrow points at.
func next_point(d: float) -> Vector3:
	return _ahead(_way(player, d + 60.0), d)

static func _ahead(way: PackedVector3Array, d: float) -> Vector3:
	var left := d
	for i in way.size() - 1:
		var l := way[i].distance_to(way[i + 1])
		if l >= left:
			return way[i].lerp(way[i + 1], left / maxf(l, 0.01))
		left -= l
	return way[-1]

func text() -> String:
	if kind == "yaris":
		return "VARIŞA İLK SEN ULAŞ"
	if stage == 0:
		return "PAKETİ AL"
	return "PAKETİ TESLİM ET" if stages == 2 else "TESLİMAT %d/%d" % [stage, stages - 1]

# ---------------------------------------------------------------- one tick

func step(dt: float) -> void:
	if not active:
		return
	time_left -= dt
	var d := distance()
	_step_rivals(dt)
	if kind == "yaris":
		place = 1
		for r in rivals:
			if r.done or r.left < d:
				place += 1
	var beep := int(ceil(time_left))
	if beep <= 10 and beep < _last_beep and beep > 0:
		_last_beep = beep
		event.emit("beep", str(beep))
	if time_left <= 0.0:
		active = false
		event.emit("late", "")
		return
	if not _guards_up and d < 620.0 and (stage > 0 or kind == "yaris"):
		_guards_up = true
		_post_guards()
	if _guards_up and not _woken and d < 210.0:
		_woken = true
		event.emit("wake", "")
	var flat := Vector2(player.pos.x - spot.x, player.pos.z - spot.z).length()
	if flat < RING:
		_hold += dt
		if _hold >= HOLD or kind == "yaris":
			_reached()
	else:
		_hold = maxf(0.0, _hold - dt * 0.5)

func hold() -> float:
	return clampf(_hold / HOLD, 0.0, 1.0)

func _reached() -> void:
	stage += 1
	if kind == "paket" and stage == 1:
		carrying = true
		_next_spot()
		event.emit("picked", "")
		return
	if stage < stages:
		event.emit("dropped", str(stages - stage))
		_clear_guards()
		_next_spot()
		return
	active = false
	carrying = false
	if _root:
		_root.visible = false
	if kind == "yaris" and place > 1:
		event.emit("beaten", str(place))
	else:
		event.emit("done", "")

# ---------------------------------------------------------------- the watched place

## Patrol cars wait on both sides of the spot, one on each edge of the road in turn: a slalom, never a wall.
func _post_guards() -> void:
	var tr: CityTraffic = ride.traffic
	var n: int = GUARDS[heat - 1]
	var ends := [map.ea[spot_edge], map.eb[spot_edge]]
	for k in n:
		# walk out from the spot along the road, to one side and the other
		var way := _walk(ends[k % 2], 34.0 + 26.0 * (k / 2) + 12.0 * (k % 2))
		if way.is_empty():
			continue
		var dir: Vector3 = way[1]
		var hw: float = way[2]
		var right := Vector3(-dir.z, 0, dir.x)
		var side := 1.0 if k % 4 < 2 else -1.0
		var a := tr.post(way[0] + right * side * (hw - 1.7), atan2(-dir.x, -dir.z) + side * 0.5, heat >= 4 and k == 0)
		_guards.append(a)
	event.emit("guards", "")

## A point d metres from the spot, out through one end of its road: [position, direction, half width].
func _walk(end: int, d: float) -> Array:
	var at := spot
	var prev := map.eb[spot_edge] if end == map.ea[spot_edge] else map.ea[spot_edge]
	var node := end
	var left := d
	for guard in 12:
		var to := map.nodes[node]
		var l := at.distance_to(to)
		var dir := Vector3(to.x - at.x, 0, to.z - at.z).normalized()
		if l >= left:
			var e := _edge(prev, node)
			var p := at + dir * left
			return [p, dir, float(map.ehw[e]) if e >= 0 else 8.0]
		left -= l
		at = to
		var nxt := -1
		for f: int in map.adj[node]:
			var v := map.eb[f] if map.ea[f] == node else map.ea[f]
			if v != prev:
				nxt = v
				break
		if nxt < 0:
			return []
		prev = node
		node = nxt
	return []

func _clear_guards() -> void:
	for a: CityTraffic.Agent in _guards:
		a.car.out = true
	_guards.clear()

# ---------------------------------------------------------------- the other drivers

func _make_rivals() -> void:
	if not rivals.is_empty():
		return
	var tr: CityTraffic = ride.traffic
	var n := 2 if heat < 4 else 3
	var f := player.forward()
	var ahead := next_point(30.0) - player.pos
	if ahead.dot(f) < 0.0:
		f = -f
	var right := Vector3(-f.z, 0, f.x)
	for k in n:
		var r := Rival.new()
		r.name = RIVAL_NAMES[k]
		r.agent = tr.racer(["golge", "karayel", "atmaca"][k], heat)
		var p := player.pos + f * (9.0 * (k / 2) - 4.0) - right * (3.6 if k % 2 == 0 else 0.0) - right * 1.8 * (k / 2)
		var q := map.locate(p.x, p.y, p.z, 6.0)
		if q[0] >= 0:
			p.y = float(q[3])
		r.agent.car.place_at(p, atan2(-f.x, -f.z))
		r.agent.prev_xf = tr._pose(r.agent.car)
		r.agent.curr_xf = r.agent.prev_xf
		rivals.append(r)

func _step_rivals(dt: float) -> void:
	if rivals.is_empty():
		return
	var tr: CityTraffic = ride.traffic
	var mine := distance()
	for i in rivals.size():
		var r := rivals[i]
		var c := r.agent.car
		r.left = distance_from(c)
		if r.left < RING and not r.done:
			r.done = true
			event.emit("rival_in", r.name)
		var way := _way(c, 260.0)
		var v := c.vel.length()
		var aim := _ahead(way, 9.0 + v * 0.42)
		var far := _ahead(way, 26.0 + v * 1.25)
		var side := Vector3(-(far.z - c.pos.z), 0, far.x - c.pos.x).normalized()
		aim += side * ([-2.4, 1.6, 3.4][i % 3])
		var to := aim - c.pos
		var diff := wrapf(atan2(-to.x, -to.z) - c.yaw, -PI, PI)
		var bend := absf(wrapf(atan2(-(far.x - c.pos.x), -(far.z - c.pos.z)) - c.yaw, -PI, PI))
		# they are quick, but wait a little when far ahead and hurry when far behind
		var gap := mine - r.left
		var want := (47.0 + 2.2 * heat - i * 1.5) * clampf(1.0 - gap / 1500.0, 0.80, 1.16)
		want = minf(want, lerpf(want, 24.0, clampf((bend - 0.12) / 0.55, 0.0, 1.0)))
		var inp := r.agent.inp
		if r.done:
			want = 12.0
		inp.steer = clampf(-diff * 2.5, -1.0, 1.0)
		inp.throttle = clampf((want - v) * 0.5, 0.0, 1.0)
		inp.brake = clampf((v - want) * 0.2, 0.0, 0.9)
		inp.nitro = false
		c.hp = 1.0
		c.tire_t = 0.0

func standings_text() -> String:
	return "%d/%d" % [place, rivals.size() + 1]

# ---------------------------------------------------------------- the light over the place

func _mark() -> void:
	if _root == null:
		_root = Node3D.new()
		add_child(_root)
		var beam := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 3.2
		cy.bottom_radius = 3.2
		cy.height = 120.0
		cy.cap_top = false
		cy.cap_bottom = false
		beam.mesh = cy
		beam.position.y = 60.0
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nrender_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;\nuniform vec3 col : source_color = vec3(1.0, 0.6, 0.1);\nvarying float h;\nvoid vertex() { h = VERTEX.y / 120.0 + 0.5; }\nvoid fragment() {\n	float rim = abs(dot(normalize(NORMAL), normalize(VIEW)));\n	ALBEDO = col * (0.35 + 0.65 * pow(rim, 1.5)) * (0.9 + 0.1 * sin(TIME * 4.0));\n	ALPHA = pow(1.0 - h, 1.6) * 0.5;\n}\n"
		var bm := ShaderMaterial.new()
		bm.shader = sh
		beam.material_override = bm
		beam.name = "beam"
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(beam)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = RING - 0.55
		tm.outer_radius = RING
		tm.rings = 48
		tm.ring_segments = 4
		ring.mesh = tm
		ring.scale.y = 0.25
		ring.position.y = 0.12
		ring.name = "ring"
		ring.material_override = StandardMaterial3D.new()
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(ring)
		_spin = Node3D.new()
		_spin.position.y = 2.6
		_root.add_child(_spin)
		var box := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(1.5, 1.1, 1.1)
		box.mesh = b
		box.name = "box"
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.62, 0.42, 0.22)
		cm.emission_enabled = true
		cm.emission = Color(0.62, 0.42, 0.22)
		cm.emission_energy_multiplier = 0.45
		box.material_override = cm
		_spin.add_child(box)
		for v: Vector3 in [Vector3(1.52, 0.2, 1.12), Vector3(0.22, 1.12, 1.12)]:
			var tape := MeshInstance3D.new()
			var tb := BoxMesh.new()
			tb.size = v
			tape.mesh = tb
			var t := StandardMaterial3D.new()
			t.albedo_color = UiTheme.ACCENT
			t.emission_enabled = true
			t.emission = UiTheme.ACCENT
			tape.material_override = t
			box.add_child(tape)
	_root.position = spot
	_root.visible = true
	var col := Color(1.0, 0.62, 0.08)
	if kind == "yaris":
		col = Color(0.12, 0.55, 1.0)
	elif stage > 0:
		col = Color(0.15, 1.0, 0.45)
	((_root.get_node("beam") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("col", col)
	var rm := (_root.get_node("ring") as MeshInstance3D).material_override as StandardMaterial3D
	rm.albedo_color = col
	rm.emission_enabled = true
	rm.emission = col
	rm.emission_energy_multiplier = 2.2
	_spin.visible = kind == "paket" and stage == 0

func _process(dt: float) -> void:
	if _spin and _spin.visible:
		_spin.rotation.y += dt * 1.6
