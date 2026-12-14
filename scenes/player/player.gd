class_name Player
extends CharacterBody3D
## デモで攻撃する側のキャラクター。原点は足元。


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
