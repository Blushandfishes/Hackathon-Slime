extends Node2D
## Grid snake driven by the exact hand-painted pose and real coins in room 003.

signal status_changed()
signal coin_eaten(cell: Vector2i)

enum Phase { DORMANT, WAKING, ACTIVE, LOOPING }

const ROOM := Rect2i(80, 0, 40, 22)
const GREEN_SOURCE := 6100
const RED_SOURCE := 6101
const PARTS = preload("res://assets/tiles/tilesets/animals/Snake/70_Animals_Snake.tres")
const EYES = preload("res://assets/animals/Snake/stone_snake_head_frames_16.tres")
const RECORDED_LOOP = preload("res://scripts/animals/Snake/snake_recorded_loop.gd")
const DIRECTIONS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN]

@export_range(0.06, 0.5, 0.01) var step_seconds := 0.16
var phase: Phase = Phase.DORMANT
var segments: Array[Vector2i] = []
var direction := Vector2i.RIGHT
var moving := false
var auto_step := true
var coins_eaten := 0
var total_coins := 0
var remaining_coins: Dictionary = {}
var blocked_reason := ""
var setup_error := ""
var tiles: TileMapLayer
var eye_sprite: AnimatedSprite2D
var recorded_path: Array[Vector2i] = []
var loop_path: Array[Vector2i] = []
var loop_index := -1
var loop_laps := 0
var loop_error := ""
var _loop_anchor := -1

var _animals: TileMapLayer
var _solid: TileMapLayer
var _markers: TileMapLayer
var _initial_pose: Dictionary = {}
var _initial_segments: Array[Vector2i] = []
var _initial_coins: Dictionary = {}
var _initial_direction := Vector2i.RIGHT
var _pending: Array[Vector2i] = []
var _elapsed := 0.0
var _part_specs: Dictionary = {}


func setup(world: Node) -> bool:
	_animals = world.get_node("40_animals_动物") as TileMapLayer
	_solid = world.get_node("20_Solid_实体地形") as TileMapLayer
	_markers = world.get_node("70_Interactables_交互标记") as TileMapLayer
	var atlas_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/animals/Snake/tiles_atlas_16.json"))
	for part_name: String in atlas_json["frames"]:
		var spec: Dictionary = atlas_json["frames"][part_name]
		var coord := Vector2i(Vector2(float(spec["x"]), float(spec["y"])) / 16.0)
		_part_specs[coord] = {"name": part_name, "ports": spec["ports"]}
	for cell: Vector2i in _animals.get_used_cells():
		if ROOM.has_point(cell) and _animals.get_cell_source_id(cell) == GREEN_SOURCE:
			_initial_pose[cell] = [_animals.get_cell_atlas_coords(cell), _animals.get_cell_alternative_tile(cell)]
	if not _order_initial_pose():
		push_error(setup_error)
		return false
	for cell: Vector2i in _markers.get_used_cells():
		if ROOM.has_point(cell) and _is_coin(cell):
			_initial_coins[cell] = [_markers.get_cell_source_id(cell), _markers.get_cell_atlas_coords(cell), _markers.get_cell_alternative_tile(cell)]
	_initial_segments = segments.duplicate()
	_initial_direction = direction
	tiles = TileMapLayer.new()
	tiles.name = "SnakeTiles"
	tiles.tile_set = PARTS.duplicate(true) as TileSet
	tiles.transform = _animals.transform
	tiles.z_index = _animals.z_index
	tiles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(tiles)
	# This controller is an identity transform under the world; the layer retains
	# the original 0.5 scale and absolute map cell positions.
	eye_sprite = AnimatedSprite2D.new()
	eye_sprite.name = "EyeTransition"
	eye_sprite.sprite_frames = EYES
	eye_sprite.visible = false
	eye_sprite.animation_finished.connect(_finish_waking)
	tiles.add_child(eye_sprite)
	for cell: Vector2i in _initial_pose:
		_animals.erase_cell(cell)
	reset_test()
	return true


func _order_initial_pose() -> bool:
	var heads: Array[Vector2i] = []
	for cell: Vector2i in _initial_pose:
		var coord: Vector2i = _initial_pose[cell][0]
		if _part_specs.has(coord) and str(_part_specs[coord]["name"]).begins_with("head_"):
			heads.append(cell)
	if heads.size() != 1:
		setup_error = "003房间必须保留一条完整青眼蛇，且只有一个蛇头。"
		return false
	var current := heads[0]
	var seen: Dictionary = {}
	while true:
		segments.append(current)
		seen[current] = true
		var ports: Array[Vector2i] = _ports(current)
		var next: Array[Vector2i] = []
		for port: Vector2i in ports:
			var candidate := current + port
			if _initial_pose.has(candidate) and not seen.has(candidate) and -port in _ports(candidate):
				next.append(candidate)
		if next.is_empty():
			break
		if next.size() != 1:
			setup_error = "003蛇身存在分叉，无法确定头尾顺序。"
			return false
		current = next[0]
	if segments.size() != _initial_pose.size() or segments.size() < 2:
		setup_error = "003蛇身没有从头到尾连续连接。"
		return false
	direction = segments[0] - segments[1]
	return true


func _ports(cell: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var coord: Vector2i = _initial_pose[cell][0]
	var alternative: int = int(_initial_pose[cell][1])
	if not _part_specs.has(coord):
		return result
	var vectors := {"N": Vector2i.UP, "S": Vector2i.DOWN, "E": Vector2i.RIGHT, "W": Vector2i.LEFT}
	for port_name: String in _part_specs[coord]["ports"]:
		var vector: Vector2i = vectors[port_name]
		if alternative & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
			vector = Vector2i(vector.y, vector.x)
		if alternative & TileSetAtlasSource.TRANSFORM_FLIP_H:
			vector.x = -vector.x
		if alternative & TileSetAtlasSource.TRANSFORM_FLIP_V:
			vector.y = -vector.y
		result.append(vector)
	return result


func _is_coin(cell: Vector2i) -> bool:
	var data := _markers.get_cell_tile_data(cell)
	if data == null:
		return false
	for field: String in ["asset_key", "display_name"]:
		if _markers.tile_set.get_custom_data_layer_by_name(field) >= 0:
			var label := str(data.get_custom_data(field)).to_lower()
			if label.contains("coin") or label.contains("金币"):
				return true
	return false


func activate() -> bool:
	if phase != Phase.DORMANT or tiles == null:
		return false
	phase = Phase.WAKING
	moving = false
	_pending.clear()
	_elapsed = 0.0
	var names := ["right", "left", "up", "down"]
	var animation := StringName("head_%s_eye_to_red" % names[DIRECTIONS.find(direction)])
	tiles.erase_cell(segments[0])
	eye_sprite.position = tiles.map_to_local(segments[0])
	eye_sprite.visible = true
	eye_sprite.set_frame_and_progress(0, 0.0)
	eye_sprite.play(animation)
	status_changed.emit()
	return true


func _finish_waking() -> void:
	if phase != Phase.WAKING:
		return
	eye_sprite.visible = false
	tiles.set_cell(segments[0], RED_SOURCE, Vector2i(DIRECTIONS.find(direction), 0), 0)
	phase = Phase.ACTIVE
	status_changed.emit()


func request_direction(value: Vector2i) -> bool:
	if phase != Phase.ACTIVE or value not in DIRECTIONS:
		return false
	var basis: Vector2i = _pending.back() if not _pending.is_empty() else direction
	if value == -basis or _pending.size() >= 2:
		return false
	if value != basis:
		_pending.append(value)
	if not moving:
		_elapsed = 0.0
	moving = true
	blocked_reason = ""
	status_changed.emit()
	return true


func _physics_process(delta: float) -> void:
	if not auto_step or phase not in [Phase.ACTIVE, Phase.LOOPING] or not moving:
		return
	_elapsed += delta
	while _elapsed >= step_seconds and moving and phase in [Phase.ACTIVE, Phase.LOOPING]:
		_elapsed -= step_seconds
		step_once()


func step_once() -> bool:
	if phase == Phase.LOOPING:
		return _step_recorded_loop()
	if phase != Phase.ACTIVE:
		return false
	var next_direction: Vector2i = _pending.pop_front() if not _pending.is_empty() else direction
	var next := segments[0] + next_direction
	var reason := ""
	if not ROOM.has_point(next):
		reason = "boundary"
	else:
		if _is_wall(next):
			reason = "wall"
	var eating := remaining_coins.has(next)
	var occupied := segments.find(next)
	if reason.is_empty() and occupied >= 0 and (occupied != segments.size() - 1 or eating):
		reason = "self"
	if not reason.is_empty():
		moving = false
		_pending.clear()
		_elapsed = 0.0
		blocked_reason = reason
		status_changed.emit()
		return false
	direction = next_direction
	segments.push_front(next)
	if eating:
		_markers.erase_cell(next)
		remaining_coins.erase(next)
		coins_eaten += 1
		coin_eaten.emit(next)
	else:
		segments.pop_back()
	recorded_path.append(next)
	_render_moving_pose()
	if remaining_coins.is_empty() and total_coins > 0:
		_start_recorded_loop()
	status_changed.emit()
	return true


func _is_wall(cell: Vector2i) -> bool:
	var point := tiles.to_global(tiles.map_to_local(cell))
	var solid_cell := _solid.local_to_map(_solid.to_local(point))
	return _solid.get_cell_source_id(solid_cell) != -1


func _start_recorded_loop() -> void:
	_pending.clear()
	_elapsed = 0.0
	phase = Phase.LOOPING
	var result: Dictionary = RECORDED_LOOP.build(recorded_path, segments, ROOM, _is_wall)
	loop_path.assign(result["path"])
	loop_index = int(result["index"])
	_loop_anchor = loop_index
	loop_laps = 0
	loop_error = "; ".join(result["errors"])
	moving = loop_error.is_empty() and not loop_path.is_empty()
	if not moving:
		blocked_reason = "loop"


func _step_recorded_loop() -> bool:
	if loop_path.is_empty() or not loop_error.is_empty():
		return false
	var next_index := (loop_index + 1) % loop_path.size()
	var next := loop_path[next_index]
	var offset := next - segments[0]
	var occupied := segments.find(next)
	if absi(offset.x) + absi(offset.y) != 1 or not ROOM.has_point(next) or _is_wall(next) or (occupied >= 0 and occupied != segments.size() - 1):
		loop_error = "记录路线出现阻挡"
		blocked_reason = "loop"
		moving = false
		status_changed.emit()
		return false
	direction = offset
	segments.push_front(next)
	segments.pop_back()
	loop_index = next_index
	if loop_index == _loop_anchor:
		loop_laps += 1
	_render_moving_pose()
	status_changed.emit()
	return true


func _render_moving_pose() -> void:
	tiles.clear()
	for i: int in range(segments.size()):
		var cell := segments[i]
		if i == 0:
			tiles.set_cell(cell, RED_SOURCE, Vector2i(DIRECTIONS.find(direction), 0), 0)
		elif i == segments.size() - 1:
			var toward_body := segments[i - 1] - cell
			var tails := {Vector2i.RIGHT: Vector2i(4, 0), Vector2i.LEFT: Vector2i(5, 0), Vector2i.DOWN: Vector2i(0, 1), Vector2i.UP: Vector2i(1, 1)}
			tiles.set_cell(cell, GREEN_SOURCE, tails[toward_body], 0)
		else:
			var a := segments[i - 1] - cell
			var b := segments[i + 1] - cell
			var coord := Vector2i.ZERO
			if a.y == 0 and b.y == 0:
				coord = Vector2i(2 + i % 3, 1)
			elif a.x == 0 and b.x == 0:
				var vertical: Array[Vector2i] = [Vector2i(5, 1), Vector2i(0, 2), Vector2i(1, 2)]
				coord = vertical[i % 3]
			else:
				var sum := a + b
				if sum == Vector2i(-1, -1):
					coord = Vector2i(2, 2)
				elif sum == Vector2i(1, -1):
					coord = Vector2i(3, 2)
				elif sum == Vector2i(-1, 1):
					coord = Vector2i(4, 2)
				else:
					coord = Vector2i(5, 2)
			tiles.set_cell(cell, GREEN_SOURCE, coord, 0)


func reset_test() -> void:
	if tiles == null:
		return
	phase = Phase.DORMANT
	moving = false
	_pending.clear()
	_elapsed = 0.0
	blocked_reason = ""
	coins_eaten = 0
	segments = _initial_segments.duplicate()
	direction = _initial_direction
	remaining_coins = _initial_coins.duplicate(true)
	total_coins = remaining_coins.size()
	recorded_path.assign([segments[0]])
	loop_path.clear()
	loop_index = -1
	_loop_anchor = -1
	loop_laps = 0
	loop_error = ""
	for cell: Vector2i in _initial_coins:
		var value: Array = _initial_coins[cell]
		_markers.set_cell(cell, int(value[0]), value[1], int(value[2]))
	eye_sprite.stop()
	eye_sprite.visible = false
	tiles.clear()
	for cell: Vector2i in _initial_pose:
		var pose: Array = _initial_pose[cell]
		tiles.set_cell(cell, GREEN_SOURCE, pose[0], int(pose[1]))
	status_changed.emit()


func handle_key(event: InputEventKey) -> bool:
	if not event.pressed or event.echo:
		return false
	var code := event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
	match code:
		KEY_Q:
			activate()
		KEY_R:
			reset_test()
		KEY_W:
			request_direction(Vector2i.UP)
		KEY_A:
			request_direction(Vector2i.LEFT)
		KEY_S:
			request_direction(Vector2i.DOWN)
		KEY_D:
			request_direction(Vector2i.RIGHT)
		_:
			return false
	return true
