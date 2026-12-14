class_name Player
extends CharacterBody3D
## デモで攻撃する側のキャラクター。原点は足元。

signal attack_started
signal attack_finished

const ATTACK_ANIMATION := &"attack"

@onready var hitbox: Hitbox = $Weapon/Hitbox
@onready var _animation: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	hitbox.source = self
	_animation.animation_finished.connect(_on_animation_finished)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		attack()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func is_attacking() -> bool:
	return _animation.current_animation == ATTACK_ANIMATION


## 攻撃を始める。攻撃中なら何もせず false を返す
func attack() -> bool:
	if is_attacking():
		return false
	_animation.play(ATTACK_ANIMATION)
	attack_started.emit()
	return true


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == ATTACK_ANIMATION:
		attack_finished.emit()
