extends SceneTree
## Real input, original map geometry and a full 68-step five-coin integration run.

const MAIN := "res://scenes/levels/main/main_levels.tscn"
const TEST_SCENE := "res://scenes/levels/tests/room003_snake_test.tscn"
const REPORT := "res://docs/room003_snake_validation.json"
const PALETTE := "res://assets/tiles/tilesets/library_all/room003_snake/40_animals_动物.tres"
const ANIMALS := "40_animals_动物"
const MARKERS := "70_Interactables_交互标记"
const SOLID := "20_Solid_实体地形"
const COINS: Array[Vector2i] = [Vector2i(95, 9), Vector2i(112, 17), Vector2i(104, 13), Vector2i(107, 7), Vector2i(115, 10)]
const ROUTE: Array[Dictionary] = [{"key": KEY_D, "steps": 15}, {"key": KEY_W, "steps": 4}, {"key": KEY_A, "steps": 8}, {"key": KEY_W, "steps": 6}, {"key": KEY_D, "steps": 11}, {"key": KEY_S, "steps": 3}, {"key": KEY_A, "steps": 20}, {"key": KEY_W, "steps": 1}]

var _checks := 0
var _errors: Array[String] = []
var _world
var _snake
var _before: Dictionary = {}
var _initial_segments: Array = []
var _main_hash := ""
var _palette_hash := ""
var _collected: Array[Dictionary] = []
var _steps := 0
var _route_history: Array[Vector2i] = []
var _loop_steps := 0
var _loop_period := 0
var _loop_laps := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_errors.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _tap(code: Key) -> void:
	_key(code, true)
	await _frames(1)
	_key(code, false)
	await _frames(1)


func _cells(layer: TileMapLayer) -> Dictionary:
	var result: Dictionary = {}
	for cell: Vector2i in layer.get_used_cells():
		result[cell] = [layer.get_cell_source_id(cell), layer.get_cell_atlas_coords(cell), layer.get_cell_alternative_tile(cell)]
	return result


func _snapshot(world: Node) -> Dictionary:
	var result: Dictionary = {}
	for node: Node in world.get_children():
		if node is TileMapLayer:
			result[str(node.name)] = _cells(node as TileMapLayer)
	return result


func _pose_matches_initial() -> void:
	var actual: Dictionary = _cells(_world.get_node(ANIMALS) as TileMapLayer)
	for cell: Vector2i in _snake.tiles.get_used_cells():
		_check(not actual.has(cell), "Dynamic and original animal layers do not double draw a snake cell")
		actual[cell] = [_snake.tiles.get_cell_source_id(cell), _snake.tiles.get_cell_atlas_coords(cell), _snake.tiles.get_cell_alternative_tile(cell)]
	_check(actual == _before[ANIMALS], "Rendered dormant pose exactly matches original atlas coordinates and transformed alternatives")
	_check(_snake.segments == _initial_segments, "Reset preserves original head-to-tail cell order")
	_check(_snake.phase == 0 and not _snake.moving, "Reset returns to dormant blue-eye stationary phase")
	_check(_snake.coins_eaten == 0 and _snake.remaining_coins.size() == 5, "Reset restores five coins and score")
	_check(_cells(_world.get_node(MARKERS) as TileMapLayer) == _before[MARKERS], "Reset restores every original marker and coin")
	_check(_snake.recorded_path == [_initial_segments[0]] and _snake.loop_path.is_empty() and _snake.loop_laps == 0, "Reset discards old travel and loop data while retaining the initial recording anchor")


func _check_palette() -> void:
	var palette: TileSet = load(PALETTE) as TileSet
	_check(palette != null, "Dedicated initial-pose animal palette loads")
	if palette == null:
		return
	_check(not palette.has_source(6300) and not palette.has_source(6101), "Drawing palette has no old 20-scene Snake browser or red-head source")
	_check(palette.has_source(6100), "Initial blue Snake remains drawable")
	var atlas := palette.get_source(6100) as TileSetAtlasSource
	_check(atlas.get_tiles_count() == 8, "Snake drawing palette contains exactly eight used initial-pose tile shapes")
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://docs/room003_snake_palette_plan.json"))
	var pattern := palette.get_pattern(int(plan["initial_pose_pattern_index"]))
	_check(pattern.resource_name == "Snake / 房间003 / 当前初始形态" and pattern.get_used_cells().size() == 20, "One named stamp reconstructs the entire current 20-cell pose")
	var origin := Vector2i(90, 17)
	for raw: Dictionary in plan["keep_cells"]:
		var cell := Vector2i(int(raw["cell"][0]), int(raw["cell"][1]))
		var coords := Vector2i(int(raw["atlas"][0]), int(raw["atlas"][1]))
		_check(pattern.get_cell_source_id(cell - origin) == int(raw["source_id"]) and pattern.get_cell_atlas_coords(cell - origin) == coords and pattern.get_cell_alternative_tile(cell - origin) == int(raw["alternative"]), "Initial pose stamp preserves placed tile and orientation at %s" % cell)
	var original: TileSet = load(str(plan["source_palette"])) as TileSet
	for i: int in range(original.get_source_count()):
		var id := original.get_source_id(i)
		if id in [6100, 6101, 6300]:
			continue
		_check(palette.has_source(id), "Unrelated animal source %d remains available" % id)
		var before := original.get_source(id) as TileSetAtlasSource
		var after := palette.get_source(id) as TileSetAtlasSource
		_check(before != null and after != null and before.texture.resource_path == after.texture.resource_path and before.get_tiles_count() == after.get_tiles_count(), "Unrelated animal source %d keeps original art and tile count" % id)


func _wake() -> void:
	_snake.auto_step = false
	await _tap(KEY_Q)
	_check(_snake.phase == 1, "Real Q input starts in-place eye transition")
	_check(_snake.eye_sprite.visible and _snake.eye_sprite.is_playing(), "Q plays the original directional head animation")
	_check(_snake.eye_sprite.sprite_frames.get_frame_count(_snake.eye_sprite.animation) == 8 and is_equal_approx(_snake.eye_sprite.sprite_frames.get_animation_speed(_snake.eye_sprite.animation), 12.5), "Eye transition uses eight original frames at 12.5 FPS")
	await _frames(47)
	_check(_snake.phase == 2 and not _snake.moving, "Eye animation completes before movement is enabled")
	_check(not _snake.eye_sprite.visible, "Transition overlay hides after completion")
	_check(_snake.tiles.get_cell_source_id(_snake.segments[0]) == 6101, "Activated head uses red-eye source")


func _validate_loop() -> void:
	_check(_snake.phase == 3 and _snake.moving, "Last coin immediately starts continuous path replay")
	var history: Array = _snake.recorded_path.duplicate()
	var circuit: Array = _snake.loop_path.duplicate()
	_check(history == _route_history and history.size() == 69, "Replay records exactly the initial head and all 68 actual successful player steps")
	_loop_period = circuit.size()
	_check(circuit.size() >= history.size() and circuit.slice(0, history.size()) == history, "Closed replay preserves the whole actual path in its original order")
	if circuit.is_empty():
		return
	for i: int in range(circuit.size()):
		var point: Vector2i = circuit[i]
		var next: Vector2i = circuit[(i + 1) % circuit.size()]
		_check(absi(next.x - point.x) + absi(next.y - point.y) == 1, "Replay closure has no teleport or diagonal at index %d" % i)
		_check(Rect2i(80, 0, 40, 22).has_point(point) and (_world.get_node(SOLID) as TileMapLayer).get_cell_source_id(point) == -1, "Every closed path cell stays in room003's free space")
	_check(_snake.loop_index == 68 and _snake.loop_laps == 0 and _snake.segments[0] == circuit[68], "Replay starts at the actual final coin rather than jumping to its first recorded position")
	var unmoved: Array = _snake.segments.duplicate()
	for code: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		await _tap(code)
	_check(_snake.segments == unmoved and not _snake.request_direction(Vector2i.LEFT), "WASD cannot override automatic replay")
	await _tap(KEY_Q)
	_check(_snake.phase == 3 and _snake.segments == unmoved, "Q cannot interrupt or restart automatic replay")
	var expected_index := 68
	for step: int in range(circuit.size() * 3):
		var old_head: Vector2i = _snake.segments[0]
		expected_index = (expected_index + 1) % circuit.size()
		_check(_snake.step_once(), "Replay progresses without stopping at step %d" % step)
		_loop_steps += 1
		var head: Vector2i = _snake.segments[0]
		_check(head == circuit[expected_index], "Replay follows the original path and its safe connector in order")
		_check(absi(head.x - old_head.x) + absi(head.y - old_head.y) == 1, "Replay moves exactly one adjacent grid cell")
		_check(_snake.segments.size() == 25 and _snake.coins_eaten == 5 and _snake.remaining_coins.is_empty(), "Replay preserves the grown Snake and does not create new food or score")
		_check(_snake.phase == 3 and _snake.moving and _snake.blocked_reason.is_empty(), "Replay remains active through repeated path boundaries")
		_check(_snake.recorded_path == history and _snake.loop_path == circuit, "Replay does not append its own movement to the recorded history")
		var occupied: Dictionary = {}
		for cell: Vector2i in _snake.segments:
			_check(Rect2i(80, 0, 40, 22).has_point(cell), "Looping body remains within room003")
			_check((_world.get_node(SOLID) as TileMapLayer).get_cell_source_id(cell) == -1, "Looping body never enters solid terrain")
			_check(not occupied.has(cell), "Looping body remains continuous without self intersection")
			occupied[cell] = true
	_loop_laps = _snake.loop_laps
	_check(_snake.loop_laps == 3 and _snake.loop_index == 68, "Three full replay laps return to the same path position")
	_snake.auto_step = true
	var auto_head: Vector2i = _snake.segments[0]
	await _frames(18)
	_check(_snake.phase == 3 and _snake.moving and _snake.segments[0] != auto_head, "Replay also continues automatically on the real physics clock")
	_check(_snake.recorded_path == history, "Automatic looping leaves the player's recorded route fixed")
	_snake.auto_step = false


func _run() -> void:
	_main_hash = FileAccess.get_sha256(MAIN)
	_palette_hash = FileAccess.get_sha256(PALETTE)
	_check_palette()
	var map: Node = (load(MAIN) as PackedScene).instantiate()
	_before = _snapshot(map)
	map.free()
	var packed: PackedScene = load(TEST_SCENE) as PackedScene
	_check(packed != null, "Isolated room003 test scene loads")
	if packed == null:
		_finish()
		return
	_world = packed.instantiate()
	root.add_child(_world)
	await _frames(3)
	_snake = _world.snake
	_check(is_instance_valid(_snake), "Test scene creates its Snake controller")
	if not is_instance_valid(_snake):
		_finish()
		return
	_initial_segments = _snake.segments.duplicate()
	_check(_snake.segments.size() == 20 and _snake.segments[0] == Vector2i(97, 17) and _snake.segments[-1] == Vector2i(101, 18), "Controller extracts the actual 20-cell placed Snake with correct head and tail")
	_check(_snake.direction == Vector2i.RIGHT and _snake.total_coins == 5, "Controller detects transformed right-facing head and five existing coins")
	_check(_world.preview_room == Vector2i(2, 0), "Test opens room003")
	_pose_matches_initial()
	_snake.auto_step = false
	await _tap(KEY_D)
	_check(_snake.segments == _initial_segments and not _snake.step_once(), "WASD and direct stepping cannot move the dormant Snake")
	_check(not _snake.request_direction(Vector2i.UP), "Dormant movement requests are rejected")
	await _tap(KEY_Q)
	_check(_snake.phase == 1, "Q starts waking")
	var frame_before: int = _snake.eye_sprite.frame
	await _frames(5)
	await _tap(KEY_Q)
	_check(_snake.phase == 1 and _snake.eye_sprite.frame >= frame_before, "Repeated Q does not restart the eye transition")
	await _tap(KEY_W)
	_check(_snake.segments == _initial_segments and not _snake.step_once(), "Body stays fixed throughout the eye transition")
	await _frames(45)
	_check(_snake.phase == 2 and _snake.tiles.get_cell_source_id(_snake.segments[0]) == 6101, "Original head turns red after its transition")
	_check(_snake.segments == _initial_segments, "Q preserves all original body positions")
	_check(not _snake.request_direction(Vector2i.LEFT), "Immediate 180-degree reversal is rejected")
	_check(_snake.request_direction(Vector2i.DOWN), "A perpendicular turn is accepted")
	_check(not _snake.step_once() and _snake.segments == _initial_segments and not _snake.moving and not _snake.blocked_reason.is_empty(), "Self collision stops safely without overwriting body cells")
	# Travel to a real wall, then reach the open right border and reject room004.
	_check(_snake.request_direction(Vector2i.RIGHT), "Safe direction can resume after self collision")
	for i: int in range(20):
		_check(_snake.step_once(), "Approach real wall step %d" % i)
	var wall_pose: Array = _snake.segments.duplicate()
	_check(_snake.segments[0] == Vector2i(117, 17), "Snake reaches the cell immediately before the actual right wall")
	_check(not _snake.step_once() and _snake.segments == wall_pose and not _snake.moving, "Solid layer blocks the next step without partial mutation")
	_check(_snake.request_direction(Vector2i.UP), "Snake can turn away from a wall")
	for i: int in range(11):
		_check(_snake.step_once(), "Open corridor upward step %d" % i)
	_check(_snake.request_direction(Vector2i.RIGHT), "Snake can approach room edge through an open corridor")
	_check(_snake.step_once() and _snake.step_once(), "Snake reaches open room003 edge")
	var edge_pose: Array = _snake.segments.duplicate()
	_check(_snake.segments[0] == Vector2i(119, 6) and not _snake.step_once() and _snake.segments == edge_pose, "Room boundary stops Snake even where solid layer has no wall")
	await _tap(KEY_R)
	_pose_matches_initial()
	await _wake()
	_snake.auto_step = true
	await _tap(KEY_D)
	await _frames(18)
	_check(_snake.segments[0].x > 97 and _snake.segments[0].x < 110 and _snake.moving, "Real D input starts continuous grid movement after awakening")
	await _tap(KEY_R)
	_snake.auto_step = false
	_pose_matches_initial()
	await _wake()
	# Every turn uses actual WASD input; each cell is then advanced deterministically.
	_route_history.append(_snake.segments[0])
	for turn: Dictionary in ROUTE:
		await _tap(int(turn["key"]) as Key)
		for i: int in range(int(turn["steps"])):
			var score_before: int = _snake.coins_eaten
			_check(_snake.step_once(), "Five-coin route advances step %d" % (_steps + 1))
			_steps += 1
			_route_history.append(_snake.segments[0])
			if _snake.coins_eaten > score_before:
				var head: Vector2i = _snake.segments[0]
				_collected.append({"step": _steps, "cell": [head.x, head.y], "length": _snake.segments.size()})
				_check((_world.get_node(MARKERS) as TileMapLayer).get_cell_source_id(head) == -1, "Eating removes the real placed coin at %s" % head)
			_check(_snake.segments.size() == 20 + _snake.coins_eaten, "Snake grows exactly one segment per original coin")
			var occupied: Dictionary = {}
			for cell: Vector2i in _snake.segments:
				_check(Rect2i(80, 0, 40, 22).has_point(cell), "Every body segment remains inside room003")
				_check((_world.get_node(SOLID) as TileMapLayer).get_cell_source_id(cell) == -1, "No body segment enters solid terrain")
				_check(not occupied.has(cell), "Snake body never overlaps itself")
				occupied[cell] = true
	_check(_steps == 68 and _snake.coins_eaten == 5 and _snake.remaining_coins.is_empty() and _snake.segments.size() == 25, "All five current room003 coins are reachable and consumed in 68 safe steps")
	await _validate_loop()
	var expected_markers: Dictionary = _before[MARKERS].duplicate(true)
	for cell: Vector2i in COINS:
		expected_markers.erase(cell)
	_check(_cells(_world.get_node(MARKERS) as TileMapLayer) == expected_markers, "Eating touches only the five room003 coin cells and preserves all other markers")
	for name: String in _before:
		if name in [ANIMALS, MARKERS]:
			continue
		_check(_cells(_world.get_node(name) as TileMapLayer) == _before[name], "Runtime test preserves all original cells in %s" % name)
	await _tap(KEY_R)
	_pose_matches_initial()
	_check(FileAccess.get_sha256(MAIN) == _main_hash, "Q/WASD/coins/reset never write back to MainLevels")
	_check(FileAccess.get_sha256(PALETTE) == _palette_hash, "Runtime private palette never changes the editor's initial-pose palette")
	_world.queue_free()
	await _frames(2)
	_finish()


func _finish() -> void:
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "checks": _checks, "errors": _errors, "room": 3, "original_snake_segments": 20, "original_coins": 5, "route_steps": _steps, "collected": _collected, "recorded_path_cells": _route_history.size(), "loop_period_steps": _loop_period, "loop_steps_checked": _loop_steps, "loop_laps_checked": _loop_laps, "main_scene_disk_unchanged": FileAccess.get_sha256(MAIN) == _main_hash, "palette_disk_unchanged": FileAccess.get_sha256(PALETTE) == _palette_hash}
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
	print("Room003 Snake integration: %s (%d checks, %d route steps, %d errors)" % [report["status"], _checks, _steps, _errors.size()])
	quit(0 if _errors.is_empty() else 1)
