extends GutTest
## アリーナでプレイヤーが武器を振り、正面のダミーに当てる

var arena: Node3D
var player: Player
var dummy: Dummy


func before_each() -> void:
	arena = load("res://scenes/arena/arena.tscn").instantiate()
	add_child_autofree(arena)
	player = arena.get_node("Player")
	dummy = arena.get_node("Dummy")
	await wait_physics_frames(10)  # 着地を待つ


func test_攻撃中は次の攻撃を受け付けない() -> void:
	assert_true(player.attack())
	assert_true(player.is_attacking())
	assert_false(player.attack())


func test_攻撃が終わると再び攻撃できる() -> void:
	player.attack()
	await wait_for_signal(player.attack_finished, 3.0)
	assert_false(player.is_attacking())
	assert_true(player.attack())


func test_一振りで正面のダミーに一回だけダメージを与える() -> void:
	var health := dummy.health
	player.attack()
	await wait_for_signal(player.attack_finished, 3.0)
	assert_eq(health.hp, health.max_hp - player.hitbox.damage)


func test_攻撃していないときは武器が当たらない() -> void:
	await wait_physics_frames(60)
	assert_eq(dummy.health.hp, dummy.health.max_hp)


func test_attackアクションの入力で攻撃する() -> void:
	var ev := InputEventAction.new()
	ev.action = "attack"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_process_frames(1)
	assert_true(player.is_attacking())


func test_待機中は剣を構えている() -> void:
	assert_eq(player.model.current_animation(), &"Sword_Idle")


func test_攻撃すると剣を振るアニメーションになり終われば構えに戻る() -> void:
	player.attack()
	await wait_physics_frames(2)
	assert_eq(player.model.current_animation(), &"Sword_Attack")
	await wait_for_signal(player.attack_finished, 3.0)
	await wait_physics_frames(2)
	assert_eq(player.model.current_animation(), &"Sword_Idle")


func test_とどめの一撃でダミーはプレイヤーから離れる向きに吹っ飛ぶ() -> void:
	dummy.health.take_damage(dummy.health.max_hp - 1)
	var pelvis := dummy.model.ragdoll.physical_bone("pelvis")
	var away := (dummy.global_position - player.global_position) * Vector3(1, 0, 1)
	var start := pelvis.global_position
	player.attack()
	await wait_for_signal(dummy.health.died, 3.0)
	await wait_seconds(0.6)
	assert_gt((pelvis.global_position - start).dot(away.normalized()), 1.0, "1m 以上離れる向きに飛ぶ")
