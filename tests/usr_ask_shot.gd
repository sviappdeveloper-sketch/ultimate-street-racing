extends Node
## shots/ask_*.png: the quit question, the upgrades panel and a race start
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/ask_%s.png" % n)
func _ready() -> void:
	Game.first_run = false
	Game.save_enabled = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	await get_tree().create_timer(3.0).timeout
	m._ask_quit()
	await get_tree().create_timer(1.5).timeout
	await shot("quit")
	ConfirmBox.current.close()
	GarageScreen.tab = 1
	m.menu.open_garage()
	await get_tree().create_timer(2.0).timeout
	await shot("upgrade")
	m.start_race({"track": str(TrackDefs.all()[3].id), "mode": "klasik", "laps": 2})
	await frames(4)
	while m._busy or m.race == null: await frames(1)
	var r: Node = m.race
	while r.state != "racing" and r.state != "race": 
		await frames(1)
		if r.hud.visible: break
	await get_tree().create_timer(6.0).timeout
	await shot("race")
	get_tree().quit()
