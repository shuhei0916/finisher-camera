extends GutTest
## ダミーは待機し、倒れないダメージではよろけ、倒れるとラグドールになる。
## 斬る武器で倒されるとその場に崩れ落ち、打撃で倒されると吹っ飛ぶ

var dummy: Dummy
var attacker: Node3D


func before_each() -> void:
	var floor := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor.add_child(shape)
	add_child_autofree(floor)
	dummy = load("res://scenes/dummy/dummy.tscn").instantiate()
	add_child_autofree(dummy)
	attacker = Node3D.new()
	attacker.position = Vector3(0, 0, 1.5)
	add_child_autofree(attacker)
	await wait_physics_frames(2)


## 攻撃者の正面（-Z）から胸の高さを横切る刃
func _hitbox(cuts: bool, damage: int) -> Hitbox:
	var hitbox := Hitbox.new()
	hitbox.source = attacker
	hitbox.cuts = cuts
	hitbox.damage = damage
	hitbox.knockback = 5.0
	hitbox.edge_start = 0.0
	hitbox.edge_end = 1.0
	attacker.add_child(hitbox)
	hitbox.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0.5, 1.3, 0.2))
	return hitbox


func _pelvis() -> PhysicalBone3D:
	return dummy.model.ragdoll.physical_bone("pelvis")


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


func test_斬る武器で倒されるとその場に崩れ落ちる() -> void:
	var start := _pelvis().global_position
	dummy.hurtbox.receive_hit(_hitbox(true, 999))
	await wait_seconds(1.5)
	var moved := (_pelvis().global_position - start) * Vector3(1, 0, 1)
	assert_lt(moved.length(), 1.0, "遠くへ飛ばない")
	assert_lt(dummy.model.ragdoll.physical_bone("Head").global_position.y, 0.7, "崩れ落ちている")


func test_斬る武器で倒されると刃に近い部位が切断される() -> void:
	dummy.hurtbox.receive_hit(_hitbox(true, 999))
	await wait_physics_frames(1)
	assert_ne(dummy.model.severed_bone(), &"")


func test_倒れない斬撃では切断しない() -> void:
	dummy.hurtbox.receive_hit(_hitbox(true, 10))
	await wait_physics_frames(1)
	assert_eq(dummy.model.severed_bone(), &"")


func test_打撃で倒されても切断しない() -> void:
	dummy.hurtbox.receive_hit(_hitbox(false, 999))
	await wait_physics_frames(1)
	assert_eq(dummy.model.severed_bone(), &"")


func test_打撃で倒されると攻撃者から離れる向きに吹っ飛ぶ() -> void:
	var start := _pelvis().global_position
	dummy.hurtbox.receive_hit(_hitbox(false, 999))
	await wait_seconds(0.6)
	assert_lt(_pelvis().global_position.z - start.z, -1.0, "攻撃者と反対（-Z）へ 1m 以上")


func _count_bursts() -> int:
	return dummy.get_parent().get_children().filter(func(n): return n is BloodBurst).size()


func test_斬られると血しぶきが出る() -> void:
	var before := _count_bursts()
	dummy.hurtbox.receive_hit(_hitbox(true, 10))
	await wait_physics_frames(1)
	assert_eq(_count_bursts() - before, 1)


func test_打撃では血しぶきが出ない() -> void:
	var before := _count_bursts()
	dummy.hurtbox.receive_hit(_hitbox(false, 10))
	await wait_physics_frames(1)
	assert_eq(_count_bursts() - before, 0)


func test_切断する部位が指定された刃で倒されるとその部位が切断される() -> void:
	var hitbox := _hitbox(true, 999)
	hitbox.sever_bone = &"calf_l"  # 刃は胸の高さだが、指定が優先される
	dummy.hurtbox.receive_hit(hitbox)
	await wait_physics_frames(1)
	assert_eq(dummy.model.severed_bone(), &"calf_l")
