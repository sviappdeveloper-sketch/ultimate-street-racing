class_name RaceCore
extends RefCounted
## The rules and simulation of one race, without nodes. The phone and the server run exactly this code.

const TICK := 1.0 / 60.0
const ELIM_FIRST := 28.0
const ELIM_EVERY := 18.0

var track: TrackData
var cars: Array[CarSim] = []
var inputs: Array[CarInput] = []
var laps := 2
var mode := "klasik"          # klasik | eleme | zaman
var tick := 0
var time := 0.0
var running := false
var finish := PackedFloat32Array()     # race time, -1 = still racing
var best_lap := PackedFloat32Array()
var lap_start := PackedFloat32Array()
var laps_done := PackedInt32Array()
var out_time := PackedFloat32Array()   # elimination time, -1 = still in
var crossings: Array = []              # this tick: [car index, laps completed]
const SAFE_START := 9.0      # no knockdowns while the grid is still packed
var knock := true
var knocked_out := -1                  # this tick: index of an eliminated car

func setup(t: TrackData, count: int, opts: Dictionary, stats: Array) -> void:
	track = t
	laps = clampi(opts.get("laps", t.laps), 1, 5)
	mode = opts.get("mode", "klasik")
	knock = opts.get("knock", true)
	for i in count:
		var c := CarSim.new()
		c.setup(stats[i], t)
		c.grip_mul = 0.72 if opts.get("weather", "acik") == "yagmur" else 1.0
		c.place(t.length - 9.0 - i * 8.0, -3.2 if i % 2 == 0 else 3.2)
		cars.append(c)
		inputs.append(CarInput.new())
		finish.append(-1.0)
		best_lap.append(-1.0)
		lap_start.append(0.0)
		laps_done.append(0)
		out_time.append(-1.0)

func go() -> void:
	running = true
	for c in cars:
		c.frozen = false

func step() -> void:
	crossings.clear()
	knocked_out = -1
	for c in cars:
		c.draft = false
		c.knock = knock and time > SAFE_START
		if c.vel.length() > 35.0:
			for o in cars:
				var g := o.progress - c.progress
				if o != c and not o.out and g > 4.0 and g < 26.0 and absf(o.lateral - c.lateral) < 1.7:
					c.draft = true
	for i in cars.size():
		if not cars[i].out:
			cars[i].step(inputs[i], TICK)
		else:
			cars[i].clear_events()
	for i in cars.size():
		for j in range(i + 1, cars.size()):
			CarSim.collide(cars[i], cars[j])
	tick += 1
	if running:
		time += TICK
		_rules()

func _rules() -> void:
	for i in cars.size():
		if finish[i] >= 0.0 or cars[i].out:
			continue
		var c := cars[i]
		var done := int(floorf(c.progress / track.length))
		if done > laps_done[i]:
			laps_done[i] = done
			var over := c.progress - done * track.length
			var at := time - clampf(over / maxf(c.vel.length(), 1.0), 0.0, TICK)
			var lt := at - lap_start[i]
			lap_start[i] = at
			if best_lap[i] < 0.0 or lt < best_lap[i]:
				best_lap[i] = lt
			crossings.append([i, done])
			if mode != "eleme" and done >= laps:
				finish[i] = at
	if mode == "eleme" and cars.size() > 1:
		var alive := active()
		if alive.size() > 1 and time >= next_elimination():
			var last: int = alive[0]
			for i in alive:
				if cars[i].progress < cars[last].progress:
					last = i
			cars[last].out = true
			out_time[last] = time
			knocked_out = last
			alive.erase(last)
			if alive.size() == 1:
				finish[alive[0]] = time

func active() -> Array:
	var a := []
	for i in cars.size():
		if not cars[i].out:
			a.append(i)
	return a

func next_elimination() -> float:
	return ELIM_FIRST + ELIM_EVERY * (cars.size() - active().size())

func car_done(i: int) -> bool:
	return finish[i] >= 0.0 or cars[i].out

func all_done() -> bool:
	for i in cars.size():
		if not car_done(i):
			return false
	return true

func rank() -> Array:
	var ids := range(cars.size())
	ids.sort_custom(func(a: int, b: int) -> bool:
		if cars[a].out != cars[b].out:
			return not cars[a].out
		if cars[a].out:
			return out_time[a] > out_time[b]
		if (finish[a] >= 0.0) != (finish[b] >= 0.0):
			return finish[a] >= 0.0
		if finish[a] >= 0.0:
			return finish[a] < finish[b]
		return cars[a].progress > cars[b].progress)
	return ids

func write_state(b: StreamPeerBuffer) -> void:
	b.put_u32(tick)
	b.put_float(time)
	b.put_u8(1 if running else 0)
	for i in cars.size():
		b.put_u32(inputs[i].pack())
		cars[i].write_state(b)
		b.put_float(finish[i])
		b.put_float(best_lap[i])
		b.put_float(lap_start[i])
		b.put_float(out_time[i])
		b.put_u8(laps_done[i])

func read_state(b: StreamPeerBuffer) -> void:
	tick = b.get_u32()
	time = b.get_float()
	running = b.get_u8() == 1
	for i in cars.size():
		inputs[i].unpack(b.get_u32())
		cars[i].read_state(b)
		finish[i] = b.get_float()
		best_lap[i] = b.get_float()
		lap_start[i] = b.get_float()
		out_time[i] = b.get_float()
		laps_done[i] = b.get_u8()
