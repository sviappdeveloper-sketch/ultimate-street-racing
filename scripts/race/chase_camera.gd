class_name ChaseCamera
extends Camera3D

var mode := "chase"   # chase | orbit | intro
var view := 0         # 0 near, 1 far, 2 bonnet
var _yaw := 0.0
var _shake := 0.0
var _t := 0.0
var _fov := 66.0
var _dist := 5.6
var _roll := 0.0
var _first := true
var _noise := FastNoiseLite.new()

var keep_out := Callable()   # open city: (car, camera) -> camera moved out of the buildings

func _ready() -> void:
	near = 0.15
	far = 3000.0
	_noise.frequency = 1.0

func snap() -> void:
	_first = true

func add_shake(a: float) -> void:
	if Game.settings.get("shake", true):
		_shake = minf(1.0, _shake + a)

func follow(xf: Transform3D, sim: CarSim, dt: float) -> void:
	_t += dt
	var v := sim.vel.length()
	var kv := clampf(v / 90.0, 0.0, 1.2)
	var target_yaw := sim.yaw
	if v > 8.0:
		# look towards where the car is travelling, so drifts show the flank
		var travel := atan2(-sim.vel.x, -sim.vel.z)
		target_yaw = lerp_angle(sim.yaw, travel, 0.55)
	if _first:
		_yaw = target_yaw
	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-9.0 * dt))
	if view == 2:
		_bonnet(xf, sim, dt, kv)
		return
	var dist := (5.5 if view == 0 else 7.6) + kv * 0.5 + (0.9 if sim.nitro_on else 0.0)
	var f := 62.0 + kv * 14.0 + (11.0 if sim.nitro_on else 0.0)
	if _first:
		_dist = dist
		_fov = f
		_first = false
	_dist = lerpf(_dist, dist, 1.0 - exp(-4.0 * dt))
	_fov = lerpf(_fov, f, 1.0 - exp(-(6.0 if sim.nitro_on else 3.0) * dt))
	fov = _fov
	var fw := Vector3(-sin(_yaw), 0, -cos(_yaw))
	var slope: float = sim.track.tan[sim.idx].y if sim.track != null else float(sim.get("slope") if sim.get("slope") != null else 0.0)
	fw.y = slope
	fw = fw.normalized()
	var p := xf.origin - fw * _dist + Vector3.UP * ((1.95 if view == 0 else 2.7) - kv * 0.2 + clampf(sim.vy, 0.0, 6.0) * 0.05)
	if sim.track == null:
		# open city: no barriers, the city keeps the camera out of the buildings
		p.y = maxf(p.y, xf.origin.y + 0.7)
		if keep_out.is_valid():
			p = keep_out.call(xf.origin, p)
		var look_c := xf.origin + fw * 7.0 + Vector3.UP * 0.95
		global_position = p
		look_at(look_c, Vector3.UP)
		_roll = lerpf(_roll, -sim.steer * kv * 0.035, 1.0 - exp(-5.0 * dt))
		rotate_object_local(Vector3.FORWARD, _roll)
		_apply_shake(sim, dt, kv)
		return
	# keep the camera inside the barriers
	var pr := sim.track.project(p, sim.idx)
	var lim: float = sim.track.half_width(pr[0]) - 0.35
	if absf(pr[1]) > lim:
		p -= sim.track.right[pr[3]] * (pr[1] - signf(pr[1]) * lim)
	p.y = maxf(p.y, sim.track.frame(pr[0], 0.0).origin.y + 0.7)
	var look := xf.origin + fw * 7.0 + Vector3.UP * 0.95
	global_position = p
	look_at(look, Vector3.UP)
	_roll = lerpf(_roll, -sim.steer * kv * 0.035, 1.0 - exp(-5.0 * dt))
	rotate_object_local(Vector3.FORWARD, _roll)
	_apply_shake(sim, dt, kv)

func _apply_shake(sim: CarSim, dt: float, kv: float) -> void:
	_shake = maxf(0.0, _shake - dt * 1.8)
	var a := _shake * _shake * 0.16 + (0.010 if sim.nitro_on else 0.0) + maxf(kv - 0.75, 0.0) * 0.008
	if a > 0.0001 and Game.settings.get("shake", true):
		h_offset = _noise.get_noise_2d(_t * 26.0, 0.0) * a
		v_offset = _noise.get_noise_2d(0.0, _t * 26.0) * a
	else:
		h_offset = 0.0
		v_offset = 0.0

func _bonnet(xf: Transform3D, sim: CarSim, dt: float, kv: float) -> void:
	_first = true
	_fov = lerpf(_fov, 72.0 + kv * 12.0 + (9.0 if sim.nitro_on else 0.0), 1.0 - exp(-4.0 * dt))
	fov = _fov
	global_transform = Transform3D(xf.basis, xf * Vector3(0.0, 1.02, -0.95))
	rotate_object_local(Vector3.RIGHT, -0.05)
	_apply_shake(sim, dt, kv * 0.7)

func orbit(center: Vector3, angle: float, dist: float, height: float, f := 45.0) -> void:
	h_offset = 0.0
	v_offset = 0.0
	fov = f
	global_position = center + Vector3(sin(angle) * dist, height, cos(angle) * dist)
	look_at(center + Vector3.UP * 0.55, Vector3.UP)
