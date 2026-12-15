extends RefCounted
## 倒れたダミーへカメラを寄せ、切断した部位を出力する（見た目確認用。kill_dummy.gd のあとに使う）
func run(scene: Node) -> void:
	var cam := Camera3D.new()
	scene.add_child(cam)
	var dummy: Dummy = scene.get_node("Dummy")
	var target := dummy.focus_position()
	cam.global_position = target + Vector3(1.2, 0.9, 0.6)
	cam.look_at(target)
	cam.make_current()
	print("severed: ", dummy.model.severed_bone())
