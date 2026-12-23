extends RefCounted
## Terrain heightfield of the data driven tracks. One grid over the whole circuit: it follows the
## road height, rises or falls beside it according to the zone, drops under bridges and into the
## sea, and is what every prop stands on (height() matches the mesh triangles exactly).

const Geo := preload("res://scripts/track/geo.gd")

const CELL := 12.0
const COARSE := 3                 # coarse influence cells are COARSE x CELL
const MARGIN := 430.0
const NEAR := 46.0                # exact road distance is kept this far out
const CLAMP := 17.5               # vertices this close to the road edge stay below the road
const TILE := 48

var w: Node3D
var t: TrackData
var th: Dictionary
var x0 := 0.0
var z0 := 0.0
var nx := 0
var nz := 0
var h := PackedFloat32Array()
var dist := PackedFloat32Array()  # horizontal distance to the centre line (approximate far away)
var sea := -1.0e9
var edge_y := 0.0
var centre := Vector3.ZERO
var half := Vector2.ZERO          # half extents of the track's bounding box
var inside_side := PackedFloat32Array()  # per sample: +1 if the right side is inside the loop
var _noise := FastNoiseLite.new()

func build(world: Node3D, theme: Dictionary) -> void:
	w = world
	t = w.track
	th = theme
	_noise.seed = 23
	_noise.frequency = 1.0
	_noise.fractal_octaves = 3
	sea = th.sea if th.get("sea") != null else -1.0e9
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	for p in t.pos:
		lo = lo.min(p)
		hi = hi.max(p)
	centre = (lo + hi) * 0.5
	half = Vector2(hi.x - lo.x, hi.z - lo.z) * 0.5
	x0 = lo.x - MARGIN
	z0 = lo.z - MARGIN
	nx = int(ceil((hi.x + MARGIN - x0) / CELL))
	nz = int(ceil((hi.z + MARGIN - z0) / CELL))
	_sides()
	var avg := 0.0
	for p in t.pos:
		avg += p.y
	edge_y = avg / t.count - 2.0
	_field()

func _sides() -> void:
	var poly: PackedVector2Array = w.poly
	var st := t.step_len()
	inside_side.resize(t.count)
	var votes := 0
	for i in range(0, t.count, 25):
		var p: Vector3 = w.edge_point(i * st, 1.0, 5.0)
		votes += 1 if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), poly) else -1
	inside_side.fill(1.0 if votes > 0 else -1.0)

## Per sample shape values taken from the zone, smoothed along the lap.
func _sample_shapes() -> Array:
	var keys := ["up_in", "up_out", "hill", "sea", "dunes", "drop", "lava", "urban", "quay"]
	var out := []
	for k: String in keys:
		var a := PackedFloat32Array()
		for i in t.count:
			var z: Dictionary = th.zones.get(w.zone_of[i], th.zones.open)
			var v: float
			if k == "urban":
				v = 1.0 if w.zone_of[i] in ["city", "downtown", "neon", "harbor", "industrial", "airport", "bridge"] else (0.4 if w.zone_of[i] in ["village", "coast"] else 0.0)
			else:
				v = float(z.shape.get(k, 0.0))
			a.append(v)
		out.append(t._smooth(a, 25))
	return out

func _field() -> void:
	var shapes := _sample_shapes()
	var cnx := nx / COARSE + 2
	var cnz := nz / COARSE + 2
	var cs := CELL * COARSE
	var nk := shapes.size() + 2
	var coarse := PackedFloat32Array()
	coarse.resize(cnx * cnz * nk)
	# inverse distance weighting of the road over the coarse grid
	var src := []
	for i in range(0, t.count, 8):
		var v := PackedFloat32Array([t.pos[i].x, t.pos[i].z, t.pos[i].y])
		for k in shapes.size():
			v.append(shapes[k][i])
		src.append(v)
	var acc := PackedFloat32Array()
	acc.resize(nk - 1)
	for cz in cnz:
		for cx in cnx:
			var x := x0 + cx * cs
			var z := z0 + cz * cs
			acc.fill(0.0)
			var tot := 0.0
			var best := 1.0e12
			for v: PackedFloat32Array in src:
				var d2 := (v[0] - x) * (v[0] - x) + (v[1] - z) * (v[1] - z)
				if d2 < best:
					best = d2
				var q := d2 + 900.0
				var wt := 1.0 / (q * q * q)
				tot += wt
				for k in nk - 2:
					acc[k] += v[k + 2] * wt
			var base := (cz * cnx + cx) * nk
			for k in nk - 2:
				coarse[base + k] = acc[k] / tot
			coarse[base + nk - 2] = sqrt(best)
	# exact distance and height limit near the road
	var n := (nx + 1) * (nz + 1)
	dist.resize(n)
	dist.fill(1.0e9)
	var lim := PackedFloat32Array()
	lim.resize(n)
	lim.fill(1.0e9)
	var bridge := PackedByteArray()
	for i in t.count:
		bridge.append(1 if w.zone_of[i] == "bridge" else 0)
	var reach := int(ceil(NEAR / CELL))
	for i in t.count:
		var p := t.pos[i]
		var deep := bridge[i] == 1
		for k in [-14, -7, 7, 14]:
			if bridge[(i + k + t.count) % t.count] == 0:
				deep = false
		var target := p.y - 1.15 - absf(t.right[i].y) * t.hw[i]     # banked: stay below the low edge
		if deep:
			target = sea - 6.0 if sea > -1.0e8 else p.y - float(th.zones.bridge.shape.drop)
		var lim_r := t.hw[i] + CLAMP
		var ix := int((p.x - x0) / CELL)
		var iz := int((p.z - z0) / CELL)
		for jz in range(maxi(iz - reach, 0), mini(iz + reach + 2, nz + 1)):
			var dz := z0 + jz * CELL - p.z
			for jx in range(maxi(ix - reach, 0), mini(ix + reach + 2, nx + 1)):
				var dx := x0 + jx * CELL - p.x
				var d := sqrt(dx * dx + dz * dz)
				var k := jz * (nx + 1) + jx
				if d < dist[k]:
					dist[k] = d
				if d < lim_r and target < lim[k]:
					lim[k] = target
	# a real gorge (or river) under the bridges, not just a slot: kept away from road on the ground
	var gorge := PackedFloat32Array()
	gorge.resize(n)
	var bed := PackedFloat32Array()
	bed.resize(n)
	var ground_road := PackedFloat32Array()
	ground_road.resize(n)
	ground_road.fill(1.0e9)
	var wide := int(ceil(90.0 / CELL))
	for i in range(0, t.count, 3):
		var deep := true
		for k in [-12, -6, 0, 6, 12]:
			if bridge[(i + k + t.count) % t.count] == 0:
				deep = false
		if bridge[i] == 1 and not deep:
			continue
		var p := t.pos[i]
		var reach2 := wide if deep else 4
		var ix := int((p.x - x0) / CELL)
		var iz := int((p.z - z0) / CELL)
		for jz in range(maxi(iz - reach2, 0), mini(iz + reach2 + 2, nz + 1)):
			var dz := z0 + jz * CELL - p.z
			for jx in range(maxi(ix - reach2, 0), mini(ix + reach2 + 2, nx + 1)):
				var dx := x0 + jx * CELL - p.x
				var d := sqrt(dx * dx + dz * dz)
				var k := jz * (nx + 1) + jx
				if deep:
					var g := smoothstep(84.0, 46.0, d)
					if g > gorge[k]:
						gorge[k] = g
						bed[k] = sea - 6.0 if sea > -1.0e8 else p.y - float(th.zones.bridge.shape.drop)
				elif d < ground_road[k]:
					ground_road[k] = d
	h.resize(n)
	var poly: PackedVector2Array = w.poly
	var has_sea := sea > -1.0e8
	for iz in nz + 1:
		var z := z0 + iz * CELL
		var fz := float(iz) / COARSE
		var cz := int(fz)
		fz -= cz
		for ix in nx + 1:
			var x := x0 + ix * CELL
			var fx := float(ix) / COARSE
			var cx := int(fx)
			fx -= cx
			var a := (cz * cnx + cx) * nk
			var b := a + nk
			var c := a + cnx * nk
			var e := c + nk
			var wa := (1.0 - fx) * (1.0 - fz)
			var wb := fx * (1.0 - fz)
			var wc := (1.0 - fx) * fz
			var wd := fx * fz
			var base_y := coarse[a] * wa + coarse[b] * wb + coarse[c] * wc + coarse[e] * wd
			var up_in := coarse[a + 1] * wa + coarse[b + 1] * wb + coarse[c + 1] * wc + coarse[e + 1] * wd
			var up_out := coarse[a + 2] * wa + coarse[b + 2] * wb + coarse[c + 2] * wc + coarse[e + 2] * wd
			var hill := coarse[a + 3] * wa + coarse[b + 3] * wb + coarse[c + 3] * wc + coarse[e + 3] * wd
			var sea_w := coarse[a + 4] * wa + coarse[b + 4] * wb + coarse[c + 4] * wc + coarse[e + 4] * wd
			var dunes := coarse[a + 5] * wa + coarse[b + 5] * wb + coarse[c + 5] * wc + coarse[e + 5] * wd
			var quay := coarse[a + 9] * wa + coarse[b + 9] * wb + coarse[c + 9] * wc + coarse[e + 9] * wd
			var k := iz * (nx + 1) + ix
			var d := dist[k]
			if d > NEAR:
				d = maxf(coarse[a + nk - 1] * wa + coarse[b + nk - 1] * wb + coarse[c + nk - 1] * wc + coarse[e + nk - 1] * wd, NEAR - CELL)
				dist[k] = d
			var inside := Geometry2D.is_point_in_polygon(Vector2(x, z), poly)
			var n1 := _noise.get_noise_2d(x * 0.0060, z * 0.0060)
			var n2 := _noise.get_noise_2d(x * 0.019 + 31.0, z * 0.019)
			var up := up_in if inside else up_out
			var y := base_y - 1.15
			y += up * smoothstep(21.0, 70.0, d) * (1.0 + n1 * 0.55 + n2 * 0.2)
			if up > 0.0:
				y += up * 0.8 * smoothstep(80.0, 260.0, d) * (0.6 + n1)
			y += hill * (n1 * 1.5 + n2 * 0.5) * smoothstep(20.0, 75.0, d)
			y += hill * 1.7 * absf(n1 + n2 * 0.4) * smoothstep(130.0, 380.0, d)
			if dunes > 0.05:
				var ridge := 1.0 - absf(sin(x * 0.034 + z * 0.017 + n1 * 5.0))
				y += dunes * ridge * ridge * (7.0 + 9.0 * (n2 + 0.5)) * smoothstep(19.0, 40.0, d)
			if has_sea:
				# open water on the outer side of sea zones
				if not inside and sea_w > 0.45 and d > 14.0:
					y = lerpf(y, sea - 6.0, smoothstep(0.45, 0.6, sea_w))
					if quay < 0.5 and d > 120.0 and n1 > 0.28:
						y = sea + (n1 - 0.28) * 90.0 * smoothstep(120.0, 240.0, d)     # headlands, islets
				else:
					y = maxf(y, sea + 0.9 + n2)
			if gorge[k] > 0.0:
				y = lerpf(y, minf(y, bed[k] + n2 * 3.0), gorge[k] * smoothstep(19.0, 45.0, ground_road[k]))
			if lim[k] < 1.0e8:
				y = minf(y, lim[k])
			# fade to one level at the rim of the grid, so the far floor meets it
			var rim := mini(mini(ix, nx - ix), mini(iz, nz - iz))
			if rim < 7:
				var low := sea - 6.0 if (has_sea and not inside and sea_w > 0.45) else edge_y
				y = lerpf(low, y, rim / 7.0)
			h[k] = y

# ---------------------------------------------------------------- queries

## Terrain height, interpolated on the same triangles the mesh is made of.
func height(x: float, z: float) -> float:
	var fx := clampf((x - x0) / CELL, 0.0, nx - 0.001)
	var fz := clampf((z - z0) / CELL, 0.0, nz - 0.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var k := iz * (nx + 1) + ix
	var h00 := h[k]
	var h11 := h[k + nx + 2]
	if fx >= fz:
		var h10 := h[k + 1]
		return h00 + (h10 - h00) * fx + (h11 - h10) * fz
	var h01 := h[k + nx + 1]
	return h00 + (h11 - h01) * fx + (h01 - h00) * fz

func water(x: float, z: float) -> bool:
	return sea > -1.0e8 and height(x, z) < sea + 0.1

# ---------------------------------------------------------------- mesh

func build_mesh(mat: Material) -> void:
	var n := (nx + 1) * (nz + 1)
	var col := PackedColorArray()
	col.resize(n)
	var normals := PackedVector3Array()
	normals.resize(n)
	var rockness := PackedFloat32Array()
	rockness.resize(n)
	var urban := PackedVector2Array()
	urban.resize(n)
	var g1: Color = th.ground[0]
	var g2: Color = th.ground[1]
	var rock: Color = th.rock
	var beach: Variant = th.get("beach")
	var town := PackedFloat32Array()
	var lava := PackedFloat32Array()
	for i in t.count:
		var z: String = w.zone_of[i]
		town.append(1.0 if z in ["city", "downtown", "neon", "harbor", "industrial", "bridge"] else (0.35 if z in ["village", "coast", "airport"] else 0.0))
		lava.append(1.0 if th.zones.get(z, th.zones.open).shape.has("lava") else 0.0)
	for iz in nz + 1:
		for ix in nx + 1:
			var k := iz * (nx + 1) + ix
			var x := x0 + ix * CELL
			var z := z0 + iz * CELL
			var hl := h[k - 1] if ix > 0 else h[k]
			var hr := h[k + 1] if ix < nx else h[k]
			var hu := h[k - nx - 1] if iz > 0 else h[k]
			var hd := h[k + nx + 1] if iz < nz else h[k]
			var nrm := Vector3(hl - hr, 2.0 * CELL, hu - hd).normalized()
			normals[k] = nrm
			var m := clampf(_noise.get_noise_2d(x * 0.016, z * 0.016 + 40.0) * 1.8 + 0.5, 0.0, 1.0)
			var c := g1.lerp(g2, m)
			var steep := smoothstep(0.92, 0.70, nrm.y)
			c = c.lerp(rock, steep)
			rockness[k] = steep
			if beach != null and h[k] < sea + 2.6:
				c = beach
			if sea > -1.0e8 and h[k] < sea:
				c = c.darkened(0.55)
			# broad patches, so open land never reads as one flat fill
			var patch_n := _noise.get_noise_2d(x * 0.0071 + 80.0, z * 0.0071)
			c = c.darkened(clampf(patch_n * 0.45, 0.0, 0.22)).lightened(clampf(-patch_n * 0.25, 0.0, 0.10))
			# crests catch the light, hollows sit in shade
			var mean := (hl + hr + hu + hd) * 0.25
			c = c.lightened(clampf((h[k] - mean) * 0.16, 0.0, 0.3)).darkened(clampf((mean - h[k]) * 0.2, 0.0, 0.35))
			# dry, worn verge right beside the road
			c = c.darkened(0.10 * smoothstep(30.0, 12.0, dist[k]))
			col[k] = c
			var u := 0.0
			var lv := 0.0
			if dist[k] < 200.0:
				var q: Array = w.nearest_xz(x, z, 80.0)
				if q[1] >= 0:
					u = town[q[1]] * smoothstep(80.0, 40.0, q[0])
					lv = lava[q[1]]
			if dist[k] >= 60.0:
				u = maxf(u, town[(ix * 7 + iz * 13) % t.count] * 0.5)
				lv = maxf(lv, 1.0 if th.zones.has("lava") and th.id == "volkan" else 0.0)
			urban[k] = Vector2(u, lv)
	var floor_y := sea - 4.0 if sea > -1.0e8 else -1.0e9
	for tz in range(0, nz, TILE):
		for tx in range(0, nx, TILE):
			var g := Geo.new()
			for iz in range(tz, mini(tz + TILE, nz)):
				for ix in range(tx, mini(tx + TILE, nx)):
					var k := iz * (nx + 1) + ix
					var q := [k, k + 1, k + nx + 2, k + nx + 1]
					if h[q[0]] < floor_y and h[q[1]] < floor_y and h[q[2]] < floor_y and h[q[3]] < floor_y:
						continue
					for j: int in [0, 1, 2, 0, 2, 3]:
						var p: int = q[j]
						g.v.push_back(Vector3(x0 + (p % (nx + 1)) * CELL, h[p], z0 + (p / (nx + 1)) * CELL))
						g.n.push_back(normals[p])
						g.c.push_back(col[p])
						g.uv.push_back(urban[p])
						g.uv2.push_back(Vector2(rockness[p], 0))
			if not g.empty():
				w._add_mesh(g.mesh(mat), 0.0, false)
	# flat floor beyond the grid (the sea covers it on the coast side)
	if sea <= -1.0e8:
		var far := Geo.new()
		var c := g1.lerp(g2, 0.5)
		var x1 := x0 + nx * CELL
		var z1 := z0 + nz * CELL
		var out := 2400.0
		var y := edge_y
		for r: Array in [[x0 - out, z0 - out, x1 + out, z0], [x0 - out, z1, x1 + out, z1 + out], [x0 - out, z0, x0, z1], [x1, z0, x1 + out, z1]]:
			far.quad(Vector3(r[0], y, r[3]), Vector3(r[2], y, r[3]), Vector3(r[2], y, r[1]), Vector3(r[0], y, r[1]), c)
		for i in far.uv2.size():
			far.uv2[i] = Vector2.ZERO
		w._add_mesh(far.mesh(mat), 0.0, false)
