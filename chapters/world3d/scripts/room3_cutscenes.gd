extends Node3D

@onready var PLAYER: CharacterBody3D = Glb.find_player(self)
@onready var UI: CanvasLayer = PLAYER.UI
@onready var YHP: Control = UI.get_node("YHP")
const yhp_values: Array[int] = [86, 122, 168, 215, 247, 287, 320, 355, 404, 443, 481, 494, 530, 565, 606]

func _on_area_12_body_entered(body: Node3D) -> void :
	if body.name == "player":
		if PLAYER.BUDGET > 1:
			PLAYER.CAN_MOVE = false
			PLAYER.CAN_SWITCH = false
			kitty_jump()
			create_tween().tween_property($kitty, "rotation_degrees:y", 25.1, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			UI.display_text_fast("[color='#ff8b7c']刺猬：[/color]！！！")
			await get_tree().create_timer(1, false).timeout
			UI.display_text("[color='#ff8b7c']刺猬：[/color]你是怎么跑出来的？")
			await get_tree().create_timer(2.75, false).timeout
			UI.display_text("[color='#ff8b7c']刺猬：[/color]可恶……你毁了我的邪恶计划！")
			await get_tree().create_timer(2.75, false).timeout
			UI.display_text("[color='#ff8b7c']刺猬：[/color]别得意！这片空间还在我的掌控之中！")
			kitty_jump()
			await get_tree().create_timer(2, false).timeout
			UI.display_text("[color='#ff8b7c']刺猬：[/color]我会亲手封住你的每一条退路！")
			kitty_jump()
			await get_tree().create_timer(2.75, false).timeout
			UI.display_text("[color='#ff8b7c']刺猬：[/color]现在开始倒数的，是……")
			await get_tree().create_timer(2.75, false).timeout
			UI.get_node("red_rect").visible = true
			UI.get_node("t1/t2/t3/tutorial").text = "[color='#ff8b7c']刺猬：[/color]"

			create_tween().tween_property($kitty, "position", Vector3(PLAYER.position.x, -0.767, PLAYER.position.z), 3)
			YHP.visible = true
			for v in yhp_values:
				YHP.size.x = v
				Glb.play_sfx("evil_text.mp3")
				await get_tree().create_timer(0.075, false).timeout

			await get_tree().create_timer(1.3, false).timeout
			get_tree().call_deferred("change_scene_to_file", "res://chapters/world3d/scenes/boss.tscn")

func kitty_jump() -> void :
	create_tween().tween_property($kitty, "offset:y", 580.363636, 0.1).set_ease(Tween.EASE_OUT)
	create_tween().tween_property($kitty, "offset:y", -156, 0.1).set_ease(Tween.EASE_IN).set_delay(0.1)
