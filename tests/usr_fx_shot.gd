extends Node3D
## Render the explosion alone: shots/fx_*.png
func _ready() -> void:
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.03, 0.04, 0.09)
	add_child(env)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 3, 14)
	cam.look_at(Vector3(0, 2, 0))
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	add_child(floor_)
	var fx := Explosion.new()
	add_child(fx)
	for k in [8, 20, 60, 160]:
		for i in k: await get_tree().physics_frame
		get_viewport().get_texture().get_image().save_png("res://shots/fx_%d.png" % k)
	get_tree().quit()
