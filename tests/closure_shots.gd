extends Node
## Window: a dead end and a closed side street on a city race route, /tmp/cl_*.png.
var ride: CityRide
var t := 0.0
var shots := 0

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "gece", "traffic": false})
	var m := ride.map
	for i in m.nodes.size():
		if m.adj[i].size() == 1:
			var e: int = m.adj[i][0]
			var other := m.eb[e] if m.ea[e] == i else m.ea[e]
			var a := m.nodes[other]
			var b := m.nodes[i]
			var d := (b - a)
			d.y = 0
			var p := b - d.normalized() * 11.0
			p.y = b.y
			ride.player.place_at(p, atan2(-d.x, -d.z))
			ride.player.vel = Vector3.ZERO
			print("dead end at ", b)
			break

func _process(dt: float) -> void:
	t += dt
	ride.player.vel = Vector3.ZERO
	if shots == 0 and t > 2.4:
		get_viewport().get_texture().get_image().save_png("/tmp/cl_deadend_a.png")
		shots = 1
	if shots == 1 and t > 2.75:
		get_viewport().get_texture().get_image().save_png("/tmp/cl_deadend_b.png")
		shots = 2
		get_tree().quit()
