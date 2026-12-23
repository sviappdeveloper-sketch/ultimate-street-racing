extends Node
## Load: N rooms with 4 clients each against ws://127.0.0.1:18081. Args: rooms seconds
var nets: Array[NetClient] = []
var preds := {}
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var hosts := []
	for r in int(a[0]):
		var h := NetClient.new(); add_child(h); nets.append(h); hosts.append(h)
		h._connect("ws://127.0.0.1:18081", {"t": "create", "name": "H", "paint": 0, "o": {"laps": 5}})
		while h.state != "lobby": await get_tree().physics_frame
		for k in 3:
			var n := NetClient.new(); add_child(n); nets.append(n)
			n._connect("ws://127.0.0.1:18081", {"t": "join", "code": h.room.code, "name": "P"})
			while n.state != "lobby": await get_tree().physics_frame
			n.set_ready(true)
	await get_tree().create_timer(0.5).timeout
	for n in nets:
		n.race_starting.connect(func(_m: Dictionary) -> void: n.send({"t": "loaded"}))
		n.snapshot.connect(func(d: PackedByteArray) -> void: preds[n] = [d.decode_u32(2), preds.get(n, [0, 0])[1] + 1])
	for h in hosts: h.start()
	await get_tree().create_timer(float(a[1])).timeout
	var c := 0
	for n in preds: c += preds[n][1]
	print("clients ", nets.size(), "  snapshots/s per client ", snappedf(c / float(a[1]) / nets.size(), 0.1))
	get_tree().quit()
func _physics_process(_dt: float) -> void:
	for n in preds:
		var t: int = preds[n][0] + 6
		if Engine.get_physics_frames() % 2 == 0:
			var b := PackedByteArray([2, 0, 0, 0, 0, 1, 127, 15, 0]); b.encode_u32(1, t); n.send_input(b)
