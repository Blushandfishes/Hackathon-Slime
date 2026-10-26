@tool
extends Node2D
## Scene-local Animal Well scale. The project's other scenes keep their viewport.

const VIEW_SIZE := Vector2i(320, 180)
const ROOM_SIZE := Vector2i(320, 176)
const TILE_SIZE := 8

@export var map_rooms: Vector2i = Vector2i(16, 16):
	set(value):
		map_rooms = Vector2i(maxi(value.x, 1), maxi(value.y, 1))
		preview_room = preview_room

@export var preview_room: Vector2i = Vector2i.ZERO:
	set(value):
		preview_room = Vector2i(clampi(value.x, 0, maxi(map_rooms.x - 1, 0)), clampi(value.y, 0, maxi(map_rooms.y - 1, 0)))
		if is_node_ready():
			_update_view()
@export var show_guides_in_game: bool = true:
	set(value):
		show_guides_in_game = value
		if is_node_ready():
			_update_guides()
@export var wrap_preview_navigation: bool = true
@export var show_preview_hud: bool = true

var overview: bool = false
var _camera: Camera2D
var _guides: Node2D
var _hud: Label
var _window: Window
var _previous_window_settings: Dictionary = {}


func _ready() -> void:
	_camera = get_node_or_null("Camera2D") as Camera2D
	_guides = get_node_or_null("90_LayoutGuides_房间标尺") as Node2D
	if not Engine.is_editor_hint():
		_window = get_window()
		for key: String in ["content_scale_size", "content_scale_mode", "content_scale_aspect", "content_scale_stretch"]:
			_previous_window_settings[key] = _window.get(key)
		_window.content_scale_size = VIEW_SIZE
		_window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER
		_create_hud()
	_update_view()


func _exit_tree() -> void:
	if not Engine.is_editor_hint() and is_instance_valid(_window):
		for key: String in _previous_window_settings:
			_window.set(key, _previous_window_settings[key])


func _update_view() -> void:
	if not is_instance_valid(_camera):
		return
	var room_center := Vector2(preview_room * ROOM_SIZE) + Vector2(ROOM_SIZE) * 0.5
	if Engine.is_editor_hint():
		# The editor still uses the project's 640x360 viewport; zoom 2 shows 320x180.
		var editor_size := Vector2(
			ProjectSettings.get_setting("display/window/size/viewport_width", 640),
			ProjectSettings.get_setting("display/window/size/viewport_height", 360)
		)
		_camera.zoom = editor_size / Vector2(VIEW_SIZE)
		_camera.position = room_center
	elif overview:
		var extent := Vector2(ROOM_SIZE * map_rooms)
		_camera.position = extent * 0.5
		var factor := minf(float(VIEW_SIZE.x) / extent.x, float(VIEW_SIZE.y) / extent.y)
		_camera.zoom = Vector2.ONE * factor
	else:
		_camera.position = room_center
		_camera.zoom = Vector2.ONE
	_update_guides()
	_update_hud()


func _update_guides() -> void:
	if is_instance_valid(_guides):
		_guides.set("map_rooms", map_rooms)
		_guides.set("active_room", preview_room)
		_guides.set("show_in_game", show_guides_in_game)
		_guides.queue_redraw()


func _update_hud() -> void:
	if not is_instance_valid(_hud):
		return
	_hud.visible = show_preview_hud
	var room_number: int = preview_room.y * map_rooms.x + preview_room.x + 1
	_hud.text = "Room %03d [%d,%d] / %d rooms | %s | Arrows M G H Home" % [room_number, preview_room.x, preview_room.y, map_rooms.x * map_rooms.y, "MAP" if overview else "ROOM"]


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var key_event := event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
	var direction := Vector2i.ZERO
	match key:
		KEY_LEFT: direction = Vector2i.LEFT
		KEY_RIGHT: direction = Vector2i.RIGHT
		KEY_UP: direction = Vector2i.UP
		KEY_DOWN: direction = Vector2i.DOWN
		KEY_M:
			overview = not overview
			_update_view()
		KEY_G:
			show_guides_in_game = not show_guides_in_game
		KEY_H:
			show_preview_hud = not show_preview_hud
			_update_hud()
		KEY_HOME:
			overview = false
			preview_room = Vector2i.ZERO
		_:
			return
	if direction != Vector2i.ZERO:
		var target := preview_room + direction
		if wrap_preview_navigation:
			target = Vector2i(posmod(target.x, map_rooms.x), posmod(target.y, map_rooms.y))
		overview = false
		preview_room = target
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or not overview:
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var point := get_global_transform_with_canvas().affine_inverse() * click.position
		var extent := Vector2(ROOM_SIZE * map_rooms)
		if Rect2(Vector2.ZERO, extent).has_point(point):
			overview = false
			preview_room = Vector2i(floori(point.x / ROOM_SIZE.x), floori(point.y / ROOM_SIZE.y))
			get_viewport().set_input_as_handled()


func _create_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "LayoutPreviewHUD"
	canvas.layer = 100
	add_child(canvas)
	_hud = Label.new()
	_hud.name = "Controls"
	_hud.position = Vector2(3, 160)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_theme_font_size_override("font_size", 8)
	_hud.add_theme_color_override("font_color", Color("d5dfed"))
	_hud.add_theme_color_override("font_shadow_color", Color("070c15"))
	_hud.add_theme_constant_override("shadow_offset_x", 1)
	_hud.add_theme_constant_override("shadow_offset_y", 1)
	canvas.add_child(_hud)
