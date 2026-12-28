extends Node
## Real taps on the settings sheet: admin switch, and the hub's exit button. Needs a window.
var fails := 0
func ok(c: bool, t: String) -> void:
	print("ok   " if c else "FAIL ", t); fails += int(not c)
func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func tap(c: Control) -> void:
	var p := c.get_global_transform_with_canvas() * (c.size * 0.5)
	p = get_viewport().get_screen_transform() * p
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0; e.position = p; e.pressed = down
		Input.parse_input_event(e)
		await frames(2)
func find(n: Node, pre: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(pre): return b
	return null
func _ready() -> void:
	Game.first_run = false
	Game.save_enabled = false
	Game.set_admin(false)
	var m: Node = load("res://scenes/main.tscn").instantiate()
	add_child(m)
	while m.menu == null: await frames(1)
	await frames(20)
	m.menu.open_settings()
	await frames(20)
	var a := find(m.menu.settings, "YÖNETİCİ")
	ok(a != null, "there is an admin button")
	if a:
		await tap(a)
		ok(Game.is_admin() and Game.money > 900000000, "admin button on")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/ayar.png")
	m.menu.close_settings()
	await frames(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/ana.png")
	var x := find(m.menu, "ÇIKIŞ")
	ok(x != null, "there is an exit button")
	if x:
		await tap(x)
		await frames(5)
		ok(ConfirmBox.current != null, "exit button asks")
	print("ADMIN ", fails); get_tree().quit(fails)
