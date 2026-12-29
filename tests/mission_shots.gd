extends Node
## Pictures of a target night: -- <goal> <heat> <seed>
func _ready() -> void:
	Game.save_enabled = false
	var a := OS.get_cmdline_user_args()
	var map := CityMap.new()
	map.build_country()
	var world := CityWorld.new()
	world.build(map, "aksam", "acik")
	var ride := CityRide.new()
	add_child(ride)
	ride.setup({"mode": "kacak", "goal": a[0], "goal_n": 1, "heat": int(a[1]), "seed": int(a[2]), "car": "doruk", "tod": "aksam", "weather": "acik"}, map, world)
	ride.autopilot = true
	ride.set_process(false)
	ride.set_physics_process(false)
	var marks := [3.0]
	var shot := 0
	var near := false
	var picked := false
	for i in 60 * 170:
		if ride.state != "racing": break
		ride._physics_process(1.0 / 60.0)
		var d := ride.mission.distance()
		var snap := false
		if shot == 0 and ride.time > 4.0: snap = true
		elif shot == 1 and d < 75.0: snap = true
		elif shot == 2 and (ride.mission.stage == 1 or a[0] == "yaris") and d < 300.0 and ride.time > 20.0: snap = true
		elif shot == 3 and ride.mission._woken and d < 80.0: snap = true
		if snap:
			for k in 12:
				ride._physics_process(1.0 / 60.0)
				ride._process(1.0 / 60.0)
			ride.hud.queue_redraw() if ride.hud.has_method("queue_redraw") else null
			for k in 4: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/mission_%s_%d.png" % [a[0], shot])
			shot += 1
	get_tree().quit()
