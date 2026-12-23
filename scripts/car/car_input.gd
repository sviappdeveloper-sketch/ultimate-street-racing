class_name CarInput
extends RefCounted
## One tick of player intent. This is all a client ever sends to the server (anti-cheat).
var steer := 0.0     # -1 left .. +1 right
var throttle := 0.0  # 0..1
var brake := 0.0     # 0..1, held with steering at speed = drift
var nitro := false
var reset := false
