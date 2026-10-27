extends Node2D
## Standalone art preview; animation sequencing does not affect level gameplay.

var _generation: int = 0
@onready var snake: Node2D = $StoneScaleSnake
@onready var status: Label = $Status


func _ready() -> void:
	_start_demo()


func _start_demo() -> void:
	_generation += 1
	var generation: int = _generation
	snake.call("reset_pose")
	status.text = "盘绕待机"
	await get_tree().create_timer(1.0).timeout
	if generation != _generation:
		return
	status.text = "展开动画 · 1.2 秒"
	if not snake.call("play_uncoil"):
		status.text = "展开动画未就绪"
		return
	await snake.animation_completed
	if generation != _generation:
		return
	status.text = "展开完成 · 保持青眼"
	await get_tree().create_timer(0.6).timeout
	if generation != _generation:
		return
	status.text = "青眼变红眼 · 0.64 秒"
	if not snake.call("play_eye_to_red"):
		status.text = "红眼动画未就绪"
		return
	await snake.animation_completed
	if generation != _generation:
		return
	status.text = "红眼待机 · 保持末帧"


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and (key.physical_keycode == KEY_R or key.keycode == KEY_R):
		_start_demo()
		get_viewport().set_input_as_handled()
