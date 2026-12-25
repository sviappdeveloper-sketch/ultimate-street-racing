extends Node
## Window: a repair stop from the road, /tmp/rs.png.
var ride: CityRide
var t := 0.0

func _ready() -> void:
	ride = CityRide.new()
	add_child(ride)
	ride.setup({"mode": "serbest", "car": "karayel", "tod": "aksam", "traffic": false})
	var s: Array = ride.repair.spots[1]
	var p: Vector3 = s[0]
	var d: Vector3 = s[1]
	ride.player.place_at(p - d * 30.0, atan2(-d.x, -d.z))

func _process(dt: float) -> void:
	t += dt
	ride.player.vel = Vector3.ZERO
	if t > 2.5:
		get_viewport().get_texture().get_image().save_png("/tmp/rs.png")
		get_tree().quit()
