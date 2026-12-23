class_name NetPredictor
extends RefCounted
## Client-side prediction: runs the shared RaceCore ahead of the server and corrects it with snapshots.

var core: RaceCore
var me := 0
var net: NetClient
var synced := false
var margin := 0.0           # how early our inputs reach the server, in ticks
var target_margin := 3.0
var corrections := 0        # statistics for tests
var err_sum := 0.0
var err_max := 0.0

var _hist := {}
var _low := 99.0
var _low_n := 0
var _adjust_wait := 0

func setup(c: RaceCore, my_car: int, n: NetClient) -> void:
	core = c
	me = my_car
	net = n

## How many simulation ticks to run this frame: normally 1, sometimes 0 or 2 to stay in step with the server.
func steps_now() -> int:
	if not synced:
		return 0
	_adjust_wait -= 1
	if _adjust_wait <= 0 and _low_n >= 10:
		var m := _low
		_low = 99.0
		_low_n = 0
		if m < 1.0:
			target_margin = minf(target_margin + 0.5, 8.0)   # jittery connection: keep more reserve
			_adjust_wait = 6
			return 2 if m > -4.0 else 4
		if m > target_margin + 2.0:
			target_margin = maxf(target_margin - 0.1, 2.0)
			_adjust_wait = 6
			return 0
	return 1

func advance(inp: CarInput) -> void:
	var t := core.tick
	var v := inp.pack()
	_hist[t] = v
	core.inputs[me].unpack(v)
	if t == NetConfig.GO_TICK:
		core.go()
	core.step()
	if t % (3 if net.relayed else 2) == 0:
		_send(t)

func _send(t: int) -> void:
	var b := PackedByteArray()
	var n := 0
	b.resize(6)
	b[0] = 2
	b.encode_u32(1, t)
	for k in range(t, t - (12 if net.relayed else 6), -1):
		if not _hist.has(k):
			break
		var v: int = _hist[k]
		b.append(v & 255)
		b.append((v >> 8) & 255)
		b.append((v >> 16) & 255)
		n += 1
	b[5] = n
	net.send_input(b)

## Applies a snapshot and replays our own newer inputs on top of it.
func on_snapshot(data: PackedByteArray) -> void:
	var b := StreamPeerBuffer.new()
	b.data_array = data
	b.get_u8()
	margin = b.get_8()
	var ahead := core.tick
	var before := core.cars[me].pos
	core.read_state(b)
	var base := core.tick
	var gap := ahead - base
	if not synced or gap < -2 or gap > 60:
		# first contact or a long pause: jump to where the server will be when our input arrives
		synced = true
		gap = clampi(int(ceil(net.rtt * 0.06)) + 5, 5, 45)
		_hist.clear()
		_low_n = 0
		_low = 99.0
		_adjust_wait = 30
	else:
		_low = minf(_low, margin)
		_low_n += 1
	for k in _hist.keys():
		if k < base:
			_hist.erase(k)
	for k in gap:
		var t := core.tick
		if _hist.has(t):
			core.inputs[me].unpack(_hist[t])
		if t == NetConfig.GO_TICK:
			core.go()
		core.step()
	var e := before.distance_to(core.cars[me].pos)
	corrections += 1
	err_sum += e
	err_max = maxf(err_max, e)
