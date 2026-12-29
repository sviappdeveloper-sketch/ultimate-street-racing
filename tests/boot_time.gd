extends Node
## Where the time goes when a track is opened (headless is enough).
func _ready() -> void:
	var t := Time.get_ticks_msec()
	for id in ["bogaz", "halic", "oto_sehir", "oto_orman", "oto_kir"]:
		var d := TrackDefs.get_def(id)
		t = Time.get_ticks_msec()
		var tr := TrackData.create(d)
		var a := Time.get_ticks_msec() - t
		var w: TrackWorld = RealWorld.new() if d.get("real", false) else TrackWorld.new()
		add_child(w)
		t = Time.get_ticks_msec()
		w.build(tr)
		print(id, " data ", a, " world ", Time.get_ticks_msec() - t)
		remove_child(w)
		w.free()
	t = Time.get_ticks_msec()
	var cm := CityMap.new(); cm.build()
	print("citymap ", Time.get_ticks_msec() - t)
	for b in ["poyraz", "falkon"]:
		t = Time.get_ticks_msec()
		var c := CarVisual.new(); add_child(c); c.setup_car({"body": b}, true)
		print("car ", b, " ", Time.get_ticks_msec() - t)
	t = Time.get_ticks_msec()
	var s := Studio.new(); add_child(s)
	print("studio ", Time.get_ticks_msec() - t)
	t = Time.get_ticks_msec()
	var m := MainMenu.new(); add_child(m)
	print("menu ", Time.get_ticks_msec() - t)
	print("sfx? ", Sfx.get("boot_ms"))
	get_tree().quit()
