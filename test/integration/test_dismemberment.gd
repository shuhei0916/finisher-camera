extends GutTest
## 部位切断: 関節から先のメッシュを切り離し、物理で飛ばす

var model: CharacterModel


func before_each() -> void:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor.add_child(shape)
	add_child_autofree(floor)
	model = load("res://scenes/character/character_model.tscn").instantiate()
	add_child_autofree(model)
	model.play(&"Idle", 0.0)
	await wait_physics_frames(2)


## メッシュの全頂点が影響を受けるボーン（スケルトンのボーン番号）
func _influencing_bones(mesh: ArrayMesh) -> Dictionary:
	var skin := model.mesh.skin
	var found := {}
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for i in bones.size():
			if weights[i] > 0.0:
				found[model.skeleton.find_bone(skin.get_bind_name(bones[i]))] = true
	return found


func _is_in_subtree(bone: int, root: int) -> bool:
	while bone != -1:
		if bone == root:
			return true
		bone = model.skeleton.get_bone_parent(bone)
	return false


func _triangle_count(mesh: ArrayMesh) -> int:
	var count := 0
	for s in mesh.get_surface_count():
		count += mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
	return count


func test_メッシュを本体と切れ端に分ける() -> void:
	var cut := model.skeleton.find_bone("upperarm_l")
	var split := MeshSplitter.split(model.mesh.mesh, model.mesh.skin, model.skeleton, cut)
	var body: ArrayMesh = split.body
	var piece: ArrayMesh = split.piece
	assert_eq(_triangle_count(body) + _triangle_count(piece), _triangle_count(model.mesh.mesh), "三角形の過不足がない")
	assert_gt(_triangle_count(piece), 100, "切れ端に腕がある")
	for bone in _influencing_bones(body):
		assert_false(_is_in_subtree(bone, cut), "本体は腕のボーンに動かされない: %s" % model.skeleton.get_bone_name(bone))
	for bone in _influencing_bones(piece):
		assert_true(_is_in_subtree(bone, cut), "切れ端は腕のボーンだけで動く: %s" % model.skeleton.get_bone_name(bone))


func test_刃にいちばん近い関節を選ぶ() -> void:
	var head := model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone("Head")).origin
	assert_eq(model.nearest_cut(head + Vector3(-0.5, 0.02, 0), head + Vector3(0.5, 0.02, 0)), &"Head")
	var knee := model.skeleton.global_transform * model.skeleton.get_bone_global_pose(model.skeleton.find_bone("calf_r")).origin
	assert_eq(model.nearest_cut(knee + Vector3(0, 0, -0.5), knee + Vector3(0, 0, 0.5)), &"calf_r")


func test_関節から遠い刃では切断しない() -> void:
	assert_eq(model.nearest_cut(Vector3(5, 1, 0), Vector3(6, 1, 0)), &"")


func test_切断すると切れ端のメッシュが出て本体からなくなる() -> void:
	model.sever(&"upperarm_l", Vector3.ZERO)
	assert_eq(model.severed_bone(), &"upperarm_l")
	var cut := model.skeleton.find_bone("upperarm_l")
	for bone in _influencing_bones(model.mesh.mesh):
		assert_false(_is_in_subtree(bone, cut))
	assert_not_null(model.severed_piece())
	assert_true(model.severed_piece().visible)


func test_切断面にふたが付く() -> void:
	model.sever(&"Head", Vector3.ZERO)
	assert_eq(model.skeleton.find_children("BodyCap", "MeshInstance3D", true, false).size(), 1, "本体側")
	assert_eq(model.severed_model().skeleton.find_children("PieceCap", "MeshInstance3D", true, false).size(), 1, "切れ端側")


func test_切れ端は本体から離れて飛ぶ() -> void:
	var chest := model.ragdoll.physical_bone("spine_02")
	var start_gap := model.ragdoll.physical_bone("upperarm_l").global_position.distance_to(chest.global_position)
	# 左腕はキャラの -X 側にあるので、外向き（-X）へ飛ばす
	model.sever(&"upperarm_l", Vector3(-3, 2, 0))
	var arm := model.severed_model().ragdoll.physical_bone("upperarm_l")
	await wait_seconds(0.6)
	assert_gt(arm.global_position.distance_to(chest.global_position), start_gap + 0.8)


func test_切断すると血しぶきが出る() -> void:
	var before := model.get_parent().get_children().filter(func(n): return n is BloodBurst).size()
	model.sever(&"Head", Vector3.ZERO)
	var after := model.get_parent().get_children().filter(func(n): return n is BloodBurst).size()
	assert_gt(after, before)
