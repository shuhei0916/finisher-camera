class_name Ragdoll
extends PhysicalBoneSimulator3D
## 倒れたキャラクターを物理で動かす。物理ボーンはボーン間の距離から自動で作る。
## 普段はシミュレーションせず、アニメーションの姿勢に従う。

signal started

## [ボーン, 先端の目安にするボーン, 半径(m)]。先端が "" なら親→自分の向きに LEAF_LENGTH 伸ばす
const BONES := [
	["pelvis", "spine_02", 0.13],
	["spine_02", "neck_01", 0.14],
	["Head", "", 0.11],
	["upperarm_l", "lowerarm_l", 0.06],
	["lowerarm_l", "hand_l", 0.05],
	["upperarm_r", "lowerarm_r", 0.06],
	["lowerarm_r", "hand_r", 0.05],
	["thigh_l", "calf_l", 0.08],
	["calf_l", "foot_l", 0.06],
	["thigh_r", "calf_r", 0.08],
	["calf_r", "foot_r", 0.06],
]
const LEAF_LENGTH := 0.22
const LAYER := 1 << 1  # 物理レイヤー 2: ragdoll（自分同士は当たらず、地形とだけ当たる）

## 親とつながない物理ボーン（切り離した部位の根元）。ツリーに入る前に設定する
var free_bones: Array[StringName] = []

var _bones := {}  # ボーン名 -> PhysicalBone3D
var _active := false


func _ready() -> void:
	var skeleton := get_skeleton()
	for spec in BONES:
		var bone := _create_bone(skeleton, spec[0], spec[1], spec[2])
		if StringName(spec[0]) in free_bones:
			bone.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		add_child(bone)
		_bones[spec[0]] = bone


static func bone_names() -> Array[StringName]:
	var names: Array[StringName] = []
	for spec in BONES:
		names.append(StringName(spec[0]))
	return names


func physical_bone(bone_name: String) -> PhysicalBone3D:
	return _bones.get(bone_name)


## point にいちばん近い物理ボーン
func nearest_bone(point: Vector3) -> PhysicalBone3D:
	var best: PhysicalBone3D
	var best_distance := INF
	for bone: PhysicalBone3D in _bones.values():
		var distance := bone.global_position.distance_to(point)
		if distance < best_distance:
			best = bone
			best_distance = distance
	return best


## bone_names の物理ボーンだけをシミュレーションし、velocity で飛ばす（切り離した部位用）
func start_bones(bone_names: Array[StringName], velocity: Vector3) -> void:
	if _active:
		return
	_active = true
	physical_bones_start_simulation(bone_names)
	for bone_name in bone_names:
		physical_bone(bone_name).linear_velocity = velocity
	started.emit()


func has_started() -> bool:
	return _active


## 物理に切り替え、全身に速度を与える
func start(velocity: Vector3) -> void:
	if _active:
		return
	_active = true
	physical_bones_start_simulation()
	for bone: PhysicalBone3D in _bones.values():
		bone.linear_velocity = velocity
	started.emit()


func _create_bone(skeleton: Skeleton3D, bone_name: String, tip_name: String, radius: float) -> PhysicalBone3D:
	var id := skeleton.find_bone(bone_name)
	var rest := skeleton.get_bone_global_rest(id)
	var tip_global: Vector3
	if tip_name == "":
		var parent_rest := skeleton.get_bone_global_rest(skeleton.get_bone_parent(id))
		tip_global = rest.origin + (rest.origin - parent_rest.origin).normalized() * LEAF_LENGTH
	else:
		tip_global = skeleton.get_bone_global_rest(skeleton.find_bone(tip_name)).origin
	# ボーンのローカル空間での、先端への向きと長さ
	var to_tip := rest.basis.inverse() * (tip_global - rest.origin)
	var half := to_tip.length() * 0.5

	var up := Vector3.UP if not Vector3.UP.cross(to_tip).is_zero_approx() else Vector3.BACK
	var body_basis := Basis.looking_at(to_tip, up)

	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(half * 2.0, radius * 2.0)
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	shape.transform.basis = Basis(Vector3.RIGHT, PI / 2)  # カプセルの Y 軸を -Z（先端の向き）へ

	var bone := PhysicalBone3D.new()
	bone.name = "Physical Bone " + bone_name
	bone.bone_name = bone_name
	bone.body_offset = Transform3D(body_basis, body_basis * Vector3(0, 0, -half))
	bone.joint_offset = Transform3D(Basis(), Vector3(0, 0, half))
	bone.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
	bone.set("joint_constraints/swing_span", 50.0)
	bone.set("joint_constraints/twist_span", 30.0)
	bone.collision_layer = LAYER
	bone.collision_mask = 1  # world
	bone.friction = 0.8
	bone.linear_damp = 0.1
	bone.angular_damp = 1.0
	bone.add_child(shape)
	return bone
