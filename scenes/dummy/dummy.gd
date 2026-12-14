class_name Dummy
extends CharacterBody3D
## 攻撃を受ける棒立ちの敵。原点は足元。

const IDLE_ANIMATION := &"Idle"
const HIT_ANIMATION := &"Hit_Chest"

@onready var model: CharacterModel = $Model
@onready var health: Health = $Health


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	model.animation_player.animation_finished.connect(_on_animation_finished)
	model.play(IDLE_ANIMATION, 0.0)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func _on_damaged(_amount: int) -> void:
	if health.is_dead():
		return
	model.play(HIT_ANIMATION, 0.05)
	model.animation_player.seek(0.0, true)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == HIT_ANIMATION:
		model.play(IDLE_ANIMATION)
