extends Node
## Every car in the garage: shots/ga_<n>.png     godot ... res://tests/usr_garage_all.tscn -- <turn>[,<turn>...]
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func _ready() -> void:
	Game.first_run = false
	Game.save_enabled = false
	seed(4)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	await frames(4)
	GarageScreen.tab = 0
	m.menu.open_garage()
	await frames(4)
	var g: GarageScreen = m.menu.screen
	var a := OS.get_cmdline_user_args()
	var turns: Array = Array((a[0] if a.size() else "0.0,2.4").split(","))
	for i in 10:
		for k in turns.size():
			GarageScreen.spin = Vector2(float(turns[k]), 0.1)
			GarageScreen.spin_ms = Time.get_ticks_msec() + 100000
			await frames(3)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("res://shots/ga_%d_%d.png" % [i, k])
		g.step_car(1)
		await frames(2)
	get_tree().quit()
