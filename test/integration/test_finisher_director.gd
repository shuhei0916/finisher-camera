extends GutTest
## アリーナでとどめの一撃が入ると、スローと演出カメラによるフィニッシャーが始まり、終われば元に戻る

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


func test_とどめの一撃でフィニッシャーが始まる() -> void:
	dummy.health.take_damage(dummy.health.max_hp - 1)
	player.attack()
	await wait_for_signal(director.finisher_started, 3.0)
	assert_signal_emitted(director, "finisher_started")
	assert_lt(Engine.time_scale, 1.0, "スローになっている")
	assert_false(main_camera.current, "演出カメラに切り替わっている")


func test_フィニッシャーが終わると元に戻る() -> void:
	dummy.health.take_damage(dummy.health.max_hp - 1)
	player.attack()
	await wait_for_signal(director.finisher_started, 3.0)
	await wait_for_signal(director.finisher_finished, 10.0)
	assert_signal_emitted(director, "finisher_finished")
	assert_eq(Engine.time_scale, 1.0)
	assert_true(main_camera.current)
