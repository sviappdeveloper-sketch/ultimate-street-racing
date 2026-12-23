class_name CarInput
extends RefCounted
## One tick of player intent. This is all a client ever sends to the server (anti-cheat).
var steer := 0.0     # -1 left .. +1 right
var throttle := 0.0  # 0..1
var brake := 0.0     # 0..1; brake + steering at speed = drift, two quick taps = flat spin
var nitro := false   # button state; the simulation reacts to the press, not to holding
var reset := false
var skill := false   # special skill, reacts to the press

func pack() -> int:
	return (int(round(clampf(steer, -1.0, 1.0) * 127.0)) + 127) | (int(round(clampf(throttle, 0.0, 1.0) * 15.0)) << 8) \
		| (int(round(clampf(brake, 0.0, 1.0) * 15.0)) << 12) | (int(nitro) << 16) | (int(reset) << 17) | (int(skill) << 18)

func unpack(v: int) -> CarInput:
	steer = clampf(((v & 255) - 127) / 127.0, -1.0, 1.0)
	throttle = ((v >> 8) & 15) / 15.0
	brake = ((v >> 12) & 15) / 15.0
	nitro = (v >> 16) & 1
	reset = (v >> 17) & 1
	skill = (v >> 18) & 1
	return self
