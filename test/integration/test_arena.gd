extends GutTest
## デモ用アリーナ: プレイヤーとダミー敵が床の上で向かい合い、カメラが両者を映す

const ARENA_SCENE := "res://scenes/arena/arena.tscn"

var arena: Node3D


func before_each() -> void:
	arena = load(ARENA_SCENE).instantiate()
	add_child_autofree(arena)


func test_プレイヤーとダミー敵が配置されている() -> void:
	assert_is(arena.get_node_or_null("Player"), Player)
	assert_is(arena.get_node_or_null("Dummy"), Dummy)


func test_両者は床に着地する() -> void:
	await wait_physics_frames(30)
	var player: Player = arena.get_node("Player")
	var dummy: Dummy = arena.get_node("Dummy")
	assert_true(player.is_on_floor(), "プレイヤーが床に立っている")
	assert_true(dummy.is_on_floor(), "ダミーが床に立っている")
	assert_almost_eq(player.global_position.y, 0.0, 0.05)
	assert_almost_eq(dummy.global_position.y, 0.0, 0.05)


func test_両者は向かい合っている() -> void:
	var player: Player = arena.get_node("Player")
	var dummy: Dummy = arena.get_node("Dummy")
	var to_dummy := (dummy.global_position - player.global_position).normalized()
	var to_player := -to_dummy
	# Godot の前方は -Z
	assert_gt(-player.global_basis.z.dot(to_dummy), 0.99, "プレイヤーがダミーを向いている")
	assert_gt(-dummy.global_basis.z.dot(to_player), 0.99, "ダミーがプレイヤーを向いている")


func test_カメラが両者を映している() -> void:
	await wait_process_frames(1)
	var camera := get_viewport().get_camera_3d()
	assert_not_null(camera)
	for name in ["Player", "Dummy"]:
		var body: Node3D = arena.get_node(name)
		assert_true(
			camera.is_position_in_frustum(body.global_position + Vector3.UP), "%s が画面内" % name
		)
