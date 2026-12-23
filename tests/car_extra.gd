extends "res://tests/car_sheet.gd"
## traffic (spec "t<type>:view") and portraits (spec "p<style>")

func _shot(spec: String) -> Image:
	var p := spec.split(":")
	if p[0].begins_with("t"):
		var car := TrafficVisual.new()
		add_child(car)
		car.setup(int(p[0].substr(1)), Game.PAINTS[[1, 7, 7, 0, 0, 4][int(p[0].substr(1))]])
		car.roll(0.3)
		var view: Array = VIEWS[p[1]]
		var k := 1.7 if int(p[0].substr(1)) >= 4 else 1.0
		cam.fov = view[2]
		cam.position = view[0] * k
		cam.look_at(view[1] * k, Vector3.UP)
		for i in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		car.queue_free()
		await get_tree().process_frame
		return img
	if p[0].begins_with("p"):
		var layer := CanvasLayer.new()
		add_child(layer)
		var back := ColorRect.new()
		back.color = Color(0.07, 0.08, 0.13)
		back.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer.add_child(back)
		var style := int(p[0].substr(1))
		var por := HelmetPortrait.new()
		var vs := get_viewport().get_visible_rect().size
		por.size = Vector2.ONE * vs.y * 0.96
		por.position = (vs - por.size) * 0.5
		layer.add_child(por)
		var h: Color = [Color(0.9, 0.9, 0.92), Color(0.75, 0.04, 0.03), Color(0.05, 0.2, 0.8), Color(0.95, 0.65, 0.03), Color(0.03, 0.45, 0.25), Color(0.05, 0.05, 0.07)][style]
		var a: Color = [Color(0.8, 0.05, 0.04), Color(0.95, 0.95, 0.95), Color(0.95, 0.95, 0.95), Color(0.05, 0.05, 0.06), Color(0.95, 0.8, 0.1), Color(0.1, 0.8, 1.0)][style]
		var s: Color = [Color(0.12, 0.14, 0.22), Color(0.08, 0.08, 0.09), Color(0.75, 0.76, 0.8), Color(0.45, 0.05, 0.05), Color(0.06, 0.16, 0.12), Color(0.05, 0.06, 0.09)][style]
		por.setup(h, s, a, style)
		por.talk(p.size() > 1)
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		layer.queue_free()
		await get_tree().process_frame
		return img
	return await super(spec)
