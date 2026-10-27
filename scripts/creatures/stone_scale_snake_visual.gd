extends Node2D
## Visual-only resource: full fixed canvases keep every pose on one origin.

signal animation_completed(animation_name: StringName)

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


func _ready() -> void:
	animated_sprite.animation_finished.connect(_on_animation_finished)
	reset_pose()


func reset_pose() -> void:
	_play_from_start(&"coiled_idle")


func play_uncoil() -> bool:
	return _play_from_start(&"uncoil")


func play_eye_to_red() -> bool:
	return _play_from_start(&"eye_to_red")


func _play_from_start(animation_name: StringName) -> bool:
	if not is_node_ready() or animated_sprite.sprite_frames == null or not animated_sprite.sprite_frames.has_animation(animation_name):
		return false
	animated_sprite.stop()
	animated_sprite.animation = animation_name
	animated_sprite.set_frame_and_progress(0, 0.0)
	animated_sprite.play()
	return true


func _on_animation_finished() -> void:
	var completed: StringName = animated_sprite.animation
	# These stills are pixel-identical to the preceding animation endpoints.
	if completed == &"uncoil":
		_play_from_start(&"straight_idle")
	elif completed == &"eye_to_red":
		_play_from_start(&"red_idle")
	animation_completed.emit(completed)
