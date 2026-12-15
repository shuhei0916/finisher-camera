extends RefCounted
## ダミーの HP を 1 にしてから、プレイヤーに攻撃させる（とどめの一撃の見た目確認用）。
## 環境変数（どれも省略可）:
##   SHOT      演出カメラのアングル名（FinisherCamera.SHOTS）
##   WEAPON    持たせる武器の番号（Player.weapons の順、0 から）
##   FINISHER  出させるフィニッシュ技の番号（Weapon.finishers の順、0 から）


func run(scene: Node) -> void:
	if OS.has_environment("SHOT"):
		var director: FinisherDirector = scene.get_node("FinisherDirector")
		director.shot_order = [StringName(OS.get_environment("SHOT"))] as Array[StringName]
	var player: Player = scene.get_node("Player")
	if OS.has_environment("WEAPON"):
		player.equip(int(OS.get_environment("WEAPON")))
	if OS.has_environment("FINISHER"):
		player.forced_finisher = int(OS.get_environment("FINISHER"))
	var dummy: Dummy = scene.get_node("Dummy")
	dummy.health.take_damage(dummy.health.hp - 1)
	player.attack()
