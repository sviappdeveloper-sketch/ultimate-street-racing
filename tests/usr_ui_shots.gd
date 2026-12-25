extends Node
## Renders: opening, garage (cars, upgrades, turned car), free ride car choice -> shots/ui6_*.png
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/ui6_%s.png" % n)
func _ready() -> void:
	Game.first_run = false
	Game.save_enabled = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	for t in [0.35, 0.9, 1.6]:
		await get_tree().create_timer(t - (0.0 if t == 0.35 else (0.35 if t == 0.9 else 0.9))).timeout
		await shot("intro_%d" % int(t * 10))
	while m.menu == null: await frames(1)
	await frames(30)
	await shot("menu")
	m.menu.open_garage()
	await frames(30)
	await shot("garage_cars")
	GarageScreen.spin = Vector2(2.6, 1.6)
	GarageScreen.spin_ms = Time.get_ticks_msec()
	await frames(10)
	await shot("garage_turned")
	(m.menu.screen as GarageScreen).show_tab(1)
	await frames(10)
	await shot("garage_up")
	m.menu.screen.press_back()
	await frames(20)
	m.menu.open_quick(true)
	await frames(20)
	await shot("free")
	get_tree().quit()
