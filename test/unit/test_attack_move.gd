extends GutTest

var move: AttackMove


func before_each() -> void:
	move = AttackMove.new()
	move.hit_windows = PackedVector2Array([Vector2(0.1, 0.3), Vector2(0.6, 0.8)])


func test_当たる区間の番号を返す() -> void:
	assert_eq(move.window_at(0.05), -1)
	assert_eq(move.window_at(0.1), 0)
	assert_eq(move.window_at(0.29), 0)
	assert_eq(move.window_at(0.45), -1)
	assert_eq(move.window_at(0.7), 1)
	assert_eq(move.window_at(0.8), -1, "終わりの時刻は含まない")
