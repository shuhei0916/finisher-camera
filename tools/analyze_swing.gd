extends SceneTree
## 攻撃アニメーションの当たる区間を決めるための分析ツール。
## アリーナと同じ配置（プレイヤーの 1.5 m 前にダミー）で、アニメーションを少しずつ進め、
## 剣の刃と両手が、ダミーの体（当たり判定のカプセル）に重なる時刻と、刃にいちばん近い関節を表で出す。
##
## 使い方:
##   [DIST=1.1] godot --headless --script res://tools/analyze_swing.gd -- Sword_Regular_A Punch_Jab ...
## DIST はプレイヤーとダミーの距離 (m)。省略時はアリーナと同じ 1.5
## 列: t 秒 / 刃先の速さ / 刃と体の中心線の距離 / 刃の高さ / 右手・左手と中心線の距離 / いちばん近い切断関節
## 距離の後ろの * は当たり判定が重なっていること（刃は HIT_RADIUS、手は HAND_RADIUS 以内）

const STEP := 1.0 / 120.0
## 当たり判定カプセルの半径 + 刃の箱の半分の厚み
const HIT_RADIUS := 0.41
## 当たり判定カプセルの半径 + 拳の当たり判定の半径
const HAND_RADIUS := 0.47


func _initialize() -> void:
	var names := OS.get_cmdline_user_args()
	var root := Node3D.new()
	get_root().add_child(root)
	var player: Node3D = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	player.position = Vector3(0, 0, float(OS.get_environment("DIST")) if OS.has_environment("DIST") else 1.5)
	var dummy: Node3D = load("res://scenes/dummy/dummy.tscn").instantiate()
	root.add_child(dummy)
	dummy.rotation.y = PI
	await process_frame
	player.set_physics_process(false)
	dummy.set_physics_process(false)

	var model: CharacterModel = player.model
	var skeleton := model.skeleton
	var sword: Node3D = player.get_node("Model/Mannequin/Armature/Skeleton3D/RightHand/Sword")
	var hand_r := skeleton.find_bone("hand_r")
	var hand_l := skeleton.find_bone("hand_l")
	var axis_a := dummy.global_position + Vector3.UP * 0.2
	var axis_b := dummy.global_position + Vector3.UP * 1.7

	for animation_name in names:
		var animation := model.animation_player.get_animation(animation_name)
		if animation == null:
			print("== %s: ありません。あるもの: %s" % [animation_name, " ".join(model.animation_player.get_animation_list())])
			continue
		print("== %s (%.2f 秒)" % [animation_name, animation.length])
		model.animation_player.play(animation_name, 0.0)
		var last_tip = null
		var t := 0.0
		while t <= animation.length + 0.0001:
			model.animation_player.seek(t, true)
			var hand_r_pose := skeleton.global_transform * skeleton.get_bone_global_pose(hand_r)
			var hand_l_pos := skeleton.global_transform * skeleton.get_bone_global_pose(hand_l).origin
			var blade := hand_r_pose * sword.transform
			var base := blade * Vector3(0, 0, -0.15)
			var tip := blade * Vector3(0, 0, -1.1)
			var speed: float = 0.0 if last_tip == null else (tip - last_tip).length() / STEP
			last_tip = tip
			var blade_d := _segment_distance(base, tip, axis_a, axis_b)
			var r_d := hand_r_pose.origin.distance_to(Geometry3D.get_closest_point_to_segment(hand_r_pose.origin, axis_a, axis_b))
			var l_d := hand_l_pos.distance_to(Geometry3D.get_closest_point_to_segment(hand_l_pos, axis_a, axis_b))
			var points := Geometry3D.get_closest_points_between_segments(base, tip, axis_a, axis_b)
			print("%5.2f  v%5.1f  blade %4.2f%s h%4.2f  R %4.2f%s  L %4.2f%s  %s" % [
				t, speed,
				blade_d, "*" if blade_d < HIT_RADIUS else " ", points[0].y,
				r_d, "*" if r_d < HAND_RADIUS else " ",
				l_d, "*" if l_d < HAND_RADIUS else " ",
				dummy.model.nearest_cut(base, tip),
			])
			t += STEP
	quit()


func _segment_distance(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> float:
	var points := Geometry3D.get_closest_points_between_segments(a, b, c, d)
	return points[0].distance_to(points[1])
