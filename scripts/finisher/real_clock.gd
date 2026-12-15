class_name RealClock
extends RefCounted
## Engine.time_scale の影響を受けない経過時間を測る。
## フレームの delta は前の時間倍率で計算されていることがあるため、演出の進行にはこちらを使う。

## 1 回の tick で進める上限（描画の引っかかりで演出が飛ばないように）
const MAX_STEP := 0.1

var _last_usec := Time.get_ticks_usec()


func reset() -> void:
	_last_usec = Time.get_ticks_usec()


## 前回の tick（または reset）からの実時間（秒）
func tick() -> float:
	var now := Time.get_ticks_usec()
	var elapsed := (now - _last_usec) / 1_000_000.0
	_last_usec = now
	return minf(elapsed, MAX_STEP)
