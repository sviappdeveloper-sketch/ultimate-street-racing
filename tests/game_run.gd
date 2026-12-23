extends Node
## Drives the real app: menu -> race with an AI in the player's seat -> results. Args: -- seconds-between-shots
var main: Node
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/game_%s.png" % n)
	print("shot ", n)
func _ready() -> void:
	Game.first_run = false
	Game.race_opts = Game.RACE_DEFAULTS.duplicate()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	while main.menu == null: await get_tree().process_frame
	for i in 12: await get_tree().process_frame
	main.fade.modulate.a = 0.0
	await shot("menu")
	main.start_race()
	while main.race == null: await get_tree().process_frame
	var r: Race = main.race
	for t in [1.0, 2.8, 4.6]:
		while r._clock < t and r.state == "intro": await get_tree().physics_frame
		main.fade.modulate.a = 0.0
		await shot("intro_%d" % int(t * 10))
	while r.state != "racing": await get_tree().physics_frame
	var ai := AiDriver.new()
	ai.setup(r.player, 1.03, 3)
	r.bot = ai
	var marks := [100.0, 185.0, 700.0, 1215.0, 1262.0, 1440.0, 2100.0, 2700.0]
	var nit := false
	for m in marks:
		while r.player.progress < m: await get_tree().physics_frame
		await shot("race_%04d" % int(m))
		print(" pos ", r.race_position, " kmh ", int(r.player.kmh()), " hits t=", r.time)
	while not r.player.nitro_on: await get_tree().physics_frame
	for i in 25: await get_tree().physics_frame
	await shot("nitro")
	while r.state != "finished": await get_tree().physics_frame
	await get_tree().create_timer(1.0).timeout
	await shot("finish")
	while not r._emitted: await get_tree().process_frame
	await get_tree().create_timer(2.0).timeout
	await shot("results")
	print("DONE time ", r.core.finish, " best ", r.core.best_lap)
	get_tree().quit()
