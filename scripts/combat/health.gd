class_name Health
extends Node
## HP を管理する。0 になったら died を一度だけ出す。

signal damaged(amount: int)
signal died

@export var max_hp := 100

var hp: int


func _ready() -> void:
	hp = max_hp


func is_dead() -> bool:
	return hp <= 0


## このダメージを受けたら倒れるか（フィニッシャーをダメージ適用前に判定するため）
func would_kill(amount: int) -> bool:
	return not is_dead() and amount >= hp


func take_damage(amount: int) -> void:
	if is_dead():
		return
	hp = maxi(hp - amount, 0)
	damaged.emit(amount)
	if is_dead():
		died.emit()
