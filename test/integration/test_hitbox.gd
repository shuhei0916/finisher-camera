extends GutTest
## 武器側の Hitbox が、体側の Hurtbox に重なったときだけダメージを与える

var attacker: Node3D
var hitbox: Hitbox
var target: Node3D
var hurtbox: Hurtbox
var health: Health


func before_each() -> void:
	attacker = Node3D.new()
	add_child_autofree(attacker)
	hitbox = Hitbox.new()
	hitbox.damage = 30
	hitbox.source = attacker
	hitbox.add_child(_box_shape())
	attacker.add_child(hitbox)

	target = Node3D.new()
	add_child_autofree(target)
	health = Health.new()
	health.max_hp = 100
	target.add_child(health)
	hurtbox = Hurtbox.new()
	hurtbox.health = health
	hurtbox.add_child(_box_shape())
	target.add_child(hurtbox)

	watch_signals(hitbox)
	watch_signals(hurtbox)


func _box_shape() -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	return shape


func test_非アクティブなら重なっていても当たらない() -> void:
	await wait_physics_frames(3)
	assert_eq(health.hp, 100)
	assert_signal_not_emitted(hitbox, "hit")


func test_アクティブにすると重なっている相手にダメージを与える() -> void:
	hitbox.active = true
	await wait_physics_frames(3)
	assert_eq(health.hp, 70)
	assert_signal_emitted_with_parameters(hitbox, "hit", [hurtbox])
	assert_signal_emitted_with_parameters(hurtbox, "hurt", [hitbox])


func test_一度のアクティブ中は同じ相手に一回だけ当たる() -> void:
	hitbox.active = true
	await wait_physics_frames(10)
	assert_eq(health.hp, 70)
	assert_signal_emit_count(hitbox, "hit", 1)


func test_アクティブにし直すと再び当たる() -> void:
	hitbox.active = true
	await wait_physics_frames(3)
	hitbox.active = false
	hitbox.active = true
	await wait_physics_frames(3)
	assert_eq(health.hp, 40)


func test_離れている相手には当たらない() -> void:
	target.position = Vector3(5, 0, 0)
	hitbox.active = true
	await wait_physics_frames(3)
	assert_eq(health.hp, 100)


func test_攻撃者自身のHurtboxには当たらない() -> void:
	var own_health := Health.new()
	attacker.add_child(own_health)
	var own_hurtbox := Hurtbox.new()
	own_hurtbox.health = own_health
	own_hurtbox.add_child(_box_shape())
	attacker.add_child(own_hurtbox)
	hitbox.active = true
	await wait_physics_frames(3)
	assert_eq(own_health.hp, own_health.max_hp)
	assert_eq(health.hp, 70)


func test_倒せる一撃ならダメージを与える前にとどめを知らせる() -> void:
	health.take_damage(70)
	var hp_when_notified := []
	hitbox.killing_blow.connect(func(_h): hp_when_notified.append(health.hp))
	hitbox.active = true
	await wait_physics_frames(3)
	assert_eq(hp_when_notified, [30], "通知の時点ではまだダメージ前")
	assert_true(health.is_dead())


func test_倒せない一撃ではとどめを知らせない() -> void:
	hitbox.active = true
	await wait_physics_frames(3)
	assert_signal_not_emitted(hitbox, "killing_blow")


func test_刃の付け根と先端の位置() -> void:
	hitbox.edge_start = 0.2
	hitbox.edge_end = 1.0
	hitbox.global_transform = Transform3D(Basis(), Vector3(1, 2, 3))
	var points := hitbox.edge_points()
	assert_almost_eq(points[0], Vector3(1, 2, 2.8), Vector3.ONE * 0.001)
	assert_almost_eq(points[1], Vector3(1, 2, 2.0), Vector3.ONE * 0.001)


func test_刃先の速度を測る() -> void:
	hitbox.edge_end = 1.0
	# 毎物理フレーム、ノードの処理より先に 0.1m ずつ動かす
	var mover := func() -> void:
		if is_instance_valid(hitbox):
			hitbox.global_position += Vector3(0.1, 0, 0)
	get_tree().physics_frame.connect(mover)
	await wait_physics_frames(5)
	get_tree().physics_frame.disconnect(mover)
	var per_second := 0.1 * Engine.physics_ticks_per_second
	assert_almost_eq(hitbox.edge_velocity.x, per_second, per_second * 0.05)
