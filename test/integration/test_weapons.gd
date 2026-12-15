extends GutTest
## 武器の持ち替えと、武器ごとの技・フィニッシュ技。
## アリーナの配置（プレイヤーの 1.5 m 前にダミー）で、全武器の全技が実際に当たることも確かめる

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


func _make_dummy_tough() -> void:
	dummy.health.max_hp = 100000
	dummy.health.hp = 100000


func _horizontal_distance(a: Node3D, b: Node3D) -> float:
	return ((a.global_position - b.global_position) * Vector3(1, 0, 1)).length()


func test_剣_斧_素手_剣と盾を持ち替えられる() -> void:
	var names := player.weapons.map(func(w: Weapon): return w.display_name)
	assert_eq(names, ["剣", "斧", "素手", "剣と盾"])


func test_最初は剣を持っている() -> void:
	assert_eq(player.weapon, player.weapons[0])
	assert_not_null(player.hitbox(AttackMove.Hand.RIGHT))


func test_持ち替えると構えと手の当たり判定が変わる() -> void:
	assert_true(player.equip(2))
	await wait_physics_frames(2)
	assert_eq(player.weapon.display_name, "素手")
	assert_eq(player.model.current_animation(), player.weapon.idle_animation)
	assert_not_null(player.hitbox(AttackMove.Hand.RIGHT), "右の拳")
	assert_not_null(player.hitbox(AttackMove.Hand.LEFT), "左の拳")
	assert_false(player.hitbox(AttackMove.Hand.RIGHT).cuts, "拳は斬らない")


func test_持ち替えると前の武器はなくなる() -> void:
	var sword := player.hitbox(AttackMove.Hand.RIGHT)
	player.equip(1)
	await wait_physics_frames(1)
	assert_false(is_instance_valid(sword))


func test_攻撃中は持ち替えられない() -> void:
	player.attack()
	await wait_physics_frames(2)
	assert_false(player.equip(1))
	assert_eq(player.weapon, player.weapons[0])


func test_数字キーのアクションで持ち替える() -> void:
	var ev := InputEventAction.new()
	ev.action = "weapon_4"
	ev.pressed = true
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await wait_process_frames(1)
	assert_eq(player.weapon.display_name, "剣と盾")


func test_技を出すと技の間合いまで踏み込んで相手を向く() -> void:
	_make_dummy_tough()
	player.equip(2)
	var move: AttackMove = player.weapon.moves[0]
	assert_gt(move.distance, 0.0)
	player.attack()
	await wait_seconds(0.3)
	assert_almost_eq(_horizontal_distance(player, dummy), move.distance, 0.05)
	var forward := -player.global_basis.z
	var to_dummy := ((dummy.global_position - player.global_position) * Vector3(1, 0, 1)).normalized()
	assert_gt(forward.dot(to_dummy), 0.99, "相手を向いている")


func test_全武器の全技が正面のダミーに当たる() -> void:
	_make_dummy_tough()
	for index in player.weapons.size():
		player.equip(index)
		for move: AttackMove in player.weapon.moves:
			var before := dummy.health.hp
			player.play_move(move)
			await wait_for_signal(player.attack_finished, 6.0)
			assert_eq(
				before - dummy.health.hp,
				move.damage * move.hit_windows.size(),
				"%s の %s" % [player.weapon.display_name, move.animation]
			)


func test_倒せない相手には通常の技を出す() -> void:
	player.attack()
	await wait_physics_frames(2)
	assert_eq(player.current_move(), player.weapon.moves[0])
	assert_false(player.is_finishing())


func test_次の一撃で倒せる相手にはフィニッシュ技を出す() -> void:
	dummy.health.hp = 1
	watch_signals(player)
	player.attack()
	await wait_physics_frames(2)
	assert_true(player.is_finishing())
	assert_has(player.weapon.finishers, player.current_move())
	assert_signal_emitted(player, "finisher_started")


## [武器の番号, フィニッシュ技の番号] の組み合わせ全部
static func _finisher_cases() -> Array:
	var cases := []
	var weapons: Array = load("res://scenes/player/player.tscn").instantiate().weapons
	for index in weapons.size():
		for finisher_index in weapons[index].finishers.size():
			cases.append([index, finisher_index])
	return cases


func test_全武器の全フィニッシュ技でダミーを倒し決まった部位を切断する(case = use_parameters(_finisher_cases())) -> void:
	player.equip(case[0])
	player.forced_finisher = case[1]
	var finisher: AttackMove = player.weapon.finishers[case[1]]
	dummy.health.hp = 1
	player.attack()
	await wait_for_signal(dummy.health.died, 4.0)
	var label := "%s の %s" % [player.weapon.display_name, finisher.animation]
	assert_true(dummy.health.is_dead(), label)
	assert_eq(dummy.model.severed_bone(), finisher.sever_bone, label)


func test_フィニッシュ技が空振りしても当たる区間の終わりでとどめになる() -> void:
	var finisher := AttackMove.new()
	finisher.animation = &"Sword_Regular_A"
	finisher.damage = 999
	finisher.hit_windows = PackedVector2Array([Vector2(0.0, 0.05)])  # 振りかぶりの間は刃が届かない
	finisher.sever_bone = &"Head"
	var weapon: Weapon = player.weapon.duplicate()
	weapon.finishers = [finisher]
	player.equip_weapon(weapon)
	dummy.health.hp = 1
	player.attack()
	await wait_for_signal(dummy.health.died, 2.0)
	assert_true(dummy.health.is_dead())
	assert_eq(dummy.model.severed_bone(), &"Head")
