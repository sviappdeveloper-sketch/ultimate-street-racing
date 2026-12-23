extends Node
## Quick look: menu, grid side and a few chase views without playing a race.
func _ready() -> void:
	Game.first_run = false
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await get_tree().process_frame
	for i in 6: await get_tree().process_frame
	m.fade.modulate.a = 0.0
	await shot("menu")
	m.start_race()
	while m.race == null: await get_tree().process_frame
	var r: Race = m.race
	while r._clock < 2.9 and r.state == "intro": await get_tree().physics_frame
	m.fade.modulate.a = 0.0
	await shot("intro")
	r._skip = true
	while r.state != "racing": await get_tree().physics_frame
	for s in [600.0, 1500.0, 2700.0]:
		for k in 4: 
			r.cars[k].place(s + (0.0 if k == 3 else 7.0 + k * 6.0), (k % 2) * 5.0 - 2.5)
			r.cars[k].vel = r.cars[k].forward() * 60.0
		r.cam.snap()
		for i in 5: await get_tree().physics_frame
		await shot("s%d" % int(s))
	get_tree().quit()
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/look_%s.png" % n)
