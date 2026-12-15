class_name Hitbox
extends Area3D
## 武器側の当たり判定。active の間、重なった Hurtbox に一度ずつ当たる。
## 攻撃アニメーションに合わせて active を切り替えて使う。

signal hit(hurtbox: Hurtbox)
## この一撃で相手が倒れるとき、ダメージを与える前に出す（フィニッシャーのきっかけ）
signal killing_blow(hurtbox: Hurtbox)

const GROUP := &"hitboxes"

@export var damage := 25
## 打撃でとどめを刺したときに相手を吹っ飛ばす速さ (m/s)
@export var knockback := 5.0
## 斬る武器か。斬る武器でとどめを刺すと相手はその場に崩れ落ち、当たった所から血が出る
@export var cuts := false
## とどめを刺したときに切断する部位（CharacterModel.CUTS のボーン名）。空なら刃にいちばん近い関節を切る
@export var sever_bone: StringName = &""
## 刃の付け根と先端の、ローカル -Z 方向の距離 (m)。斬った場所や刃の速さを求めるのに使う
@export var edge_start := 0.0
@export var edge_end := 0.0
## 攻撃者。この下にある Hurtbox（自分の体）には当たらない
@export var source: Node3D
@export var active := false:
	set(value):
		if value and not active:
			_already_hit.clear()
		active = value

## 刃先の速度 (m/s)。物理フレームごとに更新する
var edge_velocity := Vector3.ZERO

var _already_hit: Array[Hurtbox] = []
var _last_tip = null


func _init() -> void:
	collision_layer = 0
	collision_mask = Hurtbox.LAYER
	monitorable = false
	add_to_group(GROUP)


func _physics_process(delta: float) -> void:
	_update_edge_velocity(delta)
	if not active:
		return
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox in _already_hit:
			continue
		if source and source.is_ancestor_of(hurtbox):
			continue
		strike(hurtbox)


## hurtbox に当てる。重なっていなくても当てる（フィニッシュ技を確実に決めるときにも使う）
func strike(hurtbox: Hurtbox) -> void:
	_already_hit.append(hurtbox)
	if hurtbox.health and hurtbox.health.would_kill(damage):
		killing_blow.emit(hurtbox)
	hit.emit(hurtbox)
	hurtbox.receive_hit(self)


## 刃の付け根と先端（グローバル座標）
func edge_points() -> Array[Vector3]:
	return [
		global_transform * Vector3(0, 0, -edge_start),
		global_transform * Vector3(0, 0, -edge_end),
	]


func _update_edge_velocity(delta: float) -> void:
	var tip := global_transform * Vector3(0, 0, -edge_end)
	if _last_tip != null and delta > 0.0:
		edge_velocity = (tip - _last_tip) / delta
	_last_tip = tip
