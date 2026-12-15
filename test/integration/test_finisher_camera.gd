extends GutTest
## フィニッシャーカメラ: 攻撃者と相手の位置からアングルを決め、遮られていないものを選ぶ

var main_camera: Camera3D
var camera: FinisherCamera
var attacker: Node3D
var victim: Node3D


func before_each() -> void:
	main_camera = Camera3D.new()
	add_child_autofree(main_camera)
	main_camera.make_current()
	attacker = Node3D.new()
	attacker.position = Vector3(0, 0, 1.5)
	add_child_autofree(attacker)
	victim = Node3D.new()
	add_child_autofree(victim)
	camera = FinisherCamera.new()
	add_child_autofree(camera)
	await wait_physics_frames(1)


func after_each() -> void:
	Engine.time_scale = 1.0


func _focus() -> Vector3:
	return victim.global_position + Vector3.UP


func _add_wall(at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.6, 4, 0.6)
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	add_child_autofree(wall)


func test_どのアングルも相手を画面に収める() -> void:
	for shot in camera.shots():
		var xf := camera.shot_transform(shot, attacker.global_position, victim.global_position)
		camera.global_transform = xf
		assert_true(camera.is_position_in_frustum(_focus()), "%s で相手が画面内" % shot)
		assert_true(camera.is_position_in_frustum(attacker.global_position + Vector3.UP), "%s で攻撃者も画面内" % shot)


func test_開始すると演出カメラに切り替わる() -> void:
	camera.start(attacker, victim, _focus)
	assert_true(camera.current)


func test_終了すると元のカメラに戻る() -> void:
	camera.start(attacker, victim, _focus)
	camera.finish()
	assert_true(main_camera.current)


func test_遮られているアングルは選ばない() -> void:
	var first: StringName = camera.shots()[0]
	var xf := camera.shot_transform(first, attacker.global_position, victim.global_position)
	# 最初の候補のカメラと相手の間に柱を立てる
	_add_wall(xf.origin.lerp(_focus(), 0.5))
	await wait_physics_frames(2)
	camera.start(attacker, victim, _focus, [first] + camera.shots().slice(1))
	assert_ne(camera.current_shot(), first)


func test_遮られていなければ最初の候補を選ぶ() -> void:
	var order := camera.shots()
	camera.start(attacker, victim, _focus, order)
	assert_eq(camera.current_shot(), order[0])


func test_寄る速さは時間倍率が変わっても実時間で一定() -> void:
	camera.start(attacker, victim, _focus)
	var start := camera.global_position
	Engine.time_scale = 0.03
	var begin := Time.get_ticks_msec()
	while Time.get_ticks_msec() - begin < 500:
		await get_tree().process_frame
	Engine.time_scale = 1.0
	var moved := camera.global_position.distance_to(start)
	assert_almost_eq(moved, camera.dolly_speed * 0.5, 0.08, "0.5 秒ぶんだけ寄る")


func test_フレームの経過時間と時間倍率が食い違っても飛ばない() -> void:
	# 時間倍率 1.0 で計算されたフレーム時間のまま、倍率が 0.03 に下がった状況
	camera.start(attacker, victim, _focus)
	var start := camera.global_position
	Engine.time_scale = 0.03
	camera._process(0.5)
	assert_lt(camera.global_position.distance_to(start), 0.05)
