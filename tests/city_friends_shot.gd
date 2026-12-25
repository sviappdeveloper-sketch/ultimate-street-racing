extends Node
## Window: a friend's car in the shared city, with its name tag and minimap dot. /tmp/cf.png
var ride: CityRide
var t := 0.0
var done := false

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": true})
	var n := NetClient.new()
	add_child(n)
	n.room = {"you": 0}
	ride.join_net(n, [{"slot": 0, "name": "Ali", "paint": 0, "look": {}}, {"slot": 1, "name": "Veli", "paint": 3, "look": {"body": "yildirim"}}])
	ride.net = null          # nothing to send in the test

func _process(dt: float) -> void:
	t += dt
	var p := ride.player.pos - ride.player.forward() * -16.0 + Vector3(-ride.player.forward().z, 0, ride.player.forward().x) * 3.0
	ride.on_poses([{"s": 1, "q": [p.x, p.y, p.z, ride.player.yaw + 0.3, 0.0, 0.0, 0]}])
	if t > 3.0 and not done:
		done = true
		get_viewport().get_texture().get_image().save_png("/tmp/cf.png")
		print("FRIENDS shot, friends=%d" % ride.friends.size())
		get_tree().quit()
