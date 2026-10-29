extends SceneTree
## Validate selectable flip phases and Q pause/resume without a clock reset.

const MAIN := "res://scenes/levels/main/main_levels.tscn"
const TEST_SCENE := "res://scenes/levels/tests/room004_mouse_test.tscn"
const CONTROL := "res://scripts/animals/mouse/room004_mouse.gd"
const PALETTE := "res://assets/tiles/tilesets/library_all/mouse_phase_select/40_animals_动物.tres"
const BEFORE_PALETTE := "res://assets/tiles/tilesets/library_all/room004_mouse/40_animals_动物.tres"
const REPORT := "res://docs/room004_mouse_validation.json"
const ANIMALS := "40_animals_动物"
const ROOM := Rect2i(120, 0, 40, 22)

var _checks := 0
var _errors: Array[String] = []
var _main_hash := ""
var _palette_hash := ""
var _before: Dictionary = {}
var _world
var _mouse
var _actual_mouse_count := 0
var _actual_groups: Array[int] = []


func _initialize() -> void:
	call_deferred("_run")


func _check(value: bool, message: String) -> void:
	_checks += 1
	if not value:
		_errors.append(message)
		push_error(message)


func _frames(count: int) -> void:
	for i: int in range(count):
		await physics_frame
		await process_frame


func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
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
	for child: Node in world.get_children():
		if child is TileMapLayer:
			result[str(child.name)] = _cells(child as TileMapLayer)
	return result


func _frame(sprite: Sprite2D) -> int:
	var atlas := sprite.texture as AtlasTexture
	_check(atlas != null, "Mouse uses an explicit atlas frame rather than an independently running animation")
	return roundi(atlas.region.position.x / 16.0) if atlas != null else -1


func _visual(control) -> Array:
	var result: Array = []
	for entry: Dictionary in control.mice:
		var sprite: Sprite2D = entry["sprite"]
		result.append([sprite.global_transform, _frame(sprite)])
	return result


func _expected_transform(layer: TileMapLayer, cell: Vector2i, alternative: int) -> Transform2D:
	var x_axis := Vector2.RIGHT
	var y_axis := Vector2.DOWN
	if alternative & TileSetAtlasSource.TRANSFORM_TRANSPOSE:
		x_axis = Vector2.DOWN
		y_axis = Vector2.RIGHT
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_H:
		x_axis.x = -x_axis.x
		y_axis.x = -y_axis.x
	if alternative & TileSetAtlasSource.TRANSFORM_FLIP_V:
		x_axis.y = -x_axis.y
		y_axis.y = -y_axis.y
	return layer.global_transform * Transform2D(x_axis, y_axis, layer.map_to_local(cell))


func _check_initial(control, layer: TileMapLayer) -> void:
	for entry: Dictionary in control.mice:
		var sprite: Sprite2D = entry["sprite"]
		_check(int(entry["initial_frame"]) == (entry["atlas"] as Vector2i).x, "Both mouse sources use the actually painted flip phase as their starting frame")
		_check(_frame(sprite) == int(entry["initial_frame"]), "Mouse displays exactly its chosen initial frame")
		_check(sprite.global_transform.is_equal_approx(_expected_transform(layer, entry["cell"], int(entry["alternative"]))), "Initial mouse position, scale and transformed alternative match the painted cell")
	_check(is_zero_approx(control.elapsed) and not control.frozen, "Reset restores the running clock at the painted starting pose")


func _check_groups(control) -> void:
	var ownership: Dictionary = {}
	for group_index: int in range(control.groups.size()):
		var group: Dictionary = control.groups[group_index]
		var cells: Array = group["cells"]
		_check(cells.size() == group["sprites"].size() and cells.size() == group["initial_frames"].size(), "A connected group retains every cell, sprite and starting frame")
		for cell: Vector2i in cells:
			_check(not ownership.has(cell), "No painted mouse belongs to multiple groups")
			ownership[cell] = group_index
		var seen: Dictionary = {cells[0]: true}
		var pending: Array = [cells[0]]
		while not pending.is_empty():
			var cell: Vector2i = pending.pop_back()
			for candidate: Vector2i in cells:
				if not seen.has(candidate) and absi(candidate.x - cell.x) == 1 and absi(candidate.y - cell.y) <= 1:
					seen[candidate] = true
					pending.append(candidate)
		_check(seen.size() == cells.size(), "Every wave group is connected by a left/right adjacent or diagonal mouse")
	for a: Vector2i in ownership:
		for b: Vector2i in ownership:
			if absi(a.x - b.x) == 1 and absi(a.y - b.y) <= 1:
				_check(ownership[a] == ownership[b], "All left/right neighbors, including diagonals, share the same rigid group")


func _check_motion_groups(control, solid: TileMapLayer) -> void:
	var initial: Dictionary = {}
	for entry: Dictionary in control.mice:
		initial[entry["cell"]] = (entry["sprite"] as Sprite2D).global_position
	for sample: int in range(40):
		control.advance(0.05)
		for group: Dictionary in control.groups:
			var cells: Array = group["cells"]
			var sprites: Array = group["sprites"]
			_check(str(group.get("motion_mode", "")) == "wave", "The actual painted zigzag chains use travelling wave movement")
			var moved := false
			for i: int in range(cells.size()):
				var position: Vector2 = (sprites[i] as Sprite2D).global_position
				var start: Vector2 = initial[cells[i]]
				_check(is_equal_approx(position.x, start.x), "Wave movement never shifts a mouse horizontally")
				if not is_equal_approx(position.y, start.y):
					moved = true
				for corner: Vector2 in [Vector2(-3.99, -3.99), Vector2(3.99, -3.99), Vector2(-3.99, 3.99), Vector2(3.99, 3.99)]:
					var map_cell := solid.local_to_map(solid.to_local(position + corner))
					_check(solid.get_cell_source_id(map_cell) == -1, "Travelling mice stay in the real free corridor without overlapping solid wall tiles")
				if i > 0:
					var previous: Vector2 = (sprites[i - 1] as Sprite2D).global_position
					_check(absf(position.x - previous.x) <= 8.01 and absf(position.y - previous.y) <= 8.01, "Left/right mice remain connected along the travelling wave without gaps")
			if sample % 10 == 4:
				_check(moved, "The wave chains visibly move within the corridor")
	control.reset_test()


func _check_palette() -> void:
	var palette := load(PALETTE) as TileSet
	var before := load(BEFORE_PALETTE) as TileSet
	_check(palette != null and before != null, "New mouse starting-frame palette and original palette load")
	if palette == null or before == null:
		return
	for source_id: int in [6200, 6201]:
		var static_mouse := palette.get_source(source_id) as TileSetAtlasSource
		_check(static_mouse != null and static_mouse.get_tiles_count() == 4, "Mouse source %d exposes all four independently paintable flip frames" % source_id)
		if static_mouse == null:
			continue
		for i: int in range(4):
			var coord := Vector2i(i, 0)
			_check(static_mouse.has_tile(coord) and static_mouse.get_tile_animation_frames_count(coord) == 1, "Source %d initial frame %d is a deterministic static tile" % [source_id, i + 1])
			_check(static_mouse.get_tile_texture_region(coord) == Rect2i(i * 16, 0, 16, 16), "Source %d initial frame %d uses the exact original 16px crop" % [source_id, i + 1])
	for i: int in range(before.get_source_count()):
		var source_id := before.get_source_id(i)
		if source_id in [6200, 6201]:
			continue
		_check(palette.has_source(source_id), "Unrelated animal source %d is retained" % source_id)
		if not palette.has_source(source_id):
			continue
		var a := before.get_source(source_id) as TileSetAtlasSource
		var b := palette.get_source(source_id) as TileSetAtlasSource
		_check(a != null and b != null and a.texture.resource_path == b.texture.resource_path and a.get_tiles_count() == b.get_tiles_count(), "Unrelated animal source %d keeps its artwork and tile count" % source_id)
		if a != null and b != null:
			for ti: int in range(a.get_tiles_count()):
				_check(b.has_tile(a.get_tile_id(ti)), "Every non-mouse animal tile is still available")
	var frame_patterns: Dictionary = {}
	for i: int in range(palette.get_patterns_count()):
		var pattern := palette.get_pattern(i)
		for cell: Vector2i in pattern.get_used_cells():
			if pattern.get_cell_source_id(cell) in [6200, 6201]:
				frame_patterns["%d/%d" % [pattern.get_cell_source_id(cell), pattern.get_cell_atlas_coords(cell).x]] = true
	_check(frame_patterns.size() == 8, "Patterns offer all four selectable mouse starting frames in both existing sources")


func _synthetic_fixture() -> void:
	for source_id: int in [6200, 6201]:
		await _synthetic_source_fixture(source_id)


func _synthetic_source_fixture(source_id: int) -> void:
	var fixture := Node2D.new()
	fixture.name = "MouseInitialFramesFixture_%d" % source_id
	var animals := TileMapLayer.new()
	animals.name = ANIMALS
	animals.scale = Vector2(0.5, 0.5)
	animals.tile_set = (load(PALETTE) as TileSet).duplicate(true) as TileSet
	fixture.add_child(animals)
	var solid := TileMapLayer.new()
	solid.name = "20_Solid_实体地形"
	solid.scale = Vector2(0.5, 0.5)
	solid.tile_set = TileSet.new()
	solid.tile_set.tile_size = Vector2i(16, 16)
	fixture.add_child(solid)
	var coords: Array[Vector2i] = [Vector2i(125, 5), Vector2i(126, 6), Vector2i(130, 5), Vector2i(130, 6), Vector2i(134, 5), Vector2i(135, 8)]
	var alts: Array[int] = [0, 20480, 4096, 8192, 0, 0]
	for i: int in range(coords.size()):
		animals.set_cell(coords[i], source_id, Vector2i(i % 4, 0), alts[i])
	root.add_child(fixture)
	var script: Script = load(CONTROL)
	var control = script.new()
	control.auto_step = false
	fixture.add_child(control)
	_check(control.setup(fixture), "A synthetic map can choose different starting frames per painted mouse in source %d" % source_id)
	_check(control.mouse_count == 6 and control.groups.size() == 5, "Diagonal neighbors join while vertical-only neighbors, gaps and excessive height differences remain separate")
	_check_initial(control, animals)
	_check_groups(control)
	control.advance(0.25)
	for entry: Dictionary in control.mice:
		_check(_frame(entry["sprite"]) == (int(entry["initial_frame"]) + 1) % 4, "Each chosen starting frame advances from its own phase after 250ms")
	control.advance(0.75)
	for entry: Dictionary in control.mice:
		_check(_frame(entry["sprite"]) == int(entry["initial_frame"]), "All four phase choices return after the original 1-second flip loop")
	control.advance(0.37)
	control.freeze()
	var held := _visual(control)
	var held_time: float = control.elapsed
	control.advance(5.0)
	_check(_visual(control) == held and is_equal_approx(control.elapsed, held_time), "Every selected flip phase freezes without advancing its time")
	control.resume()
	_check(not control.frozen and _visual(control) == held and is_equal_approx(control.elapsed, held_time), "Every selected flip phase resumes at its paused sub-frame progress")
	control.advance(0.25)
	for entry: Dictionary in control.mice:
		var expected_frame := (int(entry["initial_frame"]) + floori((held_time + 0.25 + 0.00000001) * 4.0)) % 4
		_check(_frame(entry["sprite"]) == expected_frame, "Resuming a selected middle flip frame continues its original phase order")
	control.reset_test()
	_check_initial(control, animals)
	fixture.queue_free()
	await _frames(2)


func _run() -> void:
	_main_hash = FileAccess.get_sha256(MAIN)
	_palette_hash = FileAccess.get_sha256(PALETTE)
	_check_palette()
	var original := (load(MAIN) as PackedScene).instantiate()
	_before = _snapshot(original)
	original.free()
	_world = (load(TEST_SCENE) as PackedScene).instantiate()
	root.add_child(_world)
	await _frames(2)
	_mouse = _world.mouse
	_check(is_instance_valid(_mouse) and _mouse.setup_error.is_empty(), "Independent room004 test initializes successfully")
	if not is_instance_valid(_mouse):
		_finish()
		return
	_mouse.auto_step = false
	_mouse.reset_test()
	_actual_mouse_count = _mouse.mouse_count
	var expected_mouse_count := 0
	for cell: Vector2i in _before[ANIMALS]:
		if ROOM.has_point(cell) and int(_before[ANIMALS][cell][0]) in [6200, 6201]:
			expected_mouse_count += 1
	_check(_actual_mouse_count == expected_mouse_count and _mouse.groups.size() == 2, "The actual room004 painted mice are all retained in their two connected chains")
	for group: Dictionary in _mouse.groups:
		_actual_groups.append(group["cells"].size())
	_actual_groups.sort()
	_check(_actual_groups.reduce(func(total: int, value: int) -> int: return total + value, 0) == expected_mouse_count, "The connected chains contain every actual painted mouse")
	_check(_world.preview_room == Vector2i(3, 0), "Camera opens room004")
	var layer := _world.get_node(ANIMALS) as TileMapLayer
	_check_initial(_mouse, layer)
	_check_groups(_mouse)
	var expected_animals: Dictionary = _before[ANIMALS].duplicate(true)
	for entry: Dictionary in _mouse.mice:
		var cell: Vector2i = entry["cell"]
		_check(ROOM.has_point(cell) and expected_animals.has(cell), "Runtime mouse comes from an original room004 painted cell")
		expected_animals.erase(cell)
	_check(_cells(layer) == expected_animals, "Only room004 mouse cells are replaced at runtime; all other animals and Snake stay unchanged")
	_check_motion_groups(_mouse, _world.get_node("20_Solid_实体地形") as TileMapLayer)
	var initial := _visual(_mouse)
	_mouse.advance(0.25)
	for entry: Dictionary in _mouse.mice:
		_check(_frame(entry["sprite"]) == (int(entry["initial_frame"]) + 1) % 4, "Real mice flip at the original 4 FPS")
	_mouse.advance(0.25)
	_check(_visual(_mouse) != initial, "Normal operation visibly moves or flips the real mice")
	_mouse.advance(1.5)
	_check(_visual(_mouse) == initial, "Two-second movement and flip cycles return exactly to the painted pose")
	_mouse.reset_test()
	_mouse.advance(0.37)
	await _tap(KEY_Q)
	_check(_mouse.frozen, "Real Q input freezes the mouse chains")
	var frozen_pose := _visual(_mouse)
	var frozen_time: float = _mouse.elapsed
	_mouse.advance(10.0)
	await _frames(90)
	_check(_visual(_mouse) == frozen_pose and is_equal_approx(_mouse.elapsed, frozen_time), "Q holds the exact current displacement and flip frame across later time and physics frames")
	await _tap(KEY_Q)
	_check(not _mouse.frozen and _visual(_mouse) == frozen_pose and is_equal_approx(_mouse.elapsed, frozen_time), "A second real Q resumes at the exact paused position, frame and clock without resetting")
	_mouse.advance(0.25)
	_check(is_equal_approx(_mouse.elapsed, frozen_time + 0.25) and _visual(_mouse) != frozen_pose, "Resumed motion continues from the old elapsed time instead of restarting the wave")
	for entry: Dictionary in _mouse.mice:
		var expected_frame := (int(entry["initial_frame"]) + floori((frozen_time + 0.25 + 0.00000001) * 4.0)) % 4
		_check(_frame(entry["sprite"]) == expected_frame, "Resumed flipping continues from the paused phase in the original frame order")
	await _tap(KEY_Q)
	var second_pause := _visual(_mouse)
	var second_time: float = _mouse.elapsed
	_mouse.advance(3.0)
	_check(_mouse.frozen and _visual(_mouse) == second_pause and is_equal_approx(_mouse.elapsed, second_time), "A third Q pauses the resumed motion again at its new position and flip frame")
	await _tap(KEY_R)
	_check(not _mouse.frozen and _mouse.elapsed < 0.1, "Real R input restarts normal mouse movement and clears elapsed time")
	_mouse.auto_step = false
	_mouse.reset_test()
	_check_initial(_mouse, layer)
	_mouse.auto_step = true
	await _frames(22)
	_check(_mouse.elapsed > 0.2 and _visual(_mouse) != initial, "Normal mouse motion also advances on the real physics clock")
	await _tap(KEY_Q)
	var auto_frozen := _visual(_mouse)
	await _frames(30)
	_check(_visual(_mouse) == auto_frozen, "Q freezes the actual automatic physics-driven animation")
	var automatic_pause_time: float = _mouse.elapsed
	await _tap(KEY_Q)
	await _frames(18)
	_check(not _mouse.frozen and _mouse.elapsed > automatic_pause_time and _visual(_mouse) != auto_frozen, "A second Q also resumes real physics-driven movement and flipping")
	for layer_name: String in _before:
		if layer_name != ANIMALS:
			_check(_cells(_world.get_node(layer_name) as TileMapLayer) == _before[layer_name], "Independent mouse test preserves all cells in %s" % layer_name)
	_check(FileAccess.get_sha256(MAIN) == _main_hash, "Mouse movement, Q and R never write back to MainLevels")
	_check(FileAccess.get_sha256(PALETTE) == _palette_hash, "Runtime animation never edits the drawing palette")
	_world.queue_free()
	await _frames(2)
	await _synthetic_fixture()
	_finish()


func _finish() -> void:
	var result := {"status": "passed" if _errors.is_empty() else "failed", "checks": _checks, "errors": _errors, "room": 4, "mouse_count": _actual_mouse_count, "connected_group_sizes": _actual_groups, "flip_fps": 4, "motion_period_seconds": 2, "selectable_initial_frames": 4, "selectable_initial_frame_sources": [6200, 6201], "q_freezes_translation_and_frame": _errors.is_empty(), "q_resumes_without_reset": _errors.is_empty(), "main_scene_disk_unchanged": FileAccess.get_sha256(MAIN) == _main_hash, "palette_disk_unchanged": FileAccess.get_sha256(PALETTE) == _palette_hash}
	var file := FileAccess.open(REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(result, "\t") + "\n")
	file.close()
	print("Room004 mouse integration: %s (%d checks, %d mice, groups %s)" % [result["status"], _checks, _actual_mouse_count, _actual_groups])
	quit(0 if _errors.is_empty() else 1)
