class_name Weapon
extends Resource
## 武器 1 つぶんの設定。手に持つ見た目と当たり判定、構え、連撃、フィニッシュ技をまとめる。

@export var display_name := ""
## 待機中の構えのアニメーション
@export var idle_animation: StringName = &"Idle"
## 右手・左手に持たせるシーン（中に Hitbox を 1 つ含める）。null ならその手には何も持たない
@export var right_item: PackedScene
@export var left_item: PackedScene
## 攻撃ボタンで順に出す連撃
@export var moves: Array[AttackMove] = []
## 次の一撃で相手を倒せるときに、連撃の代わりに出す技（この中から 1 つ選ぶ）
@export var finishers: Array[AttackMove] = []
