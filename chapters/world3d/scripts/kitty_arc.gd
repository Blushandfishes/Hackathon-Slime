extends Node3D

@onready var player: CharacterBody3D = Glb.find_player(self)





func _on_catch_area_body_entered(_body: Node3D) -> void :
	if player.BUDGET > 1:
		player.CAN_MOVE = false
		player.CAN_SWITCH = false

		$kitty / AnimationPlayer.pause()
		$bubble.play("evil")
		$kitty.frame = 0

		Glb.play_bgm("Encounter.mp3")
		Glb.play_sfx("kotto_muahaha.mp3")

		var xx: float = player.position.x
		var zz: float = player.position.z

		$cage.position = Vector3(xx, 20, zz)
		create_tween().tween_property($cage, "position:y", 0, 2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)
		create_tween().tween_property($kitty, "position", Vector3(xx, -0.767, zz), 8).set_delay(2)
		create_tween().tween_property($bubble, "position", Vector3(xx, 2, zz), 8).set_delay(2)
		create_tween().tween_property(player.UI.get_node("black_rect"), "modulate:a", 1, 3).set_delay(3)

		await get_tree().create_timer(7, false).timeout
		get_tree().call_deferred("change_scene_to_file", "res://chapters/world3d/scenes/room_2.tscn")

func _on_move_area_body_entered(body: Node3D) -> void :
	if !body.name == "player": return
	$kitty.position = Vector3(32.5, -0.767, -50.27)
	$bubble.position = Vector3(32.34, 2, -50.5)
