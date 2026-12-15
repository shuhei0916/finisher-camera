class_name Hitbox
extends Area3D
## 武器側の当たり判定。active の間、重なった Hurtbox に一度ずつ当たる。
## 攻撃アニメーションのトラックから active を切り替えて使う。

signal hit(hurtbox: Hurtbox)
## この一撃で相手が倒れるとき、ダメージを与える前に出す（フィニッシャーのきっかけ）
signal killing_blow(hurtbox: Hurtbox)

const GROUP := &"hitboxes"

@export var damage := 25
## とどめを刺したときに相手を吹っ飛ばす速さ (m/s)
@export var knockback := 5.0
## 攻撃者。この下にある Hurtbox（自分の体）には当たらない
@export var source: Node3D
@export var active := false:
	set(value):
		if value and not active:
			_already_hit.clear()
		active = value

var _already_hit: Array[Hurtbox] = []


func _init() -> void:
	collision_layer = 0
	collision_mask = Hurtbox.LAYER
	monitorable = false
	add_to_group(GROUP)


func _physics_process(_delta: float) -> void:
	if not active:
		return
	for area in get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox in _already_hit:
			continue
		if source and source.is_ancestor_of(hurtbox):
			continue
		_already_hit.append(hurtbox)
		if hurtbox.health and hurtbox.health.would_kill(damage):
			killing_blow.emit(hurtbox)
		hit.emit(hurtbox)
		hurtbox.receive_hit(self)
