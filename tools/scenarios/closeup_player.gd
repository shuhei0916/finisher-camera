extends RefCounted
## 環境変数 WEAPON の番号の武器を持たせ、プレイヤーの斜め前にカメラを寄せる（持ち方の見た目確認用）
func run(scene: Node) -> void:
	var player: Player = scene.get_node("Player")
	if OS.has_environment("WEAPON"):
		player.equip(int(OS.get_environment("WEAPON")))
	var cam := Camera3D.new()
	scene.add_child(cam)
	var target := player.global_position + Vector3.UP * 1.0
	cam.global_position = target + Vector3(1.6, 0.4, -1.4)
	cam.look_at(target)
	cam.make_current()
