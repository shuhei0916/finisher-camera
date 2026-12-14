class_name Dummy
extends CharacterBody3D
## 攻撃を受ける棒立ちの敵。原点は足元。

@onready var health: Health = $Health


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
