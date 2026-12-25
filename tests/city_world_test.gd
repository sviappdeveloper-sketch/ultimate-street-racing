extends Node3D
## Builds the city world headless and prints timings and sizes.
func _ready() -> void:
	var m := CityMap.new()
	m.build()
	var w := CityWorld.new()
	add_child(w)
	w.build(m, "gece")
	print("CITYWORLD build=%dms map=%dms stats=%s" % [w.build_ms, m.build_ms, w.stats])
	var mi := 0
	for c in w.get_children():
		if c is MeshInstance3D or c is MultiMeshInstance3D:
			mi += 1
	print("CITYWORLD meshes=%d" % mi)
	get_tree().quit()
