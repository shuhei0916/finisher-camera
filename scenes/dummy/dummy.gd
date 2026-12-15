class_name Dummy
extends CharacterBody3D
## 攻撃を受ける棒立ちの敵。原点は足元。
## 倒れるとラグドールになる。斬られたらその場に崩れ落ち、打撃なら吹っ飛ぶ。

const IDLE_ANIMATION := &"Idle"
const HIT_ANIMATION := &"Hit_Chest"
## 打撃のとどめで上向きに足す速度の割合（少し浮かせて吹っ飛んだ感じを出す）
const KNOCKBACK_LIFT := 0.35
## 斬られて倒れるときに体全体へ与える速さ (m/s)。崩れる向きを決める程度
const CUT_DRIFT := 0.6
## 斬られた部位に刃の向きで与える力積 (N·s)
const CUT_IMPULSE := 2.5
## 切り離した部位を飛ばす速さ (m/s)。刃の向きに、少し上向きを足す
const SEVER_SPEED := 2.5
const SEVER_LIFT := 1.5

@onready var model: CharacterModel = $Model
@onready var health: Health = $Health
@onready var hurtbox: Hurtbox = $Hurtbox

## 最後に受けた攻撃
var _last_hitbox: Hitbox
var _last_contact := Vector3.ZERO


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


## カメラが追う注視点。倒れたあとは体（骨盤）を追う
func focus_position() -> Vector3:
	if model.ragdoll.has_started():
		return model.ragdoll.physical_bone("pelvis").global_position + Vector3.UP * 0.2
	return global_position + Vector3.UP * 1.1


## 刃が体に当たった所（刃と体の中心線がいちばん近づく刃の上の点）
func contact_point(hitbox: Hitbox) -> Vector3:
	var edge := hitbox.edge_points()
	var points := Geometry3D.get_closest_points_between_segments(
		edge[0], edge[1], global_position + Vector3.UP * 0.2, global_position + Vector3.UP * 1.7
	)
	return points[0]


func _on_hurt(hitbox: Hitbox) -> void:
	_last_hitbox = hitbox
	_last_contact = contact_point(hitbox)
	if hitbox.cuts:
		var spray := hitbox.edge_velocity.normalized() + _away_from(hitbox) * 0.5
		BloodBurst.spawn(get_parent(), _last_contact, spray)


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
	if _last_hitbox == null:
		model.ragdoll.start(Vector3.ZERO)
	elif _last_hitbox.cuts:
		model.ragdoll.start(_away_from(_last_hitbox) * CUT_DRIFT)
		var push := _last_hitbox.edge_velocity.normalized()
		var edge := _last_hitbox.edge_points()
		var cut := _last_hitbox.sever_bone
		if cut == &"":
			cut = model.nearest_cut(edge[0], edge[1])
		if cut != &"":
			model.sever(cut, push * SEVER_SPEED + Vector3.UP * SEVER_LIFT)
		else:
			model.ragdoll.nearest_bone(_last_contact).apply_central_impulse(push * CUT_IMPULSE)
	else:
		var away := _away_from(_last_hitbox)
		model.ragdoll.start((away + Vector3.UP * KNOCKBACK_LIFT) * _last_hitbox.knockback)


## 攻撃者から離れる水平な向き
func _away_from(hitbox: Hitbox) -> Vector3:
	var away := global_position - hitbox.source.global_position if hitbox.source else global_basis.z
	away.y = 0.0
	return away.normalized() if away.length() > 0.001 else Vector3.ZERO


func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == HIT_ANIMATION:
		model.play(IDLE_ANIMATION)
