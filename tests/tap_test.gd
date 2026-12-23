extends Node
## Real screen taps on the story talk: both lines must pass and the box must close.
func tap(p: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventScreenTouch.new()
		e.position = get_viewport().get_final_transform() * p; e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame
func _ready() -> void:
	var bad := 0
	for spot in [Vector2(0.3, 0.75), Vector2(0.85, 0.4), Vector2(0.5, 0.2), Vector2(0.9, 0.93), Vector2(0.03, 0.5)]:
		var layer := CanvasLayer.new(); add_child(layer)
		var d := DialogueBox.make([{"who": "rifat", "text": "Bir."}, {"who": "arda", "text": "İki."}])
		var ended := [false]
		d.finished.connect(func() -> void: ended[0] = true)
		layer.add_child(d)
		for i in 2:
			await get_tree().create_timer(0.4).timeout
			await tap(get_viewport().get_visible_rect().size * spot)
		print("ok   " if ended[0] else "FAIL ", "tap at ", spot)
		bad += int(not ended[0])
		layer.queue_free()
		await get_tree().process_frame
	print("TAP ", "PASS" if bad == 0 else "FAIL")
	get_tree().quit(bad)
