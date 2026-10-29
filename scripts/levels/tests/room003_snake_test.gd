@tool
extends "res://scripts/levels/main/main_levels.gd"
## Separate test of room 003; all edits and pickups exist only in this instance.

const SNAKE_CONTROL = preload("res://scripts/animals/Snake/room003_snake.gd")
var snake
var _test_hint: Label


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	# These unrelated inherited rooms schedule setup after ready. Remove them
	# before those callbacks can replace their lever/platform/plug map cells.
	for room_name: String in ["Room013", "Room017", "Room001"]:
		var mechanism := get_node_or_null(room_name)
		if mechanism != null:
			mechanism.free()
	_window.content_scale_size = Vector2i(640, 360)
	_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	_update_view()
	snake = SNAKE_CONTROL.new()
	snake.name = "Room003Snake"
	add_child(snake)
	_create_snake_hud()
	snake.status_changed.connect(_update_snake_hud)
	if not snake.setup(self):
		_test_hint.text = snake.setup_error
		return
	_update_snake_hud()


func _update_view() -> void:
	super._update_view()
	if not Engine.is_editor_hint() and is_instance_valid(_camera):
		_camera.zoom = Vector2(2, 2)


func _create_snake_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "SnakeTestHUD"
	canvas.layer = 120
	add_child(canvas)
	var panel := ColorRect.new()
	panel.color = Color(0.025, 0.035, 0.05, 0.88)
	panel.position = Vector2(8, 8)
	panel.size = Vector2(624, 43)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(panel)
	_test_hint = Label.new()
	_test_hint.name = "Instructions"
	_test_hint.position = Vector2(16, 10)
	_test_hint.size = Vector2(608, 40)
	_test_hint.add_theme_font_size_override("font_size", 14)
	_test_hint.add_theme_color_override("font_color", Color("e0eee8"))
	_test_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_test_hint)


func _update_snake_hud() -> void:
	if not is_instance_valid(_test_hint) or snake == null:
		return
	var title := "003 · Snake     金币 %d / %d     长度 %d" % [snake.coins_eaten, snake.total_coins, snake.segments.size()]
	var instruction := "Q 青眼变红眼，开始测试  ·  R 重置"
	match snake.phase:
		SNAKE_CONTROL.Phase.WAKING:
			instruction = "眼睛正在变红…  ·  R 重置"
		SNAKE_CONTROL.Phase.ACTIVE:
			instruction = "WASD 转向，持续移动并吃金币  ·  R 重置"
			if not snake.blocked_reason.is_empty():
				instruction = "前方被挡住了，换个方向继续  ·  R 重置"
		SNAKE_CONTROL.Phase.LOOPING:
			instruction = "金币已吃完，正在沿记录路线循环  ·  R 重置"
			if not snake.loop_error.is_empty():
				instruction = "路线无法接成闭环  ·  R 重置后再试"
	_test_hint.text = title + "\n" + instruction


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or snake == null:
		return
	var key := event as InputEventKey
	if key != null and snake.handle_key(key):
		get_viewport().set_input_as_handled()


func _unhandled_input(_event: InputEvent) -> void:
	pass
