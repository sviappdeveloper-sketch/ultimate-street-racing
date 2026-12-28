extends Node
## Renders the studio garage: shots/g7_*.png
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/g7_%s.png" % n)
func _ready() -> void:
	Game.first_run = false
	Game.save_enabled = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	await frames(10)
	GarageScreen.tab = 0
	GarageScreen.spin = Vector2(2.3, 0.1)
	m.menu.open_garage()
	await frames(20)
	await shot("a")
	var g: GarageScreen = m.menu.screen
	g.step_car(1)
	g.step_car(1)
	g.step_car(1)
	await frames(15)
	await shot("b")
	GarageScreen.spin = Vector2(2.4, 0.6)
	GarageScreen.spin_ms = Time.get_ticks_msec()
	await frames(10)
	await shot("c")
	g.show_tab(1)
	await frames(15)
	await shot("d")
	get_tree().quit()
