extends Node
## Prints each track's length, and the build time and node count of one: -- t=istanbul
func _ready() -> void:
	var id := "bogaz"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("t="):
			id = a.substr(2)
	for d in TrackDefs.all():
		var tt := TrackData.create(d)
		print("%s %.0f m" % [d.id, tt.length])
	var t0 := Time.get_ticks_msec()
	var t := TrackData.create(TrackDefs.get_def(id))
	var w := TrackWorld.new()
	add_child(w)
	w.build(t)
	print("BUILD %s length %.0f: %d ms, %d nodes, mem %.0f MB" % [id, t.length, Time.get_ticks_msec() - t0, _count(w), OS.get_static_memory_usage() / 1048576.0])
	get_tree().quit()

func _count(n: Node) -> int:
	var k := 1
	for c in n.get_children():
		k += _count(c)
	return k
