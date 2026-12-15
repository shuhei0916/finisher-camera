class_name FinisherDirector
extends Node
## とどめの一撃（Hitbox.killing_blow）を受けて、スローと演出カメラによるフィニッシャーを行う。

signal finisher_started(attacker: Node3D, victim: Node3D)
signal finisher_finished

@export var enabled := true
## スローが終わってから元のカメラに戻すまで（実時間・秒）。倒れた相手を少し見せる
@export var hold_after := 0.6
## 試すアングルの順番。空なら毎回ランダム（FinisherCamera.SHOTS の名前を使う）
@export var shot_order: Array[StringName] = []

var _running := false

@onready var slow_motion: SlowMotion = $SlowMotion
@onready var camera: FinisherCamera = $FinisherCamera


func _ready() -> void:
	slow_motion.finished.connect(_on_slow_motion_finished)
	for node in get_tree().get_nodes_in_group(Hitbox.GROUP):
		_watch(node)
	get_tree().node_added.connect(_on_node_added)


func is_running() -> bool:
	return _running


func _on_node_added(node: Node) -> void:
	if node is Hitbox:
		_watch(node)


func _watch(hitbox: Hitbox) -> void:
	if not hitbox.killing_blow.is_connected(_on_killing_blow):
		hitbox.killing_blow.connect(_on_killing_blow.bind(hitbox))


func _on_killing_blow(hurtbox: Hurtbox, hitbox: Hitbox) -> void:
	if not enabled or _running:
		return
	var attacker := hitbox.source
	var victim := hurtbox.get_parent() as Node3D
	if attacker == null or victim == null:
		return
	var focus := (
		Callable(victim, "focus_position")
		if victim.has_method("focus_position")
		else func() -> Vector3: return victim.global_position + Vector3.UP
	)
	_running = true
	slow_motion.start()
	camera.start(attacker, victim, focus, shot_order)
	finisher_started.emit(attacker, victim)


func _on_slow_motion_finished() -> void:
	await get_tree().create_timer(hold_after, true, false, true).timeout
	camera.finish()
	_running = false
	finisher_finished.emit()
