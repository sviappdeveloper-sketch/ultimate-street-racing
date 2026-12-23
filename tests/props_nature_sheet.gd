extends SceneTree
## Contact sheets of PropsNature.
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-method mobile -s tests/props_nature_sheet.gd -- day|dusk|far [names...] [v=N] [yaw=deg]

const COLS := 4
const ROWS := 3
const CELL := Vector2(10.0, 8.4)

func _initialize() -> void:
	_run()

func _run() -> void:
	var P = load("res://scripts/track/props_nature.gd")
	var mode := "day"
	var names := []
	var variant := 0
	var yaw := 0.0
	var tag := ""
	for a in OS.get_cmdline_user_args():
		if a in ["day", "dusk", "far"]:
			mode = a
		elif a.begins_with("v="):
			variant = int(a.substr(2))
		elif a.begins_with("yaw="):
			yaw = deg_to_rad(float(a.substr(4)))
		elif a.begins_with("tag="):
			tag = a.substr(4)
		else:
			names.append(a)
	if names.is_empty():
		names = P.NAMES.keys()
	root.size = Vector2i(1600, 900)
	var mats := {}
	mats.prop = ShaderMaterial.new()
	mats.prop.shader = load("res://shaders/vcolor.gdshader")
	mats.foliage = ShaderMaterial.new()
	mats.foliage.shader = load("res://shaders/foliage.gdshader")
	mats.foliage.set_shader_parameter("atlas", load("res://assets/tex/leaves.png"))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.55
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.04
	var sun := DirectionalLight3D.new()
	var fill := DirectionalLight3D.new()
	var ground_col := Color(0.50, 0.46, 0.38)
	if mode == "dusk":
		env.background_color = Color(0.42, 0.26, 0.40)
		env.ambient_light_color = Color(0.52, 0.53, 0.80)
		env.ambient_light_energy = 1.05
		sun.light_color = Color(1.0, 0.60, 0.34)
		sun.light_energy = 1.35
		fill.light_color = Color(0.40, 0.52, 1.0)
		fill.light_energy = 0.35
		ground_col = Color(0.30, 0.27, 0.27)
	else:
		env.background_color = Color(0.62, 0.74, 0.90)
		env.ambient_light_color = Color(0.62, 0.70, 0.88)
		env.ambient_light_energy = 0.8
		sun.light_color = Color(1.0, 0.95, 0.85)
		sun.light_energy = 1.35
		fill.light_color = Color(0.6, 0.7, 1.0)
		fill.light_energy = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	root.add_child(sun)
	root.add_child(fill)
	sun.look_at_from_position(Vector3.ZERO, -Vector3(-0.6, 0.55, 0.55).normalized(), Vector3.UP)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	fill.look_at_from_position(Vector3.ZERO, -Vector3(0.7, 0.45, 0.2).normalized(), Vector3.UP)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = ground_col
	gm.roughness = 1.0
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.material_override = gm
	ground.position.y = -0.02
	root.add_child(ground)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = ROWS * CELL.y * 0.93
	root.add_child(cam)
	var tilt := deg_to_rad(20.0)
	var dirv := Vector3(0, sin(tilt), cos(tilt))
	cam.look_at_from_position(dirv * 90.0, Vector3.ZERO, Vector3.UP)
	cam.make_current()
	var holder: Node3D = null
	var labels := Control.new()
	root.add_child(labels)
	var pages := int(ceil(names.size() / float(COLS * ROWS)))
	for page in pages:
		if holder:
			holder.free()
		for c in labels.get_children():
			c.free()
		holder = Node3D.new()
		root.add_child(holder)
		for i in COLS * ROWS:
			var k := page * COLS * ROWS + i
			if k >= names.size():
				break
			var name: String = names[k]
			var info: Dictionary = P.NAMES[name]
			var g = P.make(name, variant, mode == "far")
			var mi := MeshInstance3D.new()
			mi.mesh = g.mesh(mats[info.mat])
			var lo := Vector3.ONE * 1e9
			var hi := -lo
			var rot := Basis(Vector3.UP, yaw - 0.35)
			for p: Vector3 in g.v:
				var q := rot * p
				lo = lo.min(q)
				hi = hi.max(q)
			var lift := lo.y if name == "balloon" else 0.0
			var wid := hi.x - lo.x
			var tall := (hi.y - lift) * cos(tilt) + (hi.z - lo.z) * sin(tilt)
			var s := minf((CELL.x - 0.6) / wid, (CELL.y - 1.3) / tall)
			# cells laid out in the camera plane, standing on their own patch of ground
			var cx := (i % COLS - (COLS - 1) * 0.5) * CELL.x
			var cy := ((ROWS - 1) * 0.5 - i / COLS) * CELL.y - CELL.y * 0.5 + 0.75
			var up := cam.global_basis.y
			var right := cam.global_basis.x
			var anchor := right * cx + up * cy
			# slide along the view ray down to the ground plane
			anchor -= dirv * (anchor.y / dirv.y)
			var mid := Vector3((lo.x + hi.x) * 0.5, lift, (lo.z + hi.z) * 0.5)
			var front := (hi.z - lo.z) * 0.5 * sin(tilt) * s
			mi.transform = Transform3D(rot.scaled(Vector3.ONE * s), anchor - mid * s - Vector3(0, 0, 0))
			mi.position += -dirv * 0.0 + Vector3(0, 0, -front / sin(tilt) * 1.0)
			holder.add_child(mi)
			var l := Label.new()
			l.text = "%s  %d tri  %.1fm" % [name, g.v.size() / 3, hi.y - lift]
			l.add_theme_font_size_override("font_size", 15)
			l.add_theme_color_override("font_color", Color.WHITE)
			l.add_theme_color_override("font_outline_color", Color.BLACK)
			l.add_theme_constant_override("outline_size", 4)
			l.position = Vector2((i % COLS) * 400 + 8, (i / COLS) * 240 + 2)
			labels.add_child(l)
		for f in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var file := "res://shots/pn_%s%s_%d.png" % [mode, tag, page + 1]
		root.get_texture().get_image().save_png(file)
		print("saved ", file)
	quit()
