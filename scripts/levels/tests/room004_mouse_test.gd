@tool
extends "res://scripts/levels/main/main_levels.gd"
## Room 004 only: painted mouse waves with an exact motion/frame freeze.

const MOUSE_CONTROL = preload("res://scripts/animals/mouse/room004_mouse.gd")
var mouse
var _test_hint: Label


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	for room_name: String in ["Room013", "Room017", "Room001"]:
		var mechanism := get_node_or_null(room_name)
		if mechanism != null:
			mechanism.free()
	_window.content_scale_size = Vector2i(640, 360)
	_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
	_update_view()
	mouse = MOUSE_CONTROL.new()
	mouse.name = "Room004Mouse"
	add_child(mouse)
	_create_mouse_hud()
	mouse.status_changed.connect(_update_mouse_hud)
	if not mouse.setup(self):
		_test_hint.text = mouse.setup_error
		return
	_update_mouse_hud()


func _update_view() -> void:
	super._update_view()
	if not Engine.is_editor_hint() and is_instance_valid(_camera):
		_camera.zoom = Vector2(2, 2)


func _create_mouse_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "MouseTestHUD"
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


func _update_mouse_hud() -> void:
	if not is_instance_valid(_test_hint) or mouse == null:
		return
	var title := "004 · Mouse     %d只 · %d组" % [mouse.mouse_count, mouse.groups.size()]
	var instruction := "规律起伏与翻转  ·  Q 暂停 / 继续  ·  R 重置"
	if mouse.frozen:
		instruction = "位置与翻转已暂停  ·  Q 接着运动  ·  R 重置"
	_test_hint.text = title + "\n" + instruction


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or mouse == null:
		return
	var key := event as InputEventKey
	if key != null and mouse.handle_key(key):
		get_viewport().set_input_as_handled()


func _unhandled_input(_event: InputEvent) -> void:
	pass
