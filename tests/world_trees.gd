extends Node3D
## Foliage gallery: near variants (front row) and far versions (back row).
const Foliage := preload("res://scripts/track/foliage.gd")

func _ready() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/foliage.gdshader")
	mat.set_shader_parameter("atlas", load("res://assets/tex/leaves.png"))
	var x := 0.0
	for type: String in Foliage.VARIANTS:
		for v in Foliage.VARIANTS[type]:
			for far in [false, true]:
				if far and type == "bush":
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = Foliage.make(type, v, far).mesh(mat)
				mi.position = Vector3(x, 0, -14.0 if far else 0.0)
				add_child(mi)
			x += 7.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.5, 0.7)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.53, 0.8)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-30, -50, 0)
	sun.light_color = Color(1.0, 0.6, 0.34)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 45
	add_child(cam)
	cam.position = Vector3(28, 6, 37)
	cam.look_at(Vector3(28, 4, 0))
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/world_trees.png")
	get_tree().quit()
