extends Node3D

@onready var PLAYER: CharacterBody3D = Glb.find_player(self)
@onready var UI: CanvasLayer = PLAYER.UI

func _on_area_6_body_entered(_body: Node3D) -> void :
	$area_6.queue_free()
	UI.display_text("[color='#86c9e8']鲍勃：[/color]那只坏刺猬！它也骗了我！")
	await get_tree().create_timer(2.75, false).timeout
	UI.display_text("[color='#86c9e8']鲍勃：[/color]不过说实话，这里倒也挺安静。")
	await get_tree().create_timer(2.75, false).timeout
	UI.display_text("[color='#86c9e8']鲍勃：[/color]我就坐这儿，待到无聊了再说。")
	await get_tree().create_timer(2.75, false).timeout
	UI.display_text("")

var passed: bool = false

func _on_area_7_body_entered(_body: Node3D) -> void :
	if PLAYER.BUDGET > 1:
		$area_7.queue_free()
		UI.display_text("[color='#ffc17d']小熊守卫：[/color]站住！我是平面守卫！")
		await get_tree().create_timer(3.75, false).timeout
		if passed: return
		UI.display_text("[color='#ffc17d']小熊守卫：[/color]三维的家伙，谁也别想过去！")
		await get_tree().create_timer(3, false).timeout
		UI.display_text("")

func _on_area_8_body_entered(_body: Node3D) -> void :
	if PLAYER.BUDGET > 1:
		$area_8.queue_free()
		passed = true
		UI.display_text("[color='#ffc17d']小熊守卫：[/color]不！等等！")
		await get_tree().create_timer(2.5, false).timeout
		UI.display_text("[color='#ffc17d']小熊守卫：[/color]你会后悔的！")
		await get_tree().create_timer(2.5, false).timeout
		UI.display_text("")

func _on_area_9_body_entered(_body: Node3D) -> void :
	$bad17.position.y = -1.55
	$guard2.position.y = 0
	$area_10.position.y = 0

func _on_area_10_body_entered(_body: Node3D) -> void :
	$area_10.queue_free()
	UI.display_text("[color='#ffc17d']猫头鹰守卫：[/color]嗨，我是四十五度守卫。")

func _on_area_11_body_entered(_body: Node3D) -> void :
	$area_11.queue_free()
	$"2d_snap_area9".position.z = -69
	UI.display_text("[color='#ffc17d']猫头鹰守卫：[/color]行吧，再见……也可能不见。")
	await get_tree().create_timer(3.5, false).timeout
	UI.display_text("")

func _on_area_12_body_entered(_body: Node3D) -> void :
	PLAYER.CAN_MOVE = false
	PLAYER.CAN_SWITCH = false
	create_tween().tween_property(UI.get_node("black_rect"), "modulate:a", 1, 0.5)
	await get_tree().create_timer(0.75, false).timeout
	get_tree().call_deferred("change_scene_to_file", "res://chapters/world3d/scenes/room_3.tscn")
