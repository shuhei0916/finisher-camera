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


## ヘッドレス（ダミーの描画サーバー）では、色を変えたメッシュを消すと無害なエラーが出るので、それだけは許す
func _allow_headless_material_errors() -> void:
	for error in get_errors():
		if error.is_engine_error() and "\"material\" is null" in str(error.code, error.rationale):
			error.handled = true


func test_ダミーを出し直すと元の場所に倒れていないダミーが立つ() -> void:
	await wait_physics_frames(10)
	var old: Dummy = arena.get_node("Dummy")
	var start := old.global_transform
	old.hurtbox.receive_hit(_lethal_cut(old))
	await wait_physics_frames(2)
	assert_true(arena.reset_dummy())
	await wait_physics_frames(2)
	var dummy: Dummy = arena.get_node("Dummy")
	assert_ne(dummy, old)
	assert_false(dummy.health.is_dead())
	assert_almost_eq(dummy.global_position * Vector3(1, 0, 1), start.origin * Vector3(1, 0, 1), Vector3.ONE * 0.01)
	assert_true(dummy.global_basis.is_equal_approx(start.basis), "向きも元どおり")
	assert_eq(arena.find_children("SeveredPiece*", "", true, false).size(), 0, "切れ端も片付く")
	_allow_headless_material_errors()


func test_ダミーを出し直すとプレイヤーも元の場所に戻る() -> void:
	var player: Player = arena.get_node("Player")
	var start := player.global_transform
	player.global_position += Vector3(0.5, 0, -0.5)
	arena.reset_dummy()
	await wait_physics_frames(1)
	assert_true(player.global_transform.origin.distance_to(start.origin) < 0.05)
	_allow_headless_material_errors()


func test_操作説明に今の武器が出る() -> void:
	var player: Player = arena.get_node("Player")
	var hud: Label = arena.get_node("Hud/Help")
	assert_string_contains(hud.text, "剣")
	player.equip(1)
	assert_string_contains(hud.text, "武器: 素手")


## 胸の高さを横切る、斬る一撃
func _lethal_cut(dummy: Dummy) -> Hitbox:
	var hitbox := Hitbox.new()
	hitbox.cuts = true
	hitbox.damage = 999
	hitbox.edge_end = 1.0
	hitbox.sever_bone = &"Head"
	add_child_autofree(hitbox)
	hitbox.global_transform = Transform3D(Basis(Vector3.UP, PI / 2), dummy.global_position + Vector3(0.5, 1.3, 0.2))
	return hitbox
