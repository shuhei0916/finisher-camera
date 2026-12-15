extends GutTest
## アリーナでフィニッシュ技を出すと、振りかぶりから演出カメラで見せ、当たる直前からスロー、
## 当たった瞬間にヒットストップ → スローになり、終われば元に戻る

var arena: Node3D
var player: Player
var dummy: Dummy
var director: FinisherDirector
var main_camera: Camera3D


func before_each() -> void:
	arena = load("res://scenes/arena/arena.tscn").instantiate()
	add_child_autofree(arena)
	player = arena.get_node("Player")
	dummy = arena.get_node("Dummy")
	director = arena.get_node("FinisherDirector")
	main_camera = arena.get_node("Camera3D")
	watch_signals(director)
	await wait_physics_frames(10)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_倒せない攻撃ではフィニッシャーにならない() -> void:
	player.attack()
	await wait_for_signal(player.attack_finished, 3.0)
	assert_signal_not_emitted(director, "finisher_started")
	assert_true(main_camera.current)
	assert_eq(Engine.time_scale, 1.0)


func test_フィニッシャーが終わると元に戻る() -> void:
	dummy.health.hp = 1
	player.attack()
	await wait_physics_frames(2)
	assert_signal_emitted(director, "finisher_started")
	await wait_for_signal(director.finisher_finished, 10.0)
	assert_signal_emitted(director, "finisher_finished")
	assert_eq(Engine.time_scale, 1.0)
	assert_true(main_camera.current)


func test_フィニッシュ技を出し始めた時点で当たる前から演出カメラに切り替わる() -> void:
	dummy.health.hp = 1
	player.attack()
	await wait_physics_frames(3)
	assert_signal_emitted(director, "finisher_started")
	assert_false(main_camera.current, "演出カメラに切り替わっている")
	assert_false(dummy.health.is_dead(), "まだ当たっていない")
	assert_eq(Engine.time_scale, 1.0, "振りかぶりは等速")


func test_当たる直前からスローになり当たった瞬間にほぼ止まる() -> void:
	dummy.health.hp = 1
	var slowest_before_hit := 1.0
	var scale_at_hit := [1.0]
	dummy.health.died.connect(func(): scale_at_hit[0] = Engine.time_scale)
	player.attack()
	for i in 600:
		if dummy.health.is_dead():
			break
		slowest_before_hit = minf(slowest_before_hit, Engine.time_scale)
		await wait_process_frames(1)
	assert_true(dummy.health.is_dead())
	assert_lt(slowest_before_hit, 1.0, "当たる前にスローになり始める")
	assert_gt(slowest_before_hit, director.slow_motion.hitstop_scale, "当たる前はまだ止めない")
	assert_almost_eq(scale_at_hit[0], director.slow_motion.hitstop_scale, 0.001, "当たった瞬間にほぼ止まる")


func test_フィニッシュ技が当たらずに終わったら元に戻る() -> void:
	dummy.health.hp = 1
	player.attack()
	await wait_physics_frames(3)
	player.attack_finished.emit()  # 何らかの理由でとどめが入らないまま技が終わった
	await wait_physics_frames(2)
	assert_signal_emitted(director, "finisher_finished")
	assert_true(main_camera.current)
	assert_eq(Engine.time_scale, 1.0)


func test_フィニッシュ技を通さないとどめでも当たった瞬間からフィニッシャーになる() -> void:
	dummy.health.hp = 1
	var hitbox := player.hitbox(AttackMove.Hand.RIGHT)
	hitbox.damage = 999
	hitbox.strike(dummy.hurtbox)
	assert_signal_emitted(director, "finisher_started")
	assert_eq(Engine.time_scale, director.slow_motion.hitstop_scale)
	assert_false(main_camera.current)
