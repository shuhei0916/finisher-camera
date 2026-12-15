class_name FinisherCamera
extends Camera3D
## フィニッシャー用のカメラ。攻撃者と相手の位置からアングルを決め、遮られていないものを使う。
## 演出中はゆっくり寄りながら、相手（吹っ飛ぶラグドール）を追い続ける。

## アングルの候補（既定の優先順）
const SHOTS: Array[StringName] = [&"side_low", &"victim_front_low", &"over_shoulder", &"side_low_mirror"]

## 遮蔽物の判定に使う物理レイヤー
@export_flags_3d_physics var occlusion_mask := 1
## 寄っていく速さ（実時間 m/s）
@export var dolly_speed := 0.35
## 追いかけの滑らかさ（大きいほどきびきび追う）
@export var look_smoothing := 6.0
## 注視点を攻撃者側へ寄せる割合（0 なら相手だけを見る）。両者を画面に収めるため
@export_range(0.0, 1.0) var attacker_weight := 0.35

var _previous: Camera3D
var _shot: StringName = &""
var _focus: Callable
var _attacker: Node3D
var _active := false
var _clock := RealClock.new()


func shots() -> Array[StringName]:
	return SHOTS.duplicate()


func current_shot() -> StringName:
	return _shot


## アングルごとのカメラの置き場所と向き
func shot_transform(shot: StringName, attacker_pos: Vector3, victim_pos: Vector3) -> Transform3D:
	var forward := victim_pos - attacker_pos
	forward.y = 0.0
	forward = forward.normalized() if forward.length() > 0.001 else Vector3.FORWARD
	var side := forward.cross(Vector3.UP).normalized()
	var middle := (attacker_pos + victim_pos) * 0.5
	var target := middle + Vector3.UP * 1.0
	var pos: Vector3
	match shot:
		&"side_low":
			pos = middle + side * 3.2 + Vector3.UP * 0.5
		&"side_low_mirror":
			pos = middle - side * 3.2 + Vector3.UP * 0.5
		&"victim_front_low":
			# 相手の向こう側の低い位置から。相手がカメラに向かって飛んでくる
			pos = victim_pos + forward * 2.8 + side * 1.6 + Vector3.UP * 0.5
		&"over_shoulder":
			pos = attacker_pos - forward * 2.2 - side * 0.9 + Vector3.UP * 1.9
			target = victim_pos + Vector3.UP * 1.0
		_:
			push_warning("不明なアングル: %s" % shot)
			pos = middle + side * 2.8 + Vector3.UP * 0.5
	return Transform3D(Basis.looking_at(target - pos, Vector3.UP), pos)


## 演出を始める。focus は相手の注視点を返す Callable。order を省くと候補をランダムな順に試す
func start(attacker: Node3D, victim: Node3D, focus: Callable, order: Array = []) -> void:
	if order.is_empty():
		order = shots()
		order.shuffle()
	_focus = focus
	_attacker = attacker
	var exclude := _collision_rids([attacker, victim])
	var chosen: StringName = order[0]
	for shot: StringName in order:
		var xf := shot_transform(shot, attacker.global_position, victim.global_position)
		if not _is_occluded(xf.origin, focus.call(), exclude):
			chosen = shot
			break
	_shot = chosen
	global_transform = shot_transform(chosen, attacker.global_position, victim.global_position)
	var viewport_camera := get_viewport().get_camera_3d()
	_previous = viewport_camera if viewport_camera != self else _previous
	make_current()
	_active = true
	_clock.reset()


func finish() -> void:
	_active = false
	if is_instance_valid(_previous):
		_previous.make_current()
	else:
		clear_current()


func _process(_delta: float) -> void:
	if not _active:
		return
	# スロー中も一定の速さで動かすため、実時間で進める
	var real_delta := _clock.tick()
	global_position += -global_basis.z * dolly_speed * real_delta
	var to_focus := _look_target() - global_position
	if to_focus.length() < 0.05:
		return
	var desired := Basis.looking_at(to_focus, Vector3.UP)
	var weight := 1.0 - exp(-look_smoothing * real_delta)
	global_basis = global_basis.orthonormalized().slerp(desired, weight)


## 相手の注視点を、攻撃者の胸の高さへ少し寄せた点
func _look_target() -> Vector3:
	var target: Vector3 = _focus.call()
	if is_instance_valid(_attacker):
		target = target.lerp(_attacker.global_position + Vector3.UP * 1.1, attacker_weight)
	return target


func _is_occluded(from: Vector3, to: Vector3, exclude: Array[RID]) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, occlusion_mask, exclude)
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _collision_rids(nodes: Array) -> Array[RID]:
	var rids: Array[RID] = []
	for node in nodes:
		if node is CollisionObject3D:
			rids.append(node.get_rid())
	return rids
