extends SceneTree
func _initialize() -> void:
	var P = load("res://scripts/track/props_nature.gd")
	P.make("boulder", 0, false)
	for n in ["waterfall", "wooden_house_yayla", "tea_terrace", "volcano", "stone_bridge_small", "fairy_cluster"]:
		var a := []
		for i in 9:
			var t := Time.get_ticks_usec()
			P.make(n, i % 3, false)
			a.append((Time.get_ticks_usec() - t) / 1000.0)
		a.sort()
		print(n, " median ", a[4], " max ", a[8])
	quit()
