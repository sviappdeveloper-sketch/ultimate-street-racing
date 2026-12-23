extends Node3D
## Renders the car in a dusk scene close to the game's lighting.
##   godot --path . res://tests/car_render.tscn -- shots [name ...]
## Each shot: [view, paint index, state, lod1]. Without names all shots are made.
const VIEWS := {
	"front34": [Vector3(3.6, 1.45, -4.4), Vector3(0, 0.5, -0.2), 34.0],
	"front": [Vector3(0.7, 0.75, -5.6), Vector3(0, 0.4, -1.8), 26.0],
	"side": [Vector3(8.0, 0.85, 0.0), Vector3(0, 0.55, 0), 32.0],
	"side34": [Vector3(5.2, 1.3, 1.2), Vector3(0, 0.5, 0.1), 32.0],
	"rear34": [Vector3(-3.3, 1.55, 4.6), Vector3(0, 0.55, 0.3), 34.0],
	"chase": [Vector3(0, 2.05, 5.6), Vector3(0, 0.7, -1.2), 58.0],
	"tail": [Vector3(0.9, 1.05, 4.6), Vector3(0.05, 0.55, 2.0), 30.0],
	"low": [Vector3(-1.9, 0.45, 4.2), Vector3(0, 0.45, 2.0), 32.0],
	"mouth": [Vector3(0.9, 0.55, -4.3), Vector3(0.25, 0.28, -2.1), 22.0],
	"duct": [Vector3(3.6, 1.0, 1.9), Vector3(0.9, 0.55, 0.5), 24.0],
}
## name: [view, paint, state, lod1]
const SHOTS := {
	"chase": ["chase", 1, "", false], "rear34": ["rear34", 1, "", false], "front34": ["front34", 1, "", false],
	"tail": ["tail", 0, "", false], "low": ["low", 0, "", false], "front": ["front", 1, "", false],
	"side": ["side", 1, "", false], "mouth": ["mouth", 7, "", false], "duct": ["duct", 7, "", false], "side34": ["side34", 7, "", false], "lod1": ["chase", 0, "", true],
	"lod1_34": ["rear34", 7, "", true],
	"nitro1": ["chase", 0, "n1", false], "nitro2": ["chase", 0, "n2", false], "nitro3": ["chase", 0, "n3", false],
	"nitro3_ring": ["chase", 0, "ring", false], "roll": ["chase", 1, "roll", false], "wreck": ["rear34", 1, "wreck", false],
	"ghost": ["chase", 0, "ghost", false], "out": ["chase", 0, "out", false],
}
var cam: Camera3D

func _ready() -> void:
	var env := Environment.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.10, 0.13, 0.36)
	sm.sky_horizon_color = Color(0.95, 0.52, 0.40)
	sm.ground_horizon_color = Color(0.45, 0.27, 0.32)
	sm.ground_bottom_color = Color(0.08, 0.07, 0.10)
	var sky := Sky.new()
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.53, 0.80)
	env.ambient_light_energy = 1.05
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 5.0
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_hdr_threshold = 1.05
	env.glow_intensity = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for d: Array in [[Vector3(-28, 55, 0), Color(1.0, 0.60, 0.34), 1.35, true], [Vector3(-35, -130, 0), Color(0.40, 0.52, 1.0), 0.35, false]]:
		var l := DirectionalLight3D.new()
		l.rotation_degrees = d[0]
		l.light_color = d[1]
		l.light_energy = d[2]
		l.shadow_enabled = d[3]
		l.directional_shadow_max_distance = 30.0
		add_child(l)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.16, 0.15, 0.17)
	gm.roughness = 0.75
	ground.material_override = gm
	add_child(ground)
	cam = Camera3D.new()
	add_child(cam)
	var names := OS.get_cmdline_user_args()
	if names.is_empty():
		names = PackedStringArray(SHOTS.keys())
	for n in names:
		if n.begins_with("paint"):     # paint3 = rear 3/4 of paint colour 3
			await _shot(n, ["rear34", int(n.substr(5)), "", false])
		else:
			await _shot(n, SHOTS[n])
	get_tree().quit()

func _shot(n: String, s: Array) -> void:
	var car := CarVisual.new()
	add_child(car)
	car.setup(Game.PAINTS[s[1]], not s[3])
	var sim := CarSim.new()
	var inp := CarInput.new()
	var state: String = s[2]
	var view: Array = VIEWS[s[0]]
	cam.fov = view[2]
	var frames := 4
	var speed := 0.0
	if state != "":
		speed = 30.0
		sim.vel = Vector3(0, 0, -40)
		car.position.z = 20.0
		frames = 40
	for i in frames:
		sim.clear_events()
		if state in ["n1", "n2", "n3", "ring"]:
			sim.nitro_on = true
			var lv := int(state.substr(1)) if state != "ring" else (3 if i >= frames - 7 else 1)
			if state == "n3" and i < 2:
				lv = 1
			if lv != sim.nitro_level:
				sim.nitro_level = lv
				sim.ev_nitro_up = lv if lv > 1 else 0
		elif state == "roll":
			sim.airborne = true
			car.position.y = 1.3
			car.set_trick(Vector2(2.3, 0.0))
		elif state == "wreck":
			sim.wreck_t = 1.0
			sim.ev_wreck = i == 0
			car.set_trick(Vector2(0.0, 0.7))
		elif state == "ghost":
			sim.ghost_t = 1.0
		elif state == "out":
			sim.out = i >= frames - 22
		car.position.z -= speed / 60.0
		car.sync(sim, inp, 1.0 / 60.0)
		if state == "ghost" and i == frames - 1:
			car._apply_ghost(true, 0.22)   # show the translucent half of the blink
		cam.position = view[0] + Vector3(0, 0, car.position.z)
		cam.look_at(view[1] + Vector3(0, 0, car.position.z), Vector3.UP)
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://shots/car2_%s.png" % n)
	print("saved ", n)
	car.queue_free()
	await get_tree().process_frame
