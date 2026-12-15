class_name Hurtbox
extends Area3D
## 体側の当たり判定。Hitbox に当てられると Health にダメージを渡す。

signal hurt(hitbox: Hitbox)

const LAYER := 1 << 2  # 物理レイヤー 3: hurtbox
## 攻撃の相手を探すためのグループ
const GROUP := &"hurtboxes"

@export var health: Health


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false
	add_to_group(GROUP)


func receive_hit(hitbox: Hitbox) -> void:
	hurt.emit(hitbox)
	if health:
		health.take_damage(hitbox.damage)
