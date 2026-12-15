class_name Player
extends CharacterBody3D
## デモで攻撃する側のキャラクター。原点は足元。
## 攻撃ボタンで、持っている武器の技を順に出す連撃。技の途中の入力は 1 つだけ先行入力として覚える。
## 次の一撃で相手を倒せるときは、連撃の代わりに武器のフィニッシュ技を出す（先読みフィニッシャー）。

signal attack_started
## 連撃が終わって構えに戻った
signal attack_finished
## フィニッシュ技を出し始めた
signal finisher_started(move: AttackMove, target: Hurtbox)
signal weapon_changed(weapon: Weapon)

enum State { IDLE, STRIKE, RECOVERY }

## この距離 (m) より遠い相手は狙わない
const TARGET_RANGE := 3.0
## 技の間合いまで詰める時間 (秒)
const APPROACH_TIME := 0.12
## 武器を持ち替える入力アクション（weapons の順）
const WEAPON_ACTIONS: Array[StringName] = [&"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4"]

@export var weapons: Array[Weapon] = []
## 0 以上なら、フィニッシュ技をランダムに選ばず、この番号のものを出す（確認・テスト用）
@export var forced_finisher := -1

var weapon: Weapon

var _state := State.IDLE
var _move: AttackMove
var _combo_index := -1
var _queued := false
var _window := -1
var _finishing := false
var _target: Hurtbox
var _hitboxes := {}
var _rng := RandomNumberGenerator.new()

@onready var model: CharacterModel = $Model
@onready var _hands := {
	AttackMove.Hand.RIGHT: $Model/Mannequin/Armature/Skeleton3D/RightHand,
	AttackMove.Hand.LEFT: $Model/Mannequin/Armature/Skeleton3D/LeftHand,
}


func _ready() -> void:
	model.animation_player.animation_finished.connect(_on_model_animation_finished)
	if not weapons.is_empty():
		equip_weapon(weapons[0])


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		attack()
	for i in WEAPON_ACTIONS.size():
		if event.is_action_pressed(WEAPON_ACTIONS[i]):
			equip(i)


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	_update_hit_window()


func is_attacking() -> bool:
	return _state != State.IDLE


## フィニッシュ技を出している最中か
func is_finishing() -> bool:
	return _finishing


func current_move() -> AttackMove:
	return _move if _state == State.STRIKE else null


func hitbox(hand: AttackMove.Hand) -> Hitbox:
	return _hitboxes.get(hand)


## weapons の index 番目に持ち替える。攻撃中は持ち替えられない
func equip(index: int) -> bool:
	if index < 0 or index >= weapons.size():
		return false
	return equip_weapon(weapons[index])


func equip_weapon(new_weapon: Weapon) -> bool:
	if is_attacking():
		return false
	weapon = new_weapon
	_mount(AttackMove.Hand.RIGHT, weapon.right_item)
	_mount(AttackMove.Hand.LEFT, weapon.left_item)
	_combo_index = -1
	model.play(weapon.idle_animation, 0.15)
	weapon_changed.emit(weapon)
	return true


## いちばん近い、まだ倒れていない相手。TARGET_RANGE 内にいなければ null
func find_target() -> Hurtbox:
	var best: Hurtbox
	var best_distance := TARGET_RANGE
	for node in get_tree().get_nodes_in_group(Hurtbox.GROUP):
		var hurtbox := node as Hurtbox
		if is_ancestor_of(hurtbox) or hurtbox.health == null or hurtbox.health.is_dead():
			continue
		var distance := _flat(hurtbox.global_position - global_position).length()
		if distance < best_distance:
			best = hurtbox
			best_distance = distance
	return best


## 攻撃ボタン。受け付けたら true
func attack() -> bool:
	if weapon == null or weapon.moves.is_empty():
		return false
	match _state:
		State.IDLE:
			_start_combo(0)
		State.STRIKE:
			if _queued or _finishing:
				return false
			_queued = true
		State.RECOVERY:
			_start_combo(_next_index())
	return true


## 技を 1 つ出す（連撃の順番やフィニッシュ技の判断を通さない）
func play_move(move: AttackMove) -> void:
	_play(move, find_target(), false)


func _next_index() -> int:
	return (_combo_index + 1) % weapon.moves.size()


## 連撃の index 段目を出す。その一撃で相手を倒せるなら、代わりにフィニッシュ技を出す
func _start_combo(index: int) -> void:
	_combo_index = index
	var move: AttackMove = weapon.moves[index]
	var target := find_target()
	if target and not weapon.finishers.is_empty() and target.health.would_kill(move.damage):
		_play(_choose_finisher(), target, true)
		finisher_started.emit(_move, target)
	else:
		_play(move, target, false)


func _choose_finisher() -> AttackMove:
	if forced_finisher >= 0 and forced_finisher < weapon.finishers.size():
		return weapon.finishers[forced_finisher]
	return weapon.finishers[_rng.randi_range(0, weapon.finishers.size() - 1)]


func _play(move: AttackMove, target: Hurtbox, finishing: bool) -> void:
	_move = move
	_target = target
	_finishing = finishing
	_state = State.STRIKE
	_queued = false
	_window = -1
	for each: Hitbox in _hitboxes.values():
		each.active = false
	var hitbox := hitbox(move.hand)
	if hitbox:
		hitbox.damage = move.damage
		hitbox.knockback = move.knockback
		hitbox.sever_bone = move.sever_bone
	_approach(target, move.distance)
	var same := model.current_animation() == move.animation
	model.play(move.animation, 0.08)
	if same:
		model.animation_player.seek(0.0, true)
	attack_started.emit()


## 相手を向き、相手との距離を distance に詰める（離れすぎていれば下がる）
func _approach(target: Hurtbox, distance: float) -> void:
	if target == null:
		return
	var to_target := _flat(target.global_position - global_position)
	if to_target.length() < 0.001:
		return
	look_at(global_position + to_target, Vector3.UP)
	if distance <= 0.0:
		return
	var destination := target.global_position - to_target.normalized() * distance
	destination.y = global_position.y
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(self, "global_position", destination, APPROACH_TIME)


## 技のアニメーションの進み具合に合わせて武器の当たりを切り替える。
## 区間ごとに入り直すので、1 つの技の中でも区間が別なら同じ相手にもう一度当たる
func _update_hit_window() -> void:
	if _state != State.STRIKE:
		return
	var window := _move.window_at(model.animation_player.current_animation_position)
	if window == _window:
		return
	var hitbox := hitbox(_move.hand)
	if hitbox:
		hitbox.active = false
		hitbox.active = window >= 0
	if _finishing and _window == _move.hit_windows.size() - 1:
		_ensure_kill()
	_window = window


## フィニッシュ技は空振りしても決める（最後の当たる区間が終わった時点で当てる）
func _ensure_kill() -> void:
	var hitbox := hitbox(_move.hand)
	if hitbox and is_instance_valid(_target) and not _target.health.is_dead():
		hitbox.strike(_target)


func _on_model_animation_finished(animation_name: StringName) -> void:
	if _state == State.STRIKE and animation_name == _move.animation:
		_end_strike()
	elif _state == State.RECOVERY and animation_name == _move.recovery_animation:
		_to_idle()


func _end_strike() -> void:
	for each: Hitbox in _hitboxes.values():
		each.active = false
	if _finishing:
		_ensure_kill()
		_combo_index = -1
	elif _queued:
		_start_combo(_next_index())
		return
	if _move.recovery_animation != &"":
		_state = State.RECOVERY
		model.play(_move.recovery_animation, 0.05)
	else:
		_to_idle()


func _to_idle() -> void:
	_state = State.IDLE
	_finishing = false
	model.play(weapon.idle_animation, 0.2)
	attack_finished.emit()


## hand の手に scene を持たせる（前に持っていた物は捨てる）
func _mount(hand: AttackMove.Hand, scene: PackedScene) -> void:
	var attachment: Node3D = _hands[hand]
	for child in attachment.get_children():
		attachment.remove_child(child)
		child.queue_free()
	_hitboxes.erase(hand)
	if scene == null:
		return
	var item := scene.instantiate()
	attachment.add_child(item)
	for node in item.find_children("*", "Area3D"):
		if node is Hitbox:
			node.source = self
			_hitboxes[hand] = node
			break


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)
