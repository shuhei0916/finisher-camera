class_name SlowMotion
extends Node
## フィニッシャーの時間演出。ヒットストップ → スロー → 等速へ戻す、を実時間で進める。
## Engine.time_scale を書き換えるので、止まった・消えたときは必ず等速に戻す。

signal finished

## 当たった瞬間のほぼ静止（実時間・秒）
@export var hitstop_duration := 0.12
@export var hitstop_scale := 0.03
## スローの長さ（実時間・秒）
@export var slow_duration := 1.6
@export var slow_scale := 0.2
## 等速へ戻すのにかける時間（実時間・秒）
@export var ramp_duration := 0.5
## false なら advance を呼んだぶんだけ進む（テスト用）
@export var auto_advance := true

var _elapsed := 0.0
var _running := false
var _clock := RealClock.new()


func _process(_delta: float) -> void:
	if auto_advance and _running:
		advance(_clock.tick())


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_PREDELETE:
		cancel()


func total_duration() -> float:
	return hitstop_duration + slow_duration + ramp_duration


## 開始から t 秒（実時間）後の時間倍率
func scale_at(t: float) -> float:
	if t < hitstop_duration:
		return hitstop_scale
	t -= hitstop_duration
	if t < slow_duration:
		return slow_scale
	t -= slow_duration
	if t < ramp_duration:
		return lerpf(slow_scale, 1.0, t / ramp_duration)
	return 1.0


func is_running() -> bool:
	return _running


func start() -> void:
	_elapsed = 0.0
	_running = true
	_clock.reset()
	Engine.time_scale = scale_at(0.0)


func advance(real_delta: float) -> void:
	if not _running:
		return
	_elapsed += real_delta
	if _elapsed >= total_duration():
		_stop()
		finished.emit()
	else:
		Engine.time_scale = scale_at(_elapsed)


func cancel() -> void:
	if _running:
		_stop()


func _stop() -> void:
	_running = false
	Engine.time_scale = 1.0
