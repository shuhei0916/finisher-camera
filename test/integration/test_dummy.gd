extends GutTest
## ダミーは待機し、倒れないダメージを受けるとよろける

var dummy: Dummy


func before_each() -> void:
	dummy = load("res://scenes/dummy/dummy.tscn").instantiate()
	add_child_autofree(dummy)
	await wait_physics_frames(2)


func test_待機アニメーションを再生している() -> void:
	assert_eq(dummy.model.current_animation(), &"Idle")


func test_ダメージを受けるとよろける() -> void:
	dummy.health.take_damage(10)
	await wait_physics_frames(2)
	assert_eq(dummy.model.current_animation(), &"Hit_Chest")


func test_よろけたあと待機に戻る() -> void:
	dummy.health.take_damage(10)
	await wait_seconds(0.6)
	assert_eq(dummy.model.current_animation(), &"Idle")


func test_倒れたらラグドールになる() -> void:
	dummy.health.take_damage(dummy.health.max_hp)
	await wait_physics_frames(1)
	assert_true(dummy.model.ragdoll.has_started())


func test_倒れたら体の当たりとヒット判定がなくなる() -> void:
	dummy.health.take_damage(dummy.health.max_hp)
	await wait_physics_frames(1)
	assert_eq(dummy.collision_layer, 0, "体の当たりがない")
	assert_false(dummy.hurtbox.monitorable, "ヒット判定がない")


func test_倒れたときはよろけない() -> void:
	dummy.health.take_damage(dummy.health.max_hp)
	await wait_physics_frames(2)
	assert_ne(dummy.model.current_animation(), &"Hit_Chest")
