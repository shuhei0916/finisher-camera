class_name MeshSplitter
extends RefCounted
## スキンメッシュを、ある関節から先（切れ端）とそれ以外（本体）に分ける。
## 三角形は、切れ端側のボーンの影響が半分を超えるかで振り分ける。
## 切れ目が伸びないよう、本体は切れ端側の影響を関節の親ボーンへ、切れ端は本体側の影響を関節のボーンへ付け替える。

## 分割結果のキャッシュ（同じメッシュ・同じ関節なら使い回す）
static var _cache := {}


## { body: ArrayMesh, piece: ArrayMesh, body_sources: 本体の各面の元の面番号, piece_sources: 同じく切れ端 }
static func split(mesh: Mesh, skin: Skin, skeleton: Skeleton3D, cut_bone: int) -> Dictionary:
	var key := "%d:%d" % [mesh.get_instance_id(), cut_bone]
	if not _cache.has(key):
		_cache[key] = _split(mesh, skin, skeleton, cut_bone)
	return _cache[key]


static func _split(mesh: Mesh, skin: Skin, skeleton: Skeleton3D, cut_bone: int) -> Dictionary:
	# スキンのバインド番号ごとに、切れ端側か、付け替え先のバインド番号
	var in_piece := PackedByteArray()
	var bind_of_bone := {}
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if bone < 0:
			bone = skeleton.find_bone(skin.get_bind_name(i))
		bind_of_bone[bone] = i
		in_piece.append(1 if _is_in_subtree(skeleton, bone, cut_bone) else 0)
	var piece_bind: int = bind_of_bone[cut_bone]
	var body_bind := -1
	var ancestor := skeleton.get_bone_parent(cut_bone)
	while ancestor != -1 and body_bind == -1:
		body_bind = bind_of_bone.get(ancestor, -1)
		ancestor = skeleton.get_bone_parent(ancestor)

	var body := ArrayMesh.new()
	var piece := ArrayMesh.new()
	var body_sources := PackedInt32Array()
	var piece_sources := PackedInt32Array()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertex_count: int = arrays[Mesh.ARRAY_VERTEX].size()
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var per_vertex := bones.size() / vertex_count
		var piece_weight := PackedFloat32Array()
		piece_weight.resize(vertex_count)
		for v in vertex_count:
			for j in per_vertex:
				if in_piece[bones[v * per_vertex + j]]:
					piece_weight[v] += weights[v * per_vertex + j]

		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var body_triangles := PackedInt32Array()
		var piece_triangles := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			var a := indices[t]
			var b := indices[t + 1]
			var c := indices[t + 2]
			var target := piece_triangles if (piece_weight[a] + piece_weight[b] + piece_weight[c]) / 3.0 > 0.5 else body_triangles
			target.append(a)
			target.append(b)
			target.append(c)

		if not body_triangles.is_empty():
			_add_surface(body, mesh, surface, arrays, body_triangles, per_vertex, in_piece, 1, body_bind)
			body_sources.append(surface)
		if not piece_triangles.is_empty():
			_add_surface(piece, mesh, surface, arrays, piece_triangles, per_vertex, in_piece, 0, piece_bind)
			piece_sources.append(surface)
	return {body = body, piece = piece, body_sources = body_sources, piece_sources = piece_sources}


## triangles が使う頂点だけを集めた面を out に足す。
## in_piece が replace_side のバインドへの影響は replacement に付け替える
static func _add_surface(
	out: ArrayMesh, source: Mesh, surface: int, arrays: Array, triangles: PackedInt32Array,
	per_vertex: int, in_piece: PackedByteArray, replace_side: int, replacement: int
) -> void:
	var remap := {}
	var kept := PackedInt32Array()
	var new_indices := PackedInt32Array()
	for index in triangles:
		if not remap.has(index):
			remap[index] = kept.size()
			kept.append(index)
		new_indices.append(remap[index])

	var result := []
	result.resize(Mesh.ARRAY_MAX)
	for type in Mesh.ARRAY_MAX:
		var data = arrays[type]
		if data == null or type == Mesh.ARRAY_INDEX:
			continue
		var stride := 1
		match type:
			Mesh.ARRAY_TANGENT:
				stride = 4
			Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS:
				stride = per_vertex
		var copied = data.duplicate()
		copied.resize(kept.size() * stride)
		for i in kept.size():
			for j in stride:
				copied[i * stride + j] = data[kept[i] * stride + j]
		result[type] = copied
	var bones: PackedInt32Array = result[Mesh.ARRAY_BONES]
	for i in bones.size():
		if in_piece[bones[i]] == replace_side:
			bones[i] = replacement
	result[Mesh.ARRAY_BONES] = bones
	result[Mesh.ARRAY_INDEX] = new_indices
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, result)
	out.surface_set_material(out.get_surface_count() - 1, source.surface_get_material(surface))


static func _is_in_subtree(skeleton: Skeleton3D, bone: int, root: int) -> bool:
	while bone != -1:
		if bone == root:
			return true
		bone = skeleton.get_bone_parent(bone)
	return false
