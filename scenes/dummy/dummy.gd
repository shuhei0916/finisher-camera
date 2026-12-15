class_name Dummy
extends CharacterBody3D
## 攻撃を受ける棒立ちの敵。原点は足元。倒れるとラグドールになって吹っ飛ぶ。

const IDLE_ANIMATION := &"Idle"
const HIT_ANIMATION := &"Hit_Chest"
## とどめの一撃で上向きに足す速度の割合（少し浮かせて吹っ飛んだ感じを出す）
const KNOCKBACK_LIFT := 0.35

@onready var model: CharacterModel = $Model
@onready var health: Health = $Health
@onready var hurtbox: Hurtbox = $Hurtbox

## 最後に受けた攻撃による吹っ飛びの速度
var _knockback := Vector3.ZERO


func _ready() -> void:
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	hurtbox.hurt.connect(_on_hurt)
	model.animation_player.animation_finished.connect(_on_animation_finished)
	model.play(IDLE_ANIMATION, 0.0)


func _physics_process(delta: float) -> void:
	if health.is_dead():
		return
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


## カメラが追う注視点。倒れたあとは吹っ飛ぶ体（骨盤）を追う
func focus_position() -> Vector3:
	if model.ragdoll.has_started():
		return model.ragdoll.physical_bone("pelvis").global_position + Vector3.UP * 0.2
	return global_position + Vector3.UP * 1.1


func _on_hurt(hitbox: Hitbox) -> void:
	var away := global_position - hitbox.source.global_position if hitbox.source else -global_basis.z
	away.y = 0.0
	var direction := away.normalized() if away.length() > 0.001 else Vector3.ZERO
	_knockback = (direction + Vector3.UP * KNOCKBACK_LIFT) * hitbox.knockback


func _on_damaged(_amount: int) -> void:
	if health.is_dead():
		return
	model.play(HIT_ANIMATION, 0.05)
	model.animation_player.seek(0.0, true)


func _on_died() -> void:
	collision_layer = 0
	collision_mask = 0
	hurtbox.set_deferred("monitorable", false)
	model.animation_player.pause()
	model.ragdoll.start(_knockback)


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == HIT_ANIMATION:
		model.play(IDLE_ANIMATION)
