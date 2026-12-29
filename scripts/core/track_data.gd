class_name TrackData
extends RefCounted
## Pure track geometry (no nodes), shared by visuals, physics and the future server.
## The closed centre line is resampled every STEP metres.

const STEP := 2.0

var id := ""
var title := ""
var laps := 2
var theme := "bogaz"
var count := 0
var length := 0.0
var pos := PackedVector3Array()
var tan := PackedVector3Array()    # unit tangent (3D)
var right := PackedVector3Array()  # unit right, includes banking
var up := PackedVector3Array()
var hw := PackedFloat32Array()     # half width of drivable road
var curv := PackedFloat32Array()   # signed curvature 1/m, + = right turn
var ideal := PackedFloat32Array()  # racing line lateral offset
var ramps: Array = []              # [{s, lat, width, len, h, roll}]  s = start of the ramp in metres, roll -1/0/1
var bottles: Array = []            # [{s, lat}] nitro pick-ups
var zones: Array = []              # [{name, from, to}] with from/to in metres
var districts: Array = []          # [{name, from, to}] place names shown while driving (big maps)
var one_way := false              # motorway: all traffic runs our way, in lanes
var open_world := false            # big map: no start gantry, the drive starts anywhere

static func create(def: Dictionary) -> TrackData:
	var t := TrackData.new()
	t.id = def.id
	t.title = def.title
	t.laps = def.laps
	t.theme = def.get("theme", "bogaz")
	t._build(def.points)
	for z in def.get("zones", []):
		t.zones.append({"name": z[0], "from": z[1] * t.length, "to": z[2] * t.length})
	for z in def.get("districts", []):
		t.districts.append({"name": z[0], "from": z[1] * t.length, "to": z[2] * t.length})
	t.one_way = def.get("real", false)
	t.open_world = def.get("open_world", false)
	for r in def.get("ramps", []):
		t.ramps.append({"s": r[0] * t.length, "lat": r[1], "width": r[2], "len": r[3], "h": r[4], "roll": r[5]})
	for b in def.get("bottles", []):
		t.bottles.append({"s": b[0] * t.length, "lat": b[1]})
	return t

## Index of the ramp under a point, or -1.
func ramp_at(s: float, lateral: float) -> int:
	for i in ramps.size():
		var r: Dictionary = ramps[i]
		if s >= r.s and s < r.s + r.len and absf(lateral - r.lat) < r.width * 0.5:
			return i
	return -1

## Ramp surface height above the road. Profile: h * u^1.6, u = 0..1 along the ramp.
func ramp_height(s: float, lateral: float) -> float:
	var i := ramp_at(s, lateral)
	if i < 0:
		return 0.0
	return ramps[i].h * pow((s - ramps[i].s) / ramps[i].len, 1.6)

static func _cr(a: float, b: float, c: float, d: float, u: float) -> float:
	return 0.5 * ((2.0 * b) + (c - a) * u + (2.0 * a - 5.0 * b + 4.0 * c - d) * u * u + (3.0 * b - a - 3.0 * c + d) * u * u * u)

func _build(p: Array) -> void:
	# p: [x, y, z, half_width]
	var n := p.size()
	var dense: Array[Vector4] = []
	for i in n:
		var a: Array = p[(i - 1 + n) % n]
		var b: Array = p[i]
		var c: Array = p[(i + 1) % n]
		var d: Array = p[(i + 2) % n]
		for k in 64:
			var u := k / 64.0
			dense.append(Vector4(_cr(a[0], b[0], c[0], d[0], u), _cr(a[1], b[1], c[1], d[1], u), _cr(a[2], b[2], c[2], d[2], u), lerpf(b[3], c[3], smoothstep(0.0, 1.0, u))))
	var cum := PackedFloat32Array([0.0])
	for i in dense.size():
		var q := dense[i]
		var r := dense[(i + 1) % dense.size()]
		cum.append(cum[i] + Vector3(q.x, q.y, q.z).distance_to(Vector3(r.x, r.y, r.z)))
	var total := cum[cum.size() - 1]
	count = int(round(total / STEP))
	var st := total / count
	var j := 0
	for i in count:
		var s := i * st
		while cum[j + 1] < s:
			j += 1
		var f := (s - cum[j]) / maxf(cum[j + 1] - cum[j], 0.0001)
		var q := dense[j].lerp(dense[(j + 1) % dense.size()], f)
		pos.append(Vector3(q.x, q.y, q.z))
		hw.append(q.w)
	# light smoothing removes spline ripples
	for _pass in 6:
		var np := pos.duplicate()
		for i in count:
			np[i] = (pos[(i - 1 + count) % count] + pos[i] * 2.0 + pos[(i + 1) % count]) * 0.25
		pos = np
	length = 0.0
	for i in count:
		length += pos[i].distance_to(pos[(i + 1) % count])
		tan.append((pos[(i + 1) % count] - pos[(i - 1 + count) % count]).normalized())
	var raw := PackedFloat32Array()
	for i in count:
		var a := tan[(i - 3 + count) % count]
		var b := tan[(i + 3) % count]
		var ang := atan2(a.x * b.z - a.z * b.x, a.x * b.x + a.z * b.z)
		raw.append(ang / (6.0 * step_len()))
	curv = _smooth(raw, 8)
	var bank := _smooth(curv, 14)
	for i in count:
		var r := tan[i].cross(Vector3.UP).normalized()
		var roll := clampf(bank[i] * 9.0, -0.12, 0.12)
		r = r.rotated(tan[i], roll)
		right.append(r)
		up.append(r.cross(tan[i]).normalized())
	var line := _smooth(curv, 24)
	for i in count:
		ideal.append(clampf(line[i] * 420.0, -1.0, 1.0) * (hw[i] - 2.6))
	ideal = _smooth(ideal, 14)

func _smooth(a: PackedFloat32Array, r: int) -> PackedFloat32Array:
	var o := PackedFloat32Array()
	var acc := 0.0
	for k in range(-r, r + 1):
		acc += a[posmod(k, count)]
	for i in count:
		o.append(acc / (2 * r + 1))
		acc += a[posmod(i + r + 1, count)] - a[posmod(i - r, count)]
	return o

func step_len() -> float:
	return length / count

func wrap_s(s: float) -> float:
	return fposmod(s, length)

## Nearest index on the centre line, searching around a hint (hint < 0 = full search).
func nearest(p: Vector3, hint: int) -> int:
	var best := 0
	var bd := INF
	if hint < 0:
		for i in count:
			var d := p.distance_squared_to(pos[i])
			if d < bd:
				bd = d
				best = i
		return best
	for k in range(-8, 13):
		var i := posmod(hint + k, count)
		var d := p.distance_squared_to(pos[i])
		if d < bd:
			bd = d
			best = i
	return best

## Exact projection. Returns [s, lateral, frac, index]
func project(p: Vector3, hint: int) -> Array:
	var i := nearest(p, hint)
	var along := (p - pos[i]).dot(tan[i])
	if along < 0.0:
		i = posmod(i - 1, count)
		along = (p - pos[i]).dot(tan[i])
	var f := clampf(along / step_len(), 0.0, 1.0)
	var k := (i + 1) % count
	var c := pos[i].lerp(pos[k], f)
	var r := right[i].lerp(right[k], f).normalized()
	return [wrap_s((i + f) * step_len()), (p - c).dot(r), f, i]

## Interpolated transform: origin on the road surface, -Z along the track.
func frame(s: float, lateral := 0.0) -> Transform3D:
	var x := wrap_s(s) / step_len()
	var i := int(x) % count
	var f := x - floorf(x)
	var k := (i + 1) % count
	var t := tan[i].lerp(tan[k], f).normalized()
	var r := right[i].lerp(right[k], f).normalized()
	var u := r.cross(t).normalized()
	return Transform3D(Basis(r, u, -t), pos[i].lerp(pos[k], f) + r * lateral)

func half_width(s: float) -> float:
	return hw[int(wrap_s(s) / step_len()) % count]

func district_at(s: float) -> String:
	s = wrap_s(s)
	for z in districts:
		if s >= z.from and s < z.to:
			return z.name
	return ""

func zone_at(s: float) -> String:
	s = wrap_s(s)
	for z in zones:
		if s >= z.from and s < z.to:
			return z.name
	return ""
