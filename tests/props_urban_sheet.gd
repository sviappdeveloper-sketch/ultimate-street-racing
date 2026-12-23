extends Node
## Contact sheets and stats for PropsUrban.
## godot --path . res://tests/props_urban_sheet.tscn -- [stats] [tod=gun,gece] [names=a,b] [v=0] [far] [cols=6] [cell=320] [out=pu_x]

const U := preload("res://scripts/track/props_urban.gd")

var vp: SubViewport
var cam: Camera3D
var env: Environment
var sun: DirectionalLight3D
var mi: MeshInstance3D
var ground: MeshInstance3D
var label: Label
var mats := {}

func _ready() -> void:
	var names: Array = U.NAMES.keys()
	var tods := []
	var v := 0
	var far := false
	var cols := 6
	var cell := 320
	var out := "pu"
	var yaw := 32.0
	var zoom := 1.0
	for a: String in OS.get_cmdline_user_args():
		var kv := a.split("=")
		match kv[0]:
			"tod": tods = Array(kv[1].split(","))
			"names": names = Array(kv[1].split(","))
			"v": v = int(kv[1])
			"far": far = true
			"cols": cols = int(kv[1])
			"cell": cell = int(kv[1])
			"out": out = kv[1]
			"yaw": yaw = float(kv[1])
			"zoom": zoom = float(kv[1])
			"stats": _stats()
	if not tods.is_empty():
		_setup(cell)
		for tod: String in tods:
			var per := cols * 3
			for i in range(0, names.size(), per):
				var file := "%s_%s" % [out, tod] if names.size() <= per else "%s_%s_%d" % [out, tod, i / per + 1]
				await _sheet(names.slice(i, i + per), tod, v, far, cols, cell, file, yaw, zoom)
	get_tree().quit()

func _stats() -> void:
	var bad := 0
	var worst := 0.0
	for name: String in U.NAMES:
		var info: Dictionary = U.NAMES[name]
		var line := "%-18s %-6s" % [name, info.get("mat", "prop")]
		var r := 0.0
		var h := 0.0
		var tn := []
		var tf := []
		var ms := 0.0
		for v in 3:
			for far: bool in [false, true]:
				var t0 := Time.get_ticks_usec()
				var g = U.make(name, v, far)
				var dt := (Time.get_ticks_usec() - t0) / 1000.0
				ms = maxf(ms, dt)
				(tf if far else tn).append(g.v.size() / 3)
				for p: Vector3 in g.v:
					r = maxf(r, Vector2(p.x, p.z).length())
					h = maxf(h, p.y)
		var lim := 30.0 if name.begins_with("sky") else 15.0
		worst = maxf(worst, ms)
		var flags := ""
		if ms > lim:
			flags += " SLOW"
		if tf.max() > 80:
			flags += " FAR>80"
		if tn.max() > 6000:
			flags += " NEAR>6000"
		if absf(r - float(info.r)) > 0.6 or absf(h - float(info.h)) > 0.6:
			flags += " SIZE"
		if flags != "":
			bad += 1
		print(line, " near=", tn.max(), " far=", tf.max(), " r=%.1f h=%.1f ms=%.1f" % [r, h, ms], flags)
	print("props ", U.NAMES.size(), " flagged ", bad, " worst ms ", snappedf(worst, 0.1))

func _shader(n: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/%s.gdshader" % n)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

func _setup(cell: int) -> void:
	mats.prop = _shader("vcolor")
	mats.facade = _shader("facade", {"atlas": load("res://assets/tex/facade.png"), "interior": load("res://assets/tex/interior.png")})
	mats.sign = _shader("sign", {"atlas": load("res://assets/tex/signs.png")})
	vp = SubViewport.new()
	vp.size = Vector2i(cell, cell)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.55
	env.glow_bloom = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -28, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	vp.add_child(sun)
	cam = Camera3D.new()
	cam.fov = 30
	cam.far = 3000
	vp.add_child(cam)
	cam.current = true
	mi = MeshInstance3D.new()
	vp.add_child(mi)
	ground = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(2000, 2000)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.30, 0.30, 0.33)
	pm.material = gm
	ground.mesh = pm
	ground.position.y = -0.03
	vp.add_child(ground)
	var layer := CanvasLayer.new()
	vp.add_child(layer)
	label = Label.new()
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.position = Vector2(5, 2)
	layer.add_child(label)

func _sheet(names: Array, tod: String, v: int, far: bool, cols: int, cell: int, file: String, yaw: float, zoom: float) -> void:
	var night := tod == "gece"
	env.background_color = Color(0.025, 0.03, 0.075) if night else Color(0.52, 0.68, 0.86)
	env.ambient_light_color = Color(0.30, 0.34, 0.60) if night else Color(0.62, 0.68, 0.82)
	env.ambient_light_energy = 0.7 if night else 0.75
	sun.light_color = Color(0.55, 0.62, 1.0) if night else Color(1.0, 0.95, 0.86)
	sun.light_energy = 0.25 if night else 1.35
	var rows := int(ceil(names.size() / float(cols)))
	var sheet := Image.create(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	for i in names.size():
		var name: String = names[i]
		var g = U.make(name, v, far)
		var mesh: ArrayMesh = g.mesh(mats[U.NAMES[name].get("mat", "prop")])
		mi.mesh = mesh
		var box := mesh.get_aabb()
		var c := box.get_center()
		var dir := Vector3(sin(deg_to_rad(yaw)), 0.34, cos(deg_to_rad(yaw))).normalized()
		var right := Vector3.UP.cross(dir).normalized()
		var up := dir.cross(right)
		var t := tan(deg_to_rad(cam.fov) * 0.5)
		var dist := 0.0
		for k in 8:
			var p := box.get_endpoint(k) - c
			dist = maxf(dist, p.dot(dir) + maxf(absf(p.dot(right)), absf(p.dot(up))) / t)
		dist = dist * 1.04 / zoom
		cam.look_at_from_position(c + dir * dist, c)
		sun.directional_shadow_max_distance = dist * 2.0
		label.text = "%s  %d" % [name, g.v.size() / 3]
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(img, Rect2i(0, 0, cell, cell), Vector2i((i % cols) * cell, (i / cols) * cell))
	sheet.save_png("res://shots/%s.png" % file)
	print("saved ", file)
