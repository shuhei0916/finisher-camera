class_name Arena
extends Node3D
## デモ用アリーナ。武器の持ち替えとフィニッシャーを何度も試せるよう、ダミーを出し直せる。

const DUMMY_SCENE := preload("res://scenes/dummy/dummy.tscn")
const HELP := "Space: 攻撃　1〜4: 武器を持ち替える（%s）　R: ダミーを出し直す\n武器: %s"

@onready var player: Player = $Player
@onready var director: FinisherDirector = $FinisherDirector
@onready var help: Label = $Hud/Help

var _dummy_start: Transform3D
var _player_start: Transform3D


func _ready() -> void:
	_dummy_start = $Dummy.global_transform
	_player_start = player.global_transform
	player.weapon_changed.connect(_update_help.unbind(1))
	_update_help()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("reset"):
		reset_dummy()


## ダミーを最初の場所に立たせ直し、プレイヤーも最初の場所に戻す。切れ端と血も片付ける。
## フィニッシャーの演出中は出し直さない
func reset_dummy() -> bool:
	if director.is_running():
		return false
	for child in get_children():
		if child is Dummy or child is BloodBurst or String(child.name).begins_with("SeveredPiece"):
			remove_child(child)
			child.queue_free()
	var dummy := DUMMY_SCENE.instantiate()
	dummy.name = "Dummy"
	add_child(dummy)
	dummy.global_transform = _dummy_start
	player.global_transform = _player_start
	player.velocity = Vector3.ZERO
	return true


func _update_help() -> void:
	var names := ", ".join(player.weapons.map(func(w: Weapon): return w.display_name))
	help.text = HELP % [names, player.weapon.display_name if player.weapon else "なし"]
