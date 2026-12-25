class_name CityCar
extends CarSim
## A car driving freely in the open city: no race line, the buildings beside the roads are the walls.
## Everything else (engine, nitro, drift, gears) is CarSim's.

var map: CityMap
var edge := -1              # road under the car
var edge_t := 0.0
var slope := 0.0            # rise per metre along the car's heading
var odo := 0.0              # metres driven
var _last_good := Transform3D.IDENTITY

func setup_city(stats: Dictionary, m: CityMap) -> void:
	setup(stats, null)
	map = m

func place_at(p: Vector3, heading: float) -> void:
	pos = p
	yaw = heading
	vel = Vector3.ZERO
	vy = 0.0
	var q := map.locate(p.x, p.y, p.z, 8.0)
	edge = q[0]
	edge_t = q[1]
	_last_good = Transform3D(Basis(Vector3.UP, yaw), pos)

func _move(dt: float, throttle: float) -> void:
	var before := pos
	pos += vel * dt
	var q := map.locate(pos.x, pos.y, pos.z)
	if q[0] < 0:
		# fell off everything (should not happen): back to the last good spot
		respawn()
		return
	edge = q[0]
	edge_t = q[1]
	var lim: float = map.drive_hw(edge) - HALF_W * 0.9
	if q[2] > lim:
		_wall(q, lim)
	_dead_ends()
	var ground: float = q[3]
	var gvy := (ground - pos.y) / dt
	vy = clampf(gvy, -30.0, 16.0)
	pos.y = ground
	airborne = false
	# slope along the heading, for the body pitch
	var f := forward()
	var ahead := map.locate(pos.x + f.x * 2.0, pos.y, pos.z + f.z * 2.0)
	slope = (float(ahead[3]) - ground) / 2.0 if ahead[0] >= 0 else 0.0
	var moved := Vector2(pos.x - before.x, pos.z - before.z).length()
	odo += moved
	progress += moved
	wrong_way = false
	if q[2] < lim - 0.5 and wreck_t <= 0.0:
		_last_good = Transform3D(Basis(Vector3.UP, yaw), pos)
	_gearbox(throttle, dt)
	_stuck = _stuck + dt if (vel.length() < 2.0 and throttle > 0.5) else 0.0
	if _stuck > 2.5:
		respawn()

## Push back onto the road off the building line, bounce and scrape like the race barriers.
func _wall(q: Array, lim: float) -> void:
	var e: int = q[0]
	var a := map.nodes[map.ea[e]]
	var b := map.nodes[map.eb[e]]
	var centre := a.lerp(b, float(q[1]))
	var out := Vector3(pos.x - centre.x, 0.0, pos.z - centre.z)
	var d := out.length()
	if d < 0.001:
		return
	out /= d
	pos.x -= out.x * (d - lim)
	pos.z -= out.z * (d - lim)
	var into := vel.dot(out)
	if into > 0.0:
		vel -= out * into * 1.3
		vel *= 1.0 - clampf(into * 0.012, 0.0, 0.35)
		if into > 1.5:
			ev_hit = into
			ev_hit_side = signf(out.dot(Vector3(-forward().z, 0.0, forward().x)))
	vel *= 0.996
	# scrape the nose along the wall
	var along := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	if along.dot(forward()) < 0.0:
		along = -along
	var ty := atan2(-along.x, -along.z)
	yaw += wrapf(ty - yaw, -PI, PI) * 0.05
	if ev_hit > 3.0:
		drifting = false
		chain = 0.0
		combo = 1.0

func respawn() -> void:
	pos = _last_good.origin
	yaw = _last_good.basis.get_euler().y
	vel = forward() * 10.0
	vy = 0.0
	drifting = false
	airborne = false
	roll_dir = 0
	spin_t = 0.0
	nitro_level = 0
	nitro_on = false
	_stuck = 0.0
	var q := map.locate(pos.x, pos.y, pos.z, 8.0)
	edge = q[0]
	edge_t = q[1]
	if q[0] >= 0:
		pos.y = q[3]

## Where a road just stops (the edge of the city), the barrier there is a wall.
func _dead_ends() -> void:
	for end: int in [map.ea[edge], map.eb[edge]]:
		if map.adj[end].size() != 1:
			continue
		var n := map.nodes[end]
		var other := map.nodes[map.eb[edge] if end == map.ea[edge] else map.ea[edge]]
		var d := Vector3(other.x - n.x, 0.0, other.z - n.z).normalized()
		var along := Vector3(pos.x - n.x, 0.0, pos.z - n.z).dot(d)
		if along < CityMap.DEAD_END_STOP:
			pos += d * (CityMap.DEAD_END_STOP - along)
			var into := -vel.dot(d)
			if into > 0.0:
				vel += d * into * 1.3
				vel *= 0.8
				if into > 1.5:
					ev_hit = into
