extends Node3D
func _ready() -> void:
	get_viewport().transparent_bg = true
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color(0, 0, 0, 0)
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.environment.ambient_light_color = Color(0.5, 0.5, 0.8); e.environment.ambient_light_energy = 0.4
	e.environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	add_child(e)
	var l := DirectionalLight3D.new(); add_child(l); l.rotation_degrees = Vector3(-35, 150, 0); l.light_color = Color(1, 0.8, 0.6); l.light_energy = 0.8
	var c := CarVisual.new(); add_child(c); c.setup(Color(1.0, 0.32, 0.01), true); c.set_showroom(true); c.set_headlights(true)
	var cam := ChaseCamera.new(); add_child(cam); cam.current = true
	cam.orbit(Vector3.ZERO, PI - 0.55, 7.6, 1.0, 40.0)
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/icon_car.png")
	get_tree().quit()
