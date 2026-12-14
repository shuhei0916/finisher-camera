class_name CharacterModel
extends Node3D
## Quaternius Universal Animation Library のマネキン。
## UAL1 と UAL2 のアニメーションを 1 つのライブラリにまとめ、名前だけで再生できるようにする。

## 追加でアニメーションを取り込む glb（同じスケルトン構成であること）
@export var extra_animation_sources: Array[PackedScene] = []
## ループ再生にするアニメーション
@export var looping_animations: Array[StringName] = [&"Idle", &"Sword_Idle"]
## 体（マテリアル 0 番）の色
@export var tint := Color.WHITE:
	set(value):
		tint = value
		if is_node_ready():
			_apply_tint()

## まとめたライブラリはインスタンス間で共有する（glb の読み込みが重いため）
static var _shared_library: AnimationLibrary

@onready var animation_player: AnimationPlayer = $Mannequin/AnimationPlayer
@onready var skeleton: Skeleton3D = $Mannequin/Armature/Skeleton3D
@onready var mesh: MeshInstance3D = $Mannequin/Armature/Skeleton3D/Mannequin
@onready var ragdoll: Ragdoll = $Mannequin/Armature/Skeleton3D/Ragdoll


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


func _build_library() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	_add_animations_from(animation_player, library)
	for source in extra_animation_sources:
		var instance := source.instantiate()
		_add_animations_from(instance.get_node("AnimationPlayer"), library)
		instance.free()
	for animation_name in looping_animations:
		if library.has_animation(animation_name):
			var looped: Animation = library.get_animation(animation_name).duplicate()
			looped.loop_mode = Animation.LOOP_LINEAR
			library.add_animation(animation_name, looped)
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
