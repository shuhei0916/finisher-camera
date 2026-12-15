class_name Player
extends CharacterBody3D
## デモで攻撃する側のキャラクター。原点は足元。
## 攻撃ボタンで moves の技を順に出す連撃。技の途中の入力は 1 つだけ先行入力として覚える。

signal attack_started
## 連撃が終わって構えに戻った
signal attack_finished

enum State { IDLE, STRIKE, RECOVERY }

const IDLE_ANIMATION := &"Sword_Idle"

@export var moves: Array[AttackMove] = []

var _state := State.IDLE
var _move_index := -1
var _queued := false
var _window := -1

@onready var model: CharacterModel = $Model
@onready var hitbox: Hitbox = %Hitbox


func _ready() -> void:
	hitbox.source = self
	model.animation_player.animation_finished.connect(_on_model_animation_finished)
	model.play(IDLE_ANIMATION, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		attack()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	_update_hit_window()


func is_attacking() -> bool:
	return _state != State.IDLE


func current_move() -> AttackMove:
	return moves[_move_index] if _state == State.STRIKE else null


## 攻撃ボタン。受け付けたら true
func attack() -> bool:
	match _state:
		State.IDLE:
			_start_move(0)
		State.STRIKE:
			if _queued:
				return false
			_queued = true
		State.RECOVERY:
			_start_move(_next_index())
	return true


func _next_index() -> int:
	return (_move_index + 1) % moves.size()


func _start_move(index: int) -> void:
	var move := moves[index]
	_move_index = index
	_state = State.STRIKE
	_queued = false
	_window = -1
	hitbox.active = false
	hitbox.damage = move.damage
	var same := model.current_animation() == move.animation
	model.play(move.animation, 0.08)
	if same:
		model.animation_player.seek(0.0, true)
	attack_started.emit()


## 技のアニメーションの進み具合に合わせて刃の当たりを切り替える。
## 区間ごとに入り直すので、1 つの技の中でも区間が別なら同じ相手にもう一度当たる
func _update_hit_window() -> void:
	if _state != State.STRIKE:
		return
	var window := moves[_move_index].window_at(model.animation_player.current_animation_position)
	if window != _window:
		hitbox.active = false
		hitbox.active = window >= 0
		_window = window


func _on_model_animation_finished(animation_name: StringName) -> void:
	if _state == State.STRIKE and animation_name == moves[_move_index].animation:
		_end_strike()
	elif _state == State.RECOVERY and animation_name == moves[_move_index].recovery_animation:
		_to_idle()


func _end_strike() -> void:
	hitbox.active = false
	if _queued:
		_start_move(_next_index())
		return
	var recovery := moves[_move_index].recovery_animation
	if recovery != &"":
		_state = State.RECOVERY
		model.play(recovery, 0.05)
	else:
		_to_idle()


func _to_idle() -> void:
	_state = State.IDLE
	model.play(IDLE_ANIMATION, 0.2)
	attack_finished.emit()
