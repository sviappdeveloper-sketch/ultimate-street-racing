class_name MeshBaker
extends RefCounted
## Merges all surfaces that use plain, untextured, opaque StandardMaterials into one surface with vertex colours.
## Results are shared between cars with the same mesh and materials.

static var _cache := {}
static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://assets/cars/car_baked.gdshader")
		_mat.resource_name = "baked"
	return _mat

static func _plain(m: Material, keep: Array) -> bool:
	if not m is StandardMaterial3D or m in keep:
		return false
	return m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and m.albedo_texture == null and m.emission_texture == null \
		and m.normal_texture == null and m.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED

## Uses the override materials of the instance. keep = materials that change later and must stay separate.
static func bake(mi: MeshInstance3D, keep: Array = []) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null or mi.skin != null:
		return
	var key := str(src.get_instance_id())
	var mats := []
	var plain := 0
	for i in src.get_surface_count():
		var m := mi.get_surface_override_material(i)
		if m == null:
			m = src.surface_get_material(i)
		mats.append(m)
		var p := _plain(m, keep)
		plain += int(p)
		key += ":%d" % (m.get_instance_id() if p else -1)
	if plain < 2:
		return
	if not _cache.has(key):
		_cache[key] = [_merge(src, mats, keep), src]      # keep the source alive so that its id stays unique
	mi.mesh = _cache[key][0]
	var k := 0
	for i in mats.size():
		if not _plain(mats[i], keep):
			mi.set_surface_override_material(k, mats[i])
			k += 1
	mi.set_surface_override_material(k, material())

static func _merge(src: ArrayMesh, mats: Array, keep: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var u := PackedVector2Array()
	var ix := PackedInt32Array()
	for i in mats.size():
		var a := src.surface_get_arrays(i)
		if not _plain(mats[i], keep):
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			out.surface_set_material(out.get_surface_count() - 1, src.surface_get_material(i))
			continue
		var m: StandardMaterial3D = mats[i]
		var l := m.albedo_color.srgb_to_linear()
		var e := 0.0
		if m.emission_enabled:
			var q := m.emission.srgb_to_linear()
			e = clampf(maxf(q.r, maxf(q.g, q.b)) * m.emission_energy_multiplier / 3.0, 0.0, 1.0)
			if e > 0.12:
				l = Color(q.r, q.g, q.b) * 0.6        # lamps take their glow colour
		var col := Color(sqrt(l.r), sqrt(l.g), sqrt(l.b), e)
		var base := v.size()
		var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		v.append_array(pts)
		n.append_array(a[Mesh.ARRAY_NORMAL])
		var cc := PackedColorArray()
		cc.resize(pts.size())
		cc.fill(col)
		c.append_array(cc)
		var uu := PackedVector2Array()
		uu.resize(pts.size())
		uu.fill(Vector2(m.roughness, m.metallic))
		u.append_array(uu)
		if a[Mesh.ARRAY_INDEX] != null:
			for x: int in a[Mesh.ARRAY_INDEX]:
				ix.append(base + x)
		else:
			for x in pts.size():
				ix.append(base + x)
	var r := []
	r.resize(Mesh.ARRAY_MAX)
	r[Mesh.ARRAY_VERTEX] = v
	r[Mesh.ARRAY_NORMAL] = n
	r[Mesh.ARRAY_COLOR] = c
	r[Mesh.ARRAY_TEX_UV2] = u
	r[Mesh.ARRAY_INDEX] = ix
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r)
	out.surface_set_material(out.get_surface_count() - 1, material())
	return out
