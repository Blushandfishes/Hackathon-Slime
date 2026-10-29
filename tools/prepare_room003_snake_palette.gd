extends "res://tools/build_material_details.gd"
## Narrow the Snake brush to room 003's placed initial pose without editing the map.

const ANIMAL_LAYER: String = "40_animals_动物"
const OUTPUT_PALETTE: String = "res://assets/tiles/tilesets/library_all/room003_snake/40_animals_动物.tres"
const OUTPUT_REPORT: String = "res://docs/room003_snake_palette_plan.json"
const ROOM_003: Rect2i = Rect2i(80, 0, 40, 22)
const SNAKE_SOURCES: Array[int] = [6100, 6101, 6300]


func _run() -> void:
	var scene_hash: String = FileAccess.get_sha256(ACTIVE_SCENE)
	var packed: PackedScene = load(ACTIVE_SCENE) as PackedScene
	if packed == null:
		push_error("Cannot load MainLevels")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	var layer: TileMapLayer = scene.get_node_or_null(ANIMAL_LAYER) as TileMapLayer
	if layer == null or layer.tile_set == null or not layer.tile_set.has_source(6100):
		push_error("The placed Snake layer or source 6100 is missing")
		scene.free()
		quit(1)
		return
	var original: TileSet = layer.tile_set
	var original_hash: String = FileAccess.get_sha256(original.resource_path)
	var kept: Array[Dictionary] = []
	var removed: Array[Dictionary] = []
	var used_coords: Array[Vector2i] = []
	var origin: Vector2i = ROOM_003.end
	for cell: Vector2i in layer.get_used_cells():
		var source_id: int = layer.get_cell_source_id(cell)
		if source_id not in SNAKE_SOURCES:
			continue
		var coords: Vector2i = layer.get_cell_atlas_coords(cell)
		var record: Dictionary = {"cell": [cell.x, cell.y], "source_id": source_id, "atlas": [coords.x, coords.y], "alternative": layer.get_cell_alternative_tile(cell)}
		if ROOM_003.has_point(cell) and source_id == 6100:
			kept.append(record)
			origin = Vector2i(mini(origin.x, cell.x), mini(origin.y, cell.y))
			if coords not in used_coords:
				used_coords.append(coords)
		else:
			removed.append(record)
	if kept.is_empty():
		_errors.append("No static initial Snake pose found in room 003")
	var palette: TileSet = _copy_external(original)
	var non_snake: TileSet = _copy_external(original)
	_filter_snake_patterns(palette)
	_filter_snake_patterns(non_snake)
	for id: int in SNAKE_SOURCES:
		if non_snake.has_source(id):
			non_snake.remove_source(id)
	for id: int in [6101, 6300]:
		if palette.has_source(id):
			palette.remove_source(id)
	var atlas: TileSetAtlasSource = palette.get_source(6100) as TileSetAtlasSource
	for i: int in range(atlas.get_tiles_count() - 1, -1, -1):
		var coords: Vector2i = atlas.get_tile_id(i)
		if coords not in used_coords:
			atlas.remove_tile(coords)
	atlas.resource_name = "Snake / 房间003 / 当前初始青眼形态"
	palette.resource_name = "动物 / 房间003 Snake初始形态"
	var pattern: TileMapPattern = TileMapPattern.new()
	pattern.resource_name = "Snake / 房间003 / 当前初始形态"
	for record: Dictionary in kept:
		var cell: Vector2i = Vector2i(int(record["cell"][0]), int(record["cell"][1]))
		var coords: Vector2i = Vector2i(int(record["atlas"][0]), int(record["atlas"][1]))
		pattern.set_cell(cell - origin, int(record["source_id"]), coords, int(record["alternative"]))
	var pattern_index: int = palette.add_pattern(pattern)
	_compare_sources(palette, non_snake, 0, 0, "All non-Snake animals")
	_compare_patterns(palette, non_snake, 0, 0, "All non-Snake animal patterns")
	if not _errors.is_empty():
		_write_report(scene_hash, original, original_hash, kept, removed, used_coords, origin, pattern_index, palette)
		scene.free()
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_PALETTE.get_base_dir()))
	var saved: TileSet = _save_reload(palette, OUTPUT_PALETTE)
	if saved != null:
		_compare_sources(saved, palette, 0, 0, "Snake palette save/reload")
		_compare_patterns(saved, palette, 0, 0, "Snake pattern save/reload")
		_validate_initial_pose(saved, kept, used_coords, origin, pattern_index)
	if FileAccess.get_sha256(ACTIVE_SCENE) != scene_hash:
		_errors.append("MainLevels changed while preparing the palette")
	if original.resource_path != OUTPUT_PALETTE and FileAccess.get_sha256(original.resource_path) != original_hash:
		_errors.append("Original animal palette changed")
	_write_report(scene_hash, original, original_hash, kept, removed, used_coords, origin, pattern_index, palette)
	for error: String in _errors:
		push_error(error)
	scene.free()
	print("Room 003 Snake palette: %s; %d kept cells, %d static tiles, %d non-Snake sources retained" % ["passed" if _errors.is_empty() else "failed", kept.size(), used_coords.size(), non_snake.get_source_count()])
	quit(0 if _errors.is_empty() else 1)


func _filter_snake_patterns(palette: TileSet) -> void:
	for i: int in range(palette.get_patterns_count() - 1, -1, -1):
		var original: TileMapPattern = palette.get_pattern(i)
		var retained: TileMapPattern = TileMapPattern.new()
		retained.resource_name = original.resource_name
		for cell: Vector2i in original.get_used_cells():
			var source_id: int = original.get_cell_source_id(cell)
			if source_id not in SNAKE_SOURCES:
				retained.set_cell(cell, source_id, original.get_cell_atlas_coords(cell), original.get_cell_alternative_tile(cell))
		if retained.get_used_cells().size() == original.get_used_cells().size():
			continue
		palette.remove_pattern(i)
		if not retained.get_used_cells().is_empty():
			palette.add_pattern(retained, i)


func _validate_initial_pose(saved: TileSet, records: Array[Dictionary], coords: Array[Vector2i], origin: Vector2i, pattern_index: int) -> void:
	if saved.has_source(6101) or saved.has_source(6300):
		_errors.append("The new drawing palette still contains a red-head or animation-scene source")
	var atlas: TileSetAtlasSource = saved.get_source(6100) as TileSetAtlasSource
	if atlas == null or atlas.get_tiles_count() != coords.size():
		_errors.append("Initial pose tile coverage changed")
		return
	for coord: Vector2i in coords:
		if not atlas.has_tile(coord):
			_errors.append("Initial pose tile is missing: %s" % coord)
	var pattern: TileMapPattern = saved.get_pattern(pattern_index)
	if pattern.resource_name != "Snake / 房间003 / 当前初始形态" or pattern.get_used_cells().size() != records.size():
		_errors.append("Saved current-pose pattern is incomplete")
	for record: Dictionary in records:
		var cell: Vector2i = Vector2i(int(record["cell"][0]), int(record["cell"][1])) - origin
		var coord: Vector2i = Vector2i(int(record["atlas"][0]), int(record["atlas"][1]))
		if pattern.get_cell_source_id(cell) != int(record["source_id"]) or pattern.get_cell_atlas_coords(cell) != coord or pattern.get_cell_alternative_tile(cell) != int(record["alternative"]):
			_errors.append("Saved initial pose cell or orientation changed: %s" % cell)


func _write_report(scene_hash: String, original: TileSet, original_hash: String, kept: Array[Dictionary], removed: Array[Dictionary], coords: Array[Vector2i], origin: Vector2i, pattern_index: int, palette: TileSet) -> void:
	var atlas_coords: Array = []
	for coord: Vector2i in coords:
		atlas_coords.append([coord.x, coord.y])
	var report: Dictionary = {"status": "passed" if _errors.is_empty() else "failed", "scene_sha256": scene_hash, "source_palette": original.resource_path, "source_palette_sha256": original_hash, "resource_path": OUTPUT_PALETTE, "layer_name": ANIMAL_LAYER, "keep_cells": kept, "remove_cells": removed, "initial_pose_origin": [origin.x, origin.y], "initial_pose_atlas_coords": atlas_coords, "initial_pose_pattern_index": pattern_index, "initial_pose_pattern_name": "Snake / 房间003 / 当前初始形态", "result_source_count": palette.get_source_count(), "result_pattern_count": palette.get_patterns_count(), "main_scene_modified": false, "errors": _errors}
	var file: FileAccess = FileAccess.open(OUTPUT_REPORT, FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "\t") + "\n")
	file.close()
