extends Node3D
## Car pictures for the free ride car choice: assets/ui/cars/<id>.png (transparent, 480x270).
##   xvfb-run ... godot --path . --resolution 480x270 res://tests/usr_thumbs.tscn
const PAINT := {"poyraz": 0, "yagiz": 2, "doruk": 4, "kivilcim": 1, "karayel": 9, "falkon": 3, "golge": 8, "atmaca": 5, "yildirim": 6, "zirve": 7, "devriye": 0}

func _ready() -> void:
	get_viewport().transparent_bg = true
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.64, 0.85)
	env.ambient_light_energy = 1.2
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for d: Array in [[Vector3(-30, 50, 0), Color(1.0, 0.86, 0.72), 1.5], [Vector3(-25, -140, 0), Color(0.55, 0.65, 1.0), 0.7]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = d[0]
		l.light_color = d[1]
		l.light_energy = d[2]
		add_child(l)
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 30.0
	cam.position = Vector3(4.6, 1.7, -5.6)
	cam.look_at(Vector3(0, 0.55, -0.1))
	DirAccess.make_dir_recursive_absolute("res://assets/ui/cars")
	var ids: Array = Game.CARS.map(func(c: Dictionary) -> String: return str(c.id)) + ["devriye"]
	for id: String in ids:
		var car := CarVisual.new()
		add_child(car)
		var d := Game.car_def(id)
		car.call("setup_car", {"body": d.body, "paint": Game.PAINTS[PAINT.get(id, 0)], "rim": 0, "stripe": 0, "wing": 0,
			"helmet": Color(0.95, 0.96, 1.0), "police": id == "devriye"}, true)
		car.set_showroom(true)
		car.set_headlights(true)
		for i in 6:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://assets/ui/cars/%s.png" % id)
		car.queue_free()
		await get_tree().process_frame
	get_tree().quit()
