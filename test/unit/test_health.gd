extends GutTest

var health: Health


func before_each() -> void:
	health = Health.new()
	health.max_hp = 100
	add_child_autofree(health)
	watch_signals(health)


func test_開始時は最大HP() -> void:
	assert_eq(health.hp, 100)


func test_ダメージでHPが減る() -> void:
	health.take_damage(30)
	assert_eq(health.hp, 70)
	assert_signal_emitted_with_parameters(health, "damaged", [30])


func test_HPは0未満にならない() -> void:
	health.take_damage(150)
	assert_eq(health.hp, 0)


func test_HPが0になると死亡する() -> void:
	health.take_damage(100)
	assert_true(health.is_dead())
	assert_signal_emit_count(health, "died", 1)


func test_死亡後のダメージは無視される() -> void:
	health.take_damage(100)
	health.take_damage(10)
	assert_signal_emit_count(health, "died", 1)
	assert_signal_emit_count(health, "damaged", 1)


func test_このダメージで倒せるかを事前に判定できる() -> void:
	health.take_damage(60)
	assert_false(health.would_kill(39))
	assert_true(health.would_kill(40))


func test_死亡済みなら倒せる判定にはならない() -> void:
	health.take_damage(100)
	assert_false(health.would_kill(10))
