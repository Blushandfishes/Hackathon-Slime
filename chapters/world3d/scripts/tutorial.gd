extends Node3D

@onready var PLAYER: CharacterBody3D = Glb.find_player(self)
@onready var UI: CanvasLayer = PLAYER.UI
var waiting_for_z: bool = false
var wfz: int = 1

func _ready() -> void :
	UI.get_node("t1/t2/t3/icon_left").position.y = -61
	UI.get_node("t1/t2/t3/icon_right").position.y = -61
	UI.get_node("t1/t2/t3/icon_icon").position.y = -61
	UI.get_node("icon_bg").position.y = -115
	UI.display_text("你来到三维空间！用 WASD 或方向键移动。")
	PLAYER.CAN_SWITCH_DOWN = false
	PLAYER.CAN_SWITCH_UP = false
	Glb.play_bgm("Fear The Fang.mp3")

func _on_area_1_body_entered(_body: Node3D) -> void :
	$area_1.queue_free()
	UI.display_text("踩上地面的按钮试试。")

func _on_area_2_body_entered(_body: Node3D) -> void :
	$area_2.queue_free()
	UI.display_text("门开了！现在试着爬上梯子。")

func _on_area_3_body_entered(_body: Node3D) -> void :
	$area_3.queue_free()
	await get_tree().create_timer(2, false).timeout
	UI.display_text("哎呀……这个视角下，好像爬不上去。")
	await get_tree().create_timer(2.5, false).timeout
	UI.display_text("要不要试着降低一个维度？")
	await get_tree().create_timer(2.5, false).timeout
	UI.display_text_fast("按下 [Z]！")
	PLAYER.CAN_SWITCH_DOWN = true
	waiting_for_z = true

func _input(event: InputEvent) -> void :
	if waiting_for_z:
		if event.is_action_pressed("budget-down"):
			if wfz == 1:
				UI.display_text_fast("看，视角变了！")
				await get_tree().create_timer(0.2, false).timeout
				PLAYER.CAN_SWITCH_DOWN = false
			elif wfz == 2:
				UI.display_text_fast("路通了！")
				await get_tree().create_timer(0.2, false).timeout
				PLAYER.CAN_SWITCH_DOWN = false
			waiting_for_z = false

func _on_area_4_body_entered(_body: Node3D) -> void :
	$area_4.queue_free()
	await get_tree().create_timer(0.3, false).timeout
	UI.display_text("糟了……这里好像又走不通了。")
	await get_tree().create_timer(3, false).timeout
	UI.display_text("再变平一点吧！再按一次 [Z]！")
	PLAYER.CAN_SWITCH_DOWN = true
	waiting_for_z = true
	wfz = 2

func _on_area_5_body_entered(_body: Node3D) -> void :
	$area_5.queue_free()
	UI.display_text("按 [X] 可以升高一个维度。")
	PLAYER.CAN_SWITCH_UP = true
	await get_tree().create_timer(3, false).timeout
	PLAYER.CAN_SWITCH_DOWN = true
	UI.display_text("试着切换维度，找到前进的路吧！")
	create_tween().tween_property(UI.get_node("t1/t2/t3/icon_left"), "position:y", 39, 3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	create_tween().tween_property(UI.get_node("t1/t2/t3/icon_icon"), "position:y", 39, 3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK).set_delay(0.2)
	create_tween().tween_property(UI.get_node("t1/t2/t3/icon_right"), "position:y", 39, 3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK).set_delay(0.4)
	create_tween().tween_property(UI.get_node("icon_bg"), "position:y", -15, 3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE).set_delay(0.1)
	await get_tree().create_timer(3, false).timeout
	UI.display_text("")

func _on_area_6_body_entered(_body: Node3D) -> void :
	$area_6.queue_free()
	UI.display_text_fast("可怜的小刺猬……")
	await get_tree().create_timer(3, false).timeout
	UI.display_text("")
