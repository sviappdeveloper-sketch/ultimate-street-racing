extends SceneTree
## godot --headless --path . -s tests/props_nature_count.gd : triangles, build time, bounds.

func _initialize() -> void:
	var P = load("res://scripts/track/props_nature.gd")
	P.make("boulder", 0, false)
	print("name | near tris v0/v1/v2 | far | ms (worst) | r / h measured")
	for name: String in P.NAMES:
		var tris := []
		var worst := 0.0
		var rmax := 0.0
		var hmax := 0.0
		var ymin := 0.0
		var farmax := 0
		for v in 3:
			var t0 := Time.get_ticks_usec()
			var g = P.make(name, v, false)
			worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
			tris.append(g.v.size() / 3)
			for p: Vector3 in g.v:
				rmax = maxf(rmax, Vector2(p.x, p.z).length())
				hmax = maxf(hmax, p.y)
				ymin = minf(ymin, p.y)
			var bad: bool = g.n.size() != g.v.size() or g.c.size() != g.v.size() or g.uv.size() != g.v.size() or g.uv2.size() != g.v.size()
			if bad:
				print("BAD ARRAYS ", name)
			farmax = maxi(farmax, P.make(name, v, true).v.size() / 3)
		print("%s | %d/%d/%d | %d | %.1f | %.1f / %.1f (min y %.1f)" % [name, tris[0], tris[1], tris[2], farmax, worst, rmax, hmax, ymin])
	quit()
