class_name CharacterModel
extends Node3D
## Quaternius Universal Animation Library のマネキン。
## UAL1 と UAL2 のアニメーションを 1 つのライブラリにまとめ、名前だけで再生できるようにする。

## 追加でアニメーションを取り込む glb（同じスケルトン構成であること）
@export var extra_animation_sources: Array[PackedScene] = []
## ループ再生にするアニメーション
@export var looping_animations: Array[StringName] = [&"Idle", &"Sword_Idle", &"Idle_Shield"]
## 体（マテリアル 0 番）の色
@export var tint := Color.WHITE:
	set(value):
		tint = value
		if is_node_ready():
			_apply_tint()

## 切断できる関節（そのボーンから先を切り離す）と断面のふたの半径 (m)
const CUTS := {
	&"Head": 0.065,
	&"upperarm_l": 0.06,
	&"upperarm_r": 0.06,
	&"lowerarm_l": 0.045,
	&"lowerarm_r": 0.045,
	&"thigh_l": 0.09,
	&"thigh_r": 0.09,
	&"calf_l": 0.06,
	&"calf_r": 0.06,
}
## 刃がこれより遠い関節は切らない (m)
const CUT_REACH := 0.45
const CAP_COLOR := Color(0.36, 0.03, 0.04)

const SCENE := preload("res://scenes/character/character_model.tscn")

## まとめたライブラリはインスタンス間で共有する（glb の読み込みが重いため）
static var _shared_library: AnimationLibrary

@onready var animation_player: AnimationPlayer = $Mannequin/AnimationPlayer
@onready var skeleton: Skeleton3D = $Mannequin/Armature/Skeleton3D
@onready var mesh: MeshInstance3D = $Mannequin/Armature/Skeleton3D/Mannequin
@onready var ragdoll: Ragdoll = $Mannequin/Armature/Skeleton3D/Ragdoll

var _severed_bone: StringName = &""
var _severed_model: CharacterModel


func _ready() -> void:
	# ヒット判定（物理）と姿勢がずれないよう、物理フレームで進める
	animation_player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	if _shared_library == null:
		_shared_library = _build_library()
	animation_player.remove_animation_library(&"")
	animation_player.add_animation_library(&"", _shared_library)
	_apply_tint()


func play(animation_name: StringName, blend := 0.15) -> void:
	if not animation_player.has_animation(animation_name):
		push_warning("アニメーションがありません: %s" % animation_name)
		return
	animation_player.play(animation_name, blend)


func current_animation() -> StringName:
	return StringName(animation_player.current_animation)


## 刃（a から b の線分）にいちばん近い、切断できる関節。CUT_REACH より遠ければ空
func nearest_cut(a: Vector3, b: Vector3) -> StringName:
	var best: StringName = &""
	var best_distance := CUT_REACH
	for bone_name: StringName in CUTS:
		var joint := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
		var distance := joint.distance_to(Geometry3D.get_closest_point_to_segment(joint, a, b))
		if distance < best_distance:
			best = bone_name
			best_distance = distance
	return best


func severed_bone() -> StringName:
	return _severed_bone


## 切り離した部位（同じキャラをもう 1 体出し、部位のメッシュだけを見せたもの）
func severed_model() -> CharacterModel:
	return _severed_model


func severed_piece() -> MeshInstance3D:
	return _severed_model.mesh if _severed_model else null


## bone_name の関節から先を切り離し、velocity で飛ばす。ラグドールでなければラグドールにする
func sever(bone_name: StringName, velocity: Vector3) -> void:
	if _severed_bone != &"" or not CUTS.has(bone_name):
		return
	if not ragdoll.has_started():
		ragdoll.start(Vector3.ZERO)
	var bone := skeleton.find_bone(bone_name)
	var split := MeshSplitter.split(mesh.mesh, mesh.skin, skeleton, bone)
	var materials := []
	for surface in mesh.mesh.get_surface_count():
		materials.append(mesh.get_active_material(surface))
	_severed_bone = bone_name

	# 本体: 部位を除いたメッシュにする（物理ボーンはそのまま）
	mesh.mesh = split.body
	_apply_materials(mesh, split.body_sources, materials)

	# 切れ端: 同じキャラを今の姿勢で出し、部位のメッシュだけを見せ、部位の物理ボーンだけを動かす
	_severed_model = SCENE.instantiate()
	_severed_model.name = "SeveredPiece"
	# ragdoll（@onready）はツリーに入るまで使えないので、ノードを直接たどる
	var piece_ragdoll: Ragdoll = _severed_model.get_node("Mannequin/Armature/Skeleton3D/Ragdoll")
	piece_ragdoll.free_bones = [bone_name]
	get_parent().add_child(_severed_model)
	_severed_model.global_transform = global_transform
	_severed_model.mesh.global_transform = mesh.global_transform
	_severed_model.get_node("Mannequin").transform = $Mannequin.transform
	for i in skeleton.get_bone_count():
		_severed_model.skeleton.set_bone_pose(i, skeleton.get_bone_pose(i))
	_severed_model.mesh.mesh = split.piece
	_apply_materials(_severed_model.mesh, split.piece_sources, materials)
	var piece_bones: Array[StringName] = []
	for name: StringName in Ragdoll.bone_names():
		if MeshSplitter._is_in_subtree(skeleton, skeleton.find_bone(name), bone):
			piece_bones.append(name)
	_severed_model.ragdoll.start_bones(piece_bones, velocity)

	_add_caps(bone, CUTS[bone_name])


func _apply_materials(target: MeshInstance3D, sources: PackedInt32Array, materials: Array) -> void:
	for surface in target.mesh.get_surface_count():
		target.set_surface_override_material(surface, materials[sources[surface]])


## 切断面のふたを本体側と切れ端側に付け、両方から血を噴かせる
func _add_caps(bone: int, radius: float) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var bone_rest := skeleton.get_bone_global_rest(bone)
	var parent_rest := skeleton.get_bone_global_rest(parent)
	# 切れ端の伸びる向き（スケルトン空間）
	var children := skeleton.get_bone_children(bone)
	var direction := (
		skeleton.get_bone_global_rest(children[0]).origin - bone_rest.origin
		if not children.is_empty()
		else bone_rest.origin - parent_rest.origin
	).normalized()
	# ふた（円柱の Y 軸を切れ端の向きに合わせる）。スケルトン空間で関節の位置
	var up := Vector3.FORWARD if absf(direction.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis := up.cross(direction).normalized()
	var cap_in_skeleton := Transform3D(Basis(x_axis, direction, x_axis.cross(direction)), bone_rest.origin)

	var body_cap := _create_cap(skeleton, parent, parent_rest.affine_inverse() * cap_in_skeleton, radius)
	body_cap.name = "BodyCap"
	var piece_cap := _create_cap(_severed_model.skeleton, bone, bone_rest.affine_inverse() * cap_in_skeleton, radius)
	piece_cap.name = "PieceCap"

	var world_direction := skeleton.global_basis * direction
	var at := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
	BloodBurst.spawn(get_parent(), at, world_direction + Vector3.UP * 0.5, 2.0)
	BloodBurst.spawn(get_parent(), at, -world_direction + Vector3.UP * 0.5, 1.0)


func _create_cap(on: Skeleton3D, bone: int, offset: Transform3D, radius: float) -> MeshInstance3D:
	var attachment := BoneAttachment3D.new()
	on.add_child(attachment)
	attachment.bone_name = on.get_bone_name(bone)
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = 0.012
	cylinder.radial_segments = 12
	cylinder.rings = 1
	var material := StandardMaterial3D.new()
	material.albedo_color = CAP_COLOR
	material.roughness = 0.35
	cylinder.material = material
	var cap := MeshInstance3D.new()
	cap.mesh = cylinder
	cap.transform = offset
	attachment.add_child(cap)
	return cap


func _build_library() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	_add_animations_from(animation_player, library)
	for source in extra_animation_sources:
		var instance := source.instantiate()
		_add_animations_from(instance.get_node("AnimationPlayer"), library)
		instance.free()
	# glb の名前が _Loop で終わるものは取り込み時にループになるので、looping_animations 以外は 1 回再生にする
	for animation_name in library.get_animation_list():
		var animation := library.get_animation(animation_name)
		var loop := Animation.LOOP_LINEAR if animation_name in looping_animations else Animation.LOOP_NONE
		if animation.loop_mode != loop:
			var changed: Animation = animation.duplicate()
			changed.loop_mode = loop
			library.add_animation(animation_name, changed)
	return library


func _add_animations_from(player: AnimationPlayer, library: AnimationLibrary) -> void:
	for animation_name in player.get_animation_list():
		if not library.has_animation(animation_name):
			library.add_animation(animation_name, player.get_animation(animation_name))


func _apply_tint() -> void:
	var base := mesh.mesh.surface_get_material(0) as StandardMaterial3D
	if base == null:
		return
	var material: StandardMaterial3D = base.duplicate()
	material.albedo_color = tint
	mesh.set_surface_override_material(0, material)
