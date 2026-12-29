extends RefCounted
# Voegt de losse onderdelen van een auto (zo'n 70: elke spaak, streep en lamp apart) samen tot
# een handvol vormen. Zeven tegenstanders kostten samen ruim 500 tekenopdrachten per beeldje, in
# Heerlen meer dan de hele stad; op Android haperde een race daardoor (28-12).
#
# Onderdelen met hetzelfde soort materiaal worden één vorm, ook als de kleur verschilt: de
# kleuren komen dan uit een klein plaatje (palet) en elk onderdeel wijst naar zijn eigen vakje.
# Een plaatje geeft geen andere shader dan een effen kleur, dus het voorbereiden van de shaders
# blijft hetzelfde. Lampen (elk hun eigen gloed) en ramen houden hun eigen materiaal.
const MeshArrays = preload("res://scripts/mesh_arrays.gd")
const CELLS := 16         # vakjes in het palet
const PX := 4             # beeldpunten per vakje: ook met zachte overgangen blijft het midden zuiver

static func merge(parent: Node3D, parts: Array) -> void:
	var groups := {}       # soort -> [materiaal, kleuren, punten, normalen, uv, indexen]
	for p in parts:
		_collect(p, (p as Node3D).transform, groups)
	for key in groups:
		var g: Array = groups[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g[2]
		arrays[Mesh.ARRAY_NORMAL] = g[3]
		arrays[Mesh.ARRAY_TEX_UV] = g[4]
		arrays[Mesh.ARRAY_INDEX] = g[5]
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance3D.new()
		mi.name = "Car part"
		mi.mesh = mesh
		mi.material_override = _palette(g[0], g[1])
		parent.add_child(mi)

static func _collect(n: Node, xf: Transform3D, groups: Dictionary) -> void:
	for c in n.get_children():
		if c is Node3D:
			_collect(c, xf * (c as Node3D).transform, groups)
	if not (n is MeshInstance3D) or n.get_script() != null:
		return
	var mi := n as MeshInstance3D
	var mat := mi.material_override as StandardMaterial3D
	if mat == null or mi.mesh == null or mi.mesh.get_surface_count() != 1 or mat.albedo_texture != null:
		return
	var key := "%s|%s|%s|%d|%d" % [mat.metallic, mat.roughness, mat.metallic_specular, mat.cull_mode, mat.transparency]
	if mat.emission_enabled:
		key += "|" + str(mat.get_instance_id())
	if not groups.has(key):
		groups[key] = [mat, [], PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedInt32Array()]
	var g: Array = groups[key]
	var ci: int = g[1].find(mat.albedo_color)
	if ci < 0:
		ci = g[1].size()
		if ci >= CELLS:
			return            # past niet: dit onderdeel blijft los
		g[1].append(mat.albedo_color)
	var a: Array = MeshArrays.surface(mi.mesh, 0)
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var base: int = g[2].size()
	g[2].append_array(xf * verts)
	g[3].append_array(Transform3D(xf.basis, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))   # alleen gedraaid, niet geschaald
	var uv := PackedVector2Array()
	uv.resize(verts.size())
	uv.fill(Vector2((float(ci) + 0.5) / float(CELLS), 0.5))
	g[4].append_array(uv)
	var idx = a[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	if idx != null and idx.size() > 0:
		out.resize(idx.size())
		for k in idx.size():
			out[k] = base + idx[k]
	else:
		out.resize(verts.size())
		for k in verts.size():
			out[k] = base + k
	g[5].append_array(out)
	mi.get_parent().remove_child(mi)
	mi.free()

static func _palette(mat: StandardMaterial3D, colors: Array) -> StandardMaterial3D:
	if colors.size() == 1:
		return mat
	var img := Image.create(CELLS * PX, PX, false, Image.FORMAT_RGBA8)
	for i in colors.size():
		img.fill_rect(Rect2i(i * PX, 0, PX, PX), colors[i])
	var m: StandardMaterial3D = mat.duplicate()
	m.albedo_color = Color.WHITE
	m.albedo_texture = ImageTexture.create_from_image(img)
	return m
