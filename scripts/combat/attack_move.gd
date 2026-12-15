class_name AttackMove
extends Resource
## 連撃の 1 段ぶんの技。体のアニメーションと、刃が当たる区間を持つ。

## 技のアニメーション（CharacterModel で再生する名前）
@export var animation: StringName
## 次の技につなげなかったときに再生する戻りモーション。空なら直接構えに戻る
@export var recovery_animation: StringName
@export var damage := 25
## 刃が当たる区間。アニメーション開始からの秒で、x が開始、y が終了（終了は含まない）
@export var hit_windows := PackedVector2Array()

## hit_windows は単精度で保存されるので、境界の比較に少しゆとりを持たせる
const EPSILON := 0.00001


## 時刻 t が何番目の当たる区間に入っているか。どこにも入っていなければ -1
func window_at(t: float) -> int:
	for i in hit_windows.size():
		if t >= hit_windows[i].x - EPSILON and t < hit_windows[i].y - EPSILON:
			return i
	return -1
