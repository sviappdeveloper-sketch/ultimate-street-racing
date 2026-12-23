extends Node3D
## Renders the car from fixed viewpoints: godot res://tests/car_render.tscn -- [views] [sky] [flags]
const VIEWS := {
	"front34": [Vector3(3.9, 1.55, -4.7), Vector3(0, 0.5, -0.15), 34.0],
	"side": [Vector3(8.6, 0.85, 0.0), Vector3(0, 0.55, 0), 32.0],
	"rear34": [Vector3(-3.6, 1.7, 4.9), Vector3(0, 0.55, 0.2), 34.0],
	"top": [Vector3(0.01, 10.0, 0.0), Vector3(0, 0, 0), 30.0],
	"chase": [Vector3(0, 2.05, 5.6), Vector3(0, 0.7, -1.2), 58.0],
	"front": [Vector3(0, 0.9, -8.0), Vector3(0, 0.55, 0), 24.0],
	"rear": [Vector3(0, 1.0, 8.0), Vector3(0, 0.55, 0), 24.0],
	"wheel": [Vector3(3.0, 0.7, -2.6), Vector3(0.8, 0.42, -1.2), 30.0],
	"tail": [Vector3(-2.6, 0.95, 4.4), Vector3(-0.35, 0.55, 2.0), 30.0],
	"arch": [Vector3(3.4, 0.75, -2.7), Vector3(0.9, 0.45, -1.6), 22.0],
	"rarch": [Vector3(3.4, 0.75, 0.3), Vector3(0.9, 0.45, 1.4), 24.0],
	"nose": [Vector3(1.9, 0.95, -4.5), Vector3(0.1, 0.42, -1.9), 30.0],
}
var car: CarVisual
var cam: Camera3D

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var views: PackedStringArray = (args[0] if args.size() > 0 else "front34,side,rear34,top,chase").split(",")
	var sky_name: String = args[1] if args.size() > 1 else "venice"
	var flags: String = args[2] if args.size() > 2 else ""
	var env := Environment.new()
	var sm := PanoramaSkyMaterial.new()
	# falls back to the ZIP re-save (car_sky_convert.py) while the DWAB originals cannot be decoded
	var alt := "res://tests/car_sky_%s.exr" % sky_name
	sm.panorama = load(alt if ResourceLoader.exists(alt) else "res://assets/sky/%s.exr" % sky_name)
	var sky := Sky.new()
	sky.sky_material = sm
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.tonemap_exposure = 0.8
	env.background_energy_multiplier = 0.8
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42), deg_to_rad(35), 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.11, 0.11, 0.115)
	gm.roughness = 0.7
	ground.material_override = gm
	add_child(ground)
	car = CarVisual.new()
	add_child(car)
	var paint: Color = Game.PAINTS[int(args[3]) if args.size() > 3 else 0]
	car.setup(paint, not flags.contains("lod1"))
	cam = Camera3D.new()
	add_child(cam)
	if flags.contains("nitro"):
		var sim := CarSim.new()
		var inp := CarInput.new()
		sim.vel = Vector3(0, 0, -40)
		sim.nitro_on = true
		sim.drifting = flags.contains("drift")
		sim.drift_dir = 1.0
		sim.steer = 0.5 if sim.drifting else 0.0
		inp.brake = 1.0 if sim.drifting else 0.0
		car.position = Vector3(0, 0, 30)
		for i in 90:
			car.position.z -= 30.0 / 90.0
			sim.ev_hit = 6.0 if i >= 86 and i < 88 else 0.0
			sim.ev_hit_side = -1.0
			car.sync(sim, inp, 1.0 / 60.0)
			await get_tree().process_frame
	for v in views:
		var d: Array = VIEWS[v]
		cam.fov = d[2]
		cam.position = d[0] + car.position
		cam.look_at(d[1] + car.position, Vector3.FORWARD if v == "top" else Vector3.UP)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://shots/car_%s%s.png" % [v, "_" + flags if flags else ""])
		print("saved ", v)
	get_tree().quit()
