extends Node
func surf(n: Node, out: Array, path := "") -> void:
	if n is MeshInstance3D and n.mesh and n.is_visible_in_tree():
		out.append([path + "/" + n.name, n.mesh.get_surface_count(), n.cast_shadow, n.visibility_range_end])
	elif n is GPUParticles3D or n is MultiMeshInstance3D or n is CPUParticles3D: out.append([path + "/" + n.name + "*", 1, n.cast_shadow, 0.0])
	for c in n.get_children(): surf(c, out, path + "/" + n.name if path.length() < 60 else path)
func _ready() -> void:
	for k in [["player falkon", true, "falkon"], ["rival atmaca", false, "atmaca"], ["cop", false, "devriye"]]:
		var v := CarVisual.new(); add_child(v); v.setup_car({"body": k[2], "paint": Color.RED, "rim": 1, "stripe": 1, "wing": 1, "helmet": Color.BLUE, "police": k[2] == "devriye"}, k[1])
		await get_tree().process_frame
		var o := []; surf(v, o); var t := 0; var sh := 0
		for x in o: t += x[1]; sh += x[1] if x[2] != 0 else 0
		print(k[0], " surfaces ", t, " casting ", sh)
		for x in o: print("   ", x)
	for i in 6:
		var tv := TrafficVisual.new(); add_child(tv); tv.setup(i, Color.RED); await get_tree().process_frame
		var o := []; surf(tv, o); var t := 0
		for x in o: t += x[1]
		print("traffic ", i, " surfaces ", t, " nodes ", o.size())
	get_tree().quit()
