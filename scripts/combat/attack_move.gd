class_name AttackMove
extends Resource
## 1 つの技。体のアニメーションと、武器が当たる区間を持つ。
## 連撃の 1 段にも、フィニッシュ技にも使う。

## どちらの手の武器で当てるか
enum Hand { RIGHT, LEFT }

## 技のアニメーション（CharacterModel で再生する名前）
@export var animation: StringName
## 次の技につなげなかったときに再生する戻りモーション。空なら直接構えに戻る
@export var recovery_animation: StringName
@export var damage := 25
## 当たる区間。アニメーション開始からの秒で、x が開始、y が終了（終了は含まない）
@export var hit_windows := PackedVector2Array()
@export var hand := Hand.RIGHT
## 技を出すときに相手との距離をこの間合い (m) に詰める。0 なら動かない
@export var distance := 0.0
## 打撃でとどめを刺したときに相手を吹っ飛ばす速さ (m/s)
@export var knockback := 5.0
## この技でとどめを刺したときに切断する部位（CharacterModel.CUTS のボーン名）。
## 空なら刃にいちばん近い関節を切る
@export var sever_bone: StringName = &""

## hit_windows は単精度で保存されるので、境界の比較に少しゆとりを持たせる
const EPSILON := 0.00001


## 時刻 t が何番目の当たる区間に入っているか。どこにも入っていなければ -1
func window_at(t: float) -> int:
	for i in hit_windows.size():
		if t >= hit_windows[i].x - EPSILON and t < hit_windows[i].y - EPSILON:
			return i
	return -1
