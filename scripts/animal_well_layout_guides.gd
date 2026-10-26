@tool
extends Node2D
## Editor-only room rulers for the Animal Well scale whitebox.
## Room coordinates start at this node's local origin. No collision is generated.

const REFERENCE_VIEWPORT: Vector2i = Vector2i(320, 180)
const MIN_TILE_SCREEN_SIZE: float = 4.0
const ROOM_GRID_COLOR: Color = Color(0.48, 0.66, 0.78, 0.45)
const TILE_GRID_COLOR: Color = Color(0.65, 0.78, 0.88, 0.15)
const MAP_BORDER_COLOR: Color = Color(0.43, 0.80, 0.92, 0.95)
const ACTIVE_ROOM_COLOR: Color = Color(1.0, 0.76, 0.31, 1.0)
const VIEWPORT_COLOR: Color = Color(0.49, 0.86, 1.0, 0.90)

@export var room_size: Vector2i = Vector2i(320, 176):
	set(value):
		room_size = Vector2i(maxi(value.x, 1), maxi(value.y, 1))
		_invalidate()

@export var map_rooms: Vector2i = Vector2i(16, 16):
	set(value):
		map_rooms = Vector2i(maxi(value.x, 1), maxi(value.y, 1))
		active_room = active_room
		_invalidate()

@export_range(1, 64, 1, "or_greater") var tile_size: int = 8:
	set(value):
		tile_size = maxi(value, 1)
		_invalidate()

@export var active_room: Vector2i = Vector2i.ZERO:
	set(value):
		active_room = Vector2i(
			clampi(value.x, 0, maxi(map_rooms.x - 1, 0)),
			clampi(value.y, 0, maxi(map_rooms.y - 1, 0))
		)
		_invalidate()

@export var show_room_grid: bool = true:
	set(value):
		show_room_grid = value
		_invalidate()

@export var show_tile_grid: bool = true:
	set(value):
		show_tile_grid = value
		_invalidate()

@export var show_labels: bool = true:
	set(value):
		show_labels = value
		_invalidate()

@export var show_in_game: bool = false:
	set(value):
		show_in_game = value
		_invalidate()
		if is_inside_tree():
			set_process(Engine.is_editor_hint() or show_in_game)
			queue_redraw()

var _dirty: bool = true
var _last_canvas_transform: Transform2D = Transform2D.IDENTITY
var _last_viewport_rect: Rect2 = Rect2()


func _ready() -> void:
	active_room = active_room
	set_process(Engine.is_editor_hint() or show_in_game)
	queue_redraw()


func _invalidate() -> void:
	_dirty = true
	if is_inside_tree():
		queue_redraw()


func _process(_delta: float) -> void:
	# Watch editor pan/zoom and viewport resize; unchanged guides reuse draw commands.
	var canvas_transform: Transform2D = get_drawing_transform()
	var viewport_rect: Rect2 = get_viewport_rect()
	if _dirty or canvas_transform != _last_canvas_transform or viewport_rect != _last_viewport_rect:
		_last_canvas_transform = canvas_transform
		_last_viewport_rect = viewport_rect
		_dirty = false
		queue_redraw()


func get_drawing_transform() -> Transform2D:
	# Editor pan/zoom lives outside the canvas-item transform.
	return get_viewport().global_canvas_transform * get_global_transform_with_canvas()


func get_map_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(room_size) * Vector2(map_rooms))


func get_active_room_rect() -> Rect2:
	return Rect2(Vector2(active_room) * Vector2(room_size), Vector2(room_size))


func get_reference_viewport_rect() -> Rect2:
	var room: Rect2 = get_active_room_rect()
	return Rect2(room.position + (room.size - Vector2(REFERENCE_VIEWPORT)) * 0.5, Vector2(REFERENCE_VIEWPORT))


func get_room_label(room: Vector2i, include_coordinates: bool = true) -> String:
	var number: int = room.y * map_rooms.x + room.x + 1
	var text: String = "%03d" % number
	if include_coordinates:
		text += " [%d,%d]" % [room.x, room.y]
	return text


func _draw() -> void:
	if not Engine.is_editor_hint() and not show_in_game:
		return
	var canvas_transform: Transform2D = get_drawing_transform()
	var screen_scale: float = minf(canvas_transform.x.length(), canvas_transform.y.length())
	if screen_scale < 0.0001:
		return
	var visible_rect: Rect2 = _visible_local_rect(canvas_transform)
	var map_rect: Rect2 = get_map_rect()
	var active_rect: Rect2 = get_active_room_rect()
	var line_width: float = 1.0 / screen_scale
	if show_room_grid:
		_draw_room_grid(map_rect, visible_rect, line_width)
	if show_tile_grid and float(tile_size) * screen_scale >= MIN_TILE_SCREEN_SIZE:
		_draw_active_tile_grid(active_rect, visible_rect, line_width)
	# The full map boundary stays visible even when its interior grid is disabled.
	draw_rect(map_rect, MAP_BORDER_COLOR, false, 2.0 * line_width)
	_draw_viewport_reference(active_rect, line_width)
	draw_rect(active_rect, Color(1.0, 0.76, 0.31, 0.025), true)
	draw_rect(active_rect, ACTIVE_ROOM_COLOR, false, 2.5 * line_width)
	if show_labels:
		_draw_room_labels(visible_rect, screen_scale)


func _visible_local_rect(canvas_transform: Transform2D) -> Rect2:
	var inverse: Transform2D = canvas_transform.affine_inverse()
	var viewport_rect: Rect2 = get_viewport_rect()
	var corners: Array[Vector2] = [
		inverse * viewport_rect.position,
		inverse * Vector2(viewport_rect.end.x, viewport_rect.position.y),
		inverse * viewport_rect.end,
		inverse * Vector2(viewport_rect.position.x, viewport_rect.end.y)
	]
	var local_rect: Rect2 = Rect2(corners[0], Vector2.ZERO)
	for corner: Vector2 in corners:
		local_rect = local_rect.expand(corner)
	return local_rect


func _draw_room_grid(map_rect: Rect2, visible_rect: Rect2, width: float) -> void:
	var first_column: int = clampi(floori(visible_rect.position.x / float(room_size.x)), 0, map_rooms.x)
	var last_column: int = clampi(ceili(visible_rect.end.x / float(room_size.x)), 0, map_rooms.x)
	var first_row: int = clampi(floori(visible_rect.position.y / float(room_size.y)), 0, map_rooms.y)
	var last_row: int = clampi(ceili(visible_rect.end.y / float(room_size.y)), 0, map_rooms.y)
	for column: int in range(first_column, last_column + 1):
		var x: float = float(column * room_size.x)
		draw_line(Vector2(x, 0.0), Vector2(x, map_rect.end.y), ROOM_GRID_COLOR, width)
	for row: int in range(first_row, last_row + 1):
		var y: float = float(row * room_size.y)
		draw_line(Vector2(0.0, y), Vector2(map_rect.end.x, y), ROOM_GRID_COLOR, width)


func _draw_active_tile_grid(room: Rect2, visible_rect: Rect2, width: float) -> void:
	if not room.intersects(visible_rect):
		return
	var clipped: Rect2 = room.intersection(visible_rect)
	var step_size: float = float(tile_size)
	var first_column: int = maxi(1, ceili((clipped.position.x - room.position.x) / step_size))
	var last_column: int = mini(ceili(room.size.x / step_size) - 1, floori((clipped.end.x - room.position.x) / step_size))
	var first_row: int = maxi(1, ceili((clipped.position.y - room.position.y) / step_size))
	var last_row: int = mini(ceili(room.size.y / step_size) - 1, floori((clipped.end.y - room.position.y) / step_size))
	for column: int in range(first_column, last_column + 1):
		var x: float = room.position.x + float(column) * step_size
		draw_line(Vector2(x, room.position.y), Vector2(x, room.end.y), TILE_GRID_COLOR, width)
	for row: int in range(first_row, last_row + 1):
		var y: float = room.position.y + float(row) * step_size
		draw_line(Vector2(room.position.x, y), Vector2(room.end.x, y), TILE_GRID_COLOR, width)


func _draw_viewport_reference(room: Rect2, width: float) -> void:
	var reference: Rect2 = get_reference_viewport_rect()
	# With the defaults these two translucent strips are exactly 2 px high.
	if reference.position.y < room.position.y:
		draw_rect(Rect2(reference.position, Vector2(reference.size.x, room.position.y - reference.position.y)), Color(0.49, 0.86, 1.0, 0.13), true)
	if reference.end.y > room.end.y:
		draw_rect(Rect2(Vector2(reference.position.x, room.end.y), Vector2(reference.size.x, reference.end.y - room.end.y)), Color(0.49, 0.86, 1.0, 0.13), true)
	draw_rect(reference, VIEWPORT_COLOR, false, 1.25 * width)


func _draw_room_labels(visible_rect: Rect2, screen_scale: float) -> void:
	# Keep room numbers legible at map overview scales, then hide before they overlap.
	if float(room_size.x) * screen_scale < 18.0 or float(room_size.y) * screen_scale < 9.0:
		return
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var small_overview: bool = float(room_size.x) * screen_scale < 60.0
	var font_size: int = clampi(roundi((7.0 if small_overview else 10.0) / screen_scale), 1, 512)
	var padding: float = (1.0 if small_overview else 5.0) / screen_scale
	var first_column: int = clampi(floori(visible_rect.position.x / float(room_size.x)), 0, map_rooms.x - 1)
	var last_column: int = clampi(floori(visible_rect.end.x / float(room_size.x)), 0, map_rooms.x - 1)
	var first_row: int = clampi(floori(visible_rect.position.y / float(room_size.y)), 0, map_rooms.y - 1)
	var last_row: int = clampi(floori(visible_rect.end.y / float(room_size.y)), 0, map_rooms.y - 1)
	for row: int in range(first_row, last_row + 1):
		for column: int in range(first_column, last_column + 1):
			var room: Vector2i = Vector2i(column, row)
			var origin: Vector2 = Vector2(room) * Vector2(room_size)
			var color: Color = ACTIVE_ROOM_COLOR if room == active_room else Color(0.70, 0.80, 0.87, 0.85)
			var text: String = get_room_label(room, room == active_room and float(room_size.x) * screen_scale >= 110.0)
			draw_string(font, origin + Vector2(padding, padding + font.get_ascent(font_size)), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
