extends GutTest
## Quaternius のマネキンを表示し、UAL1 と UAL2 のアニメーションをまとめて再生できる

var model: CharacterModel


func before_each() -> void:
	model = load("res://scenes/character/character_model.tscn").instantiate()
	add_child_autofree(model)


func test_UAL1のアニメーションを再生できる() -> void:
	model.play(&"Sword_Attack")
	assert_eq(model.current_animation(), &"Sword_Attack")


func test_UAL2のアニメーションも再生できる() -> void:
	model.play(&"Hit_Knockback")
	assert_eq(model.current_animation(), &"Hit_Knockback")


func test_存在しないアニメーションは再生しない() -> void:
	model.play(&"Idle")
	model.play(&"NoSuchAnimation")
	assert_eq(model.current_animation(), &"Idle")


func test_待機アニメーションはループする() -> void:
	for name in [&"Idle", &"Sword_Idle"]:
		var animation := model.animation_player.get_animation(name)
		assert_eq(animation.loop_mode, Animation.LOOP_LINEAR, "%s はループ" % name)


func test_色を変えられる() -> void:
	model.tint = Color.RED
	var material := model.mesh.get_surface_override_material(0) as StandardMaterial3D
	assert_not_null(material)
	assert_eq(material.albedo_color, Color.RED)


func test_モデルの正面はGodotの前方マイナスZを向く() -> void:
	# つま先が足首より前（-Z）にある
	var skeleton := model.skeleton
	model.play(&"Idle")
	model.animation_player.seek(0.0, true)
	var foot := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("foot_l")).origin
	var toe := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("ball_l")).origin
	assert_lt(toe.z - foot.z, -0.05)
