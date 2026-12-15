extends GutTest
## アリーナでプレイヤーが UAL2 の剣の 3 連撃（A → B → C）を振り、正面のダミーに当てる

var arena: Node3D
var player: Player
var dummy: Dummy


func before_each() -> void:
	arena = load("res://scenes/arena/arena.tscn").instantiate()
	add_child_autofree(arena)
	player = arena.get_node("Player")
	dummy = arena.get_node("Dummy")
	arena.get_node("FinisherDirector").enabled = false
	await wait_physics_frames(10)  # 着地を待つ


func after_each() -> void:
	Engine.time_scale = 1.0


## 倒れないように HP を増やす
func _make_dummy_tough() -> void:
	dummy.health.max_hp = 1000
	dummy.health.hp = 1000


## 技を出し、その技が終わる（次の技か戻りモーションに移る）まで待つ
func _wait_move_end(animation: StringName) -> void:
	while player.model.current_animation() == animation:
		await wait_physics_frames(1)


func test_待機中は剣を構えている() -> void:
	assert_eq(player.model.current_animation(), &"Sword_Idle")


func test_一段目はA() -> void:
	assert_true(player.attack())
	await wait_physics_frames(2)
	assert_true(player.is_attacking())
	assert_eq(player.model.current_animation(), &"Sword_Regular_A")


func test_続けて押さなければ戻りモーションを経て構えに戻る() -> void:
	player.attack()
	await wait_physics_frames(2)
	await _wait_move_end(&"Sword_Regular_A")
	assert_eq(player.model.current_animation(), &"Sword_Regular_A_Rec")
	await wait_for_signal(player.attack_finished, 3.0)
	await wait_physics_frames(2)
	assert_false(player.is_attacking())
	assert_eq(player.model.current_animation(), &"Sword_Idle")


func test_技の途中で押すと次の技につながる() -> void:
	player.attack()
	await wait_physics_frames(5)
	assert_true(player.attack(), "先行入力を受け付ける")
	await _wait_move_end(&"Sword_Regular_A")
	assert_eq(player.model.current_animation(), &"Sword_Regular_B")


func test_先行入力は一つだけ() -> void:
	player.attack()
	await wait_physics_frames(5)
	player.attack()
	assert_false(player.attack())


func test_戻りモーション中に押すと次の技につながる() -> void:
	player.attack()
	await wait_physics_frames(2)
	await _wait_move_end(&"Sword_Regular_A")
	assert_true(player.attack())
	await wait_physics_frames(2)
	assert_eq(player.model.current_animation(), &"Sword_Regular_B")


func test_三段目はCでそのあと構えに戻る() -> void:
	player.attack()
	await wait_physics_frames(5)
	player.attack()
	await _wait_move_end(&"Sword_Regular_A")
	await wait_physics_frames(5)
	player.attack()
	await _wait_move_end(&"Sword_Regular_B")
	assert_eq(player.model.current_animation(), &"Sword_Regular_C")
	await wait_for_signal(player.attack_finished, 4.0)
	assert_false(player.is_attacking())


func test_Aは正面のダミーに一回当たる() -> void:
	_make_dummy_tough()
	player.attack()
	await wait_for_signal(player.attack_finished, 3.0)
	assert_eq(dummy.health.hp, 1000 - player.weapon.moves[0].damage)


func test_三連撃はA_B_Cそれぞれ当たりCは二回当たる() -> void:
	_make_dummy_tough()
	player.attack()
	await wait_physics_frames(5)
	player.attack()
	await _wait_move_end(&"Sword_Regular_A")
	await wait_physics_frames(5)
	player.attack()
	await wait_for_signal(player.attack_finished, 6.0)
	var expected: int = player.weapon.moves[0].damage + player.weapon.moves[1].damage + player.weapon.moves[2].damage * 2
	assert_eq(dummy.health.hp, 1000 - expected)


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


func test_とどめを刺したダミーはその場に崩れ落ちる() -> void:
	dummy.health.take_damage(dummy.health.max_hp - 1)
	var pelvis := dummy.model.ragdoll.physical_bone("pelvis")
	var start := pelvis.global_position
	player.attack()
	await wait_for_signal(dummy.health.died, 3.0)
	await wait_seconds(1.5)
	assert_lt(((pelvis.global_position - start) * Vector3(1, 0, 1)).length(), 1.2, "遠くへ飛ばない")
