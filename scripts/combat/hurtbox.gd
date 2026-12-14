class_name Hurtbox
extends Area3D
## 体側の当たり判定。Hitbox に当てられると Health にダメージを渡す。

signal hurt(hitbox: Hitbox)

const LAYER := 1 << 2  # 物理レイヤー 3: hurtbox

@export var health: Health


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false


func receive_hit(hitbox: Hitbox) -> void:
	hurt.emit(hitbox)
	if health:
		health.take_damage(hitbox.damage)
