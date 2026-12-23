extends SceneTree
func _init():
	var t = load("res://scripts/core/track_data.gd").create(load("res://scripts/core/track_defs.gd").BOGAZ)
	print("len ", t.length, " n ", t.count)
	var mr := 1e9; var ms := 0.0
	for i in t.count:
		mr = minf(mr, 1.0/maxf(absf(t.curv[i]),1e-6)); ms = maxf(ms, absf(t.tan[i].y))
	print("min radius ", mr, " max slope ", ms)
	var f := FileAccess.open("/tmp/track.csv", FileAccess.WRITE)
	for i in t.count: f.store_line("%f,%f,%f,%s,%f,%f" % [t.pos[i].x,t.pos[i].y,t.pos[i].z,t.zone_at(i*t.step_len()),t.curv[i],t.ideal[i]])
	quit()
