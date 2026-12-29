extends Node3D
## Barred side streets of a city route, driver's view and from above: -- <track> <tod> -> shots/guide_*.png
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Quality.apply(2)
	var def := TrackDefs.get_def(a[0])
	var t := TrackData.create(def)
	var m := CityMap.new()
	m.build()
	var w := CityWorld.new()
	add_child(w)
	w.build(m, a[1])
	w.setup_route(t, def)
	w.set_conditions("acik", a[1])
	var car := CarVisual.new()
	add_child(car)
	car.setup_car({"body": "falkon", "paint": Color(0.35, 0.05, 0.6)}, true)
	car.set_headlights(true)
	var cam := Camera3D.new()
	cam.far = 2500.0
	add_child(cam)
	cam.current = true
	print("guides ", w.stats.get("guides"), " barred ", w.stats.get("barred_streets"))
	var k := 0
	for q: Array in w.guide_spans.slice(0, 40):
		if q[2] - q[1] < 16.0: continue
		var i := int(t.wrap_s(q[1]) / t.step_len())
		var turn := 0.0
		for j in 20: turn += absf(t.curv[(i + j) % t.count])
		if turn < 0.25 and k < 1: continue
		var s: float = q[1] - 11.0
		car.global_transform = t.frame(s, 0.0)
		cam.global_position = t.frame(s - 6.2, 0.0).origin + Vector3(0, 2.3, 0)
		cam.look_at(t.frame(s + 9.0, 0.0).origin + Vector3(0, 1.0, 0))
		cam.fov = 66
		for f in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/guide_%d.png" % k)
		var mid := t.frame((q[1] + q[2]) * 0.5).origin
		cam.global_position = mid + Vector3(0, 62, 0.1)
		cam.look_at(mid, -t.frame(q[1]).basis.z)
		for f in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/guide_top_%d.png" % k)
		k += 1
		if k >= 4: break
	print("shots ", k)
	get_tree().quit()
