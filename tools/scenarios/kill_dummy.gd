extends RefCounted
## ダミーの HP を 1 にしてから、プレイヤーに攻撃させる（とどめの一撃の見た目確認用）。


func run(scene: Node) -> void:
	var dummy: Dummy = scene.get_node("Dummy")
	dummy.health.take_damage(dummy.health.hp - 1)
	scene.get_node("Player").attack()
