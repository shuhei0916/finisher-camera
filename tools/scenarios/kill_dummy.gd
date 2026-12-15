extends RefCounted
## ダミーの HP を 1 にしてから、プレイヤーに攻撃させる（とどめの一撃の見た目確認用）。
## 環境変数 SHOT にアングル名（FinisherCamera.SHOTS）を入れると、そのアングルを使う。


func run(scene: Node) -> void:
	if OS.has_environment("SHOT"):
		var director: FinisherDirector = scene.get_node("FinisherDirector")
		director.shot_order = [StringName(OS.get_environment("SHOT"))] as Array[StringName]
	var dummy: Dummy = scene.get_node("Dummy")
	dummy.health.take_damage(dummy.health.hp - 1)
	scene.get_node("Player").attack()
