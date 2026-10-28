extends Control
## The title hands its completed 1D slice to the existing room 014 opening.

const GAME = preload("res://scenes/levels/slime_adventure.tscn")
const LINE_EFFECTS = preload("res://scripts/gameplay/line_effects.gd")
const SLICE_BACKGROUND := Color(0.018, 0.025, 0.043)

var _opening := false
var _line: Node2D
var _transition: Tween

@onready var _artwork: TextureRect = $Artwork
@onready var _title: TextureRect = $Title
@onready var _button: Button = $StartButton
@onready var _backdrop: ColorRect = $Backdrop


func _ready() -> void:
	var window := get_window()
	window.content_scale_size = Vector2i(1280, 720)
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	_line = Node2D.new()
	_line.name = "OpeningSlice"
	_line.set_script(LINE_EFFECTS)
	_line.scale = Vector2.ONE * 4.0
	_line.player_point = Vector2(32, 90)
	_line.line_extent = 0.0
	_line.player_opacity = 0.0
	add_child(_line)
	_button.pressed.connect(_start_game)


func _process(delta: float) -> void:
	if _opening:
		_line.time += delta
		_line.queue_redraw()


func _start_game() -> void:
	if _opening:
		return
	_opening = true
	_button.disabled = true
	_button.release_focus()
	_transition = create_tween()
	_transition.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_transition.tween_property(_artwork, "modulate:a", 0.0, 0.28)
	_transition.parallel().tween_property(_title, "modulate:a", 0.0, 0.28)
	_transition.parallel().tween_property(_button, "modulate:a", 0.0, 0.28)
	_transition.tween_property(_line, "line_extent", 1.0, 0.9)
	_transition.parallel().tween_property(_backdrop, "color", SLICE_BACKGROUND, 0.9)
	_transition.tween_property(_line, "player_opacity", 1.0, 0.28)
	# Match the existing gameplay slice exactly before removing this scene.
	_transition.parallel().tween_property(_line, "player_point:y", 94.0, 0.28)
	_transition.tween_interval(0.1)
	_transition.tween_callback(_enter_game)


func _enter_game() -> void:
	get_tree().change_scene_to_packed(GAME)
