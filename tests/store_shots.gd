extends Node
## Window, 1920x1080: pictures for the store page, shots/store_*.png. Arg: which scene
var m: Node
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/store_%s.png" % n)
	print("shot ", n)
func race(o: Dictionary, name_: String, marks: Array) -> void:
	m.start_race(o)
	while m.race == null or m._busy: await frames(1)
	var r: Race = m.race
	r._skip = true
	while r.state != "racing": await frames(1)
	m.fade.modulate.a = 0.0
	var b := AiDriver.new()
	b.setup(r.player, 0.97, 5)
	b.core = r.core
	b.perfect = 0.5
	r.bot = b
	for k in marks:
		while r.time < k and r.state == "racing": await frames(1)
		if r.state != "racing": break
		await shot("%s_%d" % [name_, int(k)])
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.first_run = false
	Game.settings = Game.DEFAULTS.duplicate()
	Game.save_enabled = false
	Game.settings.quality = 2
	Game.settings.auto_res = false
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	await frames(10)
	m.fade.modulate.a = 0.0
	if m._fps: m._fps.visible = false
	Game.give_car("yildirim")
	Game.car_id = "yildirim"
	Game.paint = 0
	Game.owned.yildirim.paint = 0
	var q := {"mode": "klasik", "laps": 1, "rivals": 3, "level": 1, "weather": "acik", "tod": "aksam", "knock": true, "skills": true, "traffic": true}
	var a := OS.get_cmdline_user_args()
	for s in a:
		match s:
			"menu":
				await shot("menu")
			"kapak":
				m.menu.visible = false
				await frames(4)
				await shot("kapak")
			"garaj":
				m.menu.open_garage()
				await frames(30)
				await shot("garaj")
				(m.menu.screen as GarageScreen).show_tab(1)
				await frames(12)
				await shot("garaj_gelistir")
			"sehir":
				await race(q.merged({"track": "sehir_halic", "tod": "gunduz"}, true), "halic", [4.0, 9.0, 15.0])
			"bogaz":
				await race(q.merged({"track": "bogaz"}, true), "bogaz", [6.0, 11.0])
			"neon":
				await race(q.merged({"track": "neon", "tod": "gece", "weather": "yagmur"}, true), "neon", [6.0, 11.0])
			"kapadokya":
				await race(q.merged({"track": "peribacalari", "tod": "gunduz"}, true), "kapadokya", [5.0, 12.0])
			"polis":
				await race(Career.opts_for("polis_05"), "polis", [5.0, 13.0])
	get_tree().quit()
