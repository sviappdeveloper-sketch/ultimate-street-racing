extends Node
## The real app as host or guest of an internet room. Args: --net-fb=URL host|guest
func shot(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/net_%s.png" % n)
func secs(t: float) -> void: await get_tree().create_timer(t).timeout
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var guest := "guest" in OS.get_cmdline_user_args()
	Game.first_run = false
	Game.settings = Game.DEFAULTS.duplicate(); Game.settings.player = "Zeynep" if guest else "Ahmet"
	Game.paint = 2 if guest else 0
	Game.race_opts = Game.RACE_DEFAULTS.duplicate(); Game.race_opts.laps = 1; Game.race_opts.weather = "yagmur"; Game.race_opts.tod = "gece"
	var m: Node = load("res://scenes/main.tscn").instantiate(); add_child(m)
	while m.menu == null: await secs(0.1)
	m.open_multiplayer(); await secs(0.3)
	await shot("choose")
	var f := "/tmp/roomcode"
	if guest:
		while not FileAccess.file_exists(f): await secs(0.2)
		m.net.join(FileAccess.get_file_as_string(f))
	else:
		m.net.create(false)
	m.net.failed.connect(func(e: String) -> void: print("failed: ", e))
	while m.net.state != "lobby": await secs(0.2)
	if guest:
		await secs(1.0); m.net.set_ready(true); await secs(2.0); await shot("lobby")
		FileAccess.open("/tmp/guestready", FileAccess.WRITE).store_string("1")
	else:
		FileAccess.open(f, FileAccess.WRITE).store_string(m.net.room.code)
		while not FileAccess.file_exists("/tmp/guestready"): await secs(0.2)
		m.net.start()
	while m.race == null: await secs(0.1)
	var r: Race = m.race
	var b := AiDriver.new(); b.setup(r.player, 0.98, 4); r.bot = b
	print("race, my car ", r.me)
	while r.state == "countdown": await secs(0.1)
	for t in [6.0, 14.0, 24.0]:
		while r.time < t: await secs(0.05)
		if m.fade.modulate.a > 0.0: m.fade.modulate.a = 0.0
		await shot("race%d" % int(t))
		print("t=", snappedf(r.time, 0.1), " pos ", r.race_position, " kmh ", int(r.player.kmh()), " ping ", r.ping, " correction ", snappedf(r._pred.err_sum / maxi(r._pred.corrections, 1), 0.001), " status '", r.net_status, "'")
	while is_instance_valid(r) and not r._emitted: await secs(0.2)
	await secs(2.5); await shot("results")
	print("result position ", r.race_position)
	await secs(2.0)
	m._back_to_lobby(); await secs(3.0); await shot("lobby2")
	print("back: page state ", m.net.state, " players ", m.net.room.get("players", []).size())
	await secs(4.0); get_tree().quit()
