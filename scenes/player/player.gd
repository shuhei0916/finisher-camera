class_name Player
extends CharacterBody3D
## デモで攻撃する側のキャラクター。原点は足元。

signal attack_started
signal attack_finished

## 体のアニメーション（CharacterModel 側）
const IDLE_ANIMATION := &"Sword_Idle"
const ATTACK_ANIMATION := &"Sword_Attack"
## ヒット判定の切り替えだけを持つ、こちら側の AnimationPlayer のアニメーション
const ATTACK_TIMING := &"attack"

@onready var model: CharacterModel = $Model
@onready var hitbox: Hitbox = %Hitbox
@onready var _timing: AnimationPlayer = $AnimationPlayer


func _ready() -> void:
	hitbox.source = self
	_timing.animation_finished.connect(_on_timing_finished)
	model.play(IDLE_ANIMATION, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		attack()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func is_attacking() -> bool:
	return _timing.current_animation == ATTACK_TIMING


## 攻撃を始める。攻撃中なら何もせず false を返す
func attack() -> bool:
	if is_attacking():
		return false
	model.play(ATTACK_ANIMATION, 0.1)
	_timing.play(ATTACK_TIMING)
	attack_started.emit()
	return true


func _on_timing_finished(animation_name: StringName) -> void:
	if animation_name == ATTACK_TIMING:
		model.play(IDLE_ANIMATION)
		attack_finished.emit()
