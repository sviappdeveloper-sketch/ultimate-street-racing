class_name AiDriver
extends RefCounted
## Produces the same CarInput a human would. The AI never cheats the physics.

var sim: CarSim
var skill := 0.95
var pace := 1.0          # soft catch-up factor, set by the race
var inp := CarInput.new()
var _rng := RandomNumberGenerator.new()
var _bias := 0.0
var _bias_t := 0.0
var _avoid := 0.0
var perfect := 0.3       # chance of a perfect nitro
var lane := 0.0          # easy driving: lateral wish in metres, replaces the random wander
var use_lane := false
var core: RaceCore       # optional: sees traffic, strips and road blocks
var hunt: CarSim         # police: the car to chase and ram
var _skill_t := 6.0
var _nitro := false
var _perfect_at := 99.0
var _drive_t := 0.0
var _nitro_from := 0.0    # rivals do not all fire their nitro off the line

func setup(s: CarSim, sk: float, rng_seed: int) -> void:
	sim = s
	skill = sk
	_rng.seed = rng_seed
	_bias = _rng.randf_range(-1.5, 1.5)
	_nitro_from = _rng.randf_range(4.0, 13.0)

func tick(cars: Array[CarSim], dt: float) -> CarInput:
	var t := sim.track
	var v := maxf(sim.vel.length(), 1.0)
	_bias_t -= dt
	if not sim.frozen:
		_drive_t += dt
	if use_lane:
		_bias = lane
	elif _bias_t <= 0.0:
		_bias_t = _rng.randf_range(2.0, 5.0)
		_bias = _rng.randf_range(-1.8, 1.8)
	# steer round slower cars ahead
	var want := 0.0
	for c in cars:
		if c == sim:
			continue
		var gap := c.progress - sim.progress
		var close := v - c.vel.length()
		if gap > 0.0 and gap < 9.0 + maxf(close, 0.0) * 1.6 and absf(c.lateral - sim.lateral) < 2.7 and close > -1.5:
			var room_r := t.half_width(c.s) - c.lateral
			var room_l := t.half_width(c.s) + c.lateral
			want = (c.lateral + 3.0 if room_r > room_l else c.lateral - 3.0) - sim.lateral
	if core != null:
		for o in core.obstacles_ahead(sim, 14.0 + v * 1.5):
			if absf(o[1] - sim.lateral) < 3.1:
				var hw := t.half_width(sim.s)
				want = (o[1] + 3.7 if hw - o[1] > hw + o[1] else o[1] - 3.7) - sim.lateral
				break
	if hunt != null:
		var hg := hunt.progress - sim.progress
		if hg > -12.0 and hg < 55.0:
			want = hunt.lateral - sim.lateral
	_avoid = lerpf(_avoid, want, 1.0 - exp(-4.0 * dt))
	# pure pursuit towards the racing line
	var look := 9.0 + v * 0.34
	var i := int(t.wrap_s(sim.s + look) / t.step_len()) % t.count
	var lim := t.hw[i] - 1.9
	var lat := clampf(t.ideal[i] * (0.35 if use_lane else 0.8) + _bias + _avoid, -lim, lim)
	var target := t.pos[i] + t.right[i] * lat
	var to := target - sim.pos
	var want_yaw := atan2(-to.x, -to.z)
	var err := wrapf(want_yaw - sim.yaw, -PI, PI)
	inp.steer = clampf(-err * 5.0, -1.0, 1.0)
	# slowest corner ahead that we must already brake for
	var cap := sim.vmax * 2.0
	var tightest := 0.0
	var d := 0.0
	while d < 40.0 + v * 1.7:
		var k := absf(t.curv[int(t.wrap_s(sim.s + d) / t.step_len()) % t.count])
		tightest = maxf(tightest, k)
		var vc := corner_speed(k) * skill * pace
		cap = minf(cap, sqrt(vc * vc + 2.0 * 24.0 * maxf(d - 6.0, 0.0)))
		d += 8.0
	inp.throttle = 1.0 if v < cap else 0.0
	inp.brake = clampf((v - cap - 1.5) * 0.25, 0.0, 1.0)
	if inp.brake > 0.28:
		inp.brake = inp.brake if absf(inp.steer) < 0.35 else 0.28  # do not start drifts by accident
	if v > sim.vmax * skill * pace and not sim.nitro_on:
		inp.throttle = 0.35
	# tap to start, sometimes a well-timed second tap
	inp.nitro = false
	if sim.nitro_level == 0:
		if _drive_t > _nitro_from and sim.nitro > 55.0 and tightest < 0.004 and v > 25.0:
			inp.nitro = not _nitro
			_perfect_at = _rng.randf_range(0.7, 0.9) if _rng.randf() < perfect else 99.0
	elif sim.nitro_t > _perfect_at and not sim.nitro_locked:
		inp.nitro = not _nitro
	_nitro = inp.nitro
	if hunt != null:
		var g := hunt.progress - sim.progress
		if g < 2.0:                      # in front of the target: slow down and get in its way
			inp.throttle = 0.35 if sim.vel.length() > hunt.vel.length() * 0.92 else 1.0
			inp.nitro = false
			if g < -14.0:
				inp.brake = maxf(inp.brake, 0.27)
	_use_skill(cars, dt)
	return inp

func _use_skill(cars: Array[CarSim], dt: float) -> void:
	inp.skill = false
	_skill_t -= dt
	if sim.ability == "" or sim.ab_cd > 0.0 or _skill_t > 0.0 or sim.frozen:
		return
	var go := false
	match sim.ability:
		"sok":
			go = _car_within(cars, 10.0, 70.0)
		"civi":
			go = _car_within(cars, -45.0, -8.0)
		"kalkan":
			go = _car_within(cars, -14.0, 14.0)
		"turbo":
			go = sim.nitro < 25.0 and absf(sim.track.curv[sim.idx]) < 0.004
	if go:
		inp.skill = true
		_skill_t = _rng.randf_range(3.0, 11.0)

func _car_within(cars: Array[CarSim], a: float, b: float) -> bool:
	for c in cars:
		if c != sim and not c.out and c.is_cop != sim.is_cop or c != sim and not c.out and not sim.is_cop and hunt == null:
			var g := c.progress - sim.progress
			if g > a and g < b:
				return true
	return false

## Highest speed at which the steering can still follow curvature k.
func corner_speed(k: float) -> float:
	if k < 0.0015:
		return 200.0
	# yaw rate available: lerp(1.7, 0.52, v / 85) * handling * margin = v * k
	var m := sim.handling * 0.86
	return 1.7 * m / (k + (1.7 - 0.52) * m / 85.0)
