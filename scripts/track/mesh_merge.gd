class_name MeshMerge
## Junta as superfícies de uma malha que usam materiais simples (só cor, rugosidade, metal,
## emissão e verniz, sem textura nem transparência) numa superfície só, com um material único.
## Cada vértice leva o material de onde veio (CUSTOM0 = albedo linear + rugosidade,
## CUSTOM1 = emissão linear + metal); a cor de vértice continua em COLOR, como no StandardMaterial3D. É a técnica de "uber-shader" / batching por material dos
## jogos grandes: um prédio de 10 materiais passa de 10 draw calls por passada para 1, e as
## passadas de sombra multiplicam isso. A imagem fica igual.
## Superfícies com outro modo de cull ou outro verniz viram grupos separados; as que o shader não
## cobre (vidro transparente, textura...) ficam como estavam. Os LODs do import são mantidos.

const _SHADER := """shader_type spatial;
render_mode %s;

varying vec4 v_albedo;
varying vec4 v_emission;

void vertex() {
	v_albedo = CUSTOM0;
	v_emission = CUSTOM1;
}

void fragment() {
	ALBEDO = v_albedo.rgb * COLOR.rgb; // COLOR: cor de vértice x cor da instância no MultiMesh
	ROUGHNESS = v_albedo.a;
	METALLIC = v_emission.a;
	EMISSION = v_emission.rgb;
%s}
"""
const _CULL := ["cull_back", "cull_front", "cull_disabled"]

static var _materials := {} # chave do grupo -> ShaderMaterial (um por combinação, compartilhado)
static var _geometry := {} # "id da malha|superfícies" -> geometria juntada (ver _build_geometry)
static var _skeletons := {} # "id da malha|superfícies juntadas" -> malha com as que sobraram


## `mats`: o material ativo de cada superfície (com os overrides do MeshInstance3D); vazio = os da malha.
static func merged(mesh: Mesh, mats: Array = []) -> Mesh:
	if not mesh is ArrayMesh or mesh.get_surface_count() < 2:
		return mesh
	var groups := {} # chave -> [índices das superfícies]
	var active: Array[Material] = []
	for i in mesh.get_surface_count():
		var m: Material = mats[i] if i < mats.size() and mats[i] != null else mesh.surface_get_material(i)
		active.append(m)
		var key := _group_key(m)
		if key != "":
			if not groups.has(key):
				groups[key] = []
			groups[key].append(i)
	var merged_count := 0
	for key: String in groups:
		merged_count += groups[key].size()
	if merged_count - groups.size() < 1: # nada a ganhar
		return mesh
	var removed: Array[int] = []
	for key: String in groups:
		removed.append_array(groups[key])
	removed.sort()
	var skey := "%d|%s" % [mesh.get_instance_id(), removed]
	var kept: ArrayMesh = _skeletons.get(skey)
	if kept == null:
		kept = _skeleton(mesh as ArrayMesh, removed)
		if _cacheable(mesh):
			_skeletons[skey] = kept
	# Cópia só do que ficou de fora (vidro...): barata, e cada kart põe os próprios materiais nela.
	var out: ArrayMesh = kept.duplicate() if kept.get_surface_count() > 0 else ArrayMesh.new()
	var k := 0
	for i in mesh.get_surface_count():
		if not removed.has(i):
			out.surface_set_material(k, active[i])
			k += 1
	for key: String in groups:
		_add_group(out, mesh, groups[key], active, key)
	return out


## Só malhas importadas (compartilhadas e que vivem a sessão toda) vão para o cache. Cópias tingidas
## ou espelhadas são novas a cada corrida e encheriam o cache.
static func _cacheable(mesh: Mesh) -> bool:
	return mesh.resource_path != ""


## A malha só com as superfícies que não entram em grupo nenhum.
static func _skeleton(mesh: ArrayMesh, removed: Array[int]) -> ArrayMesh:
	if removed.size() == mesh.get_surface_count():
		return ArrayMesh.new()
	var out := mesh.duplicate() as ArrayMesh
	out.shadow_mesh = null # a de import tem uma superfície por material: não bate mais
	for n in range(removed.size() - 1, -1, -1):
		out.surface_remove(removed[n])
	return out


static func _add_group(out: ArrayMesh, src: Mesh, surfaces: Array, active: Array[Material], key: String) -> void:
	var gkey := "%d|%s" % [src.get_instance_id(), surfaces]
	var g: Dictionary = _geometry.get(gkey, {})
	if g.is_empty():
		g = _build_geometry(src, surfaces)
		if _cacheable(src):
			_geometry[gkey] = g
	var c0 := PackedByteArray() # meia precisão (RGBA_HALF)
	var c1 := PackedByteArray()
	var colors := PackedColorArray() # a cor de vértice original; o shader multiplica pelo albedo
	for n in surfaces.size():
		var m := active[surfaces[n]] as BaseMaterial3D
		var albedo := m.albedo_color.srgb_to_linear()
		var em := m.emission.srgb_to_linear() * m.emission_energy_multiplier if m.emission_enabled else Color.BLACK
		var count: int = g.counts[n]
		c0.append_array(_repeat(_half4(albedo, m.roughness), count))
		c1.append_array(_repeat(_half4(em, m.metallic), count))
		var vc: Variant = g.colors[n] if m.vertex_color_use_as_albedo else null
		if vc == null:
			var white := PackedColorArray()
			white.resize(count)
			white.fill(Color.WHITE)
			vc = white
		colors.append_array(vc)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.verts
	arrays[Mesh.ARRAY_NORMAL] = g.normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_CUSTOM0] = c0
	arrays[Mesh.ARRAY_CUSTOM1] = c1
	arrays[Mesh.ARRAY_INDEX] = g.indices
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], g.lods,
		(Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_HALF << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	out.surface_set_material(out.get_surface_count() - 1, _material(key))


## Posições, normais, índices e LODs das superfícies juntas: não dependem das cores, então são
## montados uma vez por peça e reaproveitados (os 8 karts, as corridas seguintes, os prédios tingidos).
static func _build_geometry(src: Mesh, surfaces: Array) -> Dictionary:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var counts: Array[int] = []
	var colors: Array = []
	var surf_idx: Array[PackedInt32Array] = []
	var surf_lods: Array = [] # por superfície: [[edge_length, índices], ...] do mais fino ao mais grosso
	for i: int in surfaces:
		var arr := src.surface_get_arrays(i)
		var base := verts.size()
		var sv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		verts.append_array(sv)
		normals.append_array(arr[Mesh.ARRAY_NORMAL])
		counts.append(sv.size())
		colors.append(arr[Mesh.ARRAY_COLOR])
		surf_idx.append(_offset(arr[Mesh.ARRAY_INDEX], base))
		var rs := RenderingServer.mesh_get_surface(src.get_rid(), i)
		var bytes_per := int(rs.index_data.size() / maxi(1, int(rs.index_count)))
		var lods: Array = []
		for l: Dictionary in rs.get("lods", []):
			var data: PackedByteArray = l.index_data
			var li := PackedInt32Array()
			if bytes_per == 4:
				li = data.to_int32_array()
			else:
				li.resize(data.size() / 2)
				for k in li.size():
					li[k] = data.decode_u16(k * 2)
			lods.append([float(l.edge_length), _offset(li, base)])
		surf_lods.append(lods)
	# Um nível para cada limiar de cada superfície: em cada um, cada superfície usa o mesmo LOD
	# que usaria sozinha, então o detalhe na tela é o mesmo de antes. Cada nível guarda o índice
	# inteiro, então só fica o que corta ao menos 15% dos triângulos do anterior (onde um nível
	# sai, vale o anterior, mais detalhado).
	var levels: Array[float] = []
	for lods: Array in surf_lods:
		for l: Array in lods:
			if not levels.has(l[0]):
				levels.append(l[0])
	levels.sort()
	var lod_dict := {}
	var all_idx := PackedInt32Array()
	for idx in surf_idx:
		all_idx.append_array(idx)
	var last_size := all_idx.size()
	for e in levels:
		var li := PackedInt32Array()
		for s in surf_idx.size():
			var pick := surf_idx[s]
			for l: Array in surf_lods[s]:
				if l[0] <= e:
					pick = l[1]
			li.append_array(pick)
		if li.size() <= last_size * 0.85:
			lod_dict[e] = li
			last_size = li.size()
	return {"verts": verts, "normals": normals, "indices": all_idx, "lods": lod_dict, "counts": counts, "colors": colors}


static func _half4(c: Color, w: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_half(0, c.r)
	b.encode_half(2, c.g)
	b.encode_half(4, c.b)
	b.encode_half(6, w)
	return b


static func _repeat(pattern: PackedByteArray, count: int) -> PackedByteArray:
	var out := pattern.duplicate()
	while out.size() < pattern.size() * count:
		out.append_array(out)
	out.resize(pattern.size() * count)
	return out


static func _material(key: String) -> ShaderMaterial:
	if not _materials.has(key):
		var p := key.split("|")
		var coat := ""
		if p[1] != "":
			var c := p[1].split(",")
			coat = "\tCLEARCOAT = %s;\n\tCLEARCOAT_ROUGHNESS = %s;\n" % [c[0], c[1]]
		var sh := Shader.new()
		sh.code = _SHADER % [_CULL[int(p[0])], coat]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		_materials[key] = mat
	return _materials[key]


static func _offset(idx: PackedInt32Array, base: int) -> PackedInt32Array:
	var out := idx.duplicate()
	if base != 0:
		for k in out.size():
			out[k] += base
	return out


## "" se o shader único não reproduz o material igual; senão a chave do grupo: "cull|verniz".
static func _group_key(mat: Material) -> String:
	var m := mat as StandardMaterial3D
	if m == null or m.next_pass != null or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
			or m.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL or m.diffuse_mode != BaseMaterial3D.DIFFUSE_BURLEY \
			or m.specular_mode != BaseMaterial3D.SPECULAR_SCHLICK_GGX or not is_equal_approx(m.metallic_specular, 0.5) \
			or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED \
			or m.proximity_fade_enabled or m.grow or m.emission_operator != BaseMaterial3D.EMISSION_OP_ADD:
		return ""
	for f in BaseMaterial3D.FEATURE_MAX:
		if m.get_feature(f) and f not in [BaseMaterial3D.FEATURE_EMISSION, BaseMaterial3D.FEATURE_CLEARCOAT]:
			return ""
	for t in BaseMaterial3D.TEXTURE_MAX:
		if m.get_texture(t) != null:
			return ""
	for f in BaseMaterial3D.FLAG_MAX:
		if m.get_flag(f) and f not in [BaseMaterial3D.FLAG_ALBEDO_FROM_VERTEX_COLOR, BaseMaterial3D.FLAG_USE_TEXTURE_REPEAT]:
			return ""
	var coat := "%.4f,%.4f" % [m.clearcoat, m.clearcoat_roughness] if m.clearcoat_enabled else ""
	return "%d|%s" % [m.cull_mode, coat]
