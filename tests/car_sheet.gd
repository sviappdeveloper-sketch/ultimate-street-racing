extends Node3D
## Contact sheets of the cars:  godot ... res://tests/car_sheet.tscn -- <sheet name> <spec> [<spec> ...]
## spec = body:view[:state[:paint[:key=value,...]]]
const VIEWS := {
	"front34": [Vector3(3.6, 1.55, -4.6), Vector3(0, 0.55, -0.15), 34.0],
	"front": [Vector3(0.0, 0.85, -6.4), Vector3(0, 0.55, -1.8), 24.0],
	"side": [Vector3(8.2, 0.85, 0.0), Vector3(0, 0.6, 0), 33.0],
	"rear34": [Vector3(-3.4, 1.7, 4.8), Vector3(0, 0.6, 0.2), 34.0],
	"rear": [Vector3(0.0, 1.0, 6.4), Vector3(0, 0.6, 1.8), 24.0],
	"chase": [Vector3(0, 2.05, 5.6), Vector3(0, 0.7, -1.2), 46.0],
	"glass": [Vector3(0.9, 1.6, -3.7), Vector3(-0.1, 0.85, -0.1), 27.0],
	"top": [Vector3(0.01, 9.0, 0.6), Vector3(0, 0, 0.0), 33.0],
}
const PAINT_OF := {"poyraz": 1, "yagiz": 2, "doruk": 0, "kivilcim": 3, "karayel": 4, "falkon": 0, "golge": 9, "atmaca": 5, "yildirim": 6, "zirve": 7, "devriye": 0}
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
	for d: Array in [[Vector3(-32, 50, 0), Color(1.0, 0.72, 0.50), 1.35, true], [Vector3(-35, -130, 0), Color(0.45, 0.58, 1.0), 0.55, false]]:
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
	gm.albedo_color = Color(0.26, 0.25, 0.28)
	gm.roughness = 0.75
	ground.material_override = gm
	add_child(ground)
	cam = Camera3D.new()
	add_child(cam)
	print("ready ", Time.get_ticks_msec())
	var args := OS.get_cmdline_user_args()
	var name_: String = args[0]
	var images: Array[Image] = []
	for i in range(1, args.size()):
		images.append(await _shot(args[i]))
	var cell := Vector2i(images[0].get_width(), images[0].get_height())
	var cols := 1 if images.size() == 1 else (2 if images.size() <= 6 else 3)
	var rows := int(ceil(images.size() / float(cols)))
	var sheet := Image.create(cell.x * cols, cell.y * rows, false, images[0].get_format())
	for i in images.size():
		sheet.blit_rect(images[i], Rect2i(Vector2i.ZERO, cell), Vector2i(i % cols, i / cols) * cell)
	sheet.save_png("res://shots/c3_%s.png" % name_)
	print("saved c3_", name_)
	get_tree().quit()

func _shot(spec: String) -> Image:
	var p := spec.split(":")
	var body := p[0]
	var view: Array = VIEWS[p[1]]
	var state := p[2] if p.size() > 2 else ""
	var paint: int = int(p[3]) if p.size() > 3 and p[3] != "" else PAINT_OF.get(body, 0)
	var look := {"body": body, "paint": Game.PAINTS[paint], "helmet": Color(0.9, 0.9, 0.93) if paint != 7 else Color(0.85, 0.1, 0.06), "police": body == "devriye"}
	var lod1 := false
	if p.size() > 4:
		for kv in p[4].split(","):
			var t := kv.split("=")
			if t[0] == "lod":
				lod1 = true
			else:
				look[t[0]] = int(t[1])
	var car := CarVisual.new()
	add_child(car)
	car.setup_car(look, not lod1)
	print("built ", Time.get_ticks_msec())
	var sim := CarSim.new()
	var inp := CarInput.new()
	if state == "damage":
		sim.set("hp", 0.12)
	elif state == "shield":
		sim.set("shield_t", 3.0)
	elif state == "emp":
		sim.set("emp_t", 3.0)
	elif state == "steer":
		sim.steer = 0.9
	if state == "siren":
		car.set_siren(true)
	cam.fov = view[2]
	cam.position = view[0]
	cam.look_at(view[1], Vector3.UP)
	var frames := 4
	if state in ["damage", "emp", "shield", "steer", "sok", "siren"]:
		frames = 26
	for i in frames:
		sim.clear_events()
		if state == "sok" and i == frames - 8:
			sim.set("ev_ability", "sok")
		else:
			sim.set("ev_ability", "")
		car.sync(sim, inp, 1.0 / 30.0)
		print("frame ", i, " ", Time.get_ticks_msec())
		if state == "siren":
			car._siren_t = 0.0
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	car.queue_free()
	await get_tree().process_frame
	return img
