extends Node
## Daylight motorways: godot ... res://tests/real_shots.tscn -- <track>[:car[:paint]] t1 t2 …   -> shots/real_<track>_<t>.png ; t "m" = menu
var m: Node
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/real_%s.png" % n)
	print("shot ", n)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var a := OS.get_cmdline_user_args()
	var sp := a[0].split(":")
	Game.first_run = false
	Game.settings = Game.DEFAULTS.duplicate()
	Game.save_enabled = false
	Game.settings.quality = 2
	Game.settings.auto_res = false
	Quality.apply(2)
	m = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	m.fade.modulate.a = 0.0
	if m._fps: m._fps.visible = false
	var car := sp[1] if sp.size() > 1 else "falkon"
	Game.give_car(car)
	Game.car_id = car
	Game.paint = int(sp[2]) if sp.size() > 2 else 6
	Game.owned[car].paint = Game.paint
	m.start_race({"mode": "klasik", "track": sp[0], "laps": 1, "rivals": 3, "level": 1, "weather": "acik", "tod": "gunduz", "knock": true, "skills": true, "traffic": true})
	while m.race == null or m._busy: await frames(1)
	print("build ms ", m.world.build_ms)
	var r: Race = m.race
	r._skip = true
	while r.state != "racing": await frames(1)
	m.fade.modulate.a = 0.0
	var b := AiDriver.new()
	b.setup(r.player, 0.95, 5)
	b.core = r.core
	r.bot = b
	for k in a.slice(1):
		while r.time < float(k) and r.state == "racing": await frames(1)
		await shot("%s_%s" % [sp[0], k])
		print("tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " vram ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1e6))
	get_tree().quit()
