extends GutTest
## CharacterModel のラグドール: 普段はアニメーションに従い、start で物理に切り替わる

var model: CharacterModel
var ragdoll: Ragdoll


func before_each() -> void:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor.add_child(shape)
	add_child_autofree(floor)

	model = load("res://scenes/character/character_model.tscn").instantiate()
	add_child_autofree(model)
	ragdoll = model.ragdoll
	model.play(&"Idle", 0.0)
	await wait_physics_frames(2)


func test_主要なボーンに物理ボーンがある() -> void:
	for bone in ["pelvis", "spine_02", "Head", "upperarm_l", "lowerarm_r", "thigh_l", "calf_r"]:
		assert_not_null(ragdoll.physical_bone(bone), "%s の物理ボーン" % bone)


func test_開始前は物理シミュレーションしていない() -> void:
	assert_false(ragdoll.has_started())
	assert_false(ragdoll.is_simulating_physics())


func test_開始すると物理シミュレーションに切り替わる() -> void:
	ragdoll.start(Vector3.ZERO)
	assert_true(ragdoll.has_started())
	assert_true(ragdoll.is_simulating_physics())


func test_開始すると床に崩れ落ちる() -> void:
	var head := ragdoll.physical_bone("Head")
	var start_height := head.global_position.y
	ragdoll.start(Vector3.ZERO)
	await wait_seconds(2.0)
	assert_gt(start_height, 1.4, "立っているときの頭の高さ")
	assert_lt(head.global_position.y, 0.6, "倒れたあとの頭の高さ")
	assert_gt(head.global_position.y, -0.1, "床を突き抜けない")


func test_与えた速度の向きに吹っ飛ぶ() -> void:
	var pelvis := ragdoll.physical_bone("pelvis")
	var start := pelvis.global_position
	ragdoll.start(Vector3(0, 2, -6))
	await wait_seconds(0.5)
	assert_lt(pelvis.global_position.z - start.z, -1.5, "-Z 方向に飛んでいる")
	assert_almost_eq(pelvis.global_position.x, start.x, 0.5, "横にはそれていない")
