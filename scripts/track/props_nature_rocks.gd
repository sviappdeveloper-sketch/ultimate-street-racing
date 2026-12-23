extends RefCounted
## Rocks, cliffs, desert and ice props.

const Geo := preload("res://scripts/track/geo.gd")
const K := preload("res://scripts/track/props_nature_kit.gd")

## Colour callback: ground AO, optional strata bands, mottling and a tint on upward faces.
## o: top (Color) + top_at (normal.y threshold), bands [colors], band_h, mottle, ao.
static func paint(base: Color, y0: float, h: float, o := {}) -> Callable:
	var bands: Array = o.get("bands", [])
	var bh: float = o.get("band_h", 1.0)
	var mottle: float = o.get("mottle", 0.14)
	var ao: float = o.get("ao", 0.42)
	var has_top: bool = o.has("top")
	var top: Color = o.get("top", base)
	var at: float = o.get("top_at", 0.62)
	return func(p: Vector3, n: Vector3) -> Color:
		var c := base
		if not bands.is_empty():
			var u := (p.y + K.nz(p.x * 0.25, p.y * 0.1, p.z * 0.25) * bh * 1.3) / bh
			var i := posmod(floori(u), bands.size())
			c = bands[i].lerp(bands[posmod(i + 1, bands.size())], smoothstep(0.7, 1.0, u - floorf(u)))
		if has_top:
			c = c.lerp(top, smoothstep(at - 0.18, at + 0.12, n.y + K.nz(p.x * 1.3, p.y * 1.3, p.z * 1.3) * 0.25))
		var s := 1.0 + K.nz(p.x * 0.9, p.y * 0.9, p.z * 0.9) * mottle * 2.0
		var t := clampf((p.y - y0) / h, 0.0, 1.0)
		s *= 1.0 - ao + ao * 1.12 * sqrt(t)
		if n.y < 0.0:
			s *= 1.0 + n.y * 0.3
		return K.mul(c, s)

# ---------------------------------------------------------------- boulders

static func rocks(g: Geo, kind: String, variant: int, far: bool) -> void:
	var rn := K.rng(kind, variant)
	var lvl := 0 if far else 2
	var base: Color
	var o := {}
	match kind:
		"rock_red":
			base = Color(0.72, 0.38, 0.24)
			o = {"bands": [Color(0.74, 0.39, 0.24), Color(0.83, 0.52, 0.30), Color(0.60, 0.29, 0.20), Color(0.86, 0.62, 0.42)], "band_h": 0.55, "top": Color(0.88, 0.60, 0.38)}
		"rock_grey":
			base = Color(0.40, 0.40, 0.41)
			o = {"top": Color(0.40, 0.46, 0.24) if variant == 1 else Color(0.52, 0.50, 0.47), "mottle": 0.26}
		_:
			base = Color(0.45, 0.41, 0.36)
			o = {"top": Color(0.53, 0.50, 0.42), "mottle": 0.24}
	var seed_ := int(rn.seed % 100000)
	var parts := []      # [centre, radii, cuts, rough, soft]
	if kind == "boulder":
		parts = [[Vector3(0, 0.95, 0), Vector3(1.55, 1.3, 1.35), 4, 0.16, 0.8],
			[Vector3(1.55, 0.3, 0.7), Vector3(0.6, 0.45, 0.55), 3, 0.2, 0.7],
			[Vector3(-1.45, 0.2, 0.5 - variant * 0.4), Vector3(0.45, 0.32, 0.42), 3, 0.2, 0.7]]
	elif kind == "rock_red":
		var lean := 1.0 if variant != 1 else -1.0
		parts = [[Vector3(0, 1.5 + variant * 0.25, 0), Vector3(1.35, 2.3 + variant * 0.4, 1.25), 11, 0.2, 0.2],
			[Vector3(1.5 * lean, 0.65, 0.3), Vector3(1.05, 1.15, 1.0), 10, 0.22, 0.2],
			[Vector3(-1.25 * lean, 0.35, 0.8), Vector3(0.75, 0.6, 0.7), 8, 0.22, 0.25]]
	else:
		parts = [[Vector3(0, 0.85, 0), Vector3(1.6 + variant * 0.2, 1.55, 1.3), 10, 0.22, 0.25],
			[Vector3(1.45, 0.45, 0.6), Vector3(0.9, 0.8, 0.85), 9, 0.22, 0.25],
			[Vector3(-1.4, 0.55, -0.2 + variant * 0.3), Vector3(0.85, 1.05, 0.8), 9, 0.2, 0.2]]
	for i in parts.size():
		var p: Array = parts[i]
		if far:
			if i < 2:
				K.rock(g, p[0], p[1] * 1.08, seed_ + i * 31, 0, paint(base, 0.0, 3.2, o), 3, 0.15, 0.3, -0.6)
			continue
		var l := lvl if i < 2 else 1
		K.rock(g, p[0], p[1], seed_ + i * 31, l, paint(base, 0.0, 3.0 if kind != "rock_red" else 3.8, o), p[2], p[3], p[4], -0.55)
	if not far:
		for i in 6:
			var a := rn.randf() * TAU
			var rr := rn.randf_range(1.8, 2.5)
			var s := rn.randf_range(0.1, 0.24)
			K.rock(g, Vector3(cos(a) * rr, s * 0.3, sin(a) * rr), Vector3(s, s * 0.75, s), seed_ + 200 + i, 0, paint(base, 0.0, 1.0, o), 2, 0.2, 0.2)

# ---------------------------------------------------------------- fairy chimneys

static func _chimney(g: Geo, base: Vector3, h: float, r: float, seed_: int, far: bool, windows: bool) -> void:
	var seg := 4 if far else 12
	var off := float(seed_ % 97)
	var lean_x := K.nz(off, 0.3, 0.0) * 0.12
	var lean_z := K.nz(off, 5.3, 0.0) * 0.12
	var prof := []
	var shape := [[1.45, 0.0], [1.12, 0.07], [0.93, 0.19], [0.83, 0.34], [0.70, 0.45], [0.73, 0.52], [0.58, 0.63], [0.47, 0.73], [0.36, 0.81], [0.33, 0.855]]
	if far:
		shape = [[1.3, 0.0], [0.33, 0.855]]
	for s: Array in shape:
		prof.append([r * s[0], h * s[1]])
	var rad := func(a: float, y: float, _j: int) -> float:
		# vertical rain gullies, stronger near the foot
		var gully := absf(K.nz(cos(a) * 2.3 + off, sin(a) * 2.3, y * 0.12))
		return 1.0 + K.nz(cos(a) + off, y * 0.45, sin(a)) * 0.2 - gully * 0.3 * (1.0 - y / h * 0.6)
	var col := func(p: Vector3, _n: Vector3) -> Color:
		var u := (p.y - base.y) / h
		var band := K.nz(off, (p.y - base.y) * 1.15 + K.nz(p.x * 0.4, 0, p.z * 0.4) * 0.6, 2.0)
		var c := Color(0.87, 0.73, 0.57).lerp(Color(0.93, 0.83, 0.68), clampf(u * 1.3, 0, 1))
		c = c.lerp(Color(0.80, 0.55, 0.43), smoothstep(0.08, 0.34, band))
		c = c.lerp(Color(0.97, 0.91, 0.80), smoothstep(0.1, 0.36, -band))
		var out := Vector2(p.x - base.x, p.z - base.z).length() / maxf(r, 0.1)
		var groove := clampf(out / maxf(1.45 - u * 1.3, 0.35), 0.0, 1.1)
		return K.mul(c, (0.62 + 0.38 * smoothstep(0.0, 0.3, u)) * (0.72 + 0.3 * groove) * (1.0 + K.nz(p.x * 1.7, p.y * 1.7, p.z * 1.7) * 0.12))
	var p := []
	for s: Array in prof:
		p.append(s)
	var tmp := Geo.new()
	K.lathe(tmp, Vector3.ZERO, p, seg, rad, func(q: Vector3, n: Vector3) -> Color: return col.call(q + base, n), 0.75, K.MATTE, false)
	var sh := Basis(Vector3(1, 0, 0), Vector3(lean_x, 1, lean_z), Vector3(0, 0, 1))
	g.add(tmp, Transform3D(sh, base))
	var top := base + Vector3(lean_x * h * 0.855, h * 0.855, lean_z * h * 0.855)
	# basalt cap: a tilted dark cone-hat with an overhang
	var cr := r * 0.62
	var ch := h * 0.2
	var capg := Geo.new()
	var crad := func(a: float, y: float, _j: int) -> float:
		return 1.0 + K.nz(cos(a) * 1.8 + off + 20.0, y, sin(a) * 1.8) * 0.3
	var ccol := func(q: Vector3, n: Vector3) -> Color:
		var c := Color(0.45, 0.34, 0.29).lerp(Color(0.66, 0.55, 0.45), clampf(q.y / ch, 0, 1))
		return K.mul(c, (0.62 if n.y < -0.2 else 1.0) * (1.0 + K.nz(q.x * 2.0, q.y * 2.0, q.z * 2.0) * 0.25))
	var cprof := [[r * 0.3, -ch * 0.08], [cr, ch * 0.02], [cr * 0.95, ch * 0.28], [cr * 0.62, ch * 0.62], [cr * 0.24, ch * 1.0], [0.0, ch * 1.08]]
	if far:
		cprof = [[cr, 0.0], [0.0, ch * 1.05]]
	K.lathe(capg, Vector3.ZERO, cprof, seg, crad, ccol, 0.5, K.MATTE, false)
	g.add(capg, Transform3D(Basis(Vector3(0, 0, 1), K.nz(off, 9.0, 0) * 0.22), top))
	if windows and not far:
		# rock-cut doors and dovecote windows facing the road
		var spots := [[0.0, 0.035, 0.34, 0.65], [-0.34, 0.25, 0.2, 0.34], [0.3, 0.33, 0.18, 0.3], [0.05, 0.47, 0.16, 0.26]]
		for w: Array in spots:
			var y: float = h * w[1]
			var a: float = PI * 0.5 + w[0]
			var pr := 0.0
			for j in prof.size() - 1:
				if y >= prof[j][1] and y <= prof[j + 1][1]:
					pr = lerpf(prof[j][0], prof[j + 1][0], (y - prof[j][1]) / (prof[j + 1][1] - prof[j][1]))
			var k: float = maxf(rad.call(a, y, 0), rad.call(a, y + h * 0.05, 0))
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(d.z, 0, -d.x)
			var o := base + d * (pr * k + 0.06) + Vector3(lean_x * y, y, lean_z * y)
			var ww: float = w[2] * r * 0.42
			var hh: float = w[3] * r * 0.42
			var dark := Color(0.16, 0.10, 0.08)
			var rim := Color(0.62, 0.47, 0.36)
			var back := -d * (hh * 0.25)
			for q: Array in [[1.35, rim, -0.02], [1.0, dark, 0.02]]:
				var s: float = q[0]
				var oo: Vector3 = o + d * q[2]
				var a0 := oo - side * ww * s
				var a1 := oo + side * ww * s
				var a2 := a1 + Vector3(0, hh * (0.9 + s * 0.1), 0) + back
				var a3 := a0 + Vector3(0, hh * (0.9 + s * 0.1), 0) + back
				var a4 := oo + Vector3(0, hh * (0.9 + s * 0.6), 0) + back * 1.3
				K.ftri(g, a0, a1, a2, q[1], q[1], q[1])
				K.ftri(g, a0, a2, a3, q[1], q[1], q[1])
				K.ftri(g, a3, a2, a4, q[1], q[1], q[1])

static func fairy(g: Geo, cluster: bool, variant: int, far: bool) -> void:
	var s := 1000 + variant * 311
	if not cluster:
		match variant:
			0:
				_chimney(g, Vector3.ZERO, 9.5, 1.65, s, far, true)
				if not far:
					_chimney(g, Vector3(1.8, -0.2, -0.7), 3.6, 0.7, s + 1, far, false)
			1:
				_chimney(g, Vector3(-0.7, 0, 0), 8.2, 1.4, s + 2, far, true)
				_chimney(g, Vector3(1.0, 0, -0.4), 6.6, 1.2, s + 3, far, false)
			_:
				_chimney(g, Vector3.ZERO, 7.2, 1.85, s + 4, far, true)
				_chimney(g, Vector3(-1.9, -0.1, 0.5), 4.6, 0.85, s + 5, far, false)
		return
	var spots := [[0.0, -2.0, 14.0, 2.5], [-4.6, -0.5, 10.0, 1.9], [4.4, -0.8, 11.5, 2.0], [-2.2, 2.6, 6.5, 1.35], [2.4, 3.0, 5.0, 1.1], [7.4, 1.6, 6.8, 1.3], [-7.4, 1.4, 5.4, 1.2]]
	for i in spots.size():
		var q: Array = spots[i]
		if far and i > 4:
			continue

		var h: float = q[2] * (1.0 + K.nz(i * 3.1, variant * 2.0, 0.5) * 0.45)
		var x: float = q[0] * (-1.0 if variant == 1 else 1.0)
		if i < 5:
			_chimney(g, Vector3(x, 0, q[1]), h, q[3], s + i, far, i == 0 or i == 1)
		else:
			_chimney(g, Vector3(x, 0, q[1]), h, q[3], s + i, true, false)
	if not far:
		for i in 5:
			K.rock(g, Vector3(-6.0 + i * 3.0, 0.2, 3.6 - absf(i - 2) * 0.3), Vector3(1.5, 0.7, 1.2), s + 40 + i, 1,
				paint(Color(0.86, 0.73, 0.58), 0.0, 1.0, {"mottle": 0.2, "ao": 0.3}), 4, 0.25, 0.6, -0.3)

# ---------------------------------------------------------------- arch

static func arch_rock(g: Geo, variant: int, far: bool) -> void:
	var o := {"bands": [Color(0.76, 0.40, 0.23), Color(0.85, 0.53, 0.30), Color(0.62, 0.29, 0.19), Color(0.89, 0.63, 0.40)], "band_h": 1.1, "top": Color(0.90, 0.62, 0.38), "mottle": 0.16, "ao": 0.3}
	var col := paint(Color(0.74, 0.40, 0.25), 0.0, 11.0, o)
	var span := 7.2 + variant * 0.6
	var high := 9.0 - variant * 0.7
	var steps := 5 if far else 26
	var seg := 4 if far else 11
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for k in steps + 1:
		var u := float(k) / steps
		var a := PI * (1.0 - u)
		# squared-off arch: thick legs, thinner crown
		var ca := cos(a)
		var sa := sin(a)
		var mid := Vector3(signf(ca) * pow(absf(ca), 0.7) * span, pow(sa, 0.62) * high - 0.4, 0)
		var thick := lerpf(2.5, 1.2, sa) + (0.5 if variant == 1 and u < 0.5 else 0.0)
		var inward := Vector3(-ca, -sa * 0.8, 0).normalized()
		var tang := Vector3(-inward.y, inward.x, 0)
		for i in seg:
			var b := TAU * i / seg
			var d := inward * cos(b) + Vector3(0, 0, 1) * sin(b)
			# blocky cross-section
			var sq := 1.0 / maxf(maxf(absf(cos(b)), absf(sin(b))), 0.78)
			var q := mid + d * thick * sq * Vector3(1, 1, 1.05)
			var nn := 1.0 + K.nz(q.x * 0.34 + variant * 9.0, q.y * 0.5, q.z * 0.34) * 0.34 + K.nz(q.x * 0.5, q.y * 2.4, q.z * 0.5) * 0.14
			p.push_back(mid + (q - mid) * nn + tang * K.nz(b * 2.0, u * 9.0, 4.0) * 0.08)
	for k in steps:
		for i in seg:
			var a := k * seg + i
			var b := k * seg + (i + 1) % seg
			var c := a + seg
			var d := b + seg
			# inward -> +z around a tube travelling left to right
			idx.append_array(PackedInt32Array([a, b, d, a, d, c]))
	K.emit(g, p, idx, col, 0.55)
	var feet := [[-span - 0.4, 0.8, 0.2, 3.0, 2.6], [span + 0.3, 0.6, -0.2, 2.7, 2.2], [-span + 2.6, 0.2, 1.6, 1.2, 0.8], [span - 2.4, 0.15, -1.4, 0.9, 0.6], [span + 3.0, 0.3, 1.0, 1.3, 1.0]]
	for i in feet.size():
		if far and i > 1:
			break
		var f: Array = feet[i]
		K.rock(g, Vector3(f[0], f[1], f[2]), Vector3(f[3], f[4], f[3] * 0.85), 400 + i + variant * 9, 0 if far else (2 if i < 2 else 1), col, 6, 0.18, 0.35, -0.4)

# ---------------------------------------------------------------- walls

## Long cliff face: profile rows swept along x with flutes and blocks. prof = [[z, y_frac]], front to back.
static func _wall(g: Geo, len_: float, h: float, prof: Array, nx: int, seed_: float, col: Callable, soft: float, flute: float) -> void:
	var ny := prof.size()
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in ny:
		for i in nx + 1:
			var u := float(i) / nx
			var x := (u - 0.5) * len_
			var z: float = prof[j][0]
			var yf: float = prof[j][1]
			var end := smoothstep(0.0, 0.16, u) * smoothstep(0.0, 0.16, 1.0 - u)
			var top := h * (1.0 + K.nz(x * 0.11 + seed_, 1.0, 0.0) * 0.3) * lerpf(0.55, 1.0, end)
			var fl := absf(K.nz(x * 0.33 + seed_, yf * 0.5, 3.0)) * flute + K.nz(x * 0.14, yf * 2.0 + seed_, 7.0) * flute * 0.9
			var block := K.nz(x * 0.55, yf * 3.0, seed_) * flute * 0.18
			var zz := z + (fl * 1.8 + block - flute * 0.6) * (1.0 if j > 0 else 0.3)
			zz -= (1.0 - end) * (z + 3.0) * 0.7 if z > -3.0 else 0.0
			p.push_back(Vector3(x + K.nz(x * 0.5, yf * 5.0, seed_) * 0.6, top * yf + (K.nz(x * 0.6, yf * 3.0, seed_ + 5.0) * 0.14 if j > 0 else -0.3), zz))
	for j in ny - 1:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			idx.append_array(PackedInt32Array([a, b, d, a, d, c]))
	K.emit(g, p, idx, col, soft)
	# end caps
	for side: int in [0, nx]:
		var ring := []
		for j in ny:
			ring.append(p[j * (nx + 1) + side])
		var mid := Vector3(ring[0].x, 0.0, -2.0)
		for j in ny - 1:
			var a: Vector3 = mid
			var b: Vector3 = ring[j]
			var c: Vector3 = ring[j + 1]
			if side > 0:
				var t := b
				b = c
				c = t
			K.ftri(g, a, b, c, col.call(a, Vector3.RIGHT), col.call(b, Vector3.RIGHT), col.call(c, Vector3.RIGHT))

static func mesa_wall(g: Geo, variant: int, far: bool) -> void:
	var h := 13.0 + variant * 2.0
	var o := {"bands": [Color(0.72, 0.36, 0.22), Color(0.84, 0.50, 0.28), Color(0.90, 0.66, 0.43), Color(0.63, 0.28, 0.19), Color(0.80, 0.44, 0.25)], "band_h": 2.1, "top": Color(0.82, 0.58, 0.36), "top_at": 0.75, "ao": 0.3}
	var col := paint(Color(0.74, 0.40, 0.25), 0.0, h, o)
	var prof := [[4.6, 0.0], [3.3, 0.1], [2.1, 0.2], [1.0, 0.3], [0.45, 0.32], [0.35, 0.52], [0.7, 0.56], [0.0, 0.6], [-0.15, 0.82], [0.25, 0.86], [0.2, 0.97], [-0.7, 1.02], [-3.5, 1.04], [-6.0, 0.55], [-7.0, 0.0]]
	if far:
		prof = [[4.6, 0.0], [0.6, 0.3], [0.0, 0.98], [-4.0, 1.02], [-7.0, 0.0]]
	_wall(g, 30.0, h, prof, 7 if far else 36, 4.0 + variant * 13.0, col, 0.35, 0.75)
	if not far:
		for i in 9:
			var x := -12.0 + i * 3.0 + K.nz(i * 1.7, variant, 0) * 2.0
			var s := 0.5 + absf(K.nz(i * 3.3, variant, 1.0)) * 1.6
			K.rock(g, Vector3(x, s * 0.4, 4.2 + K.nz(i, 2.0, variant) * 1.2), Vector3(s, s * 0.8, s * 0.9), 70 + i + variant * 17, 1, col, 8, 0.2, 0.2)

static func cliff_grey(g: Geo, variant: int, far: bool) -> void:
	var h := 14.0 + variant * 1.5
	var o := {"top": Color(0.33, 0.43, 0.20), "top_at": 0.66, "mottle": 0.2, "ao": 0.45}
	var col := paint(Color(0.42, 0.41, 0.39), 0.0, h, o)
	var prof := [[4.0, 0.0], [2.6, 0.12], [1.5, 0.2], [0.7, 0.24], [0.5, 0.45], [-0.1, 0.5], [0.0, 0.7], [-0.9, 0.73], [-0.8, 0.95], [-1.6, 1.03], [-3.6, 1.06], [-6.0, 0.6], [-7.0, 0.0]]
	if far:
		prof = [[4.0, 0.0], [0.7, 0.24], [-0.6, 0.95], [-3.6, 1.05], [-7.0, 0.0]]
	_wall(g, 24.0, h, prof, 7 if far else 32, 31.0 + variant * 11.0, col, 0.3, 1.15)
	if far:
		return
	for i in 7:
		var x := -10.0 + i * 3.3
		var s := 0.6 + absf(K.nz(i * 2.3, variant, 5.0)) * 1.8
		K.rock(g, Vector3(x, s * 0.35, 3.6 + K.nz(i, 8.0, variant)), Vector3(s, s * 0.8, s), 90 + i, 1, col, 8, 0.2, 0.15)
	# shrubs clinging to ledges and the crown
	var green := paint(Color(0.24, 0.36, 0.15), 0.0, 4.0, {"top": Color(0.40, 0.52, 0.22), "ao": 0.0, "mottle": 0.3})
	for i in 11:
		var x := -10.0 + i * 2.0 + K.nz(i, variant, 0) * 2.0
		var yf := 1.02 if i % 3 != 0 else 0.25
		var top := h * (1.0 + K.nz(x * 0.11 + 31.0 + variant * 11.0, 1.0, 0.0) * 0.3) * lerpf(0.55, 1.0, smoothstep(0.0, 0.16, x / 24.0 + 0.5) * smoothstep(0.0, 0.16, 0.5 - x / 24.0))
		var s := 0.55 + absf(K.nz(i * 4.0, 1.0, variant)) * 1.2
		K.rock(g, Vector3(x, top * yf, -1.8 if yf > 0.5 else 1.2), Vector3(s, s * 0.7, s), 300 + i, 0, green, 0, 0.45, 1.0, -0.5)

# ---------------------------------------------------------------- dune

static func dune(g: Geo, variant: int, far: bool) -> void:
	var nx := 6 if far else 24
	var nz_ := 4 if far else 16
	var len_ := 26.0
	var wid := 14.0
	var h := 3.6 + variant * 0.7
	var dirv := -1.0 if variant == 1 else 1.0
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in nz_ + 1:
		for i in nx + 1:
			var u := float(i) / nx * 2.0 - 1.0
			var v := float(j) / nz_ * 2.0 - 1.0
			var span := sqrt(maxf(1.0 - u * u, 0.0))
			# sharp crest, gentle windward side, steep slip face; horns curve forward
			var crest := -0.1 + 0.3 * sin(u * 2.6 + variant) * dirv
			var f := 0.0
			if v < crest:
				f = pow(clampf((v + 1.0) / (crest + 1.0), 0, 1), 1.5)
			else:
				f = pow(clampf((1.0 - v) / (1.0 - crest), 0, 1), 1.9)
			var y := h * f * pow(span, 1.4) * (1.0 + K.nz(u * 2.0 + variant * 5.0, v * 2.0, 0.0) * 0.2)
			var z := v * wid * 0.5 * (0.35 + 0.65 * span) + (u * u) * 3.0
			p.push_back(Vector3(u * len_ * 0.5, y - 0.08, z))
	for j in nz_:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + 1
			var c := a + nx + 1
			var d := c + 1
			idx.append_array(PackedInt32Array([a, c, d, a, d, b]))
	var col := func(q: Vector3, n: Vector3) -> Color:
		var rip := sin(q.z * 4.2 + q.x * 1.1 + K.nz(q.x * 0.3, 0, q.z * 0.3) * 5.0) * 0.5 + 0.5
		var c := Color(0.88, 0.70, 0.44).lerp(Color(0.95, 0.80, 0.54), clampf(q.y / h, 0, 1))
		var s := 0.93 + 0.11 * rip * clampf(n.y * 2.0 - 0.9, 0, 1)
		if n.z > 0.25:
			s *= 0.90
		return K.mul(c, s * (0.9 + 0.1 * clampf(q.y * 1.5, 0, 1)))
	K.emit(g, p, idx, col, 0.8)

# ---------------------------------------------------------------- volcanic

static func lava_rock(g: Geo, variant: int, far: bool) -> void:
	var col := paint(Color(0.21, 0.17, 0.17), 0.0, 2.6, {"top": Color(0.31, 0.27, 0.26), "mottle": 0.35, "ao": 0.25})
	var parts := [[Vector3(0, 0.8, 0), Vector3(1.4, 1.35, 1.25)], [Vector3(1.45, 0.45, 0.5), Vector3(0.85, 0.75, 0.8)], [Vector3(-1.3, 0.35, 0.6), Vector3(0.75, 0.6, 0.7)]]
	var meshes := []
	for i in parts.size():
		if far and i > 1:
			break
		meshes.append(K.rock(g, parts[i][0], parts[i][1], 500 + i * 7 + variant * 41, 0 if far else (2 if i == 0 else 1), col, 9, 0.3, 0.0, -0.5))
	# glowing fissures: walks along mesh edges, so they hug the facets
	var rn := K.rng("lava", variant)
	var glow_e := Vector2(0.8, 0.6)
	var walks := 3 if far else 7
	for c in walks:
		var which := 0 if far or c < 5 else 1 + (c % 2)
		if which >= meshes.size():
			which = 0
		var p: PackedVector3Array = meshes[which][0]
		var idx: PackedInt32Array = meshes[which][1]
		var centre: Vector3 = parts[which][0]
		var a := PI * 0.5 + ((c % 4) - 1.5) * 0.7 + rn.randf_range(-0.3, 0.3)
		var start := centre + Vector3(cos(a) * 0.6, rn.randf_range(0.5, 1.0), sin(a) * 0.6) * (parts[which][1] as Vector3)
		var cur := 0
		for i in p.size():
			if p[i].distance_squared_to(start) < p[cur].distance_squared_to(start):
				cur = i
		var steps := 2 if far else 5
		var used := {cur: true}
		for k in steps:
			var best := -1
			var score := -1e9
			for t in idx.size():
				if idx[t] != cur:
					continue
				var o := t - t % 3
				for j in 3:
					var other := idx[o + j]
					if used.has(other):
						continue
					var sc := (p[cur] - p[other]).normalized().y + rn.randf() * 0.9
					if sc > score:
						score = sc
						best = other
			if best < 0 or p[best].y < 0.0:
				break
			used[best] = true
			var p0 := p[cur]
			var p1 := p[best]
			var nn := ((p0 + p1) * 0.5 - centre).normalized()
			var w0 := (0.09 if not far else 0.08) * (1.0 - 0.75 * float(k) / steps)
			var w1 := (0.09 if not far else 0.08) * (1.0 - 0.75 * float(k + 1) / steps)
			var side := (p1 - p0).cross(nn).normalized()
			var lift := nn * 0.025
			var hot := Color(1.0, 0.66, 0.14)
			var red := Color(0.80, 0.14, 0.02)
			K.leaf(g, p0 + lift - side * w0 * 1.3, p0 + lift * 2.0, p1 + lift * 2.0, nn, red, hot, hot, glow_e)
			K.leaf(g, p0 + lift * 2.0, p0 + lift + side * w0 * 1.3, p1 + lift * 2.0, nn, hot, red, hot, glow_e)
			K.leaf(g, p0 + lift - side * w0 * 1.3, p1 + lift * 2.0, p1 + lift - side * w1, nn, red, hot, red, glow_e)
			K.leaf(g, p0 + lift + side * w0 * 1.3, p1 + lift + side * w1, p1 + lift * 2.0, nn, red, red, hot, glow_e)
			cur = best
	if not far:
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			K.rock(g, Vector3(cos(a) * 2.2, 0.1, sin(a) * 1.9), Vector3(0.25, 0.2, 0.22), 560 + i, 0, col, 3, 0.3, 0.0)

static func basalt_column(g: Geo, variant: int, far: bool) -> void:
	var rn := K.rng("basalt", variant)
	var rad := 0.52
	if far:
		for q: Array in [[0.0, -0.7, 6.2], [-1.2, 0.0, 4.4], [1.2, 0.0, 4.0], [-2.3, 0.3, 2.0], [2.3, 0.4, 1.8], [0.0, 0.9, 2.2]]:
			var hh: float = q[2] + variant * 0.5
			K.bbox(g, K.at(q[0], hh * 0.5, q[1], 0.5), Vector3(1.15, hh, 1.15), 0.0, Color(0.34, 0.33, 0.36), K.MATTE, 0.3)
		return
	for row in range(-2, 3):
		for i in range(-3, 4):
			var x := (i + 0.5 * posmod(row, 2)) * rad * 1.74
			var z := row * rad * 1.5
			var d := Vector2(x / 3.0, z / 1.9).length()
			if d > 1.05:
				continue
			var h := (1.0 - d * 0.62) * (5.6 + variant * 0.8) - z * 0.7 + rn.randf_range(-0.5, 0.7)
			h = maxf(h, 0.35)
			if far and (row + i) % 2 != 0:
				continue
			var r := rad * (1.7 if far else 0.985)
			var tint := rn.randf_range(0.82, 1.18)
			var lo := K.mul(Color(0.20, 0.20, 0.23), tint)
			var hi := K.mul(Color(0.42, 0.40, 0.42), tint)
			var tilt := Vector3(rn.randf_range(-0.07, 0.07), 0, rn.randf_range(-0.07, 0.07))
			var top := []
			var bot := []
			var inner := []
			for k in 6:
				var a := TAU * k / 6.0 + PI / 6.0
				var dv := Vector3(cos(a), 0, sin(a)) * r
				var yy := h + dv.dot(tilt) * 2.0
				bot.append(Vector3(x, -0.2, z) + dv)
				top.append(Vector3(x, yy - 0.09, z) + dv)
				inner.append(Vector3(x, yy, z) + dv * 0.82)
			for k in 6:
				var j := (k + 1) % 6
				K.fquad(g, bot[j], bot[k], top[k], top[j], K.mul(lo, 0.65), hi)
				if not far:
					K.fquad(g, top[j], top[k], inner[k], inner[j], K.mul(hi, 1.1), K.mul(hi, 1.45))
			var cap := K.mul(Color(0.47, 0.45, 0.44), tint * rn.randf_range(0.9, 1.15))
			var src: Array = top if far else inner
			var c := Vector3(x, h, z)
			for k in (3 if far else 6):
				var j: int = (k + (2 if far else 1)) % 6
				var kk: int = k * 2 if far else k
				if far:
					j = (kk + 2) % 6
				K.ftri(g, c, src[j], src[kk % 6], cap, cap, cap)

static func volcano(g: Geo, variant: int, far: bool) -> void:
	var h := 40.0 + variant * 5.0
	var seg := 8 if far else 56
	var prof := [[60.0, -0.5], [46.0, 0.12], [34.0, 0.3], [24.5, 0.5], [17.5, 0.68], [12.5, 0.85], [9.6, 0.98], [8.4, 1.0], [6.4, 0.93], [3.0, 0.83]]
	if far:
		prof = [[60.0, -0.5], [27.0, 0.45], [9.6, 1.0]]
	for q: Array in prof:
		q[1] = maxf(q[1], 0.0) * h if q[1] >= 0.0 else q[1]
	var off := variant * 17.0
	var rad := func(a: float, y: float, _j: int) -> float:
		var u := y / h
		var gully := absf(K.nz(cos(a) * 4.5 + off, sin(a) * 4.5, u * 1.2))
		var lump := K.nz(cos(a) * 1.6 + off, u * 3.0, sin(a) * 1.6)
		return 1.0 + lump * 0.22 - gully * 0.3 * (1.0 - u * 0.6)
	var col := func(p: Vector3, n: Vector3) -> Color:
		var u := p.y / h
		var a := atan2(p.z, p.x)
		var c := Color(0.27, 0.30, 0.17).lerp(Color(0.38, 0.27, 0.22), smoothstep(0.1, 0.36, u + K.nz(a * 3.0, u * 5.0, off) * 0.18))
		c = c.lerp(Color(0.24, 0.19, 0.19), smoothstep(0.55, 0.85, u))
		var gully := absf(K.nz(cos(a) * 4.5 + off, sin(a) * 4.5, u * 1.2))
		var s := 0.68 + gully * 1.0 + K.nz(p.x * 0.3, p.y * 0.3, p.z * 0.3) * 0.25
		# inside of the crater glows
		var inside := n.x * p.x + n.z * p.z < 0.0 and u > 0.75
		if inside:
			c = Color(0.55, 0.16, 0.08)
		return K.mul(c, s)
	K.lathe(g, Vector3.ZERO, prof, seg, rad, col, 0.45, K.MATTE, false)
	# molten lake
	var ly: float = float(prof[-1][1]) + 0.3
	var ls: int = 8 if far else 16
	if far:
		ly = h * 0.99
	for i in ls:
		var a0 := TAU * i / ls
		var a1 := TAU * (i + 1) / ls
		K.ftri(g, Vector3(0, ly, 0), Vector3(cos(a1), 0, sin(a1)) * 4.6 + Vector3(0, ly, 0), Vector3(cos(a0), 0, sin(a0)) * 4.6 + Vector3(0, ly, 0),
			Color(1.0, 0.78, 0.22), Color(0.95, 0.30, 0.04), Color(0.95, 0.30, 0.04), Vector2(1.4, 0.6))
	# lava streams pouring down the road side
	var streams := [[PI * 0.5 - 0.15, 0.3, 1.7], [PI * 0.5 + 1.0, 0.55, 1.1], [PI * 0.5 - 1.3, 0.5, 1.2]]
	for si in streams.size():
		if far and si > 0:
			break
		var st: Array = streams[si]
		var n := 2 if far else 12
		var pl := Vector3.ZERO
		var pr := Vector3.ZERO
		for k in n + 1:
			var t := float(k) / n
			var u := lerpf(1.0, st[1], t)
			var rr := 0.0
			for j in 7 if not far else 2:
				var lo: float = prof[j][1] / h
				var hi: float = prof[j + 1][1] / h
				if u >= lo and u <= hi:
					rr = lerpf(prof[j][0], prof[j + 1][0], (u - lo) / maxf(hi - lo, 0.001))
			var a: float = st[0] + K.nz(t * 4.0, si * 3.0, off) * 0.3 * t
			var w: float = st[2] * (0.5 + t * 0.6) * (1.0 - smoothstep(0.7, 1.0, t)) * (1.8 if far else 1.0)
			var rk: float = rr * maxf(rad.call(a, u * h, 0), 0.8) + 0.45
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			var c := d * rk + Vector3(0, u * h + 0.25, 0)
			var l := c + side * w - d * 0.3
			var r := c - side * w - d * 0.3
			if k > 0:
				var c0 := Color(1.0, 0.62, 0.12).lerp(Color(0.72, 0.13, 0.03), float(k - 1) / n)
				var c1 := Color(1.0, 0.62, 0.12).lerp(Color(0.72, 0.13, 0.03), t)
				var mp := (pl + pr) * 0.5 + d * 0.5
				var mc := c + d * 0.2
				var e := Vector2(1.0, 0.6)
				K.leaf(g, pl, mp, l, d, K.mul(c0, 0.6), c0, K.mul(c1, 0.6), e)
				K.leaf(g, l, mp, mc, d, K.mul(c1, 0.6), c0, c1, e)
				K.leaf(g, mp, pr, mc, d, c0, K.mul(c0, 0.6), c1, e)
				K.leaf(g, mc, pr, r, d, c1, K.mul(c0, 0.6), K.mul(c1, 0.6), e)
			pl = l
			pr = r
	# smoke plume
	var smoke := func(p: Vector3, n: Vector3) -> Color:
		return K.mul(Color(0.45, 0.42, 0.43), 0.85 + 0.3 * n.y + K.nz(p.x * 0.2, p.y * 0.2, p.z * 0.2) * 0.2 + (p.y - h) * 0.008)
	var puffs := [[0.0, 3.5, 4.6], [2.6, 9.0, 5.8], [6.0, 15.0, 7.0], [11.0, 20.0, 6.0]]
	for i in (1 if far else puffs.size()):
		var q: Array = puffs[2 if far else i]
		var r: float = q[2]
		K.rock(g, Vector3(q[0], h + q[1], 0), Vector3(r, r * 0.82, r), 800 + i, 0 if far else 2, smoke, 0, 0.3, 1.0, -1.2, Vector2(0.06, 1.0))

# ---------------------------------------------------------------- ice

static func _ice_col(h: float) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		var t := clampf(p.y / h, 0, 1)
		var c := Color(0.36, 0.66, 0.84).lerp(Color(0.80, 0.93, 0.98), t)
		c = c.lerp(Color(0.95, 0.97, 1.0), smoothstep(0.5, 0.9, n.y))
		return K.mul(c, 0.92 + absf(n.x) * 0.12 + K.nz(p.x * 1.4, p.y * 0.5, p.z * 1.4) * 0.16)

static func _shard(g: Geo, base: Vector3, r: float, h: float, lean: Vector3, sides: int, col: Callable, e: Vector2, rot: float) -> void:
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in 3:
		var f: float = [1.0, 0.86, 0.0][j]
		var y: float = [-0.15, 0.72, 0.9][j]
		for i in sides:
			var a := TAU * i / sides + rot
			var rr := r * (f if j < 2 else 0.6) * (1.0 + K.nz(i * 2.1, rot, j * 0.3) * 0.5)
			var yy := h * y + (K.nz(i * 3.0, rot, 4.0) * h * 0.14 if j > 0 else 0.0)
			p.push_back(base + lean * yy + Vector3(cos(a) * rr, yy, sin(a) * rr))
	p.push_back(base + lean * h + Vector3(0, h, 0))
	for j in 2:
		for i in sides:
			var a := j * sides + i
			var b := j * sides + (i + 1) % sides
			idx.append_array(PackedInt32Array([a, a + sides, b + sides, a, b + sides, b]))
	for i in sides:
		idx.append_array(PackedInt32Array([sides * 2 + i, sides * 3, sides * 2 + (i + 1) % sides]))
	K.emit(g, p, idx, col, 0.0, e)

static func ice_block(g: Geo, variant: int, far: bool) -> void:
	var col := _ice_col(3.2 + variant * 0.4)
	var e := Vector2(0.12, 0.18)
	var shards := [[0.0, 0.0, 0.95, 3.4, 0.06], [1.15, 0.35, 0.65, 2.1, 0.22], [-1.1, 0.2, 0.7, 2.4, -0.2], [0.45, 0.95, 0.45, 1.2, 0.1], [-0.5, -0.9, 0.55, 1.9, -0.05]]
	for i in shards.size():
		if far and i > 2:
			break
		var s: Array = shards[i]
		_shard(g, Vector3(s[0], 0, s[1]), s[2], s[3] * (1.0 + variant * 0.15 * (1 - i % 3)), Vector3(s[4] + variant * 0.04, 0, s[4] * 0.3), 4 if far else 6, col, e, i * 1.3 + variant)
	if not far:
		for i in 6:
			var a := TAU * i / 6.0 + variant
			K.rock(g, Vector3(cos(a) * 1.7, 0.14, sin(a) * 1.5), Vector3(0.38, 0.28, 0.34), 610 + i, 0, col, 4, 0.3, 0.0, -0.5, e)
		K.rock(g, Vector3(0, 0.0, 0), Vector3(2.0, 0.35, 1.7), 630, 1, _ice_col(0.4), 2, 0.25, 0.6, -0.3)

static func iceberg(g: Geo, variant: int, far: bool) -> void:
	var h := 11.0 + variant * 2.0
	var col := _ice_col(h)
	var e := Vector2(0.1, 0.35)
	var lvl := 0 if far else 2
	var parts := [[Vector3(-1.5, h * 0.2, 0), Vector3(5.5, h * 0.62, 4.5), 16], [Vector3(4.5, h * 0.1, 0.8), Vector3(4.2, h * 0.34, 3.6), 14], [Vector3(-6.0, 0.8, 1.6), Vector3(3.0, h * 0.2, 2.8), 12]]
	for i in parts.size():
		var q: Array = parts[i]
		var c: Vector3 = q[0]
		var r: Vector3 = q[1]
		if variant == 1:
			c.x = -c.x
		K.rock(g, c, r, 700 + i + variant * 23, lvl if i == 0 else mini(lvl, 1) if i == 2 else lvl, col, q[2] if not far else 5, 0.3, 0.0, -0.4, e)
	if not far:
		_shard(g, Vector3(0.5 if variant == 0 else -0.5, h * 0.25, -0.6), 2.0, h * 0.7, Vector3(0.12, 0, 0), 6, col, e, 0.4 + variant)
		K.rock(g, Vector3(0, 0.1, 0.5), Vector3(10.0, 0.55, 7.0), 790, 2, _ice_col(1.2), 5, 0.18, 0.2, -0.3, e)

# ---------------------------------------------------------------- snow

static func snow_col(y0: float, h: float) -> Callable:
	return func(p: Vector3, n: Vector3) -> Color:
		var t := clampf((p.y - y0) / h, 0, 1)
		var c := Color(0.70, 0.79, 0.93).lerp(Color(0.95, 0.96, 0.99), smoothstep(0.0, 0.7, t))
		return K.mul(c, 0.94 + 0.06 * n.y + K.nz(p.x * 0.8, p.y * 0.8, p.z * 0.8) * 0.06)

static func snow_bank(g: Geo, variant: int, far: bool) -> void:
	var nx := 6 if far else 22
	var nz_ := 3 if far else 10
	var p := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in nz_ + 1:
		for i in nx + 1:
			var u := float(i) / nx * 2.0 - 1.0
			var v := float(j) / nz_ * 2.0 - 1.0
			var span := sqrt(maxf(1.0 - pow(absf(u), 3.0), 0.0))
			var prof := pow(maxf(1.0 - v * v, 0.0), 0.62)
			var y := (1.15 + variant * 0.15) * prof * span * (1.0 + K.nz(u * 3.3 + variant * 7.0, v * 1.5, 0) * 0.55)
			p.push_back(Vector3(u * 4.0, y - 0.05, v * 1.45 * (0.3 + 0.7 * span) * (1.0 + K.nz(u * 4.0, v, variant) * 0.3)))
	for j in nz_:
		for i in nx:
			var a := j * (nx + 1) + i
			var c := a + nx + 1
			idx.append_array(PackedInt32Array([a, c, c + 1, a, c + 1, a + 1]))
	K.emit(g, p, idx, snow_col(0.0, 1.2), 1.0, Vector2(0.05, 0.7))
	if not far:
		for i in 7:
			var x := -3.3 + i * 1.1 + K.nz(i, variant, 2.0)
			var s := 0.14 + absf(K.nz(i * 5.0, variant, 0)) * 0.4
			K.rock(g, Vector3(x, s * 0.4, 1.3 + K.nz(i, 3.0, variant) * 0.4), Vector3(s, s * 0.75, s), 850 + i, 1 if i % 3 == 0 else 0, snow_col(-0.2, 0.5), 3, 0.25, 0.8, -0.4, Vector2(0.05, 0.7))
