extends Node
## Where do the draw calls come from? Args: track
func info(what: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var v := get_viewport().get_viewport_rid(); var s := what + ": "
	for t in [[RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, "3D"], [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, "shadow"], [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, "2D"]]:
		s += "%s draws %d prims %dk  " % [t[1], RenderingServer.viewport_get_render_info(v, t[0], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), RenderingServer.viewport_get_render_info(v, t[0], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000]
	print(s)
func _ready() -> void:
	Game.first_run = false; Game.save_enabled = false; Game.settings = Game.DEFAULTS.duplicate()
	var m: Node = load("res://scenes/main.tscn").instantiate(); add_child(m)
	while m.menu == null: await get_tree().process_frame
	await info("menu")
	var tr := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else "peribacalari"
	m.start_race({"track": tr, "mode": "klasik", "laps": 1, "rivals": 3, "level": 1, "weather": "acik", "tod": "gunduz", "knock": true, "skills": true, "traffic": true})
	while m.race == null or m._busy: await get_tree().process_frame
	var r: Race = m.race; r._skip = true
	while r.state != "racing" or r.time < 1.5: await get_tree().physics_frame
	get_tree().paused = true
	m.process_mode = Node.PROCESS_MODE_PAUSABLE
	await info("all")
	var q: Array = [r.hud]
	var rows := []
	while q.size():
		var n: Node = q.pop_front()
		for c in n.get_children():
			if (c is CanvasItem or c is CanvasLayer) and c.visible:
				c.visible = false
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				var d := RenderingServer.viewport_get_render_info(get_viewport().get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
				c.visible = true
				rows.append([d, str(r.hud.get_path_to(c)), c.get_script().resource_path.get_file() if c.get_script() else c.get_class()])
				if n == r.hud or n.get_parent() == r.hud: q.append(c)
	rows.sort_custom(func(a, b): return a[0] < b[0])
	for x in rows.slice(0, 30): print("draws-without ", x)
	r.hud.visible = false; await info("no hud")
	for v in r.traffic_vis: v.visible = false
	await info("no traffic")
	for i in r.total: if i != r.me: r.visuals[i].visible = false
	await info("no rivals")
	r.visuals[r.me].visible = false; await info("world only")
	get_tree().quit()
