class_name FinisherDirector
extends Node
## スローと演出カメラによるフィニッシャーを行う。
##
## 攻撃側がフィニッシュ技を出し始めたら（finisher_started(move, target) シグナル）、その時点で演出カメラに切り替え、
## 振りかぶりから見せる。当たる少し前からスローにし、とどめの一撃（Hitbox.killing_blow）でヒットストップ → スロー。
## フィニッシュ技を通さずにとどめが入ったときは、当たった瞬間から演出する。

signal finisher_started(attacker: Node3D, victim: Node3D)
signal finisher_finished

@export var enabled := true
## スローが終わってから元のカメラに戻すまで（実時間・秒）。倒れた相手を少し見せる
@export var hold_after := 0.6
## 試すアングルの順番。空なら毎回ランダム（FinisherCamera.SHOTS の名前を使う）
@export var shot_order: Array[StringName] = []
## フィニッシュ技が当たる何秒前（技のアニメーションの時間）からスローにするか
@export var windup_lead := 0.2
## 当たる直前のスローの倍率
@export var windup_scale := 0.35

var _running := false
## フィニッシュ技を出し始めて、まだとどめが入っていない
var _awaiting_hit := false

@onready var slow_motion: SlowMotion = $SlowMotion
@onready var camera: FinisherCamera = $FinisherCamera


func _ready() -> void:
	slow_motion.finished.connect(_on_slow_motion_finished)
	for node in get_tree().get_nodes_in_group(Hitbox.GROUP):
		_watch_hitbox(node)
	for node in get_tree().root.find_children("*", "Node3D", true, false):
		_watch_attacker(node)
	get_tree().node_added.connect(_on_node_added)


func is_running() -> bool:
	return _running


func _on_node_added(node: Node) -> void:
	if node is Hitbox:
		_watch_hitbox(node)
	_watch_attacker(node)


func _watch_hitbox(hitbox: Hitbox) -> void:
	if not hitbox.killing_blow.is_connected(_on_killing_blow):
		hitbox.killing_blow.connect(_on_killing_blow.bind(hitbox))


## フィニッシュ技を出す攻撃側（finisher_started(move, target) と attack_finished を持つ Node3D）を見張る
func _watch_attacker(node: Node) -> void:
	if not (node is Node3D and node.has_signal(&"finisher_started") and node.has_signal(&"attack_finished")):
		return
	if not node.is_connected(&"finisher_started", _on_finisher_move_started):
		node.connect(&"finisher_started", _on_finisher_move_started.bind(node))
		node.connect(&"attack_finished", _on_attack_finished)


func _on_finisher_move_started(move: AttackMove, target: Hurtbox, attacker: Node3D) -> void:
	if not enabled or _running:
		return
	var victim := target.get_parent() as Node3D
	if victim == null:
		return
	_awaiting_hit = true
	_begin(attacker, victim)
	if not move.hit_windows.is_empty():
		var wait := maxf(move.hit_windows[0].x - windup_lead, 0.0)
		get_tree().create_timer(wait, true, true).timeout.connect(_on_windup)


## 当たる直前のスロー（とどめがもう入っていれば何もしない）
func _on_windup() -> void:
	if _awaiting_hit:
		Engine.time_scale = windup_scale


func _on_killing_blow(hurtbox: Hurtbox, hitbox: Hitbox) -> void:
	if not enabled:
		return
	if _awaiting_hit:
		_awaiting_hit = false
		slow_motion.start()
		return
	if _running:
		return
	var victim := hurtbox.get_parent() as Node3D
	if hitbox.source == null or victim == null:
		return
	_begin(hitbox.source, victim)
	slow_motion.start()


## とどめが入らないまま技が終わったら、演出をやめて元に戻す
func _on_attack_finished() -> void:
	if _awaiting_hit:
		_awaiting_hit = false
		Engine.time_scale = 1.0
		_end()


func _begin(attacker: Node3D, victim: Node3D) -> void:
	var focus := (
		Callable(victim, "focus_position")
		if victim.has_method("focus_position")
		else func() -> Vector3: return victim.global_position + Vector3.UP
	)
	_running = true
	camera.start(attacker, victim, focus, shot_order)
	finisher_started.emit(attacker, victim)


func _on_slow_motion_finished() -> void:
	await get_tree().create_timer(hold_after, true, false, true).timeout
	_end()


func _end() -> void:
	camera.finish()
	_running = false
	finisher_finished.emit()
