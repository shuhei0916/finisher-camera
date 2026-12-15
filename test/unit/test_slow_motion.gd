extends GutTest
## ヒットストップ → スロー → 等速へ戻す時間の流れ。実時間で進める。

var slow: SlowMotion


func before_each() -> void:
	slow = SlowMotion.new()
	slow.auto_advance = false
	slow.hitstop_duration = 0.1
	slow.hitstop_scale = 0.05
	slow.slow_duration = 1.0
	slow.slow_scale = 0.2
	slow.ramp_duration = 0.5
	add_child_autofree(slow)
	watch_signals(slow)


func after_each() -> void:
	Engine.time_scale = 1.0


func test_各区間の時間倍率() -> void:
	assert_almost_eq(slow.scale_at(0.0), 0.05, 0.001, "ヒットストップ")
	assert_almost_eq(slow.scale_at(0.09), 0.05, 0.001, "ヒットストップ")
	assert_almost_eq(slow.scale_at(0.2), 0.2, 0.001, "スロー")
	assert_almost_eq(slow.scale_at(1.05), 0.2, 0.001, "スロー")
	assert_almost_eq(slow.scale_at(1.35), 0.6, 0.001, "等速へ戻る途中")
	assert_almost_eq(slow.scale_at(1.6), 1.0, 0.001, "終わり")


func test_全体の長さ() -> void:
	assert_almost_eq(slow.total_duration(), 1.6, 0.001)


func test_開始するとすぐ時間が遅くなる() -> void:
	slow.start()
	assert_true(slow.is_running())
	assert_almost_eq(Engine.time_scale, 0.05, 0.001)


func test_進めると時間倍率が変わる() -> void:
	slow.start()
	slow.advance(0.5)
	assert_almost_eq(Engine.time_scale, 0.2, 0.001)


func test_最後まで進めると等速に戻り終了を知らせる() -> void:
	slow.start()
	slow.advance(1.0)
	slow.advance(1.0)
	assert_false(slow.is_running())
	assert_eq(Engine.time_scale, 1.0)
	assert_signal_emit_count(slow, "finished", 1)


func test_中断すると等速に戻る() -> void:
	slow.start()
	slow.cancel()
	assert_false(slow.is_running())
	assert_eq(Engine.time_scale, 1.0)


func test_実行中に消えても等速に戻る() -> void:
	slow.start()
	slow.free()
	assert_eq(Engine.time_scale, 1.0)


func test_自動で進めるときは実時間で終わる() -> void:
	slow.auto_advance = true
	slow.start()
	# Engine.time_scale の影響を受けないよう、実時間で待つ
	var started := Time.get_ticks_msec()
	while slow.is_running() and Time.get_ticks_msec() - started < 3000:
		await get_tree().process_frame
	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	assert_false(slow.is_running())
	assert_almost_eq(elapsed, 1.6, 0.25)
